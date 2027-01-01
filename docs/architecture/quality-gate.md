---
type: architecture
description: How the quality gate decides that a commit passes, how its lanes run, and why it is built that way.
---

# How the quality gate works

`mise run ci:gate` runs every check once and says whether a commit may be handed off. [Contributing](../../CONTRIBUTING.md#the-quality-gate) says how to use it. This page says why it is built as it is, for whoever changes it.

## What a pass means

- **It only checks.** It never formats or fixes a file, since a gate that edits what it judges would pass a tree nobody committed.
- **A test lane passes on its test events,** not on its exit status, because `swift test` succeeds when a filter matches nothing. The `tally` lane holds what ran against `swift test list` and the scenario files.
- **The tree stays still.** The `tree` lane fails a run during which a file of the checkout changed, so the result always describes the files that were judged.
- **Old products do not count.** SwiftPM keeps the products of a removed or renamed target, so code that still imports or runs one keeps passing. The gate deletes such a build folder and builds again, at the cost of one cold build.

## How the lanes run

- **As many lanes at once as the machine has cores,** longest first: most lanes use one thread, and a smaller pool leaves cores idle.
- **`docs:lint` runs every time,** although it is among the slowest, because running it only for a change to the documentation would miss a renamed or removed symbol that a DocC link names.
- **The scenario corpus runs in four shards,** each twice in one process (`--repeat 2`). State that one scenario leaves for another is therefore caught only within a shard. CI runs one shard for each core. A longer time limit instead would have hidden what the corpus costs.
- **A busy build database is tried again.** A lane that fails because SwiftPM's database was locked starts again within the same time limit, since SwiftPM waits only five seconds for it.
- **No build on a network volume.** Linking the build folders of such a checkout to a local disk was refused, because it writes outside the checkout.

## The file-level steps

- **What the Swift steps cover:** the package, Examples, DevTools, Benchmarks, snippets, and manifests, but not `spikes/`, which stays as evidence of what was tried.
- **Order:** `swift-format` runs after `swiftlint`, so a fix applies SwiftLint's corrections first and swift-format settles the layout they leave.
- **SwiftLint on Linux** is the static program of the same release, because the other one needs a `libxml2` that newer distributions no longer ship. The static program cannot run custom rules, so `scripts/check_swiftlint_custom_rules.py` checks those of `.swiftlint.yml` there. A `swiftlint:disable` of a custom rule that is no longer needed is found on macOS only.
- **SwiftFormat reads standard input,** one file at a time. Given a path, it also reads `.swift-version`, and with that file and `--rules` the 0.64.8 Linux release crashes, in the way an [issue without a known cause](https://github.com/swiftformat/SwiftFormat/issues/2173) describes.
- **`SDKROOT` is dropped** by the steps that build through SwiftPM. Apple's `/usr/bin/git` sets it for the Xcode the system selected, which disagrees with the `DEVELOPER_DIR` of `mise.toml` and fails the manifest build inside a commit.
- **How many failures one run lists:** `quality:lint` passes `--no-fail-fast` and lists every failing step. The hook and `hk check` stop at the first.
- **Fixing:** `hk fix` runs a step that has only a `check` as a check, so the `fix` hook lists only the steps that rewrite files, and a slow one such as `docc` stays out of it.
- **JSON has one formatter,** Prettier. Nothing sorts keys, because a second formatter would fight it and can change what a generated or lock file means.
- **Warnings as errors is an environment variable and not a package trait.** A trait is public to every package that depends on Tessera, has to be given on every command, and has to be passed on by the Examples.
