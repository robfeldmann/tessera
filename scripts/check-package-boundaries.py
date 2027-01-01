#!/usr/bin/env python3
"""Reject view-layer target edges that cross Tessera's ownership boundary."""

from __future__ import annotations

import json
import sys
from collections.abc import Mapping, Sequence
from typing import Any, TextIO


ALLOWED_DIRECT_DEPENDENCIES: dict[str, frozenset[str]] = {
    "TesseraCore": frozenset(
        {"TesseraTerminalBuffer", "TesseraTerminalCore", "TesseraTerminalInput"}
    ),
    "TesseraLayout": frozenset({"TesseraCore"}),
    "TesseraWidgets": frozenset({"TesseraCore", "TesseraLayout"}),
    "TesseraRuntime": frozenset({"TesseraCore", "TesseraTerminalInput"}),
    "Tessera": frozenset(
        {
            "TesseraCore",
            "TesseraLayout",
            "TesseraRuntime",
            "TesseraTerminal",
            "TesseraWidgets",
        }
    ),
    "TesseraHarness": frozenset(
        {
            "TesseraCore",
            "TesseraRuntime",
            "TesseraTerminal",
            "TesseraTerminalANSI",
            "TesseraTerminalBuffer",
            "TesseraTerminalCore",
            "TesseraTerminalInMemory",
            "TesseraTerminalInput",
            "TesseraTerminalSnapshotSupport",
        }
    ),
}
ALLOWED_DIRECT_DEPENDENCIES["TesseraTerminalInMemory"] = frozenset(
    {"TesseraTerminal", "TesseraTerminalCore", "TesseraTerminalIO"}
)
ALLOWED_DIRECT_DEPENDENCIES["TesseraTestSupport"] = frozenset(
    {"TesseraCore", "TesseraTerminalTestSupport"}
)
# The words of dates from Foundation's language data. Nothing imports it, so that a program
# which does not ask for them takes none of that data on.
ALLOWED_DIRECT_DEPENDENCIES["TesseraLocales"] = frozenset(
    {"TesseraCore", "TesseraWidgets"}
)
# The emitter speaks TSP for a graph: the SDK's `TernCore` and `TernWire`, the renderer's
# style encoding for the ANSI rows of its cells nodes, and the kinds' own spacing table
# for the gaps it names. Nothing imports it.
ALLOWED_DIRECT_DEPENDENCIES["TesseraTern"] = frozenset(
    {
        "TesseraCore",
        "TesseraLayout",
        "TesseraRuntime",
        "TesseraTerminalANSI",
        "TesseraTerminalBuffer",
        "TesseraTerminalCore",
        "TesseraTerminalInput",
        "TesseraTerminalRendering",
        "TesseraWidgets",
    }
)
# Edges the sources import against the module graph in docs/spec/module-and-file-layout.md,
# docs/spec/phase-4/executable-architecture-boundaries.md, and
# docs/spec/phase-4/frozen-module-and-ownership-contract.md. They are listed so the manifest
# can declare every module a target imports while any other edge still fails. An entry the
# manifest no longer has fails the check too, so the list shrinks when the layering is fixed.
KNOWN_LAYERING_BREACHES: dict[str, frozenset[str]] = {
    "TesseraCore": frozenset({"TesseraTerminalANSI"}),
    "TesseraLayout": frozenset(
        {"TesseraTerminalANSI", "TesseraTerminalBuffer", "TesseraTerminalCore"}
    ),
    "TesseraWidgets": frozenset(
        {
            "TesseraTerminalANSI",
            "TesseraTerminalBuffer",
            "TesseraTerminalCore",
            "TesseraTerminalInput",
        }
    ),
}
ALLOWED_EXTERNAL_PRODUCTS: dict[str, frozenset[str]] = {
    "TesseraHarness": frozenset({"ArgumentParser"}),
    "TesseraTern": frozenset({"TernCore", "TernWire"}),
    "TesseraTestSupport": frozenset({"SnapshotTesting", "SnapshotTestingCustomDump"}),
}
ALLOWED_PRODUCT_DEPENDENCIES: dict[str, frozenset[str]] = {
    target: ALLOWED_EXTERNAL_PRODUCTS.get(target, frozenset())
    for target in ALLOWED_DIRECT_DEPENDENCIES
}
# Targets nothing else imports, each beside the targets that may, such as its own tests.
# `TesseraDocs` is the front page of the documentation: it has no code, and depends on a
# module only to link its pages.
LEAF_IMPORTERS: dict[str, frozenset[str]] = {
    "TesseraDocs": frozenset(),
    "TesseraLocales": frozenset({"TesseraDocs", "TesseraLocalesTests"}),
    "TesseraTern": frozenset({"TesseraDocs", "TesseraTernTests"}),
    "_KindCatalogue": frozenset({"TesseraTernTests", "_ReplayBench"}),
    "_ReplayBench": frozenset({"TesseraTernTests"}),
}
# The SDK's products, which a target outside the allowlist takes only when it belongs to the
# emitter: its tests, and the replay bench's reader they compile.
SDK_PRODUCTS = frozenset({"TernCore", "TernSDK", "TernWire"})
SDK_PRODUCT_IMPORTERS = frozenset({"TesseraTernTests", "_ReplayBench"})



def package_dependencies(
    package: Mapping[str, Any],
) -> tuple[dict[str, frozenset[str]], dict[str, frozenset[str]]]:
    """Return each declared target's direct target and product dependencies."""
    targets = package.get("targets")
    if not isinstance(targets, Sequence) or isinstance(targets, (str, bytes)):
        raise ValueError("Package description must contain a targets array")

    target_dependencies: dict[str, frozenset[str]] = {}
    product_dependencies: dict[str, frozenset[str]] = {}
    for target in targets:
        if not isinstance(target, Mapping):
            raise ValueError("Package description contains a non-object target")

        # SwiftPM links every sample under `Snippets/` to every library, whatever it imports.
        if target.get("type") == "snippet":
            continue

        name = target.get("name")
        if not isinstance(name, str):
            raise ValueError("Package target is missing a string name")

        target_dependencies[name] = validated_dependencies(
            target,
            name=name,
            key="target_dependencies",
            description="target",
        )
        product_dependencies[name] = validated_dependencies(
            target,
            name=name,
            key="product_dependencies",
            description="product",
        )

    return target_dependencies, product_dependencies


def validated_dependencies(
    target: Mapping[str, Any],
    *,
    name: str,
    key: str,
    description: str,
) -> frozenset[str]:
    """Validate and return one SwiftPM dependency array."""
    raw_dependencies = target.get(key, [])
    if not isinstance(raw_dependencies, Sequence) or isinstance(
        raw_dependencies, (str, bytes)
    ):
        raise ValueError(f"Target {name} has a non-array {key} value")
    if not all(isinstance(dependency, str) for dependency in raw_dependencies):
        raise ValueError(f"Target {name} has a non-string {description} dependency")
    return frozenset(raw_dependencies)


def check_package_boundaries(package: Mapping[str, Any]) -> list[str]:
    """Return deterministic diagnostics for missing or illegal view-layer edges."""
    target_dependencies, product_dependencies = package_dependencies(package)
    violations: list[str] = []

    for target, allowed_dependencies in ALLOWED_DIRECT_DEPENDENCIES.items():
        actual_dependencies = target_dependencies.get(target)
        if actual_dependencies is None:
            violations.append(f"Missing required view-layer target: {target}")
            continue

        breaches = KNOWN_LAYERING_BREACHES.get(target, frozenset())
        for dependency in sorted(actual_dependencies - allowed_dependencies - breaches):
            violations.append(f"{target} -> {dependency}")
        for dependency in sorted(breaches - actual_dependencies):
            violations.append(
                f"{target} -> {dependency} is in KNOWN_LAYERING_BREACHES but not in the manifest"
            )
        actual_products = product_dependencies[target]
        allowed_products = ALLOWED_PRODUCT_DEPENDENCIES[target]
        for dependency in sorted(actual_products - allowed_products):
            violations.append(f"{target} -> product {dependency}")

    # Allowlisted targets are checked above; this catches every other target.
    for target in sorted(target_dependencies):
        if target in ALLOWED_DIRECT_DEPENDENCIES:
            continue
        for leaf in sorted(target_dependencies[target] & LEAF_IMPORTERS.keys()):
            if target not in LEAF_IMPORTERS[leaf]:
                violations.append(f"{target} -> {leaf}")
        if target not in SDK_PRODUCT_IMPORTERS:
            for product in sorted(product_dependencies[target] & SDK_PRODUCTS):
                violations.append(f"{target} -> product {product}")

    violations.extend(shared_internal_products(package))
    return violations


def shared_internal_products(package: Mapping[str, Any]) -> list[str]:
    """Return each target of an internal product that another product offers too.

    A product whose name starts with an underscore is internal to the repository
    (Package.swift), so an app that uses any other product must not build its target.
    """
    violations: list[str] = []
    for product in package.get("products", []):
        for target in sorted(product["targets"]):
            if target.startswith("_") and target != product["name"]:
                violations.append(f"product {product['name']} -> {target}")
    return violations


def main(stdin: TextIO = sys.stdin, stderr: TextIO = sys.stderr) -> int:
    try:
        package = json.load(stdin)
        if not isinstance(package, Mapping):
            raise ValueError("Package description must be a JSON object")
        violations = check_package_boundaries(package)
    except (json.JSONDecodeError, ValueError) as error:
        print(f"Invalid SwiftPM package description: {error}", file=stderr)
        return 2

    if not violations:
        return 0

    print("Forbidden package dependency edges:", file=stderr)
    print("\n".join(violations), file=stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
