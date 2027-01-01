#!/usr/bin/env python3
"""Checks Swift files against the `custom_rules` of `.swiftlint.yml`.

SwiftLint's static Linux program skips custom rules, so scripts/swiftlint.sh runs this
there. It reads the rules from the configuration and honors `swiftlint:disable` and
`swiftlint:enable` comments. A rule that uses a setting this script does not know is an
error. Only SwiftLint itself, on macOS, reports a disable comment that is no longer needed.
"""

from __future__ import annotations

import re
import sys
from dataclasses import dataclass
from pathlib import Path

CONFIG = Path(".swiftlint.yml")
KNOWN_SETTINGS = {"message", "name", "regex", "severity"}
COMMAND = re.compile(r"swiftlint:(disable|enable)(?::(this|next|previous))?[ \t]+([^\n]*)")


@dataclass(frozen=True)
class Rule:
    identifier: str
    message: str
    pattern: re.Pattern[str]


def unquoted(value: str) -> str:
    """The text of a quoted, one-line YAML scalar."""
    if len(value) >= 2 and value[0] == value[-1] == "'":
        return value[1:-1].replace("''", "'")
    if len(value) >= 2 and value[0] == value[-1] == '"' and "\\" not in value:
        return value[1:-1]
    if value and value[0] not in "'\"|>[{&*!":
        return value
    raise ValueError(f"cannot read the value {value}")


def parse_rules(config: str) -> list[Rule]:
    settings: dict[str, dict[str, str]] = {}
    inside = False
    for line in config.splitlines():
        text = line.strip()
        if not text or text.startswith("#"):
            continue
        indent = len(line) - len(line.lstrip(" "))
        if indent == 0:
            inside = text == "custom_rules:"
        elif inside and indent == 2 and text.endswith(":"):
            settings[text[:-1]] = {}
        elif inside and indent == 4 and settings and ": " in text:
            key, value = text.split(": ", 1)
            if key not in KNOWN_SETTINGS:
                raise ValueError(f"custom rule setting {key} is not supported")
            settings[list(settings)[-1]][key] = unquoted(value.strip())
        elif inside:
            raise ValueError(f"cannot read the custom rules line {text}")
    if not settings:
        raise ValueError("found no custom rules")
    return [
        Rule(name, rule["message"], re.compile(rule["regex"], re.MULTILINE | re.DOTALL))
        for name, rule in settings.items()
    ]


def disabled_lines(source: str, identifier: str) -> set[int]:
    """The lines, from 1, on which comments turn the rule off."""
    lines = source.split("\n")
    disabled: set[int] = set()
    exceptions: dict[int, bool] = {}
    off = False
    for number, line in enumerate(lines, start=1):
        for action, scope, names in COMMAND.findall(line):
            rules = names.split(" - ")[0].split()
            if not {identifier, "all", "custom_rules"} & set(rules):
                continue
            if scope:
                offset = {"this": 0, "next": 1, "previous": -1}[scope]
                exceptions[number + offset] = action == "disable"
            else:
                off = action == "disable"
        if off:
            disabled.add(number)
    for number, is_disabled in exceptions.items():
        if is_disabled:
            disabled.add(number)
        else:
            disabled.discard(number)
    return disabled


def violations(source: str, rules: list[Rule]) -> list[tuple[int, Rule]]:
    found = []
    for rule in rules:
        disabled: set[int] | None = None
        for match in rule.pattern.finditer(source):
            if disabled is None:
                disabled = disabled_lines(source, rule.identifier)
            number = source.count("\n", 0, match.start()) + 1
            if number not in disabled:
                found.append((number, rule))
    return sorted(found, key=lambda item: (item[0], item[1].identifier))


def main(paths: list[str]) -> int:
    try:
        rules = parse_rules(CONFIG.read_text(encoding="utf-8"))
    except (KeyError, ValueError) as error:
        print(f"{CONFIG}: {error}", file=sys.stderr)
        return 1
    failed = False
    for path in paths:
        source = Path(path).read_text(encoding="utf-8")
        for number, rule in violations(source, rules):
            failed = True
            print(f"{path}:{number}: error: {rule.message} ({rule.identifier})")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
