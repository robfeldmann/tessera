---
type: guide
description: The file that names every supported version, the rule for what it holds, and the first steps of a move to a new release
---

# Moving to a new Swift

`scripts/config/supported-versions.json` names every version Tessera supports. It has two sets, `newest` and `older`, each with Swift, Xcode, macOS, Ubuntu, Windows Server, and Windows 11, plus the GitHub runner labels and VM images that have them. `.swift-version`, the local gate, DocC, and pull request checks use the newest set. A system with `"tested": false` is in the set but gets no job in CI: `.github/workflows/tests.yml` reads each set's jobs from the file with `supported_versions.py --matrix`.

The rule is that the newest release and the one before it are supported. A new release retires the oldest in the same change, and a patch release replaces the one it follows.

## Steps of a move

1. Change the versions in the file. Move what was `newest` to `older`.

2. Run the check:

   ```sh
   mise exec -- python3 scripts/supported_versions.py --check
   ```

3. Work through its list. The test jobs take their versions and runners from the file; the runner labels of the other jobs and the default Xcode of `setup-swift` are copies. Each line is a file and line number, what the line says, and what is supported there. The check compares the files that keep their own copy of a version, asks `scripts/config/swift-sdks.json` for exactly one entry for each supported Swift, and scans the other tracked files for versions the file no longer names. On a line that says `newest` or `.swift-version`, the first Swift and the first Xcode named must be the newest's. The version tables of the README, CONTRIBUTING, the project status, and the DocC front page are rendered: run `mise exec -- python3 scripts/version_tables.py` after every change to the file, a `tested` flag included, and never edit them by hand.

4. Add the new Swift's Static Linux SDK to `scripts/config/swift-sdks.json`, with the checksum swift.org publishes, and delete the entry of the release that left.

5. Build and test with both toolchains, warnings as errors, each in its own scratch path so one compiler never reuses the other's build. Run the older one with `DEVELOPER_DIR` on a direct SwiftPM command and `--only-use-versions-from-resolved-file`; `mise` replaces a `DEVELOPER_DIR` set in front of it.

6. Regenerate the three resolved files with the newest toolchain, as [Supported toolchains](../architecture/toolchain-lanes.md) describes. `xcodebuild` needs `-IDEPackageOnlyUseVersionsFromResolvedFile=NO` to change the workspace's.

7. Format with the newest Xcode: `swift-format` comes from the selected Xcode, so a new one can reformat files. Keep that in a commit of its own, and check that the older formatter agrees.

8. Look for what the check cannot see. The version that was newest is still supported, so a line that uses it to mean the newest passes. Search for it and read each hit, the workflows first:

   ```sh
   git grep -nE '6\.4\.4|27\.3'
   ```

   Also read what each runner image has: its readme in `actions/runner-images` lists the Xcodes, and an old image may stop at an older one. Add a runner label that actionlint does not know to `.github/actionlint.yaml`. A check is named for its set and system, such as `newest / test (macOS)`, so a move leaves the branch ruleset alone. After changing a runner label, `git grep` the old label: only workflows are compared, and documents name runners and check names too.

9. Say only what has been done about the virtual machines. A new base or a reprovisioned guest has the new version; one that already exists keeps what it had until it is rebuilt.

10. Give the pull request the label `test-older-versions`, which runs the older set on it.

## What goes wrong

- A build with a fresh scratch path on a network volume can fail with `repositories/<dependency> already exists`, or with a `.pcm` that is `not a valid module file`. Run it again; if that does not help, build on a local disk.
- Swift 6.4.4 prints one `Test run with` line for each test bundle. Add them up before comparing test counts with an earlier run.
- `docs:targets` builds with `--build-system native`, which Swift 6.4 deprecates. Swift Build, the default since then, writes re-exported symbols into a module's symbol graph, so the documentation of `Tessera` would repeat every symbol of the modules it exports, and `docs:lint` fails with `Tessera/… has no page`. SwiftPM has no option for it yet ([swift-package-manager#9101](https://github.com/swiftlang/swift-package-manager/issues/9101)). On each move, take the option out and run `mise run docs:lint`; if it passes, leave it out.
- An older Swift on a newer macOS can report a default target one macOS version too high. This affects bare `swiftc` only, not SwiftPM builds.
- A new release can change what builds a package: Swift 6.4 uses Swift Build where 6.3 used the native system, with other paths for products and plans, and other words for some errors. Ask SwiftPM with `--show-bin-path`, and run the gate with empty build folders: one that an older Swift filled still holds the old files.
- With Swift 6.4 each test target is a test bundle of its own, and `swift test list` with an event stream file keeps only the last bundle's events. The gate collects them through a pipe, which has to be on a local disk: a network volume may refuse to open one.
- Code that compiles on macOS can still be ambiguous on another system. Swift 6.4.4 on Windows also sees a `String.init` of the regex parser that takes `Unicode.Scalar` values, so `String(row.map { $0 == " " ? " " : "#" })` needs `as Character` on a literal. Only the pull request's own run shows this.
- A system on a new architecture needs a Swift that swift.org publishes for it and a variant in the libghostty-vt bundle. Look for both before adding it.
- A job that builds only the Examples must not save the SwiftPM cache under the package's key: it would replace a full build folder with a nearly empty one.
- The version tables are found by their headings, so renaming one means changing `PAGES` in `scripts/version_tables.py`. The tables and the list of required checks in CONTRIBUTING.md take their job names from `SYSTEMS` in `scripts/supported_versions.py`; `version_tables.py --check` names each check the list lacks or has in surplus, and the list is edited by hand.

A mention that is right as it stands, such as the release that added a feature, goes in `ALLOWED` in `scripts/supported_versions.py` with its reason.

`scripts/vm.py` reads the macOS releases from the file, so it has no copy to change. The `mise-tasks/vm/macos-*` tasks list the macOS major versions themselves, and the check compares them.
