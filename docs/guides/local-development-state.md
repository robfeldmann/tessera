---
type: guide
description: Local Development State
---

# Local Development State

Tessera uses three different kinds of local state. Keeping them separate makes multiple branches and worktrees predictable.

## Quick diagnosis

Run:

```sh
mise run core:doctor
```

This prints the active checkout, the pinned libghostty-vt version, the Ghostty VT cache path, the Lima VM name and mount, and the UTM Windows guest. `mise run vm:status` lists the Tart, Lima, and UTM guests.

## Toolchains

`.swift-version` names the newest supported Swift; the one before it is supported too. On macOS each has its own Xcode: `mise` selects the newest, and `DEVELOPER_DIR` on a direct SwiftPM command selects the other. The Lima VM keeps both toolchains under swiftly and `TESSERA_LINUX_SWIFT_VERSION` picks one per run; `mise run vm:windows-provision` installs the release `.swift-version` names. See [Toolchains](../../CONTRIBUTING.md#toolchains).

## Ghostty VT

`TesseraTerminalSnapshotSupport` links Ghostty's `libghostty-vt` on macOS, Linux, and Windows from a prebuilt artifact bundle: `Package.swift`'s `GhosttyVTLibrary` binary target downloads it from the `ghostty-vt-<version>` release into `.build/artifacts` (SwiftPM keeps a copy in its own cache), and the headers are committed under `Sources/CGhosttyVT/include/ghostty/`. A plain `swift build` or `swift test` needs no Zig. On Linux, SwiftPM needs `unzip` to unpack the bundle.

The pin lives in:

```text
scripts/ghostty-vt-version.txt
```

Only a move to another release prepares the library locally ([Updating Ghostty VT](updating-ghostty-vt.md)). `mise run core:build-libghostty-vt` installs it in a cache shared by every Tessera checkout on the machine, so worktrees do not each fetch and build it, and different branches can keep different versions side by side:

```text
${XDG_CACHE_HOME:-~/.cache}/tessera/libghostty-vt/<version>/<variant>/
```

`scripts/package-libghostty-vt-bundle.sh` copies the library into `.build/ghostty-vt/GhosttyVTLibrary.artifactbundle`, and `TESSERA_GHOSTTY_VT_BUNDLE=local` makes `Package.swift` link that bundle instead of the release. Override the cache with `GHOSTTY_VT_OUTPUT_DIR`, and remove it with:

```sh
mise run core:clean-libghostty-vt
```

## Linux

There are two Linux paths:

1. `mise run linux:build` cross-compiles the library targets with Swift's Static Linux SDK. The SDK installs per user, under SwiftPM's configuration directory, not into this repository, and every toolchain sees it there. It needs a swift.org toolchain: the task uses one that is already the active `swift` (swiftly linked, for example), runs swiftly's toolchain of the same version when Xcode's compiler is active, and stops with advice when neither exists. CI's `static Linux SDK` job runs the same build.
2. `mise run vm:linux-test` uses a Lima VM so tests run on an actual Linux userspace.

The Static Linux SDK metadata lives in `scripts/config/swift-sdks.json`, keyed by Swift version. `scripts/linux-sdk-version.sh` picks the entry that matches the active compiler (`swift --version`), because the SDK must match the compiler that uses it, and falls back to `.swift-version` when the active compiler has no entry. Each supported Swift needs an entry; [Moving to a new Swift](moving-to-a-new-swift.md) covers a change of version.

The Lima VMs are named `tessera-linux-<Ubuntu release>`, and their disks live under `~/.local/share/vms/lima/`: the VM tasks set `LIMA_HOME` for their own commands only, so other Lima users keep their default. [Tessera VMs](vms.md) has the storage, naming, and move details.

A Lima VM mounts one checkout path. If you want multiple worktrees active at the same time, give each worktree its own VM name:

```sh
env TESSERA_LINUX_VM_NAME=tessera-linux-slice6 mise run vm:linux-test
```

Forward focused SwiftPM test arguments after `--` when you do not need the full Linux suite:

```sh
mise run vm:linux-test -- --filter PlatformHandlesTests
```

If the VM is stopped and mounts a different checkout, `mise run vm:linux-test` re-points it at the current one (`limactl edit`), keeping its toolchains and caches. If it is running for another checkout, the task stops instead of silently testing the wrong tree.

You usually do not need to rebuild the Linux VM after switching branches. Each start runs the current `scripts/config/lima/provision.sh`, which installs what is missing. Delete the VM when a YAML file in `scripts/config/lima/` changes: an existing VM keeps the image and settings it was created with.

## Cloud sessions

A Claude Code session in the cloud needs the environment named `tessera`. Its setup script installs the Swift of `.swift-version` from swift.org and the tools of `mise.lock` before the session starts, and its network allows `download.swift.org` and `mise-versions.jdx.dev` for that. The four Linux steps of the gate in `AGENTS.md` run there as written, without Docker.

- No `swift` or `mise` on the path means that the session runs in another environment. Start it again in `tessera`.
- Install a missing tool with `mise install --locked`; without `--locked`, mise rewrites `mise.lock`.
- Zig is turned off there, because its host is blocked. Only building libghostty-vt needs it.
- Nothing there runs macOS or Windows.

## macOS VMs

A macOS work instance (`tessera-macos-26`, `tessera-macos-27`) does not mount the host checkout. `mise run vm:macos-push` delivers the working tree to `~/tessera` in the guest, which keeps its own `.build` between runs, so that state is VM-local. The disks live under `~/.local/share/vms/tart/`; see [Tessera VMs](vms.md).

## Windows (UTM)

The Windows guest is a UTM VM, so its state lives with UTM rather than in the repository:

- `/Applications/UTM.app` (installed by `brew bundle install`).
- `~/Library/Containers/com.utmapp.UTM/Data/Documents/tessera-*.utm`: the guest's bundles, disk included.
- `~/.local/share/vms/utm/<vm>/snapshots/<name>/`: APFS-clone snapshots of the stopped guest's `Data/` (`mise run vm:windows-snapshot <name>`).

`mise run core:doctor` prints UTM.app's presence, each `tessera-*` bundle, and its snapshots, and says how to create a guest when there is none. The guest owns a Git checkout at `C:\Users\tester\tessera` and its own `.build`, so that state is VM-local; `mise run vm:windows-push` delivers the working tree into it. Forward focused SwiftPM test arguments after `--`:

```sh
mise run vm:windows-push
mise run vm:windows-test -- --filter WindowsConsoleModeTests
```

Restore a snapshot (`mise run vm:windows-restore <name>`) to get a clean guest back, and rerun `mise run vm:windows-provision` when `.swift-version` or `scripts/provision-windows-vm.ps1` changes. [Windows VM with UTM](windows-vm.md) has the details. The tags `archive/phase4`, `archive/phase4-review-loop`, `archive/phase4-unicode-demo-stash` and `archive/catalog-workbench` keep abandoned code readable (`git show <tag>:<path>`). They have no branches; do not delete them.
