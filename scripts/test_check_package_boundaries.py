"""Unit tests for the SwiftPM view-layer package-boundary checker."""

from __future__ import annotations

import importlib.util
import io
import unittest
from pathlib import Path


CHECKER_PATH = Path(__file__).with_name("check-package-boundaries.py")
SPEC = importlib.util.spec_from_file_location("check_package_boundaries", CHECKER_PATH)
assert SPEC and SPEC.loader
checker = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(checker)


class PackageBoundaryTests(unittest.TestCase):
    def package(self, dependencies: dict[str, list[str]]) -> dict[str, object]:
        return {
            "targets": [
                {"name": name, "target_dependencies": target_dependencies}
                for name, target_dependencies in dependencies.items()
            ]
        }

    def valid_package(self) -> dict[str, object]:
        return self.package(
            {
                "TesseraCore": [
                    "TesseraTerminalANSI",
                    "TesseraTerminalBuffer",
                    "TesseraTerminalCore",
                    "TesseraTerminalInput",
                ],
                "TesseraLayout": [
                    "TesseraCore",
                    "TesseraTerminalANSI",
                    "TesseraTerminalBuffer",
                    "TesseraTerminalCore",
                ],
                "TesseraWidgets": [
                    "TesseraCore",
                    "TesseraLayout",
                    "TesseraTerminalANSI",
                    "TesseraTerminalBuffer",
                    "TesseraTerminalCore",
                    "TesseraTerminalInput",
                ],
                "TesseraRuntime": ["TesseraCore", "TesseraTerminalInput"],
                "Tessera": [
                    "TesseraCore",
                    "TesseraLayout",
                    "TesseraRuntime",
                    "TesseraTerminal",
                    "TesseraWidgets",
                ],
                "TesseraHarness": [
                    "TesseraCore",
                    "TesseraRuntime",
                    "TesseraTerminal",
                    "TesseraTerminalCore",
                    "TesseraTerminalInMemory",
                    "TesseraTerminalInput",
                    "TesseraTerminalSnapshotSupport",
                ],
                "TesseraTerminalInMemory": [
                    "TesseraTerminal",
                    "TesseraTerminalCore",
                    "TesseraTerminalIO",
                ],
                "TesseraTern": [
                    "TesseraCore",
                    "TesseraLayout",
                    "TesseraRuntime",
                    "TesseraTerminalANSI",
                    "TesseraTerminalBuffer",
                    "TesseraTerminalCore",
                    "TesseraTerminalInput",
                    "TesseraTerminalRendering",
                    "TesseraWidgets",
                ],
                "TesseraTernTests": ["TesseraTern", "TesseraWidgets"],
                "TesseraLocales": ["TesseraCore", "TesseraWidgets"],
                "TesseraLocalesTests": ["TesseraLocales", "TesseraWidgets"],
                "TesseraTestSupport": [
                    "TesseraCore",
                    "TesseraTerminalTestSupport",
                ],
            }
        )

    def test_accepts_the_intended_acyclic_view_graph(self) -> None:
        self.assertEqual(checker.check_package_boundaries(self.valid_package()), [])

    def test_a_sample_may_link_every_library_and_no_other_target_may(self) -> None:
        package = self.valid_package()
        sample = {
            "name": "BoxViews",
            "type": "snippet",
            "target_dependencies": ["Tessera", "TesseraTern"],
        }
        package["targets"].append(sample)
        self.assertEqual(checker.check_package_boundaries(package), [])
        sample["type"] = "executable"
        self.assertNotEqual(checker.check_package_boundaries(package), [])

    def test_a_listed_layering_breach_passes_and_an_unlisted_edge_fails(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        by_name = {target["name"]: target for target in targets}
        by_name["TesseraLayout"]["target_dependencies"].append("TesseraTerminalInput")

        self.assertEqual(
            checker.check_package_boundaries(package),
            ["TesseraLayout -> TesseraTerminalInput"],
        )

    def test_a_listed_breach_the_manifest_no_longer_has_fails(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        by_name = {target["name"]: target for target in targets}
        by_name["TesseraCore"]["target_dependencies"].remove("TesseraTerminalANSI")

        self.assertEqual(
            checker.check_package_boundaries(package),
            [
                "TesseraCore -> TesseraTerminalANSI is in KNOWN_LAYERING_BREACHES "
                "but not in the manifest"
            ],
        )

    def test_reports_each_forbidden_direct_edge_in_order(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        targets[0]["target_dependencies"].append("TesseraTerminalIO")
        targets[2]["target_dependencies"].append("TesseraTerminalRendering")

        self.assertEqual(
            checker.check_package_boundaries(package),
            [
                "TesseraCore -> TesseraTerminalIO",
                "TesseraWidgets -> TesseraTerminalRendering",
            ],
        )

    def test_reports_forbidden_runtime_and_harness_edges(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        by_name = {target["name"]: target for target in targets}
        by_name["TesseraRuntime"]["target_dependencies"].append("TesseraTerminalIO")
        by_name["TesseraHarness"]["target_dependencies"].append("TesseraTerminalRendering")

        self.assertEqual(
            checker.check_package_boundaries(package),
            [
                "TesseraRuntime -> TesseraTerminalIO",
                "TesseraHarness -> TesseraTerminalRendering",
            ],
        )

    def test_the_harness_may_take_the_in_memory_terminal_but_not_test_support(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        by_name = {target["name"]: target for target in targets}
        by_name["TesseraHarness"]["target_dependencies"].extend(
            ["TesseraTerminalTestSupport", "TesseraTestSupport"]
        )

        self.assertEqual(
            checker.check_package_boundaries(package),
            [
                "TesseraHarness -> TesseraTerminalTestSupport",
                "TesseraHarness -> TesseraTestSupport",
            ],
        )

    def test_the_in_memory_terminal_links_no_snapshot_or_test_support_target(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        by_name = {target["name"]: target for target in targets}
        by_name["TesseraTerminalInMemory"]["product_dependencies"] = [
            "SnapshotTesting",
            "CustomDump",
        ]
        by_name["TesseraTerminalInMemory"]["target_dependencies"].extend(
            ["TesseraTerminalSnapshotSupport", "TesseraTerminalTestSupport"]
        )

        self.assertEqual(
            checker.check_package_boundaries(package),
            [
                "TesseraTerminalInMemory -> TesseraTerminalSnapshotSupport",
                "TesseraTerminalInMemory -> TesseraTerminalTestSupport",
                "TesseraTerminalInMemory -> product CustomDump",
                "TesseraTerminalInMemory -> product SnapshotTesting",
            ],
        )

    def test_reports_forbidden_product_dependencies(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        targets[0]["product_dependencies"] = ["UnexpectedProduct"]

        self.assertEqual(
            checker.check_package_boundaries(package),
            ["TesseraCore -> product UnexpectedProduct"],
        )

    def test_accepts_high_level_test_support_products(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        targets[-1]["product_dependencies"] = [
            "SnapshotTesting",
            "SnapshotTestingCustomDump",
        ]

        self.assertEqual(checker.check_package_boundaries(package), [])

    def test_accepts_argument_parser_in_the_harness_and_nowhere_else(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        by_name = {target["name"]: target for target in targets}
        by_name["TesseraHarness"]["product_dependencies"] = ["ArgumentParser"]
        self.assertEqual(checker.check_package_boundaries(package), [])

        by_name["TesseraRuntime"]["product_dependencies"] = ["ArgumentParser"]
        self.assertEqual(
            checker.check_package_boundaries(package),
            ["TesseraRuntime -> product ArgumentParser"],
        )

    def test_only_its_tests_import_the_locales(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        by_name = {target["name"]: target for target in targets}
        by_name["Tessera"]["target_dependencies"].append("TesseraLocales")
        by_name["TesseraTernTests"]["target_dependencies"].append("TesseraLocales")
        self.assertEqual(
            checker.check_package_boundaries(package),
            ["Tessera -> TesseraLocales", "TesseraTernTests -> TesseraLocales"],
        )

    def test_the_front_page_depends_on_any_module_and_nothing_depends_on_it(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        targets.append(
            {
                "name": "TesseraDocs",
                "target_dependencies": ["Tessera", "TesseraLocales", "TesseraTern"],
                "product_dependencies": [],
            }
        )
        self.assertEqual(checker.check_package_boundaries(package), [])
        targets.append(
            {
                "name": "TesseraDocsTests",
                "target_dependencies": ["TesseraDocs"],
                "product_dependencies": [],
            }
        )
        self.assertEqual(
            checker.check_package_boundaries(package), ["TesseraDocsTests -> TesseraDocs"]
        )

    def test_the_emitter_takes_the_sdk_and_only_its_tests_import_it(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        by_name = {target["name"]: target for target in targets}
        by_name["TesseraTern"]["product_dependencies"] = ["TernCore", "TernWire"]
        self.assertEqual(checker.check_package_boundaries(package), [])

        by_name["TesseraTern"]["target_dependencies"].append("TesseraHarness")
        by_name["TesseraHarness"]["target_dependencies"].append("TesseraTern")
        by_name["TesseraRuntime"]["product_dependencies"] = ["TernWire"]
        by_name["TesseraWidgetsTests"] = {
            "name": "TesseraWidgetsTests",
            "target_dependencies": ["TesseraTern"],
        }
        targets.append(by_name["TesseraWidgetsTests"])
        self.assertEqual(
            checker.check_package_boundaries(package),
            [
                "TesseraRuntime -> product TernWire",
                "TesseraHarness -> TesseraTern",
                "TesseraTern -> TesseraHarness",
                "TesseraWidgetsTests -> TesseraTern",
            ],
        )

    def test_a_terminal_leaf_or_the_catalogue_takes_no_sdk_product(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        targets.extend(
            [
                {
                    "name": "TesseraTerminalANSI",
                    "target_dependencies": ["TesseraTerminalCore"],
                    "product_dependencies": ["TernWire"],
                },
                {
                    "name": "_KindCatalogue",
                    "target_dependencies": ["Tessera"],
                    "product_dependencies": ["TernCore", "TernSDK"],
                },
                {
                    "name": "_ReplayBench",
                    "target_dependencies": ["Tessera"],
                    "product_dependencies": ["TernWire"],
                },
                {
                    "name": "TesseraTernTests",
                    "target_dependencies": ["TesseraTern", "_ReplayBench"],
                    "product_dependencies": ["TernCore", "TernWire"],
                },
            ]
        )

        self.assertEqual(
            checker.check_package_boundaries(package),
            [
                "TesseraTerminalANSI -> product TernWire",
                "_KindCatalogue -> product TernCore",
                "_KindCatalogue -> product TernSDK",
            ],
        )

    def test_only_the_emitter_tests_import_the_replay_bench_reader(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        targets.append(
            {
                "name": "TesseraWidgetsTests",
                "target_dependencies": ["_ReplayBench"],
            }
        )

        self.assertEqual(
            checker.check_package_boundaries(package),
            ["TesseraWidgetsTests -> _ReplayBench"],
        )

    def test_no_library_target_depends_on_the_kind_catalogue(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        targets.append(
            {"name": "TesseraTerminal", "target_dependencies": ["_KindCatalogue"]}
        )

        self.assertEqual(
            checker.check_package_boundaries(package),
            ["TesseraTerminal -> _KindCatalogue"],
        )

    def test_no_other_product_offers_the_target_of_an_internal_one(self) -> None:
        package = self.valid_package()
        package["products"] = [
            {"name": "_KindCatalogue", "targets": ["_KindCatalogue"]},
            {"name": "Tessera", "targets": ["Tessera", "_KindCatalogue"]},
        ]

        self.assertEqual(
            checker.check_package_boundaries(package),
            ["product Tessera -> _KindCatalogue"],
        )

    def test_requires_all_view_layer_targets(self) -> None:
        package = self.valid_package()
        targets = package["targets"]
        assert isinstance(targets, list)
        del targets[1]

        self.assertEqual(
            checker.check_package_boundaries(package),
            ["Missing required view-layer target: TesseraLayout"],
        )

    def test_rejects_invalid_target_dependencies_shape(self) -> None:
        with self.assertRaisesRegex(ValueError, "non-array target_dependencies"):
            checker.check_package_boundaries(
                {"targets": [{"name": "TesseraCore", "target_dependencies": "bad"}]}
            )

    def test_rejects_invalid_product_dependencies_shape(self) -> None:
        with self.assertRaisesRegex(ValueError, "non-array product_dependencies"):
            checker.check_package_boundaries(
                {"targets": [{"name": "TesseraCore", "product_dependencies": "bad"}]}
            )

    def test_main_reports_invalid_json(self) -> None:
        stderr = io.StringIO()

        exit_code = checker.main(io.StringIO("not json"), stderr)

        self.assertEqual(exit_code, 2)
        self.assertIn("Invalid SwiftPM package description", stderr.getvalue())

    def test_main_reports_violations(self) -> None:
        stderr = io.StringIO()

        exit_code = checker.main(
            io.StringIO(
                '{"targets":[{"name":"TesseraCore",'
                '"target_dependencies":["TesseraTerminalIO"]}]}'
            ),
            stderr,
        )

        self.assertEqual(exit_code, 1)
        self.assertEqual(
            stderr.getvalue(),
            "Forbidden package dependency edges:\n"
            "TesseraCore -> TesseraTerminalIO\n"
            "TesseraCore -> TesseraTerminalANSI is in KNOWN_LAYERING_BREACHES "
            "but not in the manifest\n"
            "Missing required view-layer target: TesseraLayout\n"
            "Missing required view-layer target: TesseraWidgets\n"
            "Missing required view-layer target: TesseraRuntime\n"
            "Missing required view-layer target: Tessera\n"
            "Missing required view-layer target: TesseraHarness\n"
            "Missing required view-layer target: TesseraTerminalInMemory\n"
            "Missing required view-layer target: TesseraTestSupport\n"
            "Missing required view-layer target: TesseraLocales\n"
            "Missing required view-layer target: TesseraTern\n",
        )


if __name__ == "__main__":
    unittest.main()
