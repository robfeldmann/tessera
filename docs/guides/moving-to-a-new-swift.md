---
type: guide
description: The file that names every supported version, the rule for what it holds, and the first steps of a move to a new release
---

# Moving to a new Swift

`scripts/config/supported-versions.json` names every version Tessera supports. It has two sets, `newest` and `older`, each with Swift, Xcode, macOS, Ubuntu, Windows Server, and Windows 11, plus the GitHub runner labels and VM images that have them. `.swift-version`, the local gate, DocC, and pull request checks use the newest set. A system with `"tested": false` is in the set but gets no job in CI: `.github/workflows/tests.yml` reads each set's jobs from the file with `supported_versions.py --matrix`.

The rule is that the newest release and the one before it are supported. A new release retires the oldest in the same change, and a patch release replaces the one it follows.

A weekly job (`.github/workflows/upkeep.yml`) keeps one issue open while a move is due: a newer release than the file names, an older set that is not the release just before the newest, or a supported system within 12 weeks of losing support. It comments on the issue when a finding is added, and rewrites the issue's text, so keep notes in comments. To see what it would file, run `mise exec -- python3 scripts/version_upkeep.py --dry-run`. A new Xcode counts once a GitHub runner image has it. A failed run means a source could not be read, changed its shape, or no longer lists a version the file names: fix the script or the file. Nobody publishes an end of support for Swift or Xcode, so check those by hand.

## Steps of a move

1. Change the versions in the file. The rule applies to each system on its own: a new Swift and its Xcode move only `swift` and `xcode`, and `macos`, `ubuntu`, and Windows move when that system has a new release. For a new release, move what was `newest` to `older`. For a patch release, change the set it belongs to in place and leave the other alone: a 6.4 patch does not move 6.3 out. The older set's macOS runner must still have the older set's Xcode; when no image does, settle how that macOS gets its Swift before going on. A runner label must have the version: the readmes in [`actions/runner-images`](https://github.com/actions/runner-images) list what each image has. A `vmImage` must exist: its tags are at `ghcr.io/cirruslabs/<image>` for macOS and [cloud-images.ubuntu.com](https://cloud-images.ubuntu.com/releases/) for Ubuntu.

2. Run the check:

   ```sh
   mise exec -- python3 scripts/supported_versions.py --check
   ```

3. Work through its list. The test jobs take their versions and runners from the file; the runner labels of the other jobs and the default Xcode of `setup-swift` are copies. Each line is a file and line number, what the line says, and what is supported there. The check compares the files that keep their own copy of a version, asks `scripts/config/swift-sdks.json` for exactly one entry for each supported Swift, and scans the other tracked files for versions the file no longer names. On a line that says `newest` or `.swift-version`, the first Swift and the first Xcode named must be the newest's. The version tables of the README, CONTRIBUTING, the project status, and the DocC front page are rendered: run `mise exec -- python3 scripts/version_tables.py` after every change to the file, a `tested` flag included, and never edit them by hand.

4. When the older set's Swift or macOS changed, the floor changes with it, as [Supported toolchains](../architecture/toolchain-lanes.md) describes: raise `swift-tools-version` and the deployment target where the check lists them. Remove what only the release that left needed, such as a workaround and the comments that name it. A job that runs no Swift moves to the newest generally available image. When the last Intel runner leaves, decide whether the bundle still ships its `x86_64` macOS slice.

5. Add the new Swift's Static Linux SDK to `scripts/config/swift-sdks.json`, with the checksum from [swift.org's release list](https://www.swift.org/api/v1/install/releases.json), and delete the entry of the release that left.

6. Build and test the package and the Examples with both toolchains, warnings as errors and with `--no-parallel` (tests reach their time limits otherwise), each in its own scratch path so one compiler never reuses the other's build. Run the older one with `DEVELOPER_DIR` on a direct SwiftPM command and `--only-use-versions-from-resolved-file`; `mise` replaces a `DEVELOPER_DIR` set in front of it.

7. Regenerate the three resolved files with the newest toolchain, as [Supported toolchains](../architecture/toolchain-lanes.md) describes. `xcodebuild` needs `-IDEPackageOnlyUseVersionsFromResolvedFile=NO` to change the workspace's.

8. Format with the newest Xcode, with `npm ci` and then `mise run quality:format`: `swift-format` comes from the selected Xcode, so a new one can reformat files. Keep that in a commit of its own, and check that the older formatter agrees.

9. Look for what the check cannot see. The version that was newest is still supported, so a line that uses it to mean the newest passes. Search for the Swift and Xcode versions of both sets, as they were before the move, and read each hit, the workflows first. In the same way search for `.build/`: a workflow or script that spells out where a product is built breaks when the build system changes, and only its own run shows it.

   Read the comments on runners that are pinned to one release, since the reason may have left with an old Swift. An old image may stop at an older Xcode. Add a runner label that actionlint does not know to `.github/actionlint.yaml`. A check is named for its set and system, such as `newest / test (macOS)`, so a move leaves the branch ruleset alone. After changing a runner label, `git grep` the old label: only workflows are compared, and documents name runners and check names too.

10. Move the virtual machines, as [Virtual machines](vms.md) describes. Set `macos.version` in the file to what the guest will really run; `vmImage` is only the image its base starts from, and the two may differ. For each macOS major, run `vm:macos-base`, `vm:macos-clone`, `vm:macos-start`, `vm:macos-push`, and `vm:macos-check`, about an hour each. Run `vm:linux-test` for each Ubuntu release, which installs that set's Swift. Update the Windows guest in place, with a snapshot before it. A guest keeps its old version until this is done, so say only what has been done, and delete an old guest or base only after the new one passes.

11. Say in the changelog which versions are supported now, and the floor when it moved.

12. Run the gate in [CONTRIBUTING](../../CONTRIBUTING.md#the-quality-gate) with empty build folders, then give the pull request the label `test-older-versions`, which runs the older set on it.

## What goes wrong

- A build with a fresh scratch path on a network volume can fail with `repositories/<dependency> already exists`, or with a `.pcm` that is `not a valid module file`. Run it again; if that does not help, build on a local disk.
- Swift 6.4 prints one `Test run with` line for each test bundle. Add them up before comparing test counts with an earlier run.
- `docs:targets` builds with `--build-system native`, which Swift 6.4 deprecates. Swift Build, the default since then, writes re-exported symbols into a module's symbol graph, so the documentation of `Tessera` would repeat every symbol of the modules it exports, and `docs:lint` fails with `Tessera/… has no page`. SwiftPM has no option for it yet ([swift-package-manager#9101](https://github.com/swiftlang/swift-package-manager/issues/9101)). On each move, take the option out and run `mise run docs:lint`; if it passes, leave it out.
- An older Swift on a newer macOS can report a default target one macOS version too high. This affects bare `swiftc` only, not SwiftPM builds.
- A new release can change what builds a package: Swift 6.4 uses Swift Build where 6.3 used the native system, with other paths for products and plans, and other words for some errors. Ask SwiftPM with `--show-bin-path`, and run the gate with empty build folders: one that an older Swift filled still holds the old files.
- With Swift 6.4 each test target is a test bundle of its own, and `swift test list` with an event stream file keeps only the last bundle's events. The gate collects them through a pipe, which has to be on a local disk: a network volume may refuse to open one.
- Code that compiles on macOS can still be ambiguous on another system. Swift 6.4 on Windows also sees a `String.init` of the regex parser that takes `Unicode.Scalar` values, so `String(row.map { $0 == " " ? " " : "#" })` needs `as Character` on a literal. Only the pull request's own run shows this.
- `vm.py` finds a macOS release by its major version, so when both sets name one major, only the newest set's base can be built.
- `softwareupdate` can report success for a macOS update it failed to prepare; only `/var/log/install.log` in the guest says so. `vm:macos-base` compares the version afterwards and stops.
- A toolchain download into a guest that stops moving is usually the network. Measure the speed on the host before looking for a fault in the guest.
- A system on a new architecture needs a Swift that swift.org publishes for it and a variant in the libghostty-vt bundle. Look for both before adding it.
- A job that builds only the Examples must not save the SwiftPM cache under the package's key: it would replace a full build folder with a nearly empty one.
- The version tables are found by their headings, so renaming one means changing `PAGES` in `scripts/version_tables.py`. The tables and the list of required checks in CONTRIBUTING.md take their job names from `SYSTEMS` in `scripts/supported_versions.py`; `version_tables.py --check` names each check the list lacks or has in surplus, and the list is edited by hand.

A mention that is right as it stands, such as the release that added a feature, goes in `ALLOWED` in `scripts/supported_versions.py` with its reason.

`scripts/vm.py` reads the macOS and Ubuntu releases from the file, so it has no copy to change. The `mise-tasks/vm/macos-*` and `linux-*` tasks list the versions themselves, and the check compares them.
