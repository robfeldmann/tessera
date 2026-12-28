---
type: plan
stage: proposed
created: 2026-12-19
order: 49
description: A Tessera app runs as a block in Rex, made with options, called through its methods, and brought back with its state after a restart.
---

# A Tessera app runs as a Rex block

An author adds the `TesseraRex` product to a package, says what options and methods the app has, and a Rex server runs it as a block: made from typed options, drawn in a pane, called from scripts, and restored after a restart. Every reader sees it work without Rex, because the tests run against a scripted fake server. The product is experimental, for macOS, and outside the 1.0 promise.

## Steps

- [ ] The loop can be woken, asked to redraw, and ended from outside
- [ ] A stream that is not a terminal can carry a session
- [ ] One page describes Rex's plugin protocol, checked against the current Rex
- [ ] A fake server plays the protocol in tests, and fails a host that breaks a rule
- [ ] Any Tessera app runs as a block with a terminal
- [ ] Owner: choose how an author declares a block, and its names (10 minutes)
- [ ] Options, methods, events, and palette actions work
- [ ] Owner: settle three questions about bringing an app back (10 minutes)
- [ ] A block keeps its state across a restart and can be copied
- [ ] One command says whether a new Rex still speaks as before
- [ ] Owner: try a demo block in the Rex app on a Mac and an iPad (20 minutes)
- [ ] A guide and the architecture pages describe it, and a tag replaces the spike's branch

## Calls

- The demo block is the deploy dashboard, with one option, one method, one palette action, and its selection saved. The other way: a small app written for Rex, which shows less of Tessera.
- A new Rex is checked by a task that compares its answers with stored ones. The other way: look by hand when something breaks.
- A tag keeps the spike's commit when its branch goes, so that the files the research record cites can still be read. The other way: delete both.

## Done when

- `swift test --filter TesseraRexTests` passes on a machine without Rex.
- Only `TernHost`, which its owner drives, and the harness's `ActorHost`, which has no terminal, step an app outside the shared loop, and the harness's traces are unchanged.
- A block made with options, called, closed with its server, and started again shows the state it had.
- A Rex newer than those listed is served and the log says so; one older than all of them is refused with a message that names both.
- No trace or log holds a client's name, machine, or address.

## Not doing

- Linux and Windows until Rex documents plugins; the shape allows for them.
- Drag and drop, `data.open` streams, `net.*` requests, and blocks that are not a terminal.
- Restoring state in a plain terminal, and saving what single views remember by themselves.
- Merging the spike's code: it was built without the first two steps. `RexFrameDecoder.swift` and its tests may be carried over.

## Approach

It follows the first beta, which gives `TesseraRuntime` the [one loop](first-beta.md) that the harness and an app share. The Rex host is a third user of that loop, never a copy of it.

`TesseraRex` is a library product of this repository outside the `Tessera` umbrella: a control channel, one `TerminalDevice` for each data stream, a block contract over `Application`, and one saved value for each block. It may move to a package of its own once its API is stable.

[What the spike found](../research/rex-block-host-spike.md) is the evidence: "Seams Tessera lacks, or that had to bend" and "Failure modes" name what each step must handle. Its code is on the branch `spike/rex-block` at `55f0ea8e`, which only the owner's Mac has: `Sources/TesseraRex/RexBlockHost.swift` and `RexTerminalStream.swift` first. On `main`, open `Sources/TesseraHarness/{Driver,LiveHost}.swift`, `Sources/TesseraRuntime/Step.swift`, `Sources/TesseraTerminalIO/TerminalDevice.swift`, and `Sources/TesseraTerminal/TerminalSession.swift`.

**The process.** One process holds many blocks. Apps and their graphs live on the main actor; the control channel's reader, its acks, and its pings do not, and none of them waits for it. An app lives from `block.create` or `block.restore` to `block.close`, and its session only while a terminal is open. The session's environment comes from `terminal.open`, never from the process, whose `TERM` is `dumb`. A write that fails after the stream ended is no error. Input is bounded. One block's failure never ends another.

**Tests.** Nothing needs Rex. Tasks that do start a server of their own, with its own socket and state, and never touch one in use.

## Step notes

### The loop can be woken, asked to redraw, and ended from outside

A `Sendable` handle takes three requests from any isolation: wake (step without an event and draw if something changed), redraw (draw every cell again and set the terminal's modes again), and end. Requests join: a hundred before the loop turns cost one step. A tick is another kind of wake and stays the clock's. Check over an in-memory session, with the harness's traces unchanged.

### A stream that is not a terminal can carry a session

`TerminalDevice` documents its idle mark (an empty chunk after 25 ms without input), and one helper adds it, so that a lone Escape arrives. A device can say it has ended, after which the teardown writes nothing. `write` may suspend instead of blocking a thread. The spike's `writeFailed(errno: 32)` is the failing case.

### One page describes Rex's plugin protocol, checked against the current Rex

`docs/research/rex-plugin-protocol.md` replaces [the first note](../research/rex-block-plugins.md). It has a section for each API revision and marks every statement as Rex's own, observed, or inferred. The spike saw revision 57. Rex server 1.1.0-preview.2 added block types written in Lua, so look at the newest before writing the message types.

### A fake server plays the protocol in tests, and fails a host that breaks a rule

It lives in the test target. It plays a script of control messages and data frames over descriptors made in the process, and fails a host that leaves a ping unanswered, ends without `data.closed`, or miscounts bytes. The host therefore starts from a connection value and reads `REX_PLUGIN_PIPES` only in its entry point.

### Any Tessera app runs as a block with a terminal

- **Revisions.** The host asks for the highest revision it lists that the server has. Check with servers at 56, 57, and 58. A test holds the list of revisions equal to the folders under `Tests/Fixtures/Rex/`.
- **The channel.** A ping is answered while a test holds the main actor for five seconds, and ten thousand events are acknowledged meanwhile.
- **The block.** Create, a terminal at 80x24, a key, a resize, a repaint, a second block, a close while a frame is on its way, and an app that finishes and sends `data.closed` with `done`. 200,000 keys in four frames leave the queue bounded.
- **Identity.** A session's events name the client that sizes a block. The host reads the size and drops the rest.

### Owner: choose how an author declares a block, and its names (10 minutes)

- **A. A Rex contract.** A protocol `RexBlock` that refines `Application`, with `Codable` options, arguments, results, and events, whose schemas come from the types; creators and methods declared as data; `RexPlugin.run` as the entry point.
- **B. A contract without Rex in it.** `HostedApplication`, with methods and events, in `TesseraRuntime`. `TesseraRex` and later hosts adopt it, and it joins the 1.0 API.

### Options, methods, events, and palette actions work

A counter takes a starting count, has an `add` method, sends `changed`, and has a palette action. Options that do not fit are refused in the server's error shape. A method answers with no terminal open, and one that throws leaves the block alive.

### Owner: settle three questions about bringing an app back (10 minutes)

They become `docs/spec/state-restoration.md`: what happens to a saved value that a newer build cannot read; what makes two runs of a terminal app the same one outside Rex; and whether focus and what a `StatefulView` holds are saved too.

### A block keeps its state across a restart and can be copied

The server asks for a snapshot every 10 or 20 minutes, so a change the app marks is also written to `state_dir`, which covers a crash. A snapshot is answered in time from the last saved value while the app is busy. A saved value that does not decode does what the spec says, and a block made from another's value is a copy of it.

### One command says whether a new Rex still speaks as before

`mise run rex:check-revision` compares the API reference, the block types, and Rex's own revision notes with those stored under `Tests/Fixtures/Rex/<revision>/`. `mise run rex:probe` starts a server of its own, sends what a correct host never sends, and compares a masked trace. The stored files hold no name or path of a machine.

### Owner: try a demo block in the Rex app on a Mac and an iPad (20 minutes)

An agent cannot see a pane or feel a gesture. On the iPad the pane shrinks from 39 rows to 15 after the first tap, and keys arrive in the old form, so a form must work there. At the Mac, also try what the spike left unseen: the palette action, a flood of output with the block on screen, and a server update with the block in place. "Try it in the Rex app" in [the record](../research/rex-block-host-spike.md) has the steps.

### A guide and the architecture pages describe it, and a tag replaces the spike's branch

The pages are `docs/architecture/host-loop.md`, `docs/architecture/rex-block-host.md`, `docs/spec/rex-blocks.md`, and `docs/guides/rex-blocks.md`. Pushing the tag is the owner's to approve.

## Decided

- macOS only for now, and an opt-in product outside the 1.0 promise.
- On a newer Rex the host goes on and logs it; refusing every unlisted Rex would stop every block at each update.
- An app names one `Codable` value as its state, answers it when its host asks, and is made again from it. A host saves when it chooses and promises nothing about how often. An app whose options are its state can be copied.
