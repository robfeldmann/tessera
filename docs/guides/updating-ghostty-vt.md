---
type: guide
description: Moving Tessera to a new libghostty-vt release, from verifying its files to publishing the bundle.
---

# Updating Ghostty VT

`scripts/ghostty-vt-version.txt` names the [libghostty-vt release](https://lib.ghostty.org/vt/installing.html) Tessera uses. Nobody needs Ghostty's files to build or test Tessera: `.github/workflows/ghostty-vt.yml` packs the release into one bundle and publishes it as the `ghostty-vt-<version>` prerelease, and `Package.swift` downloads that by URL and checksum. [libghostty-vt distribution](../architecture/libghostty-vt-distribution.md) records why.

Update when Tessera needs a fix or an API from a newer release. libghostty-vt has its own versions, apart from the Ghostty app's; read the notes of every release between the two.

## Update process

1. Write the version and install the release for this Mac, copying its headers into the repository:

   ```sh
   echo <version> > scripts/ghostty-vt-version.txt
   mise run core:build-libghostty-vt -- --update-headers
   ```

   Review the diff of `Sources/CGhosttyVT/include/ghostty/`: it is the C API Tessera compiles against. Without `--update-headers`, the script fails when the committed headers differ from the release's.

   If `minimum_zig_version` in the source release's `build.zig.zon` changed, move `zig` in `mise.toml` (then `mise install` to update `mise.lock`), and `zig_version` in `scripts/config/lima/tessera-linux.yaml` to it. An existing Lima instance keeps the provisioning script it was created with: recreate it, or edit its copy with `limactl edit`.

   Ghostty may build its Windows library with another Zig than that minimum; `strings` on the library shows which. When it changed, disassemble `__chkstk` in `compiler_rt.obj` on both architectures. It replaces Microsoft's in the whole program, so it must only probe the stack and leave the stack pointer alone.

2. If the C API changed, update the boundary between `CGhosttyVT` and `VirtualTerminal` only. Several parameters are `void *`, so a changed type can compile and fail only in the tests.

3. Pack a local bundle and test against it:

   ```sh
   scripts/package-libghostty-vt-bundle.sh
   TESSERA_GHOSTTY_VT_BUNDLE=local swift test
   ```

   `TESSERA_GHOSTTY_VT_BUNDLE=local` makes `Package.swift` link `.build/ghostty-vt/GhosttyVTLibrary.artifactbundle` instead of the published bundle. For Linux, run `scripts/build-libghostty-vt.sh` and the same two commands in `limactl shell tessera-linux-26.04`; each run adds its variant to the bundle. For Windows, in the guest after `mise run vm:windows-push`:

   ```powershell
   $bash = "$env:ProgramFiles\Git\bin\bash.exe"
   & $bash scripts/build-libghostty-vt.sh
   & $bash scripts/package-libghostty-vt-bundle.sh
   $env:TESSERA_GHOSTTY_VT_BUNDLE = "local"; swift test --no-parallel
   ```

   Ghostty never runs its Windows arm64 library, so do not skip this in the arm64 guest.

4. Check the licenses of what the archives contain. `deps/libghostty-vt-third-party.json` in the source release lists the third-party code; the entries with `"use": "linked"` are in the library. Compare it, and `zig ar t` on an archive of each platform, with the table in `scripts/ghostty-vt-licenses/README.md`, and update that directory and `THIRD_PARTY_NOTICES.md`.

5. Open the pull request. Its `test` jobs link the previous bundle until step 7, so they can fail and do not test the new version. To build every variant without publishing, run `gh workflow run ghostty-vt.yml --ref <branch>`.

6. Publish the bundle by tagging the pull request's head commit:

   ```sh
   tag="ghostty-vt-$(cat scripts/ghostty-vt-version.txt)"
   git tag "$tag"
   git push origin "$tag"
   ```

   The workflow publishes only when the tag names the version and all seven variants built. If a job fails, what to do depends on the cause:

   - **Outside the repository**, such as a failed download or a lost runner: run `gh run rerun <run-id> --failed`. A rerun uses the commit the run started from, so it never picks up a fix to a script or to the workflow.
   - **In the repository, and the release has no zip yet:** commit the fix to the pull request, then move the tag to it with `git tag -f "$tag"` and `git push -f origin "$tag"`, which starts a new run.
   - **In the repository, and the release has its zip:** leave the tag and [publish the version again](#publishing-a-version-again) under a new one.

7. In the `GhosttyVTLibrary` block of `Package.swift`, replace the tag in the URL and set `checksum` to the contents of the release's `checksum.txt`. Push; every CI job now links the new bundle. Give the pull request the label `test-older-versions` before the merge: only the older set has an Intel Mac, so without it nothing runs the bundle's x86_64 macOS slice until the zip is pinned on `main`, and a published zip is permanent.

## Publishing a version again

A published zip never changes, because every `Package.swift` that pins its checksum would stop resolving. To publish the same version again, for example after fixing the workflow, push the tag `ghostty-vt-<version>-r<N>`, with N of 2 or more, and point `Package.swift` at it.

Two inputs of a manual run on a tag relax the workflow's checks:

- `replace-assets` replaces the zip of a release that no commit of `Package.swift` references yet.
- `allow-partial` publishes without a variant that cannot be built. Record why in the pull request.

## Variants

| Variant                                 | Triples                                                       | Made from                                    |
| --------------------------------------- | ------------------------------------------------------------- | -------------------------------------------- |
| `macos-universal`                       | `arm64-apple-macosx`, `x86_64-apple-macosx`                   | Ghostty's XCFramework                        |
| `linux-x86_64`, `linux-arm64`           | `x86_64-unknown-linux-gnu`, `aarch64-unknown-linux-gnu`       | The source release, for glibc 2.28           |
| `linux-musl-x86_64`, `linux-musl-arm64` | `x86_64-swift-linux-musl`, `aarch64-swift-linux-musl`         | The source release, for the Static Linux SDK |
| `windows-x86_64`, `windows-arm64`       | `x86_64-unknown-windows-msvc`, `aarch64-unknown-windows-msvc` | Ghostty's Windows zips                       |

Any host can install a Linux or Windows variant: `scripts/build-libghostty-vt.sh --variant linux-musl-arm64`. Only the Linux variants are compiled. Installs and downloads go under `${XDG_CACHE_HOME:-~/.cache}/tessera/libghostty-vt/`, or `GHOSTTY_VT_OUTPUT_DIR`.

## Verified downloads

`scripts/fetch-libghostty-vt.sh` is the only way a file of a release gets in. It refuses a file unless Ghostty's minisign key signed both it and the release's `SHA256SUMS`, each under its own name, and its checksum is the one listed there. The public key is `scripts/ghostty-vt-minisign.pub`, from [Ghostty's installation page](https://lib.ghostty.org/vt/installing.html). The script downloads the minisign it runs, pinned by checksum in the script.

If a signature stops matching for a new release, do not replace the key until Ghostty's own documentation shows the new one and says why it changed.

## Avoid

- Do not commit `libghostty-vt` binaries; they ship only as release assets.
- Do not move or delete a published `ghostty-vt-*` tag: released versions of Tessera point at it.
- Do not expose Ghostty types from public Tessera modules.
