#!/usr/bin/env python3
"""Makes the page of `TesseraDocs` the front page of the merged documentation.

`docc merge` writes a front page of its own at `/documentation`, a list of the modules, and
takes no other. This puts the page of `TesseraDocs` there instead, and takes the module out of
the archive, so that the page has one address. It also gives the page its button, because DocC
ignores `@CallToAction` on the page of a module.

Swift Package Index does not run this. There `TesseraDocs` comes first in `.spi.yml`, and
`/documentation` leads to its page, without the button.

    scripts/docs-front-page.py ARCHIVE
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path
from typing import Any

MODULE = "TesseraDocs"
PAGE = f"/documentation/{MODULE.lower()}"
# How DocC writes the page in an identifier, and in an address.
NAMES = (f"/documentation/{MODULE}", PAGE)
REPOSITORY = "https://github.com/robfeldmann/tessera"
BUTTON = {
    "kind": "sampleDownload",
    "action": {
        "type": "reference",
        "isActive": True,
        "identifier": REPOSITORY,
        "overridingTitle": "View on GitHub",
    },
}


class FrontPageError(Exception):
    """An archive that is not as `docc merge` leaves it."""


def moved(content: Any) -> Any:
    """What a page says, with the links to itself leading to where it is now."""
    if isinstance(content, dict):
        return {moved(key): moved(value) for key, value in content.items()}
    if isinstance(content, list):
        return [moved(part) for part in content]
    if isinstance(content, str):
        for name in NAMES:
            content = content.replace(name, "/documentation")
    return content


def set_front_page(archive: Path) -> None:
    """Moves the page, as JSON and as Markdown, and takes its module out of the sidebar."""
    data = archive / "data"
    page, markdown = (data / f"{PAGE.lstrip('/')}{suffix}" for suffix in (".json", ".md"))
    for file in (page, markdown):
        if not file.is_file():
            raise FrontPageError(f"{file} is missing; run docs:targets and docs:merge")

    front = moved(json.loads(page.read_text(encoding="utf-8")))
    front["sampleCodeDownload"] = BUTTON
    front["references"][REPOSITORY] = {
        "type": "download",
        "identifier": REPOSITORY,
        "url": REPOSITORY,
        "checksum": None,
    }
    write_json(data / "documentation.json", front)
    (data / "documentation.md").write_text(
        moved(markdown.read_text(encoding="utf-8")), encoding="utf-8"
    )

    index = archive / "index" / "index.json"
    sidebar = json.loads(index.read_text(encoding="utf-8"))
    for roots in sidebar["interfaceLanguages"].values():
        for root in roots:
            root["children"] = [node for node in root["children"] if node.get("path") != PAGE]
    write_json(index, sidebar)

    page.unlink()
    markdown.unlink()
    # The page as HTML, which an archive made for static hosting has.
    shutil.rmtree(archive / PAGE.lstrip("/"), ignore_errors=True)


def write_json(path: Path, content: Any) -> None:
    path.write_text(json.dumps(content, ensure_ascii=False), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("archive", type=Path)
    try:
        set_front_page(parser.parse_args().archive)
    except FrontPageError as error:
        sys.exit(f"docs-front-page: {error}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
