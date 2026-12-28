---
type: plan
stage: active
created: 2026-12-28
order: 42
description: Tessera builds on the newest Swift and systems, still works on the versions just before them, and its documents always say which those are.
---

# Tessera supports the newest versions and the ones before them

Every change is tested on the newest Swift, macOS, Ubuntu, and Windows. The version before each one is tested every night and before a release, so it stays supported without slowing a change down. One file names the versions, and the documents cannot drift from it. The next Swift move follows a guide that this one wrote and tested.

## Steps

- [ ] One file names every supported version, and a check fails when a document, workflow, or script disagrees
- [ ] The package, Examples, and documentation build and pass on Swift 6.4.4 with Xcode 27.3, and still pass on 6.3.3
- [ ] README, CONTRIBUTING, the project status, and the DocC front page show the matrix, written from that file
- [ ] A pull request tests the newest versions only; the older ones run nightly and by label
- [x] Owner: Xcode 27.3 is installed on the work Mac and has been opened, and both Macs run macOS 27.3.1
- [ ] The whole gate passes on the work Mac with Xcode 27.3, no slower than before
- [ ] Owner: approve the merge and the new list of required checks (10 minutes)
- [ ] The macOS, Linux, and Windows VMs run current systems, and the older ones stay available
- [ ] A release cannot be drafted until the older versions have passed on its commit
- [ ] A weekly job opens an issue when a newer Swift, Xcode, or system is out, or one we support ends
- [ ] An agent new to the work follows the guide alone and reaches the same result
- [ ] Owner: approve the second merge (5 minutes)

## Calls

- Older versions run every night that `main` changed, so a break is found within a day. The other way: weekly, with less noise and a longer list of suspects.
- The macOS 27 check blocks a merge, although GitHub still calls that image a preview. The other way: it only reports, and then no macOS check blocks a merge.
- Required checks lose their version numbers, such as `test (macOS)`, so later moves leave the ruleset alone. The other way: keep names like `test (macos-26)` and edit the ruleset each time.
- Windows means both Windows 11 and Windows Server, two releases of each. The other way: Server only, which GitHub tests easily but few people use as a desktop.

## Done when

- The matrix below is true, and each cell names a check or a VM task that passed on it.
- Changing a version in the file alone makes `mise run quality:lint` fail and list every place still to change.
- The slowest check of three pull requests in a row takes under 35 minutes; it took 36 to 38 in the last three runs.
- The gate on the work Mac takes no longer than on the commit before the move, both measured warm.
- A deliberate break that only Swift 6.3 sees passes the pull request's normal checks, and fails the older ones when the label asks for them.
- The guide names every file the move touched.

## Not doing

- Raising the floor: `swift-tools-version` stays 6.3 and the deployment target stays macOS 26, because both are in the matrix.
- Testing every Swift on every system: newest goes with newest and older with older, which covers each version once.
- Rebuilding the published libghostty-vt bundle: its bytes do not depend on this move.
- Other Linux distributions: Ubuntu's two newest long-term releases stand for Linux.

## Approach

|                | Newest: every pull request       | Older: nightly, by label, before a release |
| -------------- | -------------------------------- | ------------------------------------------ |
| Swift          | 6.4.4                            | 6.3.3                                      |
| macOS          | 27, Xcode 27.3                   | 26, Xcode 26.6                             |
| Ubuntu         | 26.04                            | 24.04                                      |
| Windows Server | 2025                             | 2022                                       |
| Windows 11     | newest yearly release, in the VM | the one before it, on GitHub's ARM runner  |

**The rule.** The newest release of each, and the one before it: Swift's minor versions, macOS's yearly versions, Ubuntu's long-term releases, and the yearly releases of Windows. When a new one arrives, the oldest leaves in the same pull request. Patch releases replace each other. A version its maker no longer supports leaves early.

**Newest and older swap places.** Today 6.3.3 is the baseline that `.swift-version`, the local gate, DocC, and the required checks use, and 6.4 is the second lane. After the move the newest is the baseline everywhere, and the older versions are what is checked now and then.

**What a pull request loses.** The macOS 26 and Ubuntu 24.04 test jobs, about 60 of roughly 200 runner minutes. The macOS job is split into package and Examples, as Windows already is, since macOS sets the total time.

**The Swift 6.3 trap goes away.** The `Package.resolved` files belong to Swift 6.4, and Swift 6.3 rewrites them on a plain build. With 6.4 as the baseline, a plain build should leave them alone; confirm that before simplifying any rule about it.

**What a newcomer opens first:** [Toolchain lanes](../architecture/toolchain-lanes.md) for the current rules, `.github/workflows/ci.yml` for the test matrix, `.github/actions/setup-swift/action.yml`, `scripts/vm.py`, and `scripts/kinds.py` for how this repository renders a page from data and checks it.

**Two pull requests.** The first ends at the first merge: the move, the matrix, and the checks. The second holds the VMs, the release rule, the weekly job, and the proven guide. The guide, `docs/guides/moving-to-a-new-swift.md`, starts in the first and grows with each step: whoever does a step writes down what they really did, traps included.

## Step notes

### One file names every supported version, and a check fails when a document, workflow, or script disagrees

First with today's versions, so nothing changes but the check. The file holds, for the newest and the older set, the Swift, Xcode, macOS, Ubuntu, and Windows versions with their runner labels and images. A script beside `scripts/kinds.py` writes the tables and compares the other places: `.swift-version`, `mise.toml`, `setup-swift`, the workflows, `scripts/vm.py`, the Lima file, `swift-sdks.json`, `Brewfile`, the package manifests, and the VM guides. Prefer that a place reads the file; compare only where a tool insists on its own copy. Prose elsewhere says "the newest Swift" and links to the matrix. Dated records (plans, research, the log) are left alone.

Two claims are already wrong and this step should catch them: README and the project status say CI runs Windows 11 25H2, and it runs Windows Server 2025.

### The package, Examples, and documentation build and pass on Swift 6.4.4 with Xcode 27.3, and still pass on 6.3.3

Change the file, then every place the check lists. Regenerate the three `Package.resolved` files. Add the 6.4.4 static Linux SDK with its checksum. Fix new warnings, which fail the build, without an availability check where a plain form works on both. swift-format comes with Xcode: put any new formatting in a commit of its own, and check whether the older Xcode's formatter disagrees; only the newest one decides. Check the DocC pages and their pictures, since `docs.yml` and `pages.yml` change compiler too. Check 6.3.3 on this Mac with Xcode 26.6.

### README, CONTRIBUTING, the project status, and the DocC front page show the matrix, written from that file

README gets the short table for people who use Tessera. CONTRIBUTING and the project status add which check covers each cell. [Toolchain lanes](../architecture/toolchain-lanes.md) is rewritten around the rule above.

### A pull request tests the newest versions only; the older ones run nightly and by label

One reusable workflow holds the test steps; the normal and the older runs call it with their own versions. The label, `test-older-versions`, runs the older set on a pull request, which also tries this step before it merges, because GitHub schedules only what is on `main`. A nightly failure opens one issue, and later failures add to it. Try Swift on GitHub's Windows 11 ARM runner early: if it does not work there, that cell moves to a VM. Windows Server 2022 has an older console; a test that fails because of the console itself is a finding for the owner, not something to skip.

### The whole gate passes on the work Mac with Xcode 27.3, no slower than before

Take the time of a warm gate on the commit before the move first. Compare with `mise run ci:gate-times`.

### Owner: approve the merge and the new list of required checks (10 minutes)

The list goes to him with the pull request, green and with the older set run once by label. It includes the Windows Examples job, which can fail today without blocking a merge. The ruleset changes with the merge, and other open pull requests then need a rebase.

### The macOS, Linux, and Windows VMs run current systems, and the older ones stay available

macOS 27: a new base from the 27.3 image, updated inside to 27.3.1. macOS 26: updated inside to 26.7.5, since no newer image exists. Linux: a 26.04 guest beside a refreshed 24.04. Windows 11: Windows Update to the newest yearly release, with a snapshot before it. Run each VM's whole check task once. swift-tsp uses the macOS 27 base too, so its present base stays until that project moves. Keep the real-terminal trial's clone.

### A release cannot be drafted until the older versions have passed on its commit

`release.yml` runs the older set on the tag and drafts only when it passes.

### A weekly job opens an issue when a newer Swift, Xcode, or system is out, or one we support ends

It compares the file with swift.org's release list, GitHub's runner images, and endoflife.date. One open issue at a time, linking to the guide. Dependabot watches packages and actions but not these.

### An agent new to the work follows the guide alone and reaches the same result

In a throwaway checkout of the commit before the move, with only the guide. Compare its change with the real one. Every difference or question is a fault in the guide; fix it and run that part again.
