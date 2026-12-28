---
type: research
observed: 2026-12-19
status: resolved
description: A spike of `TesseraRex`, a host that runs a Tessera `Application` as a Rex terminal block, against throwaway Rex servers and the owner's own (1.1.0-preview.1, API revision 57), with what held, what the plugin protocol does beyond the first note, the seams Tessera lacks, the failure modes, steps to try in the Rex app, a sketch of state restoration for Tessera, and the pages and decisions that follow.
---

# A Tessera host for Rex blocks: what the spike found

## Question

Can a Tessera `Application` run as a Rex terminal block through the seams the package already has (`TerminalDevice`, `PlatformIO(terminalDevice:)`, `withApplicationTerminal(configuration:io:environment:)`), without a fork of the runtime, and what must a spec and an architecture page decide before the host is built for real? [Rex block plugins and a Tessera host for them](rex-block-plugins.md) describes the protocol and proposed this spike as its option B.

## Method

The spike lives on the branch `spike/rex-block` and is not for merging. It is a library product `TesseraRex` (`Sources/TesseraRex/`, seven files, about 1,400 lines, with `Tests/TesseraRexTests/`) and an example executable `RexCounter` (`Examples/Sources/RexCounter/RexCounter.swift`). Every shortcut in it is marked `SPIKE SHORTCUT`, and the methods the counter has only to provoke Rex (`drag`, `drop`, `finish`, `flood`, and `stall`) are marked `SPIKE PROBE`.

Everything below was observed on macOS 27.2 (arm64) against Rex server 1.1.0-preview.1, API revision 57, the first release with block plugins (its release note of 2026-12-18 says of them "This isn't documented yet"). The runs were in throwaway servers started with `rex server run --listen unix:///tmp/rexspike/s.sock --state-dir /tmp/rexspike/state --config /tmp/rexspike/init.lua` and driven only with the `rex` CLI against that socket (`--autostart=false -S unix:///tmp/rexspike/s.sock`). No Rex app was attached to those servers. The counter appends each control message and each data frame to a trace file, with milliseconds since the plugin started (`RexCounter --trace PATH`). A second throwaway server ran a Python probe plugin for the messages the Swift host never sends: a welcome with another revision, `block.fault`, the drag and drop declarations, the ways a terminal stream can end, and an output flood. Statements that were not observed are marked [INFERENCE].

A second pass ran the counter in the owner's own Rex server, the same build, to see the block in the Rex app (1.0.2-snapshot.2468). The plugin was declared in his machine-local configuration and loaded by `rex config reload`, and the block was made in a session of its own, `tessera-rex-spike`. The app was attached to that server throughout, but the Mac's screen was locked and the pass was not allowed to change what the app's window showed, and the app opens a block's terminal only for a block it is showing. So the terminal of that block was never opened during the pass, and nobody on this side has seen the block in an app's window. The owner then showed it in the Rex app on an iPad, and the plugin's trace of that session is the only evidence here of an app's half: it holds what the plugin was sent and nothing of how the pane looked. On 2026-12-21 he tried drag and drop in the Rex app on the Mac. The command palette and output under a real renderer remain unobserved. [Try it in the Rex app](#try-it-in-the-rex-app) lists those as steps for the owner, and [In a server with the Rex app attached](#in-a-server-with-the-rex-app-attached) says what the server alone showed.

## Findings

### The spike

| File                      | What it holds                                                                                                                                                                                                                   |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `RexBlock.swift`          | The application-facing surface: `RexBlock` (an `Application` with `call(_:arguments:)` and `snapshot(into:)`), `RexCreator`, `RexFlavor`, `RexMethod`, `RexBlockContext` (options, restore directory, IDs, events), `RexEvents` |
| `RexBlockHost.swift`      | One block: the application from `block.create` on and, while a terminal is open, a `TerminalSession` over the stream and the loop that steps the application and draws                                                          |
| `RexControlChannel.swift` | The two pipes of `REX_PLUGIN_PIPES` as newline-delimited JSON: a reader thread that acks every `block.event` itself, and one writer                                                                                             |
| `RexFrameDecoder.swift`   | The server's side of a data stream split into frames (the one part with tests)                                                                                                                                                  |
| `RexJSON.swift`           | An untyped JSON value                                                                                                                                                                                                           |
| `RexPlugin.swift`         | `RexPlugin.run(version:creators:configuration:tracePath:)`: the handshake, the table of blocks, and the dispatch of requests on the main actor                                                                                  |
| `RexTerminalStream.swift` | A data stream's socket as a `TerminalDevice`                                                                                                                                                                                    |

An application becomes a block by adopting `RexBlock` and being named in a creator. The counter is 150 lines; its plugin is this call:

```swift
try await RexPlugin.run(
  version: "0.1.0",
  creators: [
    RexCreator(
      "com.example.tessera.counter", title: "Tessera Counter",
      description: "A counter drawn by Tessera.",
      flavors: [RexFlavor("counter", title: "Counter", description: "Counts up and down.", optionsSchema: …)],
      methods: [RexMethod("add", description: "Adds to the count.", inputSchema: …, outputSchema: …)],
      events: ["changed": …],
      make: Counter.init  // (RexBlockContext) throws -> Counter
    )
  ],
  configuration: TerminalApplicationConfiguration(capabilityDetection: .active)
)
```

The application exists from `block.create` until `block.close`, and a terminal session comes and goes inside that life: Rex opens the terminal only once a size applies to the block, and a block answers methods and snapshots before that and after its terminal closed.

### Transcript

One run of `RexCounter` on a fresh state directory. `rex` stands for the CLI with `--autostart=false -S unix:///tmp/rexspike/s.sock`; lines after `# trace.log` are the plugin's own trace (`<` received, `>` sent, the number is milliseconds since the plugin started), cut with `…` where they run long.

```text
$ cat init.lua
rex.plugin { name = "counter", command = { "…/Examples/.build/arm64-apple-macosx/debug/RexCounter", "--trace", "/tmp/rexspike/trace.log" } }
$ rex server run --listen unix:///tmp/rexspike/s.sock --state-dir /tmp/rexspike/state --config /tmp/rexspike/init.lua &
$ rex server status | grep -A1 plugin
plugin: counter: running (pid 6623, version 0.1.0)
  creators: com.example.tessera.counter
$ rex block types | grep counter
com.example.tessera.counter.counter     Counter        available  Counts up and down.
$ rex new spike --shell=none --keep-open -- /bin/cat
session:01a29155-da41-7170-9616-f97ca8336510

## Create
$ rex block new -s spike com.example.tessera.counter.counter '{"step": 2}'
block:01a29155-dc6f-79ce-a5f7-9bc8cee3bb70
$ rex block call -b e3bb70 resize {"columns":44,"rows":7}
{}
$ rex capture -b e3bb70 --trim
Tessera counter block
Count: 0
Step: 2
Size: 44x7
Last key: none
+ and - change the count, r resets it
# trace.log, what the plugin was sent and answered
2452 < {"type":"block.create","id":1,"timeout_ms":30000,"session_id":"session:…","block_id":"block:…e3bb70","creator":"com.example.tessera.counter","flavor":"counter","options":{"step":2},"caller":{…}}
2708 < {"type":"block.snapshot","id":2,"timeout_ms":10000,"block_id":"block:…e3bb70","dir":"…/plugins/run/6621/scratch/counter/snapshot-3176176908"}
2708 > {"id":2,"result":{},"type":"reply"}
3101 < {"type":"terminal.open","id":3,"timeout_ms":5000,"block_id":"block:…e3bb70","stream_id":2,"token":"kTohyZZGK_XHAi9yvUePzQ","size":{"columns":44,"rows":7,"cell_width":8,"cell_height":16},"env":["TERM=xterm-256color","COLORTERM=truecolor"]}

## A key changes the count
$ rex send-key -b e3bb70 + +
$ rex capture -b e3bb70 --trim
Tessera counter block
Count: 4
Step: 2
Size: 44x7
Last key: character("+")
+ and - change the count, r resets it
# trace.log, the terminal stream's input
4774 data < input 1 bytes: +
4774 data < input 9 bytes: \x1B[43;1:3u
4774 data < input 1 bytes: +
4774 data < input 9 bytes: \x1B[43;1:3u

## A call, and the event it publishes
$ rex block call -b e3bb70 add {"by": 10}
{"count":14}
$ rex capture -b e3bb70 --trim
Tessera counter block
Count: 14
Step: 2
Size: 44x7
Last key: character("+")
+ and - change the count, r resets it
$ rex events -s spike --json | grep '"changed"'    # running since before the block was made
{"type":"session_event","payload":{"session_id":"…","event":{"type":"block_event","payload":{"block_id":"block:…e3bb70","creator_name":"com.example.tessera.counter","name":"changed","payload":{"count":2}}}}}
{"type":"session_event","payload":{"session_id":"…","event":{"type":"block_event","payload":{"block_id":"block:…e3bb70","creator_name":"com.example.tessera.counter","name":"changed","payload":{"count":4}}}}}
{"type":"session_event","payload":{"session_id":"…","event":{"type":"block_event","payload":{"block_id":"block:…e3bb70","creator_name":"com.example.tessera.counter","name":"changed","payload":{"count":14}}}}}
# trace.log, the call and the event on the control channel
5447 < {"type":"block.call","id":4,"block_id":"block:…e3bb70","method":"add","args":{"by":10},"caller":{"client_id":"client:…","principal":{"kind":"peer","transport":"unix","display":"uid 501","uid":501,"gid":20,"pid":11587}}}
5447 > {"action":{"payload":{"name":"changed","payload":{"count":14}},"type":"event"},"block_id":"block:…e3bb70","seq":3,"type":"block.action"}
5449 > {"id":4,"result":{"count":14},"type":"reply"}

## Resize
$ rex block call -b e3bb70 resize {"columns":60,"rows":8}
{}
$ rex capture -b e3bb70 --trim
Tessera counter block
Count: 14
Step: 2
Size: 60x8
Last key: character("+")
+ and - change the count, r resets it
# trace.log, the terminal stream's resize frame
6116 data < resize 60x8, cell 8x16

## A second block in the same process
$ rex block new -s spike com.example.tessera.counter.counter '{"step": 5}'
block:01a29155-ed5b-71a1-bb23-3166d1343487
$ rex block call -b 343487 resize {"columns":44,"rows":7}
{}
$ rex send-key -b 343487 + + +
$ rex capture -b 343487 --trim | sed -n 2,3p
Count: 15
Step: 5
$ rex capture -b e3bb70 --trim | sed -n 2,3p
Count: 14
Step: 2
$ rex block ls -s spike
WINDOW  ID      FLAVOR                               LABEL    PLACEMENT  STATE    OWNER
1       c39c4e  com.superlogical.terminal.shell      shell    placed     running  -
1       e3bb70  com.example.tessera.counter.counter  counter  placed     running  -
1       343487  com.example.tessera.counter.counter  counter  placed     running  -

## Snapshot, at a server stop
$ rex server stop
Rex server stopped.
# trace.log, the stop as the plugin saw it
9787 < {"type":"stopping"}
9788 < {"type":"block.snapshot","id":8,"timeout_ms":2000,"block_id":"block:…e3bb70","dir":"…/plugins/run/6621/scratch/counter/snapshot-…"}
9788 < {"type":"block.snapshot","id":9,"timeout_ms":2000,"block_id":"block:…343487","dir":"…/plugins/run/6621/scratch/counter/snapshot-…"}
9788 > {"id":8,"result":{},"type":"reply"}
9792 > {"id":9,"result":{},"type":"reply"}
9829 < {"type":"shutdown","grace_ms":1000}
9829 > {"type":"bye"}
$ cat state/servers/*/snapshot/blocks/**/*/count.json
…/snapshot/blocks/01a29155-dc6f-79ce-a5f7-9bc8cee3bb70/2/count.json: {"count":14}
…/snapshot/blocks/01a29155-ed5b-71a1-bb23-3166d1343487/2/count.json: {"count":15}

## Restore, at the next server start
$ rex server run --listen unix:///tmp/rexspike/s.sock --state-dir /tmp/rexspike/state --config /tmp/rexspike/init.lua &
$ rex block ls -s spike
WINDOW  ID      FLAVOR                               LABEL    PLACEMENT  STATE    OWNER
1       c39c4e  com.superlogical.terminal.shell      shell    placed     running  -
1       e3bb70  com.example.tessera.counter.counter  counter  placed     running  -
1       343487  com.example.tessera.counter.counter  counter  placed     running  -
# trace.log, the new plugin process
1 < {"type":"block.restore","id":1,"timeout_ms":30000,"session_id":"session:…","block_id":"block:…e3bb70","creator":"com.example.tessera.counter","flavor":"counter","options":{"step":2},"dir":"…"}
4 < {"type":"block.restore","id":2,"timeout_ms":30000,"session_id":"session:…","block_id":"block:…343487","creator":"com.example.tessera.counter","flavor":"counter","options":{"step":5},"dir":"…"}
$ rex block call -b e3bb70 resize {"columns":60,"rows":8}
{}
$ rex capture -b e3bb70 --trim
Tessera counter block
Count: 14
Step: 2
Size: 60x8
Last key: none
+ and - change the count, r resets it
$ rex block call -b 343487 resize {"columns":44,"rows":7}
{}
$ rex capture -b 343487 --trim | sed -n 2,3p
Count: 15
Step: 5

## Close
$ rex block close e3bb70
$ rex block ls -s spike
WINDOW  ID      FLAVOR                               LABEL    PLACEMENT  STATE    OWNER
1       c39c4e  com.superlogical.terminal.shell      shell    placed     running  -
1       343487  com.example.tessera.counter.counter  counter  placed     running  -
# trace.log, the close
6347 terminal stream ended
6347 < {"type":"block.close","id":5,"timeout_ms":3000,"block_id":"block:…e3bb70"}
6347 < {"type":"data.cancel","block_id":"block:…e3bb70","stream_id":1,"cause":"other"}
6347 block block:…e3bb70: terminal session failed: writeFailed(errno: 32)
6347 > {"id":5,"result":{},"type":"reply"}
$ rex block call -b 343487 finish    # the application finishes, so the block closes itself
{}
$ rex block ls -s spike
WINDOW  ID      FLAVOR                           LABEL  PLACEMENT  STATE    OWNER
1       c39c4e  com.superlogical.terminal.shell  shell  placed     running  -
$ rex server stop
Rex server stopped.
```

Three things in the transcript are easy to misread:

1. A restore makes a new application in a new plugin process, and Rex gives it the block's old ID, its creation options again, and the directory the snapshot was written to. It does not make a block with a new ID, and no `caller` comes with it.
2. Each `+` arrives twice, as the byte `+` and as `ESC [ 43 ; 1 : 3 u`: the session opened with active capability detection, found the Kitty keyboard protocol, and turned on key releases. The counter ignores releases.
3. `writeFailed(errno: 32)` at the close is the session's teardown writing to a stream the server had already closed. It harms nothing, and it is one of the seams below.

### What held

| Part                    | What was seen                                                                                                                                                                                                                                                  |
| ----------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Active probe            | With `capabilityDetection: .active` the session's queries were answered through the stream: Kitty keyboard, grapheme clustering (mode 2027), and synchronized output (mode 2026) supported, DA1 `?62;22c`, and the terminal's foreground and background colour |
| Calls                   | `block.call` reaches `call(_:arguments:)` on the main actor; the reply waits for the frame, so a `rex capture` straight after a call shows the new state                                                                                                       |
| Cells                   | The cell renderer's output reaches Rex's terminal unchanged; `rex capture` reads it back                                                                                                                                                                       |
| Environment             | `env` of `terminal.open` as the session's environment gives `xterm-256color` and truecolor; the process's own `TERM=dumb` is never read                                                                                                                        |
| Events                  | `block.action` with an `event` action becomes the session's `block_event`, in order with the reply of the call that caused it                                                                                                                                  |
| Handshake               | `hello`, `welcome`, `shutdown`, `bye`, and `rex server status` naming the plugin's version and creators                                                                                                                                                        |
| Keys                    | `rex send-key` and `rex send` arrive as input frames and come out of the input parser as `InputEvent`s                                                                                                                                                         |
| Resize                  | A resize frame becomes a `.resize` event through `TerminalDevice.sizeChanges`, and the next frame is drawn at the new size                                                                                                                                     |
| Snapshot and restore    | The count survived a server stop and start, a plugin restart through the API, and (up to the last snapshot) a `kill -9` of the plugin                                                                                                                          |
| Two blocks, one process | Two applications and two sessions side by side on one main actor, each with its own stream, size, and state                                                                                                                                                    |

### What the first note got wrong or left out

Each of these is corrected in [the first note](rex-block-plugins.md) itself.

| Topic               | The first note                                                            | What is so                                                                                                                                                                                                                                                                                                                                    |
| ------------------- | ------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Drag and drop       | `"drag":{…}`, `"drop":{…}` on a flavor                                    | `"drag": true` and `"drop": ["file","directory"]`, and a creator that declares `drag` is refused unless its API has a method named `drag`                                                                                                                                                                                                     |
| Events to a block   | `block.event` carries session events concerning the block                 | A block is sent every event of its session: other blocks' `block_event`s, `block_created`, `client_connected`, and its own events echoed back. Each must be acked                                                                                                                                                                             |
| Host loop           | Run the application through `LiveHost.drive`'s loop (`LiveHost.swift:15`) | `LiveHost` and `Driver` are internal to `TesseraHarness` (`Sources/TesseraHarness/LiveHost.swift:10`, `:45`; `Driver.swift:36`), which depends on ArgumentParser and the in-memory and snapshot targets. Another target cannot call them                                                                                                      |
| Liveness            | Not mentioned                                                             | The server sends `ping` every 15 s with a 10 s timeout. One missed ping kills the plugin and restarts it, with every block restored                                                                                                                                                                                                           |
| Revision            | The plugin echoes `api_revision`, and the runtime checks it               | The welcome chooses the revision, any from 0 to the server's. A larger one fails the plugin for good: "host speaks 0..57 and the plugin chose 58"                                                                                                                                                                                             |
| Shutdown            | The server snapshots each block, then sends `shutdown`                    | `{"type":"stopping"}` comes first, then the snapshots with a 2 s timeout, then `shutdown` with `grace_ms` 1000 at a server stop and 5000 at a plugin restart                                                                                                                                                                                  |
| Snapshot timing     | Right after create, and on stop                                           | Also before a plugin restart through the API, after the block's window moves to another session, and on a timer, mostly every 10 or 20 minutes. Keys, calls, events, a resize, a rename, a focus change, and a split beside the block do not cause one, so a crash loses what changed since the last snapshot (a count of 16 came back as 14) |
| Terminal seams      | `withApplicationTerminal(configuration:io:environment:)`                  | Right, with two more defaulted parameters, `probeImageID` and `probeSleep`, before the body (`Sources/TesseraTerminal/TerminalSession.swift:450`). The `TerminalDevice` hooks are named `enterRawMode` and `exitRawMode` and default to nothing (`Sources/TesseraTerminalIO/TerminalDevice.swift:42`)                                         |
| Terminal stream end | Not mentioned                                                             | A plugin that ends a terminal stream must send `data.closed` with the stream's output byte count and a `terminal_result`. Without it the block's terminal shows an error after 2 s                                                                                                                                                            |

### The "Not explored" list, item by item

| Item                                | What is known now                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| ----------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `block.fault`                       | A plugin sends `{"type":"block.fault","block_id":…,"message":…,"stack":…}`. The block becomes `unavailable: block_failed`, the server logs the message and stack, closes the block's stream, and sends `data.cancel` with cause `other`. The plugin and its other blocks keep running, and closing the failed block later sends no `block.close`                                                                                                           |
| `cancel`                            | The server sends `{"type":"cancel","id":N,"cause":…}` for a request it gave up on: `deadline` when a timed request expires (a snapshot after 10 s), `abandoned` when a block closes with a call in flight. `block.call` has no timeout, and a caller that times out or is interrupted causes no `cancel`                                                                                                                                                   |
| `data.open` streams                 | Not observed. `rex block stream` answers "not implemented"; the API method `data.connect` (`session_id`, `block_id`, `data_ref_id`, `subprotocol`) returns a ticket without asking the plugin, and redeeming it needs a WebSocket client on `/api/data`. A plugin that sends `data.open` itself is answered `unsupported`. Rex's revision notes say what a drag uses such a stream for: an item's `ref` names one that serves its content as a tar         |
| Drag and drop                       | Declared as above. A drag arrives as an ordinary `block.call` of `drag` with `{"at":{"x":…,"y":…}}` and answers `{"items":[{"kind","name","mime","size","path","data","ref"}]}`; a drop arrives as a call of `drop` with `{"at":…,"items":…}`. The counter now declares both, and `rex block call` of each reached it and was answered. Only an app's window can start the gesture; [the owner's try on the Mac](#drag-and-drop-in-the-mac-app) shows both |
| `net.*` and `host.issue_ticket`     | Requests from the plugin to the server. `host.issue_ticket` wants the `call_id` of a call in flight. `net.whois`, `net.dial`, and `data.open` are answered with the error `unsupported`, "this version of Rex does not answer"; `net.status` got no reply. Action types other than `event` (`api`, and an invented one) were acked and did nothing                                                                                                         |
| `ping`                              | Server to plugin every 15 s, answered with an empty `reply` within 10 s, or the plugin is killed ("the plugin stopped answering pings") and restarted. A plugin's own `ping` to the server is answered too                                                                                                                                                                                                                                                 |
| A second `terminal.open`            | CLI clients connecting and leaving cause none: the terminal belongs to the server, not to a client. A new `terminal.open` with a new `stream_id` comes after a restore, after a plugin restart, and at the next input after a run that ended with `terminal_result: "stopped"`. Whether an app attaching causes one was not seen; nothing suggests it [INFERENCE]                                                                                          |
| A welcome of another `api_revision` | 56, 0, and a welcome without the field (read as 0) were accepted with no visible difference; 58 made the plugin `plugin_failed` with no retry                                                                                                                                                                                                                                                                                                              |
| Windows pipes                       | Not observed: there is no Windows Rex server on this machine. The spike is Darwin-only as written (descriptors from `REX_PLUGIN_PIPES`, a unix-socket data endpoint, `SO_NOSIGPIPE`)                                                                                                                                                                                                                                                                       |

### More of the protocol

- **Block methods of a terminal:** `clear` and `reset` wipe the server's terminal and send a resize frame with the size it already has, which means "draw again". `reset` also turns off the modes the session turned on (the alternate screen, bracketed paste, focus reporting); `rex block call -b ID modes` showed the primary screen afterwards.
- **Calls the plugin never sees:** the server checks a call's method name and its arguments against the declared `input_schema` itself and answers the caller.
- **Error codes:** a reply's `{"error":{"code":…,"message":…}}` reaches the caller as 403 for `refused`, 404 for `not_found`, and 500 for every other code.
- **Methods of a restored block:** a block keeps the method list its creator declared when the block was made. A restarted plugin's new methods reach only blocks made after it, within one server run.
- **Restore:** after a server restart a block starts at 80 by 24 whatever size it had, and gets `terminal.open` only once a size applies again. After a plugin restart in a running server the block keeps its size: on the owner's server `terminal.open` came 1 ms after `block.restore`, at the pane's 94 by 62.
- **Saving:** a block is asked for a snapshot 250 to 400 ms after it is created and after its window moves to another session, before a plugin restart, and at a server stop; the server's own wording is "a session is saved soon after it changes". The server also saves on a timer: the trace of the counter on the owner's server holds 150 requests in about 40 hours, nearly all of them 600 or 1,200 s after the one before, through hours in which the block was sent no event. What makes it skip a turn is not known. Nothing a block does itself was seen to cause one. `state_dir` of the `hello` is the plugin's own durable directory and is the only place for state that must survive a crash.
- **The end of a terminal run:** `{"type":"data.closed","block_id":…,"stream_id":…,"count":N,"terminal_result":…}`, with `count` the output bytes after the 17-byte preface, and optional `code` and `message`. `"done"` has the server close the block; `"stopped"` leaves the block and opens the terminal again at the next input; any other string shows "Error: the terminal UI failed". A stream closed with no `data.closed` shows "Error: the plugin's connection for the stream ended without a reason / Press a key to start again", and later input is refused with "the plugin has not ended the last run of the terminal UI".
- **What the server polices**, from its binary's strings, none of them provoked: "the plugin's byte count does not match its data stream's bytes", "the plugin sent more than its window allows", "terminal UI is not reading its input, so input is dropped until it reads again", "a block flooded the server, so the plugin restarts to free it", and "the plugin broke the protocol too often, so it was killed".

### Rex's own notes on its API

Rex's app and server binaries carry the notes of the control API's revisions, as text that `strings` prints: in the app, one JSON object for each change, with a `doc` line and `notes` in Markdown. They are Rex's own words on what a client may expect, and the nearest thing to documentation of block plugins until Rex publishes some. They cover the `availability` of blocks and creators, `plugins` in `server.status`, `server.plugin_restart`, the `drag` and `drop` fields and methods, and how content is copied between blocks. The notes read so far say nothing of the control pipes, the handshake, or the terminal stream, which rest on observation alone.

What they add to this record on drag and drop:

- **The client runs the drag.** It asks the block under the pointer what can be dragged, and tells the block under the drop what it received; the two blocks never talk to each other. No `items` in the answer means there is nothing to drag from that cell, and is no error.
- **`drop` entries** are kinds (`file`, `directory`, `data`) or media types such as `text/plain`.
- **`at` is left out** of a drop with no position, such as a paste.
- **`data`** is at most 64 KiB for all the items of one drag.
- **`path`** is sent to a target only when both blocks are on the same host, and is a hint there.
- **`ref`** names a data stream of the source block that serves the item as a tar with one top-level entry, over the subprotocol `rex.data.bytes.v1`. The file browser keeps the refs of its last 64 items, for 10 minutes each.
- **A target that needs content** answers `drop` with `send`, a list of `{"item":N,"ref":…}`, and the client copies each item's stream to the target's.
- **A refusal** is the error code `refused`, with a message the app shows to the person.

### Seams Tessera lacks, or that had to bend

Held as they are, at `package` level, which is why the host is a target of this package:

| Seam                                                     | Where                                                                                    | Note                                                                                                                                                                |
| -------------------------------------------------------- | ---------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Application`                                            | `Sources/TesseraRuntime/Application.swift:81`                                            | Untouched; `RexBlock` refines it                                                                                                                                    |
| `PlatformIO(terminalDevice:)`                            | `Sources/TesseraTerminalIO/PlatformIO.swift:51`                                          | Its cleanup registry is disabled, which is right for a block: nothing process-wide is registered, and two blocks do not meet                                        |
| `Step.run` and `ViewGraph`                               | `Sources/TesseraRuntime/Step.swift:37`, `Sources/TesseraCore/Runtime/ViewGraph.swift:30` | What the spike's loop is made of                                                                                                                                    |
| `StyleRoles` from `TerminalColorInputs`                  | `Sources/TesseraCore/Styling/StyleRoles.swift:26`, `:192`                                | Resolved once, when the terminal opens                                                                                                                              |
| `TerminalDevice`                                         | `Sources/TesseraTerminalIO/TerminalDevice.swift:4`                                       | Bytes, size, size changes, cell pixel size, write, and the alternate-screen hooks were enough                                                                       |
| `TerminalSession.size`                                   | `Sources/TesseraTerminal/TerminalSession.swift:184`                                      | Documented as a test and harness seam; a host needs it for the first frame                                                                                          |
| `withApplicationTerminal(configuration:io:environment:)` | `Sources/TesseraTerminal/TerminalSession.swift:450`                                      | The environment parameter is what keeps the process's `TERM=dumb` out; its default, `TerminalCapabilityDetector.currentEnvironment()`, must never apply in a plugin |

Lacking or bent:

1. **A host loop outside the harness.** `LiveHost.drive` (`Sources/TesseraHarness/LiveHost.swift:45`) and `Driver` (`Sources/TesseraHarness/Driver.swift:36`) are internal to `TesseraHarness`, whose dependencies (ArgumentParser, `TesseraTerminalInMemory`, `TesseraTerminalSnapshotSupport`, `Package.swift:317`) a plugin should not link. The spike repeats the loop (`Sources/TesseraRex/RexBlockHost.swift:151`) without the driver's trace records and without its colour refresh on each step. A second copy of the driver's loop is the strongest argument for one loop at `package` level in `TesseraRuntime`; `TernHost` (`Sources/TesseraTern/TernHost.swift:48`) keeps no loop and no clock and leaves both to its owner, which is the other shape such a seam could take.
2. **A wake that is not input.** The driver's loop turns only on the session's events. A block must also step and draw when a method changed the model, when Rex asks for a repaint, and when it is closed, so the spike's loop takes messages from one queue (`RexBlockHost.swift:44`, `:240`) into which input is pumped (`:170`). A shared loop needs this as a first-class source.
3. **A redraw request.** Rex's "draw again" is a resize frame with an unchanged size, which `TerminalDevice.sizeChanges` carries but nothing acts on, so the block stayed blank after `clear`. The spike watches for it beside the device and calls `TerminalSession.invalidateRenderer()` (`Sources/TesseraTerminal/TerminalSession.swift:914`; `RexBlockHost.swift:220`). Nothing re-asserts the session's modes, which `reset` drops.
4. **The end of the device.** When the server closes the stream first, the session's teardown still writes its mode resets and fails with `EPIPE` (`writeFailed(errno: 32)` in the transcript). The session has no way to learn that its device is gone and that leaving is a normal end.
5. **The idle mark on `bytes`.** The input parser tells a lone Escape from a sequence by an empty chunk that the POSIX input loop yields after 25 ms without input (`Sources/TesseraTerminalIO/POSIXInputLoop.swift:52`). `TerminalDevice.bytes` does not say so (`TerminalDevice.swift:6`), and the spike re-implements it (`Sources/TesseraRex/RexTerminalStream.swift:164`).
6. **A write that may block.** `TerminalDevice.write` must block until it makes progress (`TerminalDevice.swift:36`), and `PlatformIO.flush` awaits it (`PlatformIO.swift:139`). On a socket that is a blocking `write` on a thread of the cooperative pool (`RexTerminalStream.swift:200`), once per block.
7. **An application's life without a terminal.** `Application` assumes a host that steps it; a block is called and snapshotted with no session open. The spike calls the application's methods directly on the main actor and steps a view graph only while a terminal is open, which is sound for a model object and unexamined for anything that needs the graph (focus, tasks tied to views).

### Failure modes

| Failure                           | What happens                                                                                                                                                                                                                                                                                                                                             | What the host must do                                                                                                                                                                                |
| --------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Application finishes              | The host sends `data.closed` with `"done"` and the server closes the block (the `finish` call in the transcript)                                                                                                                                                                                                                                         | Decide what `isFinished` means for a block: close it (`done`) or leave it restartable (`stopped`)                                                                                                    |
| Block closed while drawing        | With 200,000 keys queued and a frame per key in flight, `rex block close` closed the stream, sent `data.cancel` and `block.close`; the draw in flight failed with `EPIPE`, the close was answered in 1 ms, the queued input was dropped, and the plugin and its other block ran on                                                                       | Treat a failed write after the stream ended as the end of the run, not an error; never let a block's failure leave its task                                                                          |
| Input faster than the application | 200,000 `+` sent with `rex send` arrived as 4 frames in 35 ms and were all buffered in the plugin, in an unbounded `AsyncStream`. The counter drained about 1,050 keys a second (a step, a frame, and an event each); pings were answered throughout, resident memory stayed at 66 MB, and the server took no action against about 1,000 events a second | Bound the input queue or coalesce more than one event per frame; the server's "input is dropped until it reads again" suggests it applies its own limit once the socket stops being read [INFERENCE] |
| Main actor busy                   | A method that kept the main actor for 27 s missed a ping; the server killed the plugin, restarted it, and restored both blocks from their last snapshots                                                                                                                                                                                                 | Answer `ping` off the main actor, as acks already are, and decide whether a stuck application should take its neighbours down with it                                                                |
| Output faster than the server     | The counter's `flood` method writes without blocking and counts each time the socket is full. With no client showing the block, 1 MB went in 3 ms and 67 MB in 76 ms, the socket was never full, and the server said nothing: it read as fast as the plugin wrote, so its "window" was not reached                                                       | Unknown until an app shows the block (step 9 of [Try it in the Rex app](#try-it-in-the-rex-app)); a blocking write is the only back-pressure the spike has                                           |
| Plugin crash (`kill -9`)          | The server restarts the plugin and restores every block from its last snapshot under the same ID, then opens the terminals again. State since the snapshot is gone, which with the server's timer is usually 10 to 20 minutes of it at most                                                                                                              | Tell applications that `snapshot(into:)` is not durability; offer `state_dir`                                                                                                                        |
| Plugin restart through the API    | `server.plugin_restart`: a snapshot of each block, the streams closed, `shutdown` with 5 s of grace, `data.cancel`, `bye`, then restore. The count survived. A `block.call` that never answers blocks the save, and the plugin is killed instead                                                                                                         | Answer every snapshot within its timeout whatever the application is doing                                                                                                                           |
| Server restart                    | `stopping`, snapshots with 2 s, `shutdown` with 1 s; at the next start the plugin is started, each block restored with its ID and options, and each terminal opened once a size applies                                                                                                                                                                  | Snapshot synchronously and fast; restore without a terminal                                                                                                                                          |
| Two blocks in one process         | Independent in every run. A flood in one block sent the other 63,785 `block.event`s to ack, since each block hears every event of its session                                                                                                                                                                                                            | Keep acks off the main actor and cheap; never deliver the session's events to applications by default                                                                                                |

### In a server with the Rex app attached

The plugin runs in the owner's server from five lines appended to `~/.config/rex/init.lua`, a machine-local file that no repository tracks: a blank line, a marker comment `-- >>> tessera rex-block spike >>>`, a comment that says how to remove them, the closing marker `-- <<< tessera rex-block spike <<<`, and between them this declaration, with `HOME` standing for the home directory's absolute path:

```lua
rex.plugin { name = "tessera-counter", command = { "HOME/.local/share/tessera-rex-spike/RexCounter", "--trace", "HOME/.local/share/tessera-rex-spike/trace.log" } }
```

`rex config check` reported one plugin, and `rex config reload` started it with no server restart: `rex server status` named `tessera-counter` with the creator `com.example.tessera.counter`, and `rex block types` listed `com.example.tessera.counter.counter` as available. Rex's documentation of [`rex config reload`](https://www.superlogical.com/rex/docs/reference/cli#rex-config-reload) says the same: the server "starts, restarts, or stops the block plugins the file declares with rex.plugin". The binary is a release build copied out of the worktree, so a later build does not change what runs.

The block is the `counter` tab of the session `tessera-rex-spike`, made with `{"step":2}`, beside a `shell` tab. It answered `add` at once and was sent no `terminal.open`: the app was attached to the session and showed another one, and with no client showing the block's window no size applies to it (`rex block call … size` answers 80 by 24 with `"owner":null,"desired":[]`). The table says what was seen from the server's side, on the owner's server where a row says so and otherwise on a throwaway server with the same binary, where a call of the block's `resize` method stands in for a client's size.

| What                    | Seen without the app's window                                                                                                                                                                                                                                                                                                                                                                           | Left for the app                                                                            |
| ----------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| Colours and the cursor  | The session draws on the alternate screen with the cursor hidden; the counter sets no style, so its cells carry no colour                                                                                                                                                                                                                                                                               | How the app's theme draws them                                                              |
| Creators                | On the owner's server `block_creator.list` holds the creator ("Tessera Counter"), its flavor ("Counter", `"ui":["terminal"]`, `"drag":true`, `"drop":["file","directory"]`), the options schema, the methods, and the events. The app's own action list (`rex -C app actions`) has no action for a creator                                                                                              | Whether the app offers "Counter" where a new block is chosen                                |
| Drag and drop           | `rex block call … drop '{"at":{"x":1,"y":2},"items":[{"kind":"file","name":"a.txt"}]}'` reached `call(_:arguments:)` and the block drew "Last drop: 1 at column 1, row 2: a.txt"; `drag '{"at":{"x":0,"y":0}}'` answered one item of kind `data`, `count.txt`, `text/plain`, in base64                                                                                                                  | Seen since, in [Drag and drop in the Mac app](#drag-and-drop-in-the-mac-app)                |
| Focus                   | `rex focus` on another block of the window sent the counter's stream `ESC [ O`, and focusing the counter again sent `ESC [ I`; the block drew "Focus: out" and then "Focus: in". The focus is the session's, and the server keeps it                                                                                                                                                                    | Whether a click on another pane, another tab, or another application's window does the same |
| Mouse                   | With `mouseTracking: .buttonEvents` the server's terminal had `mouse_event_button` and `mouse_format_sgr` set (`rex block call … modes`), and the bytes of an SGR press sent with `rex send` came out of the input parser as a left press at column 4, row 2                                                                                                                                            | A real press, release, and scroll, and the coordinates the app reports                      |
| Output under a renderer | Nothing, as "Output faster than the server" says above                                                                                                                                                                                                                                                                                                                                                  | The flood with the block on screen                                                          |
| Palette                 | On the owner's server `rex actions`, the server's list, has `com.example.tessera.counter.add` with the title "Add to the Counter" in the category "Tessera Counter"; methods that declare no `actions` entry are listed by name, without a title. The Windows app's release note for 0.1.1-preview.60 says "Commands for new block plugins appear in the command palette as soon as the plugins change" | Whether the Mac app's palette shows the action, and how it asks for the argument `by`       |
| Paste                   | `rex send --submit TEXT` arrived as a bracketed paste and became one `.paste` event ("Last paste: 10 characters") and an Enter key                                                                                                                                                                                                                                                                      | A paste from the Mac's clipboard                                                            |
| Resize                  | A split made through the CLI changed no size, because a size comes from the client that shows the window                                                                                                                                                                                                                                                                                                | The block drawn again as its pane changes size                                              |

On 2026-12-19 the owner showed the block in the Rex app on an iPad, attached to his server over Tailscale, and reported that it worked, with drag and drop the one thing he did not try. What follows is read from the plugin's trace of that session, which holds what the plugin was sent and nothing it drew.

| What                          | What the plugin was sent                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| ----------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Flood, palette, drag and drop | None. The only `block.call` in the trace is the CLI's `add`                                                                                                                                                                                                                                                                                                                                                                                               |
| Focus                         | One focus-in (`ESC [ I`), in the same millisecond as the first tap. None came with `terminal.open`, and no focus-out came at all, not even when the client left                                                                                                                                                                                                                                                                                           |
| Identity                      | The `size_changed` event names the client that set the size: its principal with a display name, a login name, a node, a path, a remote address, and a user ID. A shell block's `process_changed` event names the user and the program's path. Every block of the session is sent both                                                                                                                                                                     |
| Keys                          | `+`, `+`, `-`, `-`, `r`, `-`, `r`, each as one byte, and the count went 2, 4, 2, 0, 0, -2, 0 with a `changed` event each. No Kitty sequence and no key release came, where `rex send-key` sent each key as the byte and as a release                                                                                                                                                                                                                      |
| Mouse                         | SGR reports, `ESC [ < button ; column ; row M` counted from 1: 35 wheel reports in 2.9 s, 23 of button 64 and 12 of button 65, and one tap as a press and a release of button 0 at column 61, row 14 in the same millisecond. No motion and no drag                                                                                                                                                                                                       |
| Paste                         | One bracketed paste of 6 characters, in one frame between `ESC [ 200 ~` and `ESC [ 201 ~`                                                                                                                                                                                                                                                                                                                                                                 |
| Probe                         | Every query of the active probe was answered within 2 ms of `terminal.open`: modes 2004, 1004, 1002, 1003, 1006, and 2026 reported as reset and 2027 as set, DA1 `?62;22c`, the Kitty keyboard flags `?0u`, the Kitty graphics query `OK`, and the foreground, the background, and the 16 palette colours. The session opened with bracketed paste, focus events, grapheme clustering, mouse tracking, Kitty graphics, and the Kitty keyboard `supported` |
| Resize                        | Two resize frames, each with a `size_changed` event: to 141 by 15 187 ms after the tap, and back to 141 by 39 152 s later. Only the rows changed, as a software keyboard coming and going would have it [INFERENCE]                                                                                                                                                                                                                                       |
| Snapshot                      | One `block.snapshot` 185 s after the client let go of the block: the first of the server's timed saves, which "Saving" in [More of the protocol](#more-of-the-protocol) describes                                                                                                                                                                                                                                                                         |
| Terminal                      | One `terminal.open`, 54 ms after the client took the block (`owner_changed` with the reason `request`, then `size_changed`): 141 columns by 39 rows, cells of 19 by 42 pixels, `TERM=xterm-256color`, and `COLORTERM=truecolor`. When the client let go 171 s later (`owner_changed` with the reason `disown`) the stream stayed open, and no second `terminal.open` came                                                                                 |

Against the steps of [Try it in the Rex app](#try-it-in-the-rex-app), the trace shows step 1 (the block shown), step 2 (keys), step 5 (a tap and scrolling), and step 6 (a paste); of step 3 only a focus-in, and of step 4 two resizes that no split or divider is known to have caused. It shows nothing of step 7 (the palette), step 8 (drag and drop), or step 9 (the flood). All of it is the app on iPadOS.

### Drag and drop in the Mac app

On 2026-12-21 the owner tried drag and drop in the Rex app on the Mac. A file dropped on the block reached it: the trace holds one `block.call` of `drop` at column 36, row 13 with one item of kind `file`, its name, its path, and its size, which the counter answered with an empty result. A drag out of the block started, and the app showed it with the name `count.txt`, but nothing he dragged it over took it. The counter answered `drag` with one item of kind `data`, `text/plain`, holding `Count: 0` in base64. The trace holds five calls of `drag`, which are not five drags: the app calls it at the press of the button, whether or not a drag follows. Four came in the same millisecond as the report of the press, and one 21 ms after a focus-in with no press reported, as a click that activates the app would have it [INFERENCE]. So a block's `drag` must be cheap and change nothing. Rex's own file browser (`com.superlogical.fs.browser`, the one built-in flavor with `"drag": true`) answers the same call, in a throwaway server, with items of kind `file` or `directory` that carry a `path` and a `ref` and no `data`, such as `{"kind":"directory","name":"Desktop","path":"/Users/rob/Desktop","ref":"drag:36ZD…"}`. The method's schema allows the counter's answer (`data` is "small content such as text, base64 encoded"), but no target at revision 57 takes it:

| Target             | An item of kind `data`                                                                                                                                                                                                  | The same content as a `file` with a `path`       |
| ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| A shell block      | Refused: `"count.txt" is not a file or folder, and a terminal only takes files and folders`                                                                                                                             | Its path is pasted                               |
| Another app        | Nothing it can read [INFERENCE]: the drag code of the Mac app (1.0.2, builds 2475 and 2486, disassembled) puts a file URL, a file promise, or a type of Rex's own on the pasteboard, and never uses the plain text type | Copied by the Finder into a folder               |
| Rex's file browser | Refused: `the file browser takes only files and folders`                                                                                                                                                                | The file is copied into the folder on its screen |

The rows for Rex's own blocks were seen on a throwaway server, with the item the counter's `drag` answered handed to each block's `drop` by `rex block call`, as the app would. The counter now writes `count.txt` to a temporary directory and answers a `file` with its `path`. With that build in his server the owner dragged out of the block in the Mac app (build 2486), onto the Finder and onto a shell pane, and reports that both work; the trace holds the app's calls of `drag`, each answered with the file. That serves targets on the machine the plugin runs on; a drag to another machine needs a `ref`, and so the data streams the spike left out. The file viewer of a later Rex takes `text/plain` as well, inline `data` included, by the revision notes in the app.

### A snapshot under a new block ID

Rex at revision 57 has no way to restore a snapshot under a new block ID. Its API reference (`rex api call help.all`, 85 server methods) has no method that duplicates, copies, exports, or imports a block, a window, or a session, and each operation that moves a block or brings one back keeps the ID:

| Operation                                                                                                  | What the plugin saw                                                                                                              | The block afterwards                                                                                                       |
| ---------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| `block.close` with `undoable_for_secs` from a client that stays attached, then `client.undo_close`         | Nothing: no `block.close` and no restore. The block is held running, and `session.list_blocks` leaves it out while it is held    | The same block and window IDs, the same application                                                                        |
| `block.close` with `undoable_for_secs` from a one-shot `rex api call`                                      | `block.close`                                                                                                                    | Gone; `client.undo_close` answers 404, "nothing to undo", because an undo belongs to the client that closed                |
| The plugin's `rex.plugin` line removed and `rex config reload`, then the line put back and a second reload | The plugin stopped as at a restart; started again, `block.restore`                                                               | Placed and `unavailable: plugin_removed` in between; the same ID and the count afterwards                                  |
| `server.plugin_restart`                                                                                    | `block.snapshot`, `shutdown`, then in the new process `block.restore`                                                            | The same ID, options, and count                                                                                            |
| `session.destroy` with `undoable_for_secs` from an attached client, then `client.undo_close`               | Nothing                                                                                                                          | The same session ID and block IDs                                                                                          |
| `session.detach_block`                                                                                     | Nothing; the block keeps running                                                                                                 | The same ID, with the placement `detached`                                                                                 |
| `session.transfer_window` to another session                                                               | `session_attached` with the new session's ID and `session_view_changed`, then a `block.snapshot` 360 to 380 ms later; no restore | The same ID and the same application, in the other session                                                                 |
| The state directory copied to a server at another listen address                                           | Nothing                                                                                                                          | Not restored: the server keeps its state under `servers/` in a directory named by a hash, and a new address gets a new one |
| The state directory copied to a server at the same address                                                 | `block.restore`, as at any server start                                                                                          | The same IDs                                                                                                               |

So duplicating a block, or carrying its state into a new one, has to be a feature of the application: a new block whose creation options hold the state or point at it. [State restoration for Tessera applications](#state-restoration-for-tessera-applications) takes that up as its third shape.

### Try it in the Rex app

Left in the owner's Rex server for this: the plugin `tessera-counter` (one process), the session `tessera-rex-spike` with the tabs `shell` (in `/tmp`) and `counter` (a counter block made with `{"step":2}`), the binary and its trace in `~/.local/share/tessera-rex-spike/`, and the five lines in `~/.config/rex/init.lua`. Nothing else of his was touched. `tail -f ~/.local/share/tessera-rex-spike/trace.log` shows what the plugin is sent while the steps run.

1. **Show the block.** Select the session `tessera-rex-spike` and its `counter` tab. The block should draw ten lines at its top left, in the default colours, with no cursor, and `Size` should be the pane's:

   ```text
   Tessera counter block
   Count: 0
   Step: 2
   Size: 120x40
   Last key: none
   Focus: in
   Last mouse: none
   Last paste: none
   Last drop: none
   + and - change the count, r resets it
   ```

   The trace should gain a `terminal.open` with that size at this moment and not before. Worth noting: whether `Focus` says `in` or `not reported`, and whether going to another tab and back causes a second `terminal.open`.

2. **Keys.** Press `+`, `-`, and `r`. `Count` should change by 2 and `Last key` should name the key.

3. **Focus.** Click the `shell` tab, another pane, and another application's window, coming back each time. `Focus` should say `out` and then `in`.

4. **Resize.** Split the pane, drag the divider, and resize the window. `Size` should follow, and the block should be drawn again with nothing left of the old size.

5. **Mouse.** Click in the block and scroll over it. `Last mouse` should name a press and a release of the left button with a column and a row counted from 0 at the block's top left.

6. **Paste.** Paste some text with Command-V. `Last paste` should give its length.

7. **Palette.** Open the command palette and type "counter". "Add to the Counter" should be there, under "Tessera Counter". Run it and note how it asks for `by`. Also worth noting: whether the app offers a Counter anywhere a new block is chosen. `rex block new com.example.tessera.counter.counter '{"step":5}'` in the `shell` tab makes a second one in any case.

8. **Drag and drop.** Drop a file from the Finder on the block. `Last drop` should say `1 at column C, row R:` and the file's name, and the trace should show a `block.call` of `drop` with what the app sent. Then press inside the block, drag, and drop on a Finder folder, which should gain `count.txt` holding `Count: N`; and again on a shell pane, which should have the file's path pasted at its prompt. The trace shows a `block.call` of `drag` at each press.

9. **Flood.** With the block on screen, in any terminal:

   ```sh
   rex block call -s tessera-rex-spike -b counter flood '{"bytes":1048576}'
   rex block call -s tessera-rex-spike -b counter flood '{"bytes":67108864}'
   ```

   Lines of `x` should run through the block, and the counter should be drawn again after them. Each call answers `{"longest_wait_us":…,"outcome":…,"sent":…,"total_us":…,"waited_us":…,"waits":…}`. With no renderer the answers were `"waits":0` with 3 ms and 76 ms in all. `waits` above 0 means the server stopped reading and the plugin waited for it, which is the back-pressure this record could not provoke; `"outcome":"stalled"` means the server read nothing for 5 s. Worth noting: whether the app stays responsive. The most the server is known to do is restart this one plugin ("a block flooded the server, so the plugin restarts to free it"), which restores the block.

10. **A server update.** With the block on screen and a count other than 0, update or restart the Rex server. The counter should come back in its pane with the same count, and the trace should show `stopping`, a `block.snapshot`, `shutdown`, then a new `hello` whose `rex_version` and `api_revision` are the new server's, a `block.restore`, and a `terminal.open`. The counter's welcome still chooses revision 57, so this also shows whether a newer server honours an older one.

To remove all of it: `rex kill tessera-rex-spike`, delete the five marked lines at the end of `~/.config/rex/init.lua`, run `rex config reload`, and delete `~/.local/share/tessera-rex-spike`.

### What the spike could not show

- **An app's window:** how the pane looks, the command palette, and the flood under a renderer. The screen was locked during the second pass, and the app attaches a renderer only to a block it shows. The owner's sessions on an iPad and on the Mac were seen only through the plugin's trace and his reports.
- **Other platforms:** Linux needs `MSG_NOSIGNAL` in place of `SO_NOSIGPIPE`; Windows is unknown, down to how the pipes are passed.
- **Other Rex versions:** one server build was run. What revision 56 or 58 changes on the wire is unknown. Server 1.1.0-preview.2, released on 2026-12-21, has not been run; its release note adds block types written in Lua (`rex.block_type`, `rex.tui`).
- **Typed methods:** options, arguments, results, and event payloads are untyped JSON in the spike, with schemas written by hand.

## Conclusion

The concept holds. A Tessera application ran as a Rex block with no change to any existing target: the cell renderer, the input parser, the capability probe, and the session lifecycle work over a `TerminalDevice` on the block's data stream, several blocks share one process and one main actor, and state survives a server restart through `snapshot(into:)` and a restore directory. What the spike had to write beside the package's seams is a protocol runtime (about 850 lines) and a copy of the host loop; what it had to work around are the seven gaps above, none of which needs a design change in the terminal layer.

The protocol is larger and stricter than the first note showed: a plugin is killed for one missed ping, a run must end with `data.closed`, every block hears every event of its session, snapshots follow a timer and what happens to a block's session and never what the block does, a snapshot is restored only into the block it was taken of, and the welcome's revision is a choice. All of that is one server build's behaviour, undocumented, and free to change.

The owner reports that the block works in the Rex app on an iPad, and the plugin's trace of his session agrees for keys, the mouse, a paste, and a resize. In the Mac app a file dropped on the block reached it, and a drag out of the block found no target until the counter offered a file. What the pane looks like, the palette, and the flood are still unobserved here; the block is left running in his server for that.

### The pages this should become

| Page                                                                       | What it decides                                                                                                                                                                                                                                                                                                                                                                                               |
| -------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Architecture: "The host loop" (`docs/architecture/host-loop.md`)           | One loop at `package` level in `TesseraRuntime` that the live host and the Rex host share: its sources (input, a wake from outside, a redraw request, an end), how it coalesces, what `Driver` keeps for the harness, and whether it owns its I/O or is driven as `TernHost` is. It comes first, since the Rex host is otherwise a second copy                                                                |
| Architecture: "The Rex block host" (`docs/architecture/rex-block-host.md`) | The process model (one process, many blocks, applications on the main actor; control channel, acks, and pings off it), the data stream as a `TerminalDevice`, the application's life against the terminal's, the policy for each failure mode above, input and output back-pressure, what is tested against a scripted fake server in process and what against `rex server run`, and the version policy below |
| Guide: "Write a Rex block" (`docs/guides/rex-blocks.md`)                   | Nothing; it shows `init.lua`, a build, driving a block with the `rex` CLI on a throwaway server, and reading a trace                                                                                                                                                                                                                                                                                          |
| Reference: "The Rex plugin protocol as observed"                           | Nothing; it is the first note and this record's protocol sections merged into one dated reference with a section per Rex revision, which the host's tests cite. [Probing a new Rex revision](#probing-a-new-rex-revision) is how it is kept                                                                                                                                                                   |
| Spec: "Rex blocks" (`docs/spec/rex-blocks.md`)                             | What an application author is promised: the block contract (creation from typed options, methods, events, state, what finishing means), which Rex features are in (terminal blocks, palette actions) and out (drag and drop, data streams, non-terminal UI, Linux and Windows) for a first version, the names, and the stability of the product                                                               |
| Spec: "State restoration" (`docs/spec/state-restoration.md`)               | Only if state restoration becomes Tessera-wide: the contract an application adopts, when a host saves, what identifies an instance outside Rex, and how the Rex host carries it in a snapshot. [State restoration for Tessera applications](#state-restoration-for-tessera-applications) is its sketch                                                                                                        |

### Probing a new Rex revision

This is a proposal. Block plugins are undocumented, so any Rex release may change them, and the host is only as right as its last observation. The host names the revisions it was observed against, 57 today, and a new one joins the list in four steps:

1. **Notice.** A task compares the installed server's API revision with the list and fails when it is not on it, so a Rex update is noticed at the next run on a machine that has Rex. Rex's release notes say whether plugins changed.

2. **Observe again**, on a throwaway server (`rex server run` with its own socket, state directory, and configuration) and never on one in use, with five probes:

   | Probe                | What it observes                                                                                                                                                                                                                                                                                                                  |
   | -------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
   | The API reference    | `rex api call help.all` and `rex block types --json`, stored for each revision and compared with the last: the server methods, block methods, and schemas that came, went, or changed                                                                                                                                             |
   | The probe plugin     | The messages a correct host never sends, each with the server's answer: a welcome above the server's revision, `block.fault`, a stream ended without `data.closed`, a missed ping, a snapshot that is never answered, the requests `net.*` and `data.open`, and an output flood                                                   |
   | The scripted counter | This record's transcript as a script: create, a key, a call, an event, a resize, a second block, a window moved to another session, a plugin restart, a server stop and start, a crash, and a close. It yields the plugin's trace with IDs, times, and paths masked, which is compared with the stored trace of the last revision |
   | The revision notes   | [Rex's own notes on its API](#rexs-own-notes-on-its-api) in the app's and the server's binaries, compared with the last: what Rex says it changed for blocks and plugins                                                                                                                                                          |
   | The server's strings | The messages about plugins in the server's binary, compared with the last, for limits it newly enforces                                                                                                                                                                                                                           |

3. **Explain each difference.** A difference is written into the reference page under the new revision, the scripted fake server that the host's tests run against is changed to match, and the host is changed where it must be. The scripted counter runs first with the welcome still choosing the last listed revision, which shows whether the new server honours an older one; nothing has shown that yet.

4. **Add the revision.** The number joins the host's list in the same change as its stored reference and trace. The welcome chooses the highest listed revision the server speaks, and a server below the lowest is refused with a message that names both.

Between a Rex update and step 4, the host asks for its highest listed revision on the newer server and says so in the plugin's log, and it refuses only a server that speaks none of its revisions (the owner's decision). The process ends when Rex documents plugins: its documentation then replaces the reference page.

### State restoration for Tessera applications

The owner's question: could Tessera restore state for any Tessera application, a Rex block or not, in the manner of Apple's frameworks, so that Rex's snapshot and restore become one host's way of keeping it? This is a sketch for that decision, with no code behind it.

Apple has six mechanisms:

| Mechanism                                                                                 | Scope                         | What the app does                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | Who decides when it is saved                                                             |
| ----------------------------------------------------------------------------------------- | ----------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| AppKit window restoration                                                                 | A window                      | Names a restoration class that makes the window again ([`NSWindowRestoration`](https://developer.apple.com/documentation/appkit/nswindowrestoration)), encodes interface state in [`encodeRestorableState(with:)`](https://developer.apple.com/documentation/appkit/nsresponder/encoderestorablestate(with:)) or lists key paths in [`restorableStateKeyPaths`](https://developer.apple.com/documentation/appkit/nsresponder/restorablestatekeypaths), and calls [`invalidateRestorableState()`](https://developer.apple.com/documentation/appkit/nsresponder/invalidaterestorablestate()) when it changes | The system, after the app marked the state dirty                                         |
| [`NSUserActivity`](https://developer.apple.com/documentation/foundation/nsuseractivity)   | An activity, on any device    | Describes what the person is doing in a small value (an activity type, a `userInfo` dictionary, a content identifier) that holds enough "to recreate the activity in your app at a later time". Handoff sends it to another device, where another instance of the app continues it                                                                                                                                                                                                                                                                                                                         | The app keeps it current, and the system takes it when it needs it                       |
| SwiftUI [`@AppStorage`](https://developer.apple.com/documentation/swiftui/appstorage)     | The app                       | Declares a property that reflects a value in `UserDefaults`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                | Each change is written                                                                   |
| SwiftUI [`@SceneStorage`](https://developer.apple.com/documentation/swiftui/scenestorage) | A scene, such as a window     | Declares a property whose value the system restores. The data must be lightweight and not model data, and it is destroyed when the scene is explicitly destroyed                                                                                                                                                                                                                                                                                                                                                                                                                                           | The system: it "makes no guarantees as to when and how often the data will be persisted" |
| UIKit scene restoration                                                                   | A scene                       | Returns an `NSUserActivity` from [`stateRestorationActivity(for:)`](https://developer.apple.com/documentation/uikit/uiscenedelegate/staterestorationactivity(for:)); UIKit archives it and gives it back in the scene session's `stateRestorationActivity` when the scene reconnects                                                                                                                                                                                                                                                                                                                       | The system, when it disconnects the scene                                                |
| UIKit view controller restoration                                                         | The view controller hierarchy | Gives each controller and view a `restorationIdentifier`. UIKit calls `encodeRestorableState(with:)` on each and, at the next launch, first makes the objects again and then decodes their state ([Preserving your app's UI across launches](https://developer.apple.com/documentation/uikit/preserving-your-app-s-ui-across-launches), [About the UI restoration process](https://developer.apple.com/documentation/uikit/about-the-ui-restoration-process))                                                                                                                                              | The system, at times it chooses, into an encrypted file                                  |

Four ideas run through them. The system chooses when to save and promises nothing about how often; the app says what to save and at most marks it changed. What is saved is small interface state, keyed by an identity the app gives, and the app's data stays in the app's own store. A scene the person closed loses its state, and one the system ended keeps it. And an activity differs from the rest: it is a description from which a new instance is made, where the others put state back into the same window.

Tessera's starting point differs in two ways. An `Application` is a class that owns its model, and views read it and write to it through `Binding`, the only property wrapper in `TesseraCore` (`Sources/TesseraCore/Views/Binding.swift`), so there is no view-local state for a host to save and what is worth restoring is in the author's model. And a terminal application has no system that starts it again and no identity from one run to the next, where a Rex block has both: the server restores it under its block ID.

Three shapes follow from Apple's:

1. **A restorable application**, after `encodeRestorableState(with:)`. A protocol that refines `Application` with one `Codable` state value: the host asks the application for it and makes or restores an application from it. The host decides when to ask, and the application may say that its state changed, through the wake that is not input (seam 2 above).
2. **Declared storage**, after `@SceneStorage` and `@AppStorage`. The author marks properties of the model as stored, for the instance or for the application, and the host keeps a small keyed store behind them and sees each write as it happens.
3. **An activity**, after `NSUserActivity`. An application is always made from a value, its options, and can at any time give the value that would make an equal instance, so creating, restoring, and duplicating are one path.

| Shape                       | `block.snapshot` and `block.restore`                                                                                                                                        | Rex's snapshot points                                                                                                                                                                  | A new block from an old one                                                                                                                   | Outside Rex                                                                                                                                                                    | Cost                                                                                                                                                                                          |
| --------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1. A restorable application | The host encodes the value into a file in the snapshot directory and decodes it at a restore; the application never sees a directory                                        | The value is as old as Rex's last request, unless the host also writes it to the plugin's `state_dir` whenever the application marks it changed, which needs no change to the contract | Not possible: a restore keeps the block's ID                                                                                                  | A file for each application under a state directory, read at launch. It needs an identity for an instance, such as a name the author gives together with the working directory | The least: one protocol and one value, and the spike's `snapshot(into:)` becomes the host's business                                                                                          |
| 2. Declared storage         | The instance's store is a file in `state_dir` named by the block's ID, copied into the snapshot directory at each request; the application's store is a file in `state_dir` | Independent of them: each write is saved, so a crash loses almost nothing                                                                                                              | Not possible                                                                                                                                  | The same two stores under a state directory. A store for the whole application is what a terminal application most plainly lacks today                                         | The most: a property wrapper on a stored property of an `@Observable` class does not compose with the macro as it is [INFERENCE], and a closed block's store must be deleted at `block.close` |
| 3. An activity              | Options and state are one type: `block.create` and `block.restore` both make the application from a value, and a snapshot writes the current one                            | As for shape 1                                                                                                                                                                         | Possible, and the only path at revision 57: a method answers the current value, and `rex block new FLAVOR VALUE` makes a second block from it | Command-line arguments or a file hold the value                                                                                                                                | Between the two: all state must fit the options schema, which Rex checks and shows, so anything large becomes a reference to a file the application keeps                                     |

The owner decided on shape 1 as the contract, written so that shape 3 is a case of it, with shape 2 left until Tessera has view-local state to store. That is one `Codable` state value for an application; a host that decides when to save and promises nothing about how often, which is Apple's own wording for `@SceneStorage` and exactly what Rex can keep; an application that may mark its state changed, for hosts that can save more often, as the Rex host can into `state_dir`; and an application whose options type is its state type, which gets duplication from that alone. The alternatives are shape 2 first, which asks the least of authors and the most of Tessera, and nothing Tessera-wide, with `snapshot(into:)` as a contract of the Rex host alone as in the spike, which is the least work and leaves a standalone application without restoration.

A spec would have to settle these, none of which the spike touched:

- **A saved value from another build:** what a host does with state that no longer decodes.
- **Identity outside Rex:** what makes two runs of a terminal application the same instance.
- **State Tessera owns:** whether what the view graph keeps (focus, and on the kind layer's branch the state a kind owns through `StatefulView`) joins the application's value in the same save.

### Decisions

The owner decided these on 2026-12-19:

- **Platforms:** macOS only, until Rex documents plugins and things settle. The API is designed for the general concept, and other platforms join later.
- **Product shape:** `TesseraRex` stays in this repository for now, as an opt-in library product outside the `Tessera` umbrella. It is expected to move to a package of its own once its API is judged stable, so the `package` seams it stands on (`TerminalDevice`, `PlatformIO(terminalDevice:)`, the session's `io` entry point, the host loop) are designed as the public API they will have to become.
- **Rex versions:** the product is experimental and outside the 1.0 API promise. It names the Rex revisions it was observed against, 57 today and the only one with plugins so far, and refuses a server that speaks none of them. On a Rex newer than the list, the host asks for its highest listed revision and logs that it did. A new revision joins the list by the steps of [Probing a new Rex revision](#probing-a-new-rex-revision).
- **State:** one `Codable` saved value for an application, which a host saves when it chooses (shape 1 of [State restoration for Tessera applications](#state-restoration-for-tessera-applications)), written so that an application whose options type is its state type gets duplication (shape 3 as a case of it). Declared storage waits until Tessera has view-local state.

Two are open. [The plan for the host](../plans/rex-block-host.md) carries both, with the three questions a spec of state restoration must settle.

1. **The host loop (the lead's call; owner to weigh).** One loop is extracted into `TesseraRuntime` before the Rex host is built, with the wake and redraw sources the spike needed. Alternative: keep a copy in `TesseraRex`, which is faster now and leaves two loops to keep alike.
2. **The block contract and its names (the owner's, open).** Recommended: a protocol that refines `Application` (the spike's `RexBlock`), with `Codable` options, arguments, results, and event payloads and schemas derived from the types, a creator declared as data (`RexCreator`, `RexFlavor`, `RexMethod`), and `isFinished` ending the block with `done`. Every name in `RexBlock.swift` is a placeholder. Alternative: untyped JSON as in the spike, which is less to build and puts hand-written schemas and string switches in every block.
