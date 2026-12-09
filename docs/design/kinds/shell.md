---
kind: view
status: sketch
wire: shell
swift: Shell
page: Work
group: work
milestone: 5
cells: fallback
described: true
props:
- cwd
- inspector
- lang
- liveOrigin
- presentation
- preview
- replayEpoch
---

# Shell

A shell command drawn from the semantic analysis its producer made of it.

The kind is `shell` (`Shell`), omp's shell-command kind. The reference has no element page for it, so the props and the events on this page are taken from the swift-tern-sdk builder at 0.5.1 (`Sources/TernSDK/Kinds/Work+Shell.swift`) and from omp's recordings. The page is `Work` and the group `work`, where the builder is filed and where the `tool` whose command it draws sits. The kind is a design for Tessera's drawing: the SDK and the recordings fix what it takes and sends, not how it looks.

The `presentation` is the producer's own analysis of the command: rows of styled segments with the state of each step, the effects it may have and the values its variables took, in a Raw or a Pseudo view, with a replay in the inspector. The program owns the presentation and every preference in it, the view, the layers, the split and the replay. A shell has no children and no slots, and no event of its own beyond the `action` events its controls send. A terminal that does not draw shell commands draws the node as plain text, which is what the fallback box carries until the kind draws.

## Prior art

- swift-tern-sdk 0.5.1, `Sources/TernSDK/Kinds/Work+Shell.swift`: the `Shell` builder with `init(_:)`, `inspector(_:)`, `replayEpoch(_:)`, `liveOrigin(_:)`, `cwd(_:)`, `language(_:)` and `preview(lines:)`. It takes the presentation as a `JSONValue`, makes none and does not read it, and states that the kind is omp's and the SDKs', outside the reference's pages.
- swift-tsp's `ShellView`: the one drawing of the kind outside omp, a column of monospaced rows with a gutter for the row running now and for the glyphs of the effects, and the steps `focus` names underlined.
- [Tool](tool.md): the command of a `tool` is a shell; the recordings put the node in the `col` that is the tool's body.

## Props

The SDK has a modifier for seven props, which the frontmatter lists, and none for the other three, which the producer sends and a program writes with `.prop`. A prop's row says which.

| Prop           | Value                          | SDK modifier      | Meaning                                                                                                                                                                                                                                                                                                                                                                                  |
| -------------- | ------------------------------ | ----------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `presentation` | JSON object                    | `init(_:)`        | The producer's `ShellVizPresentation`: `preferences`, `rows`, `original`, `output`, `running`, `executing`, `watches`, `timeline` and `message`. Source ranges are in UTF-16 units. Every shell has one.                                                                                                                                                                                 |
| `inspector`    | bool                           | `inspector(_:)`   | The replay controls and the explicit selection of rows in the gutter show, in the focused inspector alone.                                                                                                                                                                                                                                                                               |
| `replayEpoch`  | integer                        | `replayEpoch(_:)` | The replay's epoch: the producer raises it for an explicit seek, a reset, live, or a Play that restarts from the end, and never for playback ticks, so the highlight trails of the rows last run clear.                                                                                                                                                                                  |
| `liveOrigin`   | bool                           | `liveOrigin(_:)`  | The mount saw the command really execute, and not a history loaded after the fact.                                                                                                                                                                                                                                                                                                       |
| `cwd`          | string                         | `cwd(_:)`         | The directory the command ran in, shown ahead of the rows when it differs from the project's.                                                                                                                                                                                                                                                                                            |
| `lang`         | `bash` or `zsh`                | `language(_:)`    | The shell language of the command; `bash` when it is absent.                                                                                                                                                                                                                                                                                                                             |
| `preview`      | `{ lines: N }`                 | `preview(lines:)` | The command is clamped to its first `lines` drawn lines under a button while its disclosure is folded; never in the inspector.                                                                                                                                                                                                                                                           |
| `stream`       | bool                           | none              | The command text is still streaming in: the write head is marked and the clamped preview follows it.                                                                                                                                                                                                                                                                                     |
| `steps`        | bool                           | none              | Step mode: every segment with an execution node is a click target (pointer, Enter or Space) that sends `select:<executionNode>`, and hovering one highlights every segment of its step; a chip with `expanded` still sends `expand:<node>` alone, and there is no details panel and no gutter Inspect button. Sent as `true` by every recording; neither the SDK nor swift-tsp reads it. |
| `focus`        | list of execution-node strings | none              | The steps whose output the program shows now; the drawing underlines their segments.                                                                                                                                                                                                                                                                                                     |

A shell's `role` is a common prop; omp's is `omp.tool.bash.command`.

## Events

The controls of a shell send `action` events: the node's `id`, the act `shell-viz`, and as `value` the operation the control asks for, a string such as `view:pseudo`, `layer:inline`, `split`, `inspect`, `play`, `pause`, `step`, `reset`, `live`, `speed:2`, `seek:42`, `select:0:0:31` or `expand:0:0:31`. The program reads them with the `onAction(_:action:)` every node takes, given the act `shell-viz`, then changes its preferences and sends the presentation again. In step mode (`steps`) a segment with an execution node sends `select:<executionNode>` when clicked, pressed with Enter or Space, and there is no gutter Inspect button to send `inspect`.

## Samples

Four of omp 19.4.1's recordings send shells: `omp-19.4.1-bash-running`, `omp-19.4.1-gallery`, and the gallery's `omp-19.4.1-tool-bash` and `omp-19.4.1-tool-bash_service`. Every shell in them is a child of the `col` whose role is `omp.run`, in the body of a `tool` named `bash`, and sets `role`, `presentation`, `lang`, `replayEpoch`, `liveOrigin`, `preview`, `steps` and `focus`. The smallest is a command of one statement, `bun run dev`, from `omp-19.4.1-tool-bash_service`, sent while the command text streams in:

```json
{
  "id": "main/0/run/input",
  "k": "shell",
  "p": {
    "role": "omp.tool.bash.command",
    "presentation": {
      "preferences": {
        "view": "pseudo",
        "layers": { "color": true, "inline": true, "idioms": true, "effects": true, "unwrap": true },
        "split": false,
        "playing": false,
        "speed": 1,
        "expandedNodes": []
      },
      "rows": [
        {
          "id": "row-4294967295:1:2-0",
          "depth": 0,
          "node": "4294967295:1:2",
          "range": [0, 11],
          "active": false,
          "role": "stmt",
          "segments": [
            { "text": "bun", "style": "cmd", "node": "4294967295:1:3", "range": [0, 3] },
            { "text": " ", "node": "4294967295:1:2", "range": [0, 11] },
            { "text": "run", "style": "arg", "node": "4294967295:1:4", "range": [4, 7] },
            { "text": " ", "node": "4294967295:1:2", "range": [0, 11] },
            { "text": "dev", "style": "arg", "node": "4294967295:1:5", "range": [8, 11] }
          ],
          "effects": [],
          "detail": "bun run dev"
        }
      ],
      "original": [],
      "output": "",
      "running": false,
      "executing": true,
      "watches": [],
      "timeline": { "length": 0, "cursor": 0, "elapsedNs": 0, "durationNs": 0 }
    },
    "lang": "bash",
    "replayEpoch": 0,
    "liveOrigin": false,
    "stream": true,
    "preview": { "lines": 6 },
    "steps": true,
    "focus": []
  }
}
```

Once the command runs, the producer sends the node again with `liveOrigin` set, `stream` false or gone and the rows' `active` marks and `timeline` moving; the other recordings' shells have loops, whose head row holds the rows of its body at the next depth. None of the recordings sends `inspector` or `cwd`, a `lang` but `bash`, or a `focus` that names a step.
