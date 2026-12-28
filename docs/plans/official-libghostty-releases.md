---
type: plan
stage: done
created: 2026-12-27
completed: 2026-12-28
order: 43
description: Tessera's tests and tools use Ghostty's official libghostty releases, starting with 1.1.0, instead of a commit we picked and built ourselves.
---

# Tessera uses Ghostty's official libghostty releases

Tessera's virtual terminal, which its tests and the `tessera` command draw into, runs on a version of libghostty-vt that Ghostty has released and supports. Moving to a newer one means changing a version number and reading its release notes, not choosing a commit from `main`. macOS and Windows use Ghostty's own files; only Linux, for which Ghostty publishes none, is still built from its released source.

## Outcome

Tessera links libghostty-vt 1.1.0. macOS and Windows use the files Ghostty publishes, on Windows for both x86_64 and arm64; the four Linux libraries are compiled from its source release. The workflow refuses a file whose signature or checksum does not match, and packs all seven into the `ghostty-vt-1.1.0` bundle. No recorded screen changed.

On Windows a program that links the bundle needs `lld`, SwiftPM's default linker, because Microsoft's `link.exe` cannot read Ghostty's file. [Updating Ghostty VT](../guides/updating-ghostty-vt.md) says how to move to a newer release.

## Steps

- [x] Tessera compiles and passes every test and scenario against 1.1.0 on macOS
- [x] The Windows package links Ghostty's own library, or we know why it cannot
- [x] The four Linux libraries are built from the 1.1.0 source release
- [x] The release workflow downloads, verifies, and packs the official files
- [x] Owner: approve publishing the 1.1.0 bundle, which can never be replaced (2 minutes)
- [x] `Package.swift` points at the new bundle and every CI job passes
- [x] The update guide and the distribution page describe the new way

## Done when

- `mise run ci:gate` passes, and so do the Linux, Windows, version consumer, and static Linux jobs.
- `scripts/ghostty-vt-version.txt` names a release, and the workflow refuses a file whose signature or checksum does not match.
- No recorded screen changed, or each change is a fix in Ghostty that the pull request names.

## Not doing

- Exposing Ghostty's types in Tessera's public API: the virtual terminal stays the only file boundary that knows them.
- Linking Ghostty's files straight from its site: SwiftPM needs one bundle for all platforms, and an app that depends on Tessera must not need Zig.

## Approach

Ghostty publishes libghostty-vt releases as `vt-<version>` with a stable C interface since 1.0.0 ([installing libghostty-vt](https://lib.ghostty.org/vt/installing.html)). It offers an XCFramework for Apple platforms, Windows zips for x86_64 and arm64, and a source release. The files are signed with minisign and listed in `SHA256SUMS`.

Tessera keeps its own bundle, described in [libghostty-vt distribution](../architecture/libghostty-vt-distribution.md): one static library per platform behind the `CGhosttyVT` target. What changes is where each library comes from.

The headers and the published bundle must match, so they change in one pull request.

Start with `scripts/ghostty-vt-version.txt`, `.github/workflows/ghostty-vt.yml`, `scripts/package-libghostty-vt-bundle.sh`, and `Sources/CGhosttyVT/include/ghostty/`.
