---
type: guide
description: The file that names every supported version, the rule for what it holds, and the first steps of a move to a new release
---

# Moving to a new Swift

`scripts/config/supported-versions.json` names every version Tessera supports. It has two sets, `newest` and `older`, each with Swift, Xcode, macOS, Ubuntu, Windows Server, and Windows 11, plus the GitHub runner labels and VM images that have them. `baseline` names the set that `.swift-version`, the local gate, and the required checks use. A system with `"tested": false` is in the set but no test suite runs on it automatically; the check does not enforce this, so do not write that CI tests it.

The rule is that the newest release and the one before it are supported. A new release retires the oldest in the same change, and a patch release replaces the one it follows.

## First steps of a move

1. Change the versions in the file.

2. Run the check:

   ```sh
   mise exec -- python3 scripts/supported_versions.py --check
   ```

3. Work through its list. Each line is a file and line number, what the line says, and what is supported there. The check compares the files that keep their own copy of a version, asks for a `scripts/config/swift-sdks.json` entry for each supported Swift, and scans the other tracked files for versions the file no longer names. Changing `baseline` lists the copies of the baseline the same way: on a line that says `baseline` or `.swift-version`, the first Swift and the first Xcode named must be the baseline's.

4. Look for what the check cannot see. After changing `baseline`, lane wording may name the wrong lane:

   ```sh
   git grep -nE 'second (supported )?lane|6\.4 lane'
   ```

   Also reread what the lanes page says about which lane owns the `Package.resolved` files. After changing a runner label, `git grep` the old label: only workflows are compared, and documents name runners and check names too.

A mention that is right as it stands, such as the release that added a feature, goes in `ALLOWED` in `scripts/supported_versions.py` with its reason.

`scripts/vm.py` reads the macOS releases from the file, so it has no copy to change. The `mise-tasks/vm/macos-*` tasks list the macOS major versions themselves, and the check compares them.
