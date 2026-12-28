---
type: architecture
description: The newest supported toolchain and the one before it, how each is selected, and who writes the resolved files.
---

# Supported toolchains

## Decision

Two toolchains are supported, the newest Swift release and the one before it, and both must pass. [`supported-versions.json`](../../scripts/config/supported-versions.json) names them with the systems and runner images each goes with.

The newest is Swift 6.4.4, which `.swift-version` names: Xcode 27.3 on macOS and the swift.org release on Linux and Windows. It is what the local gate, DocC, GitHub Pages, and pull request checks use, and what a new VM is built or provisioned with. The older is Swift 6.3.3 with Xcode 26.6. It proves the floor for consumers, `swift-tools-version: 6.3` and macOS 26: code must compile on both toolchains without raising either, and an API that needs the macOS 27 SDK goes behind `#available` at a leaf seam. CI runs it on the `macos-26` and `ubuntu-24.04` legs and on the macOS version consumers; the last Intel macOS image has no newer Xcode. CI fails a toolchain on a Swift warning in the project's own code; [CONTRIBUTING.md](../../CONTRIBUTING.md#compiler-warnings) says how.

Selection is explicit in one place per environment. In CI, `.github/actions/setup-swift` takes an `xcode` version on macOS and a `swift-version` elsewhere, and a leg that names neither gets the newest. Locally, `mise.toml` sets `DEVELOPER_DIR` to the newest Xcode, a `DEVELOPER_DIR` on a direct SwiftPM command picks another, `TESSERA_LINUX_SWIFT_VERSION` picks the swiftly toolchain for one Lima run, and the Static Linux SDK follows the active compiler through `scripts/linux-sdk-version.sh`. The SwiftPM cache key in CI carries the toolchain label so the two never share a build directory.

`Package.resolved`, `Examples/Package.resolved`, and `Tessera.xcworkspace/xcshareddata/swiftpm/Package.resolved` are written by the newest toolchain only: regenerate them with Xcode 27.3, by `swift package resolve` for the two packages and `xcodebuild -resolvePackageDependencies -workspace Tessera.xcworkspace -scheme TesseraTerminalSnapshotSupport -IDEPackageOnlyUseVersionsFromResolvedFile=NO` for the workspace. The two toolchains resolve genuinely different graphs: xctest-dynamic-overlay ships a Swift 6.4 `Package.swift` that depends on swift-issue-reporting and a `Package@swift-6.0.swift` that does not, so no single root file survives a plain resolve on both. Swift 6.4 needs the swift-issue-reporting pin, and SwiftPM 6.3 prunes it on any plain `swift build`, `swift test`, or `swift package` command. So everything that runs the older toolchain passes `--only-use-versions-from-resolved-file`, which leaves the files alone and fails one that is out of date.

## Why

Consumers move to a new Swift release at their own pace, so supporting the one before the newest keeps the package usable while they do. The newest is the default because it is the compiler the project is built with every day and the one whose diagnostics and formatter are worth meeting first; the older one only has to prove that nothing needs the newer. One `.swift-version` for every platform keeps macOS, Linux, and Windows on the same compiler release.

## Affected plans

- [Toolchain, repository conventions, and plan consolidation](../plans/toolchain-conventions-and-plan-consolidation.md)
- [Terminal I/O concurrency review fixes](../plans/terminal-io-concurrency-review-fixes.md), whose compiler-dependent steps were checked on both toolchains.
