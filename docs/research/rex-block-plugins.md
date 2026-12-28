---
type: research
observed: 2026-12-19
status: resolved
description: How Rex's undocumented block plugins (`rex.plugin`, server 1.1.0-preview.1, API revision 57) work on the wire, observed with a probe plugin, and what a Tessera host for them would need.
---

# Rex block plugins and a Tessera host for them

## Question

Rex server 1.1.0-preview.1 (2026-12-18) added block plugins: "3rd party blocks that can have a terminal UI (other UI types coming later). Blocks run as an external process and are declared in `init.lua` with `rex.plugin` … This isn't documented yet." (Rex changelog, `server/1.1.0-preview.1`). How does a plugin talk to the server, and what would Tessera need so that a Tessera `Application` can be a Rex block?

## Method

Rex's documentation has no page on plugins; it names them only in passing, under `rex config reload`, `block_creator.list`, and `server.plugin_restart`. Everything below was observed against the installed `Rex Server.app` (rex 1.1.0-preview.1, `api_revision` 57) with a throwaway server (`rex server run --listen unix:///tmp/rexlab/s.sock --state-dir … --config init.lua`) and a 55-line Python plugin that logged every byte it was sent and answered from a script. The built-in `com.superlogical.fs.browser` block, a plugin shipped with Rex, served as the reference for what a welcome may declare. Statements not observed are marked as inference.

## Findings

### The big picture

A Rex block plugin is a long-lived process the server starts. It declares block types ("creators" with "flavors"); the server asks it to make, snapshot, restore, call, and close blocks of those types. For a block with a terminal UI, the server hosts the terminal emulator (its own VT, the same one behind shell blocks) and the plugin only writes VT output into it and reads input bytes from it. Rex's clients (the Mac, iOS, and Windows apps, the CLI's `capture`) see an ordinary terminal grid; they never talk to the plugin.

```mermaid
flowchart LR
  client["Rex clients (apps, CLI)"] <-- "grid, keys, resize" --> server["Rex server: session, layout, one VT per block"]
  server <-- "control: NDJSON on fd 3 and fd 4" --> plugin["Plugin process: every block of its creators"]
  server <-- "data: unix socket, one stream per terminal" --> plugin
```

This is the opposite of the Tern Surface Protocol. In TSP the program sends a tree of semantic nodes and the terminal lays them out and draws them; in a Rex terminal block the program draws cells and Rex draws the grid. For Tessera that means a Rex block needs the cell renderer it already has, not the kind layer's description (see [the view layer approaches](view-layer-approaches.md)). The `ui` list in a flavor (only `"terminal"` exists today) is where a non-terminal UI type would appear; that is the point at which the kind layer's neutral description would matter for Rex.

### Declaring and running a plugin

- `init.lua`: `rex.plugin { name = "probe", command = { "/abs/path/to/binary", "arg" } }`. `rex config check` lists declared plugins; `rex server status` shows each one's state; `rex.plugin.restart` (server method `server.plugin_restart`) restarts one; a `plugins_changed` event announces changes, which is how the Windows app updates its command palette.
- The server runs the command with `REX_PLUGIN_PIPES=3,4`: it writes to the plugin on fd 3 and reads the plugin's fd 4. Both carry newline-delimited JSON. The plugin's stderr goes to the server log. The plugin's own environment has `TERM=dumb`; a terminal's real environment arrives later, per terminal (see `terminal.open`).
- A plugin that exits is restarted with backoff, and its blocks are restored from their last snapshots. The server sends `{"type":"ping","id":N}` every 15 s and kills and restarts a plugin that has not replied within 10 s. Block availability reports `plugin_starting`, `plugin_crashed`, `plugin_restarting`, `plugin_disabled`, or `plugin_failed` while the plugin is not serving.
- One process serves every block of its creators, across every session.

### The handshake

The server speaks first with `hello`:

```json
{"type":"hello","api_revision":57,"rex_version":"1.1.0-preview.1","name":"probe",
 "state_dir":".../plugins/state/probe","scratch_dir":".../plugins/run/41735/scratch/probe",
 "host_id":"f822414d-…","sessions_saved":true,"data_endpoint":".../plugins/6eb53ddc/41735/0.sock"}
```

`state_dir` survives restarts; `scratch_dir` is per run. `sessions_saved` was `true` on a server that restores saved sessions. `state_dir` is the only place for state that must survive a crash of the plugin. The plugin answers with `welcome`, which declares everything Rex shows and offers, and chooses the revision the two speak: any `api_revision` from 0 to the server's was accepted, and a larger one fails the plugin until it is restarted ("host speaks 0..57 and the plugin chose 58").

```json
{"type":"welcome","api_revision":57,"version":"0.1.0","creators":[{
  "name":"com.example.probe","title":"Probe","description":"…",
  "flavors":[{"name":"page","title":"Page","description":"…","ui":["terminal"],
              "options_schema":{"type":"object"},"drag":true,"drop":["file","directory"]}],
  "api":{"methods":{"ping":{"description":"…","input_schema":{…},"output_schema":{…},
                            "actions":[{"name":"ping","title":"Ping","category":"…","keywords":["…"]}]}},
         "events":{"tick":{"type":"object"}}}}]}
```

A block's full type is creator plus flavor: `rex block new com.example.probe.page '{}'`, with the options validated against `options_schema`. `rex block types` and `block_creator.list` list them. A method's `actions` become command-palette entries [inference from the changelog's palette note and the field names; not observed in an app]. A flavor that declares `drag` is refused unless the creator's API has a method named `drag`; a drag and a drop then arrive as calls of the methods `drag` and `drop`, `drag` at every press of the mouse button.

### Requests and replies

Requests carry an `id` and a `timeout_ms`; the plugin answers `{"type":"reply","id":N,"result":{…}}`, or `{"type":"reply","id":N,"error":{"code":…,"message":…}}`, whose code reaches the caller as 403 for `refused`, 404 for `not_found`, and 500 for any other. The server gives up on a request with `{"type":"cancel","id":N,"cause":…}`: `deadline` when its timeout expires, `abandoned` when the block closes first.

| Request          | Fields                                                                                                 | Timeout | When                                                                                                                                                                                                                           |
| ---------------- | ------------------------------------------------------------------------------------------------------ | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `block.create`   | `session_id`, `block_id`, `creator`, `flavor` (short name), `options`, `caller` (client and principal) | 30 s    | A client makes a block                                                                                                                                                                                                         |
| `block.snapshot` | `block_id`, `dir`                                                                                      | 10 s    | Right after create, after the block's window moves to another session, before a plugin restart, on stop (with about 2 s), and on a timer of mostly 10 or 20 minutes, not after each change; the plugin writes files into `dir` |
| `block.restore`  | `block.create`'s fields without `caller`, plus `dir`, holding the files the plugin wrote at snapshot   | 30 s    | The server restores a saved session or restarts the plugin; the block keeps its ID                                                                                                                                             |
| `terminal.open`  | `block_id`, `stream_id`, `token`, `size` (`columns`, `rows`, `cell_width`, `cell_height`), `env`       | 5 s     | The block's first size applies                                                                                                                                                                                                 |
| `block.call`     | `block_id`, `method`, `args`, `caller`                                                                 |         | `rex block call -b ID METHOD JSON`, the API, or a palette action                                                                                                                                                               |
| `block.close`    | `block_id`                                                                                             | 3 s     | `rex block close` or the pane closes                                                                                                                                                                                           |

The observed `env` of `terminal.open` was `["TERM=xterm-256color","COLORTERM=truecolor"]`.

The server checks a call's method name and its arguments against the method's `input_schema` itself, so a plugin sees only calls that fit its declaration. `block.call` has no timeout.

Shutdown: the server sends `{"type":"stopping"}`, snapshots each block, then sends `{"type":"shutdown","grace_ms":…}`; the plugin answers `{"type":"bye"}` and exits.

### Events in both directions

- Server to plugin: `{"type":"block.event","block_id":…,"seq":N,"event":{"type":…,"payload":{…}}}` carries every event of the block's session, those of other blocks and the block's own included. The plugin must answer `{"type":"ack","block_id":…,"seq":N}`. A plugin that does not ack is marked `block_unresponsive` and restarted, so acking cannot wait for the application.
- Plugin to server: `{"type":"block.action","block_id":…,"seq":N,"action":{"type":"event","payload":{"name":"tick","payload":{"n":2}}}}`. The server acks with the same `seq` and publishes a session event `block_event` with `block_id`, `creator_name`, `name`, and `payload`, which `rex events --json` showed. The shapes `action.name` and `action.event.name` were acked but published an event with an empty name; a plugin sending `block.event` itself is logged as "skipping a message the plugin should not have sent".

### The terminal data stream

- The plugin connects to `data_endpoint` (a unix socket) and sends one byte `0x01` followed by the 16 bytes that the base64url `token` decodes to. The server sends nothing in reply.
- Plugin to server: raw VT output, unframed.
- Server to plugin: frames of a type byte, a big-endian `u32` length, and the payload. Type `0x01` is input bytes: keys already encoded by the server's terminal (an up arrow arrived as `ESC [ A`). Type `0x02` is a resize: four big-endian `u32`s, columns, rows, cell width, cell height.
- The server's VT answers queries the plugin writes, through the same `0x01` frames. One write of DA1, OSC 11, DECRQM 2027, the Kitty keyboard query, `CSI 16 t`, and `CSI 18 t` got back `ESC[?62;22c`, `ESC]11;rgb:2828/2c2c/3434 ESC\`, `ESC[?2027;1$y` (grapheme clustering on), `ESC[?0u` (Kitty keyboard supported, no flags set), `ESC[6;16;8t`, and `ESC[8;10;60t`. Tessera's active capability probe therefore works unchanged over this stream.
- With the VT on the server, `rex capture`, `rex send`, and `rex send-key` and the block methods for terminals (`resize`, `input`, `capture`, `modes`, `title`, `set_theme`, …) work on a plugin's block as on a shell. `clear` and `reset` wipe the server's VT and send a resize frame with the size it already has, which asks the plugin to draw again.
- A plugin that ends a terminal's stream sends `{"type":"data.closed","block_id":…,"stream_id":…,"count":N,"terminal_result":…}` on the control channel, with `count` the output bytes it wrote after the 17-byte preface. `"done"` has the server close the block; `"stopped"` keeps it and sends a new `terminal.open` at the next input. A stream that ends without it shows an error in the block's terminal.

### Beyond the probe

[The host spike's record](rex-block-host-spike.md) covers what a probe plugin alone did not: drag and drop, `block.fault`, `cancel`, `ping`, the `net.*` and `host.issue_ticket` requests, when `terminal.open` is sent again, and a welcome of another `api_revision`. Two things remain unobserved: generic `data.open` streams, and how the pipes are passed on Windows.

### Where Tessera stands

- An `Application` is a root view plus `apply(_:)` for unhandled input and `isFinished` (`Sources/TesseraRuntime/Application.swift:81`). It has no notion of persisted state, named methods, or outgoing events.
- The live host opens `TerminalSession.withApplicationTerminal(configuration:)` over the process's standard handles and steps the app through `Driver` (`Sources/TesseraHarness/LiveHost.swift:45`, `Sources/TesseraHarness/Driver.swift:36`). Both are internal to `TesseraHarness`, so no other target can run an application through that loop. The capability detector reads `ProcessInfo` (`Sources/TesseraTerminal/TerminalCapabilityDetector.swift:6`), which in a plugin says `TERM=dumb`.
- The seam a Rex host needs already exists at `package` level: `TerminalDevice` is bytes in, bytes out, size, size changes, cell pixel size, and mode hooks (`Sources/TesseraTerminalIO/TerminalDevice.swift:4`); `PlatformIO(terminalDevice:)` wraps one (`Sources/TesseraTerminalIO/PlatformIO.swift:51`); and `withApplicationTerminal(configuration:io:environment:)` takes the environment as a parameter (`Sources/TesseraTerminal/TerminalSession.swift:450`). `TesseraTern`'s `TernHost` is the precedent for another host over a non-tty transport (`Sources/TesseraTern/TernHost.swift:48`).

## Conclusion

A Rex terminal block is, to Tessera, one more terminal reached through a socket instead of a tty, with a control channel beside it. The cell renderer, input parser, and capability probe work as they are. What is missing is a host, and a small application-facing contract for what a block has and a plain app does not: options, saved state, methods, and events.

### What a Tessera block-plugin host needs

1. **A plugin runtime.** Read and write NDJSON on fd 3 and fd 4; send `welcome` from declared creators; keep a table of blocks by `block_id`; answer each request within its timeout; ack every `block.event` and answer every `ping` at once, off the main actor, whatever the application is doing; send `data.closed` when a terminal's run ends; send `bye` on `shutdown`.
2. **A terminal device per block.** On `terminal.open`, connect to `data_endpoint` with the token, and build a `TerminalDevice`: `write` to the socket, `bytes` from `0x01` frames, `size` and `sizeChanges` from the request and `0x02` frames, `cellPixelSize` from the cell size, raw-mode hooks as no-ops, and the alternate-screen hooks writing `?1049h`/`?1049l` as on a tty. Run the application through a loop like `LiveHost.drive`'s, which must first be reachable from outside `TesseraHarness`, over `withApplicationTerminal(configuration:io:environment:)`, with `env` from `terminal.open` as the environment, never the process's. The loop also has to turn when a method changed the model and when the server asks for a repaint.
3. **Many applications in one process.** Each block is its own application and session, side by side. Nothing on this path may touch process-wide state: the SIGWINCH registry, the emergency cleanup registry, and the standard handles stay with the live host.
4. **The block contract.** A protocol beside `Application`, adopted only by apps that want to be blocks:
   - creation from the flavor's options, with a `Decodable` options type whose JSON Schema goes in the welcome;
   - `snapshot` to files in a directory and `restore` from them, which is what makes a block survive a server restart (the file browser reopens in its folder this way);
   - named methods with input and output types, and palette actions on them, answered from `block.call`;
   - an outgoing event handle that sends `block.action`;
   - `close`, which ends the session and drops the app.
5. **Packaging.** An opt-in product in Tessera's package, say `TesseraRex`, so it can use the `package` seams above without making them public; an app is one Swift executable named in `init.lua`. Its API stays `package` or experimental while Rex calls the feature undocumented and preview, and the runtime chooses an `api_revision` it was run against.

A sketch of what an app would write, to show the shape and not a spelling:

```swift
@main enum NotesPlugin {
  static func main() async throws {
    try await RexPlugin.run(version: "0.1.0") {
      Creator("com.example.notes", title: "Notes") {
        Flavor("page", title: "Notes", options: NotesOptions.self) { options, saved in
          NotesApp(options: options, saved: saved)  // an Application that adopts the block contract
        }
      }
    }
  }
}
```

### The options

| Option                              | What it is                                                                                        | For                                                                                                      | Against                                                                                                            |
| ----------------------------------- | ------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| A. A pty bridge                     | A small plugin that runs any terminal program (Tessera or not) on a pty per block and pumps bytes | No change to Tessera; works today for every TUI                                                          | Rex's shell blocks already run programs; no typed methods, events, or saved state, which are the point of a plugin |
| B. `TesseraRex`, an in-process host | Items 1 to 5 above                                                                                | Typed blocks with methods, palette actions, events, and state across restarts; reuses the existing seams | A new product and a contract on an undocumented preview protocol that will change                                  |
| C. A native Rex UI later            | An emitter for a non-terminal `ui` type, from the kind layer's description                        | Rex draws the controls natively, as Tern does with TSP                                                   | Rex has announced only that other UI types are coming; nothing to build against                                    |

Recommendation: B, as a spike first (a counter block with one method, one event, and a snapshot), started after the kind layer's current milestone, and C considered only once Rex publishes a second UI type. A spends effort on what Rex already does. [The host spike's record](rex-block-host-spike.md) holds what B found. Whether Tessera takes on a Rex host at all is the owner's product call, as with Tern in the kind layer's open decision on drawing other programs' TSP.
