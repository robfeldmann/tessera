---
type: architecture
description: The newest supported toolchain and the one before it, how each is selected, and who writes the resolved files.
---

# Supported toolchains

## Decision

The newest release and the one before it are supported, of Swift, Xcode, macOS, Ubuntu, Windows Server, and Windows 11. A new release retires the oldest in the same change, a patch release replaces the one it follows, and a version its maker no longer supports leaves early. A release is a minor version of Swift, a yearly version of macOS or Windows, and a long-term support version of Ubuntu.

[`supported-versions.json`](../../scripts/config/supported-versions.json) is the one file that names them, as two sets, `newest` and `older`, with the runner images and VM images that have each. Newest pairs with newest and older with older, so each version is tested once rather than in every combination. The tables in the [README](../../README.md#requirements-and-supported-platforms) and [CONTRIBUTING](../../CONTRIBUTING.md#toolchains) are rendered from the file by `scripts/version_tables.py`, and `scripts/supported_versions.py` fails the lint when another file disagrees with it. [Moving to a new Swift](../guides/moving-to-a-new-swift.md) is how the file changes.

## What runs when

The newest set is what the project is built with: `.swift-version` names its Swift, and the local gate, DocC, GitHub Pages, and every pull request use it. The older set runs on GitHub every night that `main` has changed, on a pull request labeled `test-older-versions`, on demand, and before a release is drafted. Both sets call one reusable workflow, so a check is named `<set> / <job>` and no check name carries a version: a move to a new release leaves the required checks alone.

The older set proves the floor for consumers, which is its Swift's `swift-tools-version` and its macOS as the deployment target. Code must compile with both toolchains without raising either, and an API that needs the newer SDK goes behind `#available` at a leaf seam. A Swift warning in the project's own code fails the tests of either set; [CONTRIBUTING.md](../../CONTRIBUTING.md#compiler-warnings) says how.

## How a toolchain is selected

Selection is explicit in one place per environment. In CI, each set's first job reads the file and passes an `xcode` version on macOS and a `swift-version` elsewhere to `.github/actions/setup-swift`; a job that passes neither gets the newest. Locally, `mise.toml` sets `DEVELOPER_DIR` to the newest Xcode, a `DEVELOPER_DIR` on a direct SwiftPM command picks another, each Lima guest runs its set's Ubuntu and Swift and `TESSERA_LINUX_SWIFT_VERSION` picks another swiftly toolchain for one run, and the Static Linux SDK follows the active compiler through `scripts/linux-sdk-version.sh`. The SwiftPM cache key in CI carries the toolchain label so the two never share a build directory.

## Resolved files

`Package.resolved`, `Examples/Package.resolved`, and `Tessera.xcworkspace/xcshareddata/swiftpm/Package.resolved` are written by the newest toolchain only: regenerate them with its Xcode, by `swift package resolve` for the two packages and `xcodebuild -resolvePackageDependencies -workspace Tessera.xcworkspace -scheme TesseraTerminalSnapshotSupport -IDEPackageOnlyUseVersionsFromResolvedFile=NO` for the workspace. The two toolchains resolve genuinely different graphs: xctest-dynamic-overlay ships a Swift 6.4 `Package.swift` that depends on swift-issue-reporting and a `Package@swift-6.0.swift` that does not, so no single root file survives a plain resolve on both. Swift 6.4 needs the swift-issue-reporting pin, and SwiftPM 6.3 prunes it on any plain `swift build`, `swift test`, or `swift package` command. So everything that runs the older toolchain passes `--only-use-versions-from-resolved-file`, which leaves the files alone and fails one that is out of date.

## Why

Consumers move to a new release at their own pace, so supporting the one before the newest keeps the package usable while they do. The newest is the default because it is the compiler the project is built with every day and the one whose diagnostics and formatter are worth meeting first; the older one only has to prove that nothing needs the newer. That is also why a pull request does not wait for it: a break shows within a day, and the label runs it early for a change that is likely to cause one. One `.swift-version` for every platform keeps macOS, Linux, and Windows on the same compiler release.
