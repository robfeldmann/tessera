---
type: research
observed: 2026-12-05
status: resolved
description: A one-night spike that wrote the design guide's Deploys page once from thirteen kinds and drew it as cells at 80 and 40 columns and in Tern; verdict C, with seven costs.
---

# One page, two surfaces: findings

## Question

Can one Swift source produce the design guide's Deploys page both as cells in a plain terminal and as a Tern surface, with an event coming back, and does that favour approach C of [Tessera's view layer: approaches](view-layer-approaches.md) (part 5) over its rivals? The spike's answer is under Verdict.

The spike's code lived on the local branch `spike/one-page-two-surfaces`, which was never merged and is not in this repository; the paths below name files on that branch. The design guide's Deploys page is written once (`Sources/DeploysPage`) from thirteen kinds (`Sources/Kinds`). Tessera draws it as cells. A ~120-line emitter (`Sources/TernEmitter`) walks the same graph and sends TSP through swift-tern-sdk 0.4.2 (`TernCore`/`TernWire`, pinned `exact: "0.4.2"`).

## Verdict

**Verdict: C, as recommended, with qualifications.** One source produces the page at 80 and 40 columns and in Tern. At 80 columns the table loses both State and Version, so `degraded` and `down` show only in the card. The event comes back without the app importing the SDK. Describing took a walk and an id map, but only for a page built entirely of kinds: C's `rows` fallback and its primitive mapping were not built, and the walk as written conflicts with them (cost 7). See "What C costs" below.

## What was built

| Piece                                                                                                          | Where                                                                                                                            | Size        |
| -------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| Description value and hook (Tessera edit)                                                                      | `Sources/TesseraCore/Runtime/DescribedView.swift` (new, 68 lines); `ViewGraph.describedRoots()` (+13 lines in `ViewGraph.swift`) | 81 lines    |
| Kinds: `col`, `row`, `card`, `stats`, `tabs`, `table`, `badge`, `button`, `status`, `seg`, `kbd`, `text`, `kv` | `Sources/Kinds`                                                                                                                  | ~1000 lines |
| The page (head row, stats strip, tabs, table + detail card, key legend in the dock)                            | `Sources/DeploysPage`                                                                                                            | 211 lines   |
| Cells host: `HarnessCLI.main(registry:)`                                                                       | `Sources/deploys-cells`                                                                                                          | 13 lines    |
| Emitter: graph → `SurfaceRegions`, `RoutedEvent` → kind                                                        | `Sources/TernEmitter`                                                                                                            | 120 lines   |
| Tern host: scripted session, writes `NAME.raw` + `NAME.jsonl`                                                  | `Sources/deploys-tern`                                                                                                           | 107 lines   |

**The hook is the only edit to Tessera.** It adds `protocol DescribedView: View { var viewDescription: ViewDescription; func receive(_: DescribedEvent) -> Bool }` with `receive` defaulting to `false`. Alongside it are `ViewDescription { kind, props: [String: DescriptionValue] }`, `DescribedEvent { name, value }`, and `DescribedNode { view, description, children }`. `ViewGraph.describedRoots()` walks the live `RuntimeNode` tree. Each node whose view is a `DescribedView` becomes a `DescribedNode`, nested under its nearest described ancestor. Undescribed views are transparent, so a kind's own cell body never reaches the wire. The same rule drops an app's own undescribed content: a described `col` holding a plain `Text` describes as a `col` with no children, and nothing reports it. This is proved only for a page made entirely of kinds.

## Evidence

- Cells: the two captures below, from `deploys-cells shot deploys WxH --pretty` at 80×30 and 40×40. `deploys-cells check deploys` passes at both sizes; its warnings are listed under "What C costs" below.
- Tern: the scripted session wrote `out/deploys.raw` and `out/deploys.jsonl`, 8 messages: `q r o f e e f e`, meaning hello, its reply, open, frame 1, ack, select, frame 2, ack. Offscreen renders came from `mise run focus:watch -- mise run render -- out/deploys.jsonl …` in swift-tsp. Message 4 at 1000 pt (the first frame, `search` selected, the card's end slot holding `Promote`) is not kept; the two renders below are.
- The event round trip: the scripted terminal sends `select` on `main.services.list.table` with item `checkout`. `ProgramSession.read` returns it as `.event(RoutedEvent)`. `TernHost.deliver` looks up the described node by wire id and calls `Table.receive`, which calls the page's `select`. Frame 2 is a minimal diff from the SDK's reconciler: `set` on the table's selection, the card's head/meta and its facts, and `del main.services.detail.end`, because the Promote button goes away for a degraded service. The run prints `delivered=1 selected=checkout`.
- No viewer app was opened. The offscreen render stands in for the live viewer, as instructed.

### Cells at 80 columns

```text
Deploys  prod · eu-west-1 · updated 2 min ago
‹Canary running› ‹Connected› [Refresh]  r

Services              Error rate    p95 latency     Awaiting promotion
6                     0.42%         182 ms          2
1 degraded · 1 down   last 15 min   target 250 ms   search, notifications

Services 6  Deploys 41  Alerts 2  Config

Service             p95  Errors   ┌ search 3.2.0-rc.1             [Promote]  p
───────────────────────────────     State        canary
search           212 ms   0.08%     Instances    2/6
checkout         388 ms    1.9%     p95          212 ms
billing               —    100%     Errors       0.08%
api-gateway       96 ms   0.01%     Image        search:3.2.0-rc.1
accounts         142 ms   0.02%     Deployed by  mara · 2 h ago
notifications    171 ms   0.05%     [Logs]  l  [Restart]  shift+r
                                    [Roll back]  b
                                  ─────────────────────────────────────────────









────────────────────────────────────────────────────────────────────────────────
 tab  views   up+down  select   p  promote   l  logs   r  refresh        q  quit
```

### Cells at 40 columns

```text
Deploys  prod · eu-west-1 · updated 2 m…
‹Canary running› ‹Connected›
[Refresh]  r

Services              Error rate
6                     0.42%
1 degraded · 1 down   last 15 min
p95 latency     Awaiting promotion
182 ms          2
target 250 ms   search, notifications

Services 6  Deploys 41  Alerts 2  Config

Service         State        p95  Errors
────────────────────────────────────────
search          canary    212 ms   0.08%
checkout        degraded  388 ms    1.9%
billing         down           —    100%
api-gateway     live       96 ms   0.01%
accounts        live      142 ms   0.02%
notifications   canary    171 ms   0.05%

┌ search 3.2.0-rc.1        [Promote]  p
  State        canary
  Instances    2/6
  p95          212 ms
  Errors       0.08%
  Image        search:3.2.0-rc.1
  Deployed by  mara · 2 h ago
  [Logs]  l  [Restart]  shift+r
  [Roll back]  b
────────────────────────────────────────






────────────────────────────────────────
 up+down  select   p  promote    q  quit
```

### Tern at 1000 pt, after the select

The last message, after `select` on `checkout`: the table's selection moved, the card shows the degraded service, and the Promote button is gone.

![The Deploys page in swift-tsp's offscreen render at 1000 pt, after the select event.](spike-one-page-two-surfaces/tern-1000.png)

### Tern at 480 pt

Narrow: the table drops to its Service column and the status bar drops low-priority segs.

![The Deploys page in swift-tsp's offscreen render at 480 pt.](spike-one-page-two-surfaces/tern-480.png)

## What picks what

| Result                                                                                      | Observed                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                | Reading                        |
| ------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------ |
| Cell bodies are mostly stacks, Flex and `Text`; describing needed only a walk and an id map | **Partly.** No kind uses Tessera's `Flex` or `Text`; Tessera's share is `VStack`, `HStack`, `Spacer`, `Divider`, `padding` and `frame`. Of the 13 kinds, 4 (`col`, `card`, `seg`, `kv`) are built on stacks with `Label` for their text. 4 (`text`, `badge`, `kbd`, `button`) are a single `Label`. 5 sit on layouts the spike wrote: `row`, `tabs` and `stats` on `FlowRow`, the missing wrap in `Flex` (cost 3); `table` on `TableLayout`; `status` on `StatusLayout`. `TableLayout` and `StatusLayout` each restate one kind's Tern fitting rule (drop by priority, give the rest to the grow child), so those 2 kinds measure themselves. That is a partial A signal, and kinds that drop by priority (toolbars, menu bar, breadcrumbs, pager) will add more unless a priority-drop layout becomes a primitive. `Label` (cost 1) is one generic leaf shared by every kind. Describing is a tree walk plus an id map, with two exceptions. The emitter special-cases `card`, rewriting `end` from a child key to a wire id, which works only if the author keys the end child `"end"` (cost 5). It also restates the SDK's id rule (cost 6). The kinds also write Tern's own property names (`cols`, `actions`, `size: "sm"`, `"44ch"`), so the description is Tern's schema in a neutral type, not a neutral value. | **C**, not cleanly             |
| Cell bodies bypass the primitives; each kind measures and draws itself                      | Only for `table` and `status`, which measure themselves through their own `Layout`s; `Label` does the drawing for them. Every other kind uses stacks or the shared `FlowRow`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           | not A, with a partial signal   |
| The event's way back needs the SDK's session and messages inside the app                    | No. `DeploysPage` and `Kinds` import only Tessera. The SDK session lives in the host executable. A kind sees a Tessera-side `DescribedEvent("select", "checkout")`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     | not D                          |
| `TernWire` and `TernCore` do not build inside Tessera's package on Linux and Windows        | **Partly verified.** Both cross-compile for Linux (`swift build --swift-sdk swift-6.3.3-RELEASE_static-linux-0.1.0 --target TernCore`: exit 0). Neither imports Foundation, only the standard library, with CryptoKit behind `canImport`. Tessera's own Linux cross-build failed in this environment: the installed static SDK's Foundation module is older than Xcode's 6.3.3 compiler. That is a toolchain mismatch, not a code finding. Windows was not built.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | no reason to split the package |
| The guide's page reads badly at 40 columns whatever is tried                                | It reads (see the 40-column capture above). The head row wraps, the stats wrap two by two, the table keeps Service/State/p95/Errors and drops Version, the card stacks under the table, and the legend keeps its three highest-priority segs (select, promote, quit). At 80 columns the table gets only 31 columns beside the 44-column card and drops both State and Version. Tern at 480 pt does the same.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            | keep C                         |

## What C costs (findings for the plan)

1. **`Text` cannot be a kind's text.** It never shrinks below its natural width, and a line of several styles is several leaves. The kinds needed one truncating, multi-run leaf (`Label`). A real catalogue needs a truncating styled-span text primitive in Tessera.
2. **`HStack` shares space in index order.** `_LinearDistribution` gives each flexible child `ceil(remaining / flexibleLeft)` in child order, not least-flexible-first as SwiftUI does. Two truncating leaves offered exactly their natural total cut the first one short: `[Refr…`, `Serv…6` and `up+dow…` in the first shots. A minimal repro: leaves of natural width 7 and 3 at width 10 get 5 and 3, cutting the first and leaving 2 columns unused. Only leaves that can shrink trigger it, and `Text` is rigid, so today it shows only with the spike's `Label`; any truncating text primitive (cost 1) will hit it. The workarounds were one leaf per line, `layoutPriority` on spacers and keys, and `FlowRow` for tabs. This is a Tessera defect worth fixing on its own.
3. **`Flex` has no wrap.** Tern's `row` wraps, and the 480 pt render wraps the head and the stats. `FlowRow` restates Flex's fill/min/max and adds wrapping. A `wrap` option on `Flex` would absorb it.
4. **A hidden child's descendants keep their measured frames.** `TableLayout` and `StatusLayout` skip the children they drop. Tessera already hides a skipped child with a 0×0 frame at the layout's origin. Its descendants, though, are placed at their measured size inside that 0×0 frame, so `check` reports them as `frame-inside-clip` warnings (16 per size). For example, a dropped child at `(0,0,0x0)` holds a leaf at `(0,0,7x1)`. The fix is in Tessera: give an unplaced child's descendants zero frames, or have the check skip hidden subtrees.
5. **Two wire conventions the spec did not state.** A region's root is a container whose children Tern draws as blocks; the viewer's `DockView` ignores the root's own kind. A `status` root therefore has to sit inside a `col`, and the emitter wraps every non-`col` root. A `card`'s `end` names a child by wire id, so the emitter resolves a kind-relative key and drops it when the slot is empty. Both belong in the description contract.
6. **The SDK's id rule is internal in 0.4.2.** The emitter restates it (parent + `.` + `key`, else index) to route events. swift-tern-sdk `main` makes it public as `SurfaceRegions.childID`, and the emitter should call that.
   - Nit: the restatement omits floating-point keys. The SDK turns a `.number` key into a decimal and throws on duplicate keys; `childID` falls back to the index for a `.double`. No kind uses such keys, and calling `SurfaceRegions.childID` removes the gap.
7. **The description contract needs a way to mark slots and content, and `rows` needs a cell layout.** C sends an undescribed view as `rows` and maps `HStack` to `row`, `VStack` to `col`, and so on. Neither was built. The transparent walk cannot tell a kind's own cell body (the `Label`s, which must not be sent) from an app's undescribed view (which must be sent as `rows`): both are undescribed nodes under a described ancestor. Making a kind's body opaque breaks nesting, because `Card` finds its children through its body's `VStack`. The contract needs a slot or content marker, so the walk can stop at a kind's body yet still find the kinds it holds. Sending a subtree as `rows` also means laying it out as cells at the surface's width, which only Tern knows. `TernHost` keeps a fixed 80×24 graph and never lays it out.

## Not done / unverified

- The two surfaces use two event paths. In cells, keys go through the page's app-wide `apply` switch, which handles q, ↑, ↓, r and p; ↓ moves the selection. In Tern, events go to each kind's `receive`. No kind installs key handlers, so cells never reach `Table.onSelect`; only the page's `select(_:)` is shared. The one Tern round trip is the `select` event.
- Colour: cells use bold/dim/reverse only. Tones (`warning`, `pending`, …) map to bold.
- Windows build; Tessera's own Linux build (toolchain mismatch, above).
- The live viewer, by instruction.

## Running it

From the branch `spike/one-page-two-surfaces`, which is not in this repository:

```sh
cd spikes/one-page-two-surfaces
swift build
.build/debug/deploys-cells shot deploys 80x30 --pretty
.build/debug/deploys-tern out deploys      # writes out/deploys.{raw,jsonl}
# from swift-tsp's main checkout:
mise run focus:watch -- mise run render -- <abs>/out/deploys.jsonl --width 1000 --scale 1 --out <png>
```

## Conclusion

C stands, with the seven costs above as findings for the plan. The owner chose C after this spike reported; [Build the kind layer](../plans/kind-layer.md) carries it out and records each cost as a Discovery or a slice.
