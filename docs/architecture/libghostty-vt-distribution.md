---
type: architecture
description: How Tessera ships libghostty-vt, so apps that depend on Tessera by version, and Tessera's own builds, never run Zig.
---

# libghostty-vt distribution

## Decision

Tessera ships an official [libghostty-vt release](https://lib.ghostty.org/vt/installing.html), named in `scripts/ghostty-vt-version.txt`, as one SE-0482 static-library artifact bundle published from this repository. `CGhosttyVT` is a source C target that holds the release's headers (`Sources/CGhosttyVT/include/ghostty/`), depends on the `GhosttyVTLibrary` binary target, and links `ntdll` on Windows, which Zig's standard library calls. `Package.swift` points `GhosttyVTLibrary` at the bundle by URL and checksum, and has no `unsafeFlags`.

The bundle holds one static library per variant:

- **macOS:** the universal archive from Ghostty's XCFramework, unchanged.
- **Linux:** glibc and musl archives for x86_64 and arm64, built from Ghostty's source release, because Ghostty publishes no Linux library. The glibc archives target glibc 2.28.
- **Windows:** `ghostty-vt-static.lib` for x86_64 and arm64 from Ghostty's Windows zips, unchanged.

Beside them sit `info.json`, Ghostty's `LICENSE`, and `THIRD_PARTY_LICENSES/`, a copy of `scripts/ghostty-vt-licenses/`. The bundle carries no headers and no module map.

`.github/workflows/ghostty-vt.yml` makes the bundle with the scripts a contributor runs. Every file it takes from Ghostty comes through `scripts/fetch-libghostty-vt.sh`, which checks it against Ghostty's signing key and `SHA256SUMS`. The workflow publishes on a `ghostty-vt-<version>` tag, as a prerelease never marked latest, beside Tessera's own `v<SemVer>` releases. [Updating Ghostty VT](../guides/updating-ghostty-vt.md) is the procedure.

No test, docs, or VM job runs Zig. The `version consumer` CI job proves on macOS, Linux, and Windows that a package depending on Tessera by version links the bundle and runs a Ghostty round trip, and the `static Linux SDK` job does the same for the musl variants.

## Why

An app that depends on Tessera by version and uses the Ghostty-backed harness needs libghostty-vt linked, without installing Zig. Ghostty's own files cannot serve it directly: SwiftPM takes one artifact for all platforms, Ghostty has none for Linux, and its XCFramework covers only Apple platforms. Making the harness's Ghostty part optional would leave Linux and Windows consumers building Zig.

The headers stay in a source target because Xcode 26.6 and Swift Build 6.3.3 do not see a module map inside a transitive artifact bundle. Publishing from this repository keeps the version, the producer, and the manifest's URL in one change. The [research](../research/libghostty-vt-distribution.md) compares the layouts.

## Consequences

- A `ghostty-vt-*` tag and its zip are permanent once a commit of `Package.swift` references them, because a zip made again has other bytes. The workflow refuses to replace one. Publishing a version again takes a new tag, `ghostty-vt-<version>-r<N>`, and so a new URL: SwiftPM also refuses a changed checksum for a URL it has already downloaded into `.build`.
- The archives contain code from other projects, whose licenses require their notices in binary distributions. Those ship in the bundle and are listed in `THIRD_PARTY_NOTICES.md`.
- SwiftPM needs `unzip` on Linux to unpack the bundle.
- On Windows the library links with lld, which SwiftPM uses by default. Microsoft's `link.exe` refuses it (`LNK1143`), so an app linked with plain `swiftc` needs `-use-ld=lld`.
- Ghostty builds its Windows arm64 zip but never runs it, so Tessera's own arm64 tests are the check on that library.
- `swift package experimental-audit-binary-artifact` checks only the host's triple, so the musl variants are not audited; the `static Linux SDK` job links both and runs the x86_64 one instead.

## Affected plans

- [Ship libghostty-vt as a prebuilt binary](../plans/libghostty-vt-binary-distribution.md)
- [Tessera uses Ghostty's official libghostty releases](../plans/official-libghostty-releases.md)
- [Build the Phase 4 view layer with the tooling that proves it](../plans/phase-4-view-layer-and-developer-tooling.md) (as of commit `718a9d89b`), Decision 9 (ii).
