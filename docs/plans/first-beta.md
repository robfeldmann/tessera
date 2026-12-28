---
type: plan
stage: proposed
created: 2026-12-27
order: 47
description: Anyone can add a tagged Tessera to their package, write an app from its guides, and run it, and what we promise is true.
---

# The first beta

Anyone adds Tessera `v0.1.0` to a package, follows a guide, and has an app running in their terminal. Names may still change after it, with a deprecation. What the README promises is true, and every fault we know of is fixed or listed as accepted.

## Steps

- [ ] An app starts with one public call
- [ ] The terminal comes back whole however a program ends
- [ ] Input that arrives faster than it is read has a limit
- [ ] Public names that cannot be used are gone
- [ ] A guide takes a newcomer from an empty folder to a tested app, and one explains the developer tools
- [ ] The documentation site leads from the guides to every view
- [ ] A small app outside this repository builds, runs, and plays a scenario in its own checks
- [ ] Owner: go through the known issues and say which may ship (15 minutes)
- [ ] README, project status, and changelog say what is true of `v0.1.0`
- [ ] Owner: approve the tag and the release notes (10 minutes)
- [ ] `v0.1.0` is published, and a fresh package resolves it

## Calls

- The loop lives in `TesseraRuntime`, so an app that only runs in Tern links the terminal code too. The other way: a small module between them, which keeps `TesseraRuntime` as it is and adds a name.

## Done when

- Someone who has never seen Tessera follows the first guide without help, on macOS and on Linux.
- Every item of the [release checklist](../../CONTRIBUTING.md#source-release-checklist) is done.
- [Known issues](../known-issues.md) holds only what the owner accepted, and the changelog names it.

## Not doing

- A promise that names stay: that is 1.0.
- Tutorials, a performance pass, and more example apps: they come before 1.0.
- Decimals and number suffixes in other languages, and selecting text that is only read: both after the beta.

## Approach

It comes after [the public views](public-views.md) and [the calendar's languages](calendar-languages.md). The first three steps need neither and can start earlier.

The pages that describe the system lead: [the runtime](../spec/phase-5-runtime-and-polish.md) for the public call, [developer tooling](../architecture/developer-tooling.md) for the tools, and `CONTRIBUTING.md` for the release.

## Step notes

### An app starts with one public call

The spec has the shape: a main-actor `ApplicationRuntime` whose `init(app:)` and `run(configuration:)` are all of its public surface. Today only the harness can run an `Application` (`Sources/TesseraHarness/LiveHost.swift`), and `Step.run` is `package`. The harness and the runtime must share the loop. Settle here how an app does work that ends after an event was handled, how a view learns the size it was given, and whether an app may finish by itself when it is asked to end by a signal. An app whose main type lives in another module meets a compiler warning when it adopts `Application`; the documentation says how to avoid it.

### The terminal comes back whole however a program ends

Four known endings go wrong: a frozen terminal can show part of a frame after the restore, Ctrl-C on Windows can let one through, two endings at once can mix, and a terminal that never reads can keep the process alive. The README says "every exit path", so fix them or change the sentence. The crash handler's ring of states has only been read, never run under stress; add that test. A program whose raw mode fails, because its stdin is no terminal, still prints the sequence that leaves the alternate screen. The structured exit restores the terminal's settings at once, where its design waits for the output to drain: decide which is meant.

### Input that arrives faster than it is read has a limit

The README promises bounded input streams, and the queue has no limit. Decide what is dropped or joined first: pointer moves join, keys and pastes are never lost silently.

### Public names that cannot be used are gone

`VirtualTerminal.isGhosttyUnavailable` and `ghosttyUnavailable` can no longer be true. `ModeLifecycle` is public, but no public call returns one. The graph statistic `terminalRequirementChanges` is always zero, and so is `ViewGraph.terminalRequirements` empty: nothing sets a node's requirements, though the spec says that views declare them. Build that or remove it. Read the API listing once for others. In the same pass, write our own words where the sample text of the catalogue, the demos, and the tests is still copied from Stencil.

### A guide takes a newcomer from an empty folder to a tested app, and one explains the developer tools

The second is `docs/guides/developer-tools.md`, for people; the `tessera` skill is for agents. Check the skill by giving it alone to a fresh agent, which must drive an app, read a failure, and take a picture without reading Tessera's source. Check `tessera-contributing` the same way: a fresh agent adds a demo and its snapshot test. Then compare the Stability section of [developer tooling](../architecture/developer-tooling.md) with the scenario README, the command line, and the report types; check the spec's paragraph on diagnostics; and correct what has drifted in [the devtools research](../research/tui-devtools-prior-art.md).

### A small app outside this repository builds, runs, and plays a scenario in its own checks

It depends on Tessera by version, as a stranger's would, so it tests names while they can still change. It settles how an app gets the `tessera` command; the owner leans to a SwiftPM command plugin. It settles as well how the agent of the app's author gets the `tessera` skill. Until the tag exists it can point at a commit.
