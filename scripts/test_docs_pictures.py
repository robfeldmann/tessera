"""Tests for the pictures of the DocC pages: what is drawn, and what an author has to put right."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    "docs_pictures", Path(__file__).with_name("docs-pictures.py")
)
assert SPEC and SPEC.loader
PICTURES = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = PICTURES
SPEC.loader.exec_module(PICTURES)
ROOT = PICTURES.REPO


class Repository(unittest.TestCase):
    """A scratch repository with one module, one sample, and one page."""

    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.write(
            "Package.swift",
            'let package = Package(name: "kit", targets: [\n.target(\n  name: "Kit"\n)])\n',
        )
        self.write("Sources/Kit/Kit.docc/Box.md", "![A box.](box)\n")
        self.write("Snippets/Kit/Boxes.swift", "Box()\n")
        for name, value in (("REPO", self.root), ("APPS", {})):
            patch = mock.patch.object(PICTURES, name, value)
            patch.start()
            self.addCleanup(patch.stop)

    def write(self, relative: str, text: str) -> Path:
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path


class SampleTests(Repository):
    def refused(self, message: str) -> None:
        with self.assertRaisesRegex(PICTURES.PictureError, message):
            PICTURES.samples()

    def test_a_sample_in_a_modules_folder_is_found(self) -> None:
        self.assertEqual(PICTURES.samples(), [self.root / "Snippets/Kit/Boxes.swift"])

    def test_a_file_name_that_two_modules_use_is_refused(self) -> None:
        self.write("Sources/Other/Other.docc/Other.md", "# Other\n")
        self.write("Snippets/Other/Boxes.swift", "Box()\n")
        self.refused("Snippets/Other/Boxes.swift: Snippets/Kit/Boxes.swift already has a Boxes")

    def test_a_sample_named_like_a_target_is_refused(self) -> None:
        self.write("Snippets/Kit/Kit.swift", "Box()\n")
        self.refused("Snippets/Kit/Kit.swift: Package.swift already has a Kit")

    def test_a_folder_that_is_no_module_is_refused(self) -> None:
        self.write("Snippets/Kti/Cards.swift", "Box()\n")
        self.refused("Snippets/Kti/Cards.swift: a sample belongs in Snippets/<Module>/")

    def test_a_sample_outside_a_modules_folder_is_refused(self) -> None:
        self.write("Snippets/Cards.swift", "Box()\n")
        self.refused("Snippets/Cards.swift: a sample belongs in Snippets/<Module>/")


class DrawingTests(Repository):
    """The script around a harness that draws a picture as its own name."""

    def setUp(self) -> None:
        super().setUp()
        self.apps = {"Boxes": ["box"], "tessera": []}
        self.enterContext(
            mock.patch.multiple(
                PICTURES,
                built=lambda name, *options: Path(name),
                screens=lambda program: [
                    PICTURES.Screen(app, app, "8x3") for app in self.apps[program.name]
                ],
                draw=lambda program, wanted, shown: [
                    (f"{screen.picture}.svg", screen.app.encode()) for screen in wanted
                ],
            )
        )

    def run_main(self, *arguments: str) -> tuple[int | str | None, str]:
        printed = io.StringIO()
        with (
            mock.patch.object(sys, "argv", ["docs-pictures.py", *arguments]),
            contextlib.redirect_stdout(printed),
        ):
            try:
                return PICTURES.main(), printed.getvalue()
            except SystemExit as error:
                return error.code, printed.getvalue()

    def test_check_names_a_missing_a_stale_and_an_unused_picture_and_writes_nothing(self) -> None:
        folder = "Sources/Kit/Kit.docc/Resources/Pictures"
        self.apps["Boxes"] = ["box", "card"]
        stale = self.write(f"{folder}/box.svg", "old")
        unused = self.write(f"{folder}/gone.svg", "gone")
        status, printed = self.run_main("--check")
        self.assertEqual(status, 1)
        for line in ("changed: {}/box.svg", "changed: {}/card.svg", "unused: {}/gone.svg"):
            self.assertIn(line.format(folder), printed)
        self.assertEqual(stale.read_text(encoding="utf-8"), "old")
        self.assertTrue(unused.exists())

        self.assertEqual(self.run_main()[0], 0)
        self.assertEqual(self.run_main("--check")[0], 0)
        self.assertEqual(stale.read_text(encoding="utf-8"), "box")
        self.assertFalse(unused.exists())

    def test_two_pictures_with_one_name_are_refused(self) -> None:
        self.write("Snippets/Kit/Cards.swift", "Card()\n")
        self.apps["Cards"] = ["box"]
        self.assertEqual(
            self.run_main()[0], "docs-pictures: Kit has two pictures named box; rename one"
        )

    def test_an_app_and_a_sample_cannot_share_a_picture_name(self) -> None:
        screen = PICTURES.Screen("box", "live-box", "80x24")
        with mock.patch.object(PICTURES, "APPS", {"Kit": [screen]}):
            self.assertEqual(
                self.run_main()[0], "docs-pictures: Kit has two pictures named box; rename one"
            )

    def test_an_app_picture_is_drawn_by_its_name(self) -> None:
        screen = PICTURES.Screen("logs", "live-log/running", "80x24")
        with mock.patch.object(PICTURES, "APPS", {"Kit": [screen]}):
            self.assertEqual(self.run_main("logs")[0], 0)
        folder = self.root / "Sources/Kit/Kit.docc/Resources/Pictures"
        self.assertEqual([path.name for path in folder.iterdir()], ["logs.svg"])
        self.assertEqual((folder / "logs.svg").read_text(encoding="utf-8"), "live-log/running")

    def test_a_name_nothing_has_is_refused(self) -> None:
        self.assertEqual(
            self.run_main("Boxen")[0], "docs-pictures: no sample or app picture named Boxen"
        )


class FrameTests(unittest.TestCase):
    def test_a_frame_adds_a_margin_around_the_cells_and_moves_none(self) -> None:
        cell = '<rect x="0" y="0" width="10" height="20" fill="#ff0000"/>\n</svg>\n'
        svg = (
            '<svg width="80" height="60" viewBox="0 0 80 60" font-size="16.61">\n'
            f'<rect width="80" height="60" fill="#ffffff"/>\n{cell}'
        )
        self.assertEqual(
            PICTURES.framed(svg.encode()).decode(),
            '<svg width="112" height="92" viewBox="-16 -16 112 92" font-size="16.61">\n'
            f'<rect x="-16" y="-16" width="112" height="92" rx="8" fill="#ffffff"/>\n{cell}',
        )


class StepTests(unittest.TestCase):
    """The steps of an app, played by a harness that draws the last key it was sent."""

    def play(self, *steps: str, picture: str = "deploy") -> list[tuple[str, bytes]]:
        def run(program: Path, *options: object, **_: object) -> tuple[str, str]:
            _, _, _, svg, scenarios = options
            for scenario in Path(str(scenarios)).glob("*.scn"):
                folder = Path(str(svg)) / scenario.stem
                folder.mkdir(parents=True)
                drawn = "start"
                for line in scenario.read_text(encoding="utf-8").splitlines():
                    verb, _, argument = line.partition(" ")
                    if verb == "key" and argument != "F9":
                        drawn = argument
                    elif verb == "shot":
                        (folder / f"{argument}.svg").write_text(drawn, encoding="utf-8")
            return "", ""

        with (
            mock.patch.object(PICTURES, "ran", run),
            mock.patch.object(PICTURES, "program_environment", dict),
            mock.patch.object(PICTURES, "framed", lambda svg: b"framed " + svg),
        ):
            return PICTURES.draw(
                Path("app"), [PICTURES.Screen(picture, "dashboard", "8x3", steps)], set()
            )

    def test_the_picture_is_the_one_after_the_last_step(self) -> None:
        self.assertEqual(
            self.play("key a", "key b"),
            [("deploy.svg", b"framed b"), ("deploy~dark.svg", b"framed b")],
        )

    def test_a_card_has_no_frame(self) -> None:
        self.assertEqual(
            self.play("key a", picture="box-card"),
            [("box-card.svg", b"a"), ("box-card~dark.svg", b"a")],
        )

    def test_a_key_no_view_takes_is_refused(self) -> None:
        with self.assertRaisesRegex(
            PICTURES.PictureError,
            "^app `dashboard`, step `key F9`: it changes nothing on the screen$",
        ):
            self.play("key a", "key F9")

    def test_steps_that_end_where_they_began_are_refused(self) -> None:
        with self.assertRaisesRegex(
            PICTURES.PictureError, "^app `dashboard`: its steps end on the screen it starts with$"
        ):
            self.play("key a", "key start")


class ReadingTests(Repository):
    def test_a_picture_whose_alternative_text_has_brackets_is_shown(self) -> None:
        self.write(
            "Sources/Kit/Kit.docc/List.md",
            '![A box reads "[x] Greet the owl".](list-mono) and ![Plain.](list)\n',
        )
        shown = PICTURES.pictures_shown(self.root / "Sources/Kit/Kit.docc")
        self.assertEqual(shown, {"box", "list", "list-mono"})

    def test_only_a_samples_warnings_count_and_each_once(self) -> None:
        warning = "Snippets/Kit/Boxes.swift:4:7: warning: variable was never used"
        log = (
            f"/work/{warning}\n 4 | var a = 1\n   |     `- warning: variable was never used\n"
            "/work/Sources/Kit/Box.swift:1:1: warning: deprecated\n"
            f"/work/{warning}\n"
        )
        self.assertEqual(PICTURES.warnings(log), [warning])

    def test_a_build_that_warns_about_a_sample_is_refused(self) -> None:
        log = "/work/Snippets/Kit/Boxes.swift:4:7: warning: variable was never used\n"
        with (
            mock.patch.object(PICTURES, "ran", return_value=(log, "")),
            self.assertRaisesRegex(PICTURES.PictureError, "Boxes.swift:4:7: warning"),
        ):
            PICTURES.built("Boxes")

    def test_a_failed_run_says_each_reason_once(self) -> None:
        failures = [{"message": "app `box-end`, step `key x`: it changes nothing"}]
        report = json.dumps({"scenarios": [{"failures": failures}, {"failures": failures}]})
        failed = subprocess.CompletedProcess([], 3, stdout=report, stderr="")
        with (
            mock.patch.object(PICTURES.subprocess, "run", return_value=failed),
            self.assertRaises(PICTURES.PictureError) as raised,
        ):
            PICTURES.ran("Boxes", "run")
        self.assertEqual(
            str(raised.exception),
            "`Boxes run` failed\napp `box-end`, step `key x`: it changes nothing",
        )

    def test_macos_finds_swift_testing_in_the_selected_developer_folder(self) -> None:
        with (
            mock.patch.object(PICTURES.sys, "platform", "darwin"),
            mock.patch.dict(PICTURES.os.environ, {"DEVELOPER_DIR": "/X.app/Contents/Developer"}),
        ):
            environment = PICTURES.program_environment()
        platform = "/X.app/Contents/Developer/Platforms/MacOSX.platform/Developer"
        self.assertIn(
            f"{platform}/Library/Frameworks", environment["DYLD_FRAMEWORK_PATH"].split(":")
        )
        self.assertEqual(environment["DYLD_LIBRARY_PATH"], f"{platform}/usr/lib")


class RereadTests(Repository):
    """Pages whose picture changed since a commit, in a scratch repository with a history."""

    PICTURES = "Sources/Kit/Kit.docc/Resources/Pictures"

    def setUp(self) -> None:
        super().setUp()
        self.write("Sources/Kit/Kit.docc/Card.md", "A card.\n\n![A card.](card) ![A box.](box)\n")
        self.git("init", "--quiet")
        self.redraw("old", "box", "card")
        self.git("add", ".")
        self.git("commit", "--quiet", "--message", "base")

    def git(self, *arguments: str) -> None:
        identity = ("-c", "user.name=Owl", "-c", "user.email=owl@example.com")
        quiet = ("-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null")
        subprocess.run(("git", *identity, *quiet, *arguments), cwd=self.root, check=True)

    def redraw(self, text: str, *names: str) -> None:
        for name in names:
            self.write(f"{self.PICTURES}/{name}.svg", text)
            self.write(f"{self.PICTURES}/{name}~dark.svg", text)

    def reread(self, base: str = "HEAD", *, github: bool = False) -> list[str]:
        printed = io.StringIO()
        with (
            mock.patch.object(sys, "argv", ["docs-pictures.py", "--reread", base]),
            mock.patch.dict(PICTURES.os.environ, {"GITHUB_ACTIONS": str(github).lower()}),
            contextlib.redirect_stdout(printed),
        ):
            self.assertEqual(PICTURES.main(), 0)
        return printed.getvalue().splitlines()

    def test_each_page_that_shows_a_changed_picture_is_named_with_its_line(self) -> None:
        self.redraw("new", "box")
        [box, card] = sorted(self.reread())
        self.assertRegex(box, "^Sources/Kit/Kit.docc/Box.md:1: box changed")
        self.assertRegex(card, "^Sources/Kit/Kit.docc/Card.md:3: box changed")

    def test_a_page_whose_card_changed_is_named(self) -> None:
        card = (
            '@Metadata {\n    @PageImage(purpose: card, alt: "A box (thin).", source: "box")\n}\n'
        )
        self.write("Sources/Kit/Kit.docc/Box.md", f"# Box\n\n{card}")
        self.git("commit", "--quiet", "--all", "--message", "card")
        self.redraw("new", "box")
        [box, _] = sorted(self.reread())
        self.assertRegex(box, "^Sources/Kit/Kit.docc/Box.md:4: box changed")

    def test_a_picture_whose_page_changed_too_is_not_named(self) -> None:
        self.redraw("new", "box")
        self.write("Sources/Kit/Kit.docc/Box.md", "![A wide box.](box)\n")
        self.assertEqual(self.reread(), [])

    def test_a_page_that_only_moved_is_named(self) -> None:
        self.git("mv", "Sources/Kit/Kit.docc/Card.md", "Sources/Kit/Kit.docc/Cards.md")
        self.redraw("new", "card")
        [card] = self.reread()
        self.assertRegex(card, "^Sources/Kit/Kit.docc/Cards.md:3: card changed")

    def test_what_the_base_gained_since_the_branch_left_it_does_not_count(self) -> None:
        self.git("branch", "work")
        self.redraw("new", "box")
        self.write("Sources/Kit/Kit.docc/Card.md", "A flat card.\n\n![A card.](card)\n")
        self.git("commit", "--quiet", "--all", "--message", "main moves on")
        self.git("branch", "trunk")
        self.git("checkout", "--quiet", "work")
        self.redraw("new", "card")
        [card] = self.reread("trunk")
        self.assertRegex(card, "Card.md:3: card changed")

    def test_a_dark_picture_and_a_new_one(self) -> None:
        self.write(f"{self.PICTURES}/card~dark.svg", "new")
        self.redraw("new", "list")
        self.git("add", ".")
        [card] = self.reread()
        self.assertRegex(card, "Card.md:3: card changed")

    def test_github_gets_a_warning_for_each_page_and_one_for_too_many(self) -> None:
        self.redraw("new", "card")
        [warning] = self.reread(github=True)
        self.assertRegex(warning, "^::warning file=Sources/Kit/Kit.docc/Card.md,line=3,title=")
        with mock.patch.object(PICTURES, "SHOWN_WARNINGS", 0):
            [warning] = self.reread(github=True)
        self.assertRegex(warning, "^::warning title=Read 1 pages again::.*%0A.*Card.md: card$")


class ManifestTests(unittest.TestCase):
    def test_the_library_lists_every_module_that_importing_it_gives(self) -> None:
        """A sample's build sees a change only in the modules of a library product."""

        def exported(module: str) -> set[str]:
            found = {module}
            for source in (ROOT / "Sources" / module).rglob("*.swift"):
                text = source.read_text(encoding="utf-8")
                for name in re.findall(r"^@_exported import (\w+)", text, re.MULTILINE):
                    found |= exported(name)
            return found

        manifest = (ROOT / "Package.swift").read_text(encoding="utf-8")
        product = re.search(
            r'\.library\(\s*name: "Tessera",\s*targets: \[(.*?)\]', manifest, re.DOTALL
        )
        assert product
        listed = set(re.findall(r'"(\w+)"', product[1]))
        self.assertEqual(
            {name for name in exported("Tessera") if name.startswith("Tessera")}, listed
        )


if __name__ == "__main__":
    unittest.main()
