---
type: plan
stage: done
created: 2026-12-19
completed: 2026-12-19
order: 50
description: Spike a `TesseraRex` host that runs a Tessera `Application` as a Rex terminal block against a throwaway Rex server, so the spec and architecture can be designed around what was observed.
---

# Prove that a Tessera application can run as a Rex block

Goal: a counter written as a Tessera `Application` runs as a block of a throwaway Rex server, with keys and resizes reaching it, its cells reaching Rex's terminal, one method, one event, and a snapshot and restore round trip, through the package's existing seams. The owner sees it as a transcript in [the spike's research record](../research/rex-block-host-spike.md), with the seams that were missing, the failure modes, and the decisions that are his. The code is a spike on `spike/rex-block` and is not for merging.

## Progress

- [x] 1 Protocol runtime and the terminal stream as a device — `2a933915`; `swift test --only-use-versions-from-resolved-file --filter TesseraRexTests`: 2 tests passed
- [x] 2 The counter block, end to end — `2a933915`; `swift build --package-path Examples --only-use-versions-from-resolved-file --product RexCounter`, then the transcript in the record: create, a key, a call, an event, a resize, a snapshot, a restore, a close
- [x] 3 Failure modes and the first note's "Not explored" list — the record's "Failure modes" and "The 'Not explored' list, item by item"
- [x] 4 The record, and the first note corrected — `docs/research/rex-block-host-spike.md`; `docs/research/rex-block-plugins.md` corrected in place; `mise exec -- hk check` passes on the changed files
- [x] 5 The counter in the owner's Rex server, with probes for the app's window — `55f0ea8e`; `rex server status` on his server names `tessera-counter`, and `rex block call -s tessera-rex-spike -b counter add '{"by":0}'` answers `{"count":0}`; the app's window stayed unobserved and is the record's "Try it in the Rex app"
- [x] 6 A snapshot under a new block ID, the owner's decisions, and the state restoration sketch — the record's "A snapshot under a new block ID", "State restoration for Tessera applications", "Probing a new Rex revision", and "Decisions"

Next: the owner tries the palette and the flood of the record's "Try it in the Rex app" at the Mac, updates his Rex server with the block in place, and removes the spike from his Rex as that section says. The work that follows is [the plan for the host](rex-block-host.md).

## Approach

Current state. [Rex block plugins and a Tessera host for them](../research/rex-block-plugins.md) describes Rex's plugin protocol as a probe saw it and names the seams a host would use: `TerminalDevice` (`Sources/TesseraTerminalIO/TerminalDevice.swift`), `PlatformIO(terminalDevice:)` (`Sources/TesseraTerminalIO/PlatformIO.swift`), and `TerminalSession.withApplicationTerminal(configuration:io:environment:)` (`Sources/TesseraTerminal/TerminalSession.swift`).

End state. A library product `TesseraRex` (`Sources/TesseraRex/`) holds the plugin runtime, a `TerminalDevice` over a block's data stream, and a small block contract beside `Application`; `Examples/Sources/RexCounter/` is the block that proves it. No existing target changes.

Patterns to follow: the package's `package`-level seams as they are; actors and `AsyncStream`, no locks; one reader thread per blocking descriptor, as the POSIX input loop has. Patterns to avoid: a fork of the runtime, process-wide state (standard handles, the SIGWINCH and cleanup registries), and anything that reads the process's environment, which says `TERM=dumb` in a plugin.

Method. Every run is against a throwaway server (`rex server run --listen unix:///tmp/rexspike/s.sock --state-dir … --config init.lua`) driven with the `rex` CLI on that socket. Slice 5 alone uses the owner's server, with his permission and inside his limits: one marked addition to his machine-local Rex configuration, no restart of his server or app, a session of its own, nothing that changes what his Rex window shows, and no input except through the `rex` CLI to the spike's own block. Builds are scoped to `TesseraRex`, its tests, and `RexCounter`. Each shortcut in the code is marked `SPIKE SHORTCUT`, and each method that exists only to provoke Rex `SPIKE PROBE`.

Non-goals: typed options and methods, data streams, non-terminal UI, Linux and Windows, a public API, and code for state restoration.

## Slices

### 1 Protocol runtime and the terminal stream as a device

Delivers: a process started by Rex answers `hello` with a `welcome` that declares a creator, keeps a table of blocks, acks events off the main actor, and turns a `terminal.open` into a `TerminalDevice`. Verify: `rex server status` names the plugin as running and `rex block types` lists its flavor; `swift test --filter TesseraRexTests` passes.

### 2 The counter block, end to end

Delivers: `rex block new` makes a counter; `rex send-key` changes its count; `rex block call … add` changes it and answers; `rex events` shows `changed`; a resize redraws at the new size; the count survives `rex server stop` and a new start; `rex block close` ends it. Verify: the transcript in the record.

### 3 Failure modes and the first note's "Not explored" list

Delivers: what happens at a plugin restart, a server restart, a close while drawing, two blocks in one process, and input or output faster than its reader, and what is now known about each item the first note left unexplored. Verify: the record's two sections of those names, each with what was run.

### 4 The record, and the first note corrected

Delivers: the research record with the outline of the spec and architecture pages and the owner's decisions, and the first note right where it was wrong. Verify: `mise exec -- hk check` on both pages, this plan, `docs/plans.md`, and `docs/research.md`.

### 5 The counter in the owner's Rex server, with probes for the app's window

Delivers: the counter shows the last focus change, mouse event, paste, and drop it received, offers its count as a drag, and floods its terminal on request; the plugin runs in the owner's server from a marked addition to his machine-local configuration, loaded without a restart, with a block in a session of its own; and the record says what the server showed and lists what only the app's window can show as steps for him. Verify: `rex server status` on his server names the plugin, the block answers `add`, and the record's "In a server with the Rex app attached" and "Try it in the Rex app".

### 6 A snapshot under a new block ID, the owner's decisions, and the state restoration sketch

Delivers: whether Rex can restore a snapshot under a new block ID, with each operation tried on a throwaway server; the owner's decisions recorded; a proposal for probing new Rex revisions; and a sketch of state restoration for Tessera applications after Apple's mechanisms, mapped onto Rex's snapshots. Verify: the record's sections of those names.

## Acceptance

- [x] The counter block runs in a throwaway Rex server, and the record's transcript shows create, a key changing the count, a call, an event, a resize, a snapshot, a restore, and a close.
- [x] The counter runs in the owner's Rex server without a restart of it, in a session of its own, and the record gives the configuration lines, the binary's place, and how to remove all of it.
- [x] The record says whether Rex restores a snapshot under a new block ID, and which operations were tried.
- [x] The throwaway servers are stopped and their state is deleted.
- [x] `git status --short` is empty on `spike/rex-block`, and `hk check` passes on the changed docs and Swift files.

## Decisions

- 2026-12-19 The host is a target of this package, because the seams it stands on are `package`. (spike; the product's shape is the owner's to weigh)
- 2026-12-19 The host's loop is written again over `Step.run` and `ViewGraph` instead of making `TesseraHarness`'s `Driver` reachable, because the spike may not change an existing target. (spike; the shared loop is the owner's to weigh)
- 2026-12-19 Options, arguments, results, and event payloads are untyped JSON, because typing them answers no question the spike asks. (spike)
- 2026-12-19 Rex versions: the product is experimental and names the revisions it was observed against, 57 today and the only one with plugins so far; a process for probing new revisions is wanted while plugins are undocumented. (owner; the record proposes the process)
- 2026-12-19 Product shape: `TesseraRex` in this repository for now, expected to move to a package of its own once its API is judged stable. (owner)
- 2026-12-19 Platforms: macOS only until Rex documents plugins and things settle; the API is designed for the general concept and other platforms join later. (owner)
- 2026-12-19 A Rex newer than the list: the host asks for its highest listed revision and logs it, and refuses only a server that speaks none of them. (owner)
- 2026-12-19 State: the owner asked whether Tessera could restore state for any application after Apple's mechanisms, compatibly with Rex's snapshots, and chose the first of the record's three shapes: one `Codable` saved value that a host saves when it chooses, written so that an application whose options type is its state type gets duplication; declared storage waits until Tessera has view-local state. (owner)
- 2026-12-19 One host loop is extracted into `TesseraRuntime` before the Rex host is built. (the lead; owner to weigh, the alternative being a copy of the loop in `TesseraRex`)
- 2026-12-19 The block contract and its names stay open and are the owner's; [the plan for the host](rex-block-host.md) carries them. (open)
- 2026-12-19 What the Rex app's window shows is left as steps for the owner and not observed, because the screen was locked, nothing may change what his Rex window shows, and the app opens a block's terminal only for a block it shows. (spike)

## Discoveries

- A restore gives the new application the block's old ID; Rex makes no new block — the record's transcript, "Restore, at the next server start".
- `clear` and `reset` leave a block blank unless the host repaints on a resize frame of unchanged size — fixed in the spike with `TerminalSession.invalidateRenderer()`.
- `hk check` and the commit hook rewrite `Package.resolved` and `Examples/Package.resolved`, as a plain build does — `git status --short` after each; both are restored with `git checkout`.
- One missed ping kills the plugin and every block in it — a method that held the main actor for 27 s; the server log's "the plugin stopped answering pings".
- Rex's server answers the active capability probe, so a block's session finds the Kitty keyboard protocol and receives key releases — trace lines `data < input 9 bytes: \x1B[43;1:3u`.
- `rex config reload` starts a newly declared plugin with no server restart — `rex server status` on the owner's server after the reload.
- A client attached to a session causes no `terminal.open`; only a client that shows the block's window gives it a size — the trace on the owner's server holds none.
- A block keeps the methods its creator declared when it was made, so a plugin's new methods need a new block — the record's "More of the protocol"; the block on the owner's server was made again for the new probes.
- Rex restores a snapshot only into the block it was taken of — the record's "A snapshot under a new block ID".
- A window moved to another session keeps its blocks running under their IDs and causes a snapshot of each — `session.transfer_window` and the trace after it.
- The Rex app on an iPad sends keys as single bytes with no Kitty release, reports the mouse in SGR form, and gives focus-in only at the first tap — the plugin's trace of the owner's session, in the record's "In a server with the Rex app attached".
- Every block of a session is sent the identity of the client that sizes a block (a display name, a login name, a node, a remote address) — the `size_changed` event in the same trace.
- No target at revision 57 takes a dragged item of kind `data`, and the Mac app calls `drag` at every press — the record's "Drag and drop in the Mac app".

## Outcome

The concept holds: `RexCounter` ran as a Rex block with no change to an existing target, two blocks ran side by side in one process, and the count survived a server restart, a plugin restart, and (up to its last snapshot) a crash. It also runs in the owner's own server, loaded without a restart, and the server's side of focus, the mouse, paste, drag and drop, and palette actions was seen there or on a throwaway server. The spike did not see the Rex app's window. The owner showed the block in the Rex app on an iPad and reports that it works, and the plugin's trace of that session holds its keys, taps, scrolling, a paste, and two resizes. In the Rex app on the Mac a file dropped on the block reached it, and a drag out of it found no target, because no target takes the inline `data` the counter offered; it now offers a file, which he dragged onto the Finder and a shell pane. The palette, output back-pressure under a renderer, other platforms, and other Rex revisions are unobserved. Rex at revision 57 restores a snapshot only into the block it was taken of.

What to remember: the protocol is one preview build's behaviour and stricter than the first note showed (pings, `data.closed`, every session event to every block, snapshots that follow a timer and the session and never the block). The host needs a loop it can share with the live host, a wake that is not input, a redraw request, and a normal end when the device goes away; the record lists each with its file and line. The owner decided the version policy, the product's shape, the platform, and the shape of state; the block contract and its names are open and his. The spike's code is not for merging: [the plan for the host](rex-block-host.md) builds the host on `main` and says how this record reaches it.
