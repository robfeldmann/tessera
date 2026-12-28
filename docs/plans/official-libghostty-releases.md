---
type: plan
stage: proposed
created: 2026-12-27
order: 43
description: Tessera's tests and tools use Ghostty's official libghostty releases, starting with 1.1.0, instead of a commit we picked and built ourselves.
---

# Tessera uses Ghostty's official libghostty releases

Tessera's virtual terminal, which its tests and the `tessera` command draw into, runs on a version of libghostty-vt that Ghostty has released and supports. Moving to a newer one means changing a version number and reading its release notes, not choosing a commit from `main`. macOS and Windows use Ghostty's own files; only Linux, for which Ghostty publishes none, is still built from its released source.

## Steps

- [ ] Tessera compiles and passes every test and scenario against 1.1.0 on macOS
- [ ] The Windows package links Ghostty's own library, or we know why it cannot
- [ ] The four Linux libraries are built from the 1.1.0 source release
- [ ] The release workflow downloads, verifies, and packs the official files
- [ ] Owner: approve publishing the 1.1.0 bundle, which can never be replaced (2 minutes)
- [ ] `Package.swift` points at the new bundle and every CI job passes
- [ ] The update guide and the distribution page describe the new way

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

All steps but the last land as one pull request, because the headers and the published bundle must match. Until `Package.swift` points at the new bundle, build with `TESSERA_GHOSTTY_VT_BUNDLE=local`, as [Updating Ghostty VT](../guides/updating-ghostty-vt.md) describes; the CI test jobs fail until then.

Start with `scripts/ghostty-vt-version.txt`, `.github/workflows/ghostty-vt.yml`, `scripts/package-libghostty-vt-bundle.sh`, and `Sources/CGhosttyVT/include/ghostty/`.

## Step notes

### Tessera compiles and passes every test and scenario against 1.1.0 on macOS

A trial with the official macOS library passed the package's own tests with no recorded screen changed. It needed edits in `GhosttyKeyEncoder.swift`, whose output buffer is now `UInt8`, and `VirtualTerminal+Ghostty.swift`, both in `Sources/TesseraTerminalSnapshotSupport/`. The owner has the patch. The Examples and the scenario corpus were not run.

- `ghostty_key_encoder_setopt` is now `ghostty_key_encoder_set` and returns a result; the four `GHOSTTY_KITTY_IMAGE_DATA_*` names are `GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_*`.
- `GhosttyStyle` holds its attributes in one flags word, grid references and selections have no `size` field, and a key event's text is a `GhosttyString`.
- `GRAPHEMES_BUF` takes a `GhosttyCodepointBuffer`. The parameter is a `void *`, so passing the old type compiles and only the tests catch it.
- 1.0.2 made emoji with a skin tone two cells wide. Compare `TesseraText` widths with it.

### The Windows package links Ghostty's own library, or we know why it cannot

Ghostty's zips are built for the gnu target. Its documentation supports MSVC, clang, and mingw, but says the static library does not link with `link.exe`; it needs `GHOSTTY_STATIC` defined and `ntdll`. Try it in the Windows guest with Swift's own linker, on x86_64 and on arm64, which Ghostty builds but does not run. If it fails, build Windows from the source release as today, and say so on the distribution page.

### The four Linux libraries are built from the 1.1.0 source release

glibc and musl for x86_64 and arm64, with Zig 0.17, from Ghostty's release tarball and not GitHub's archive of the tag.

### The release workflow downloads, verifies, and packs the official files

Check the signature against a key committed here, then the checksum. The bundle's tag names the version. Recheck the third-party licenses of what is linked in.

### `Package.swift` points at the new bundle and every CI job passes

Take the static Linux job and the version consumer job as the proof, since they link the published bundle.

### The update guide and the distribution page describe the new way

[Updating Ghostty VT](../guides/updating-ghostty-vt.md) still says that no libghostty release exists.
