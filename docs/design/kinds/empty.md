---
kind: view
status: implemented
wire: empty
swift: Empty
page: Layout
group: layout
milestone: 1
cells: drawn
described: true
props:
- frame
- icon
- over
- text
- title
- variant
---

# Empty

> The kind is `empty` (`Empty`), with the props of the reference (`elements/layout.md#empty`). The API direction below is the SwiftUI shape the kind is modelled on.

`ContentUnavailableView` tells the user that a region has nothing to show. It draws an icon, a bold title, a description, and optional actions, centred in the space it is given. It fills its proposal and centres its content column in it; the column's width is capped by [`.readableWidth(_:)`](../primitives/readable-width.md), 72 cells by default. The modifier is a maximum only: it does not fill or centre anything itself. It covers three states: empty, search with no results, and error. Loading is not a case: a loading region is a centred [ProgressView](progress.md), as in SwiftUI. The app owns every string, icon, and action; the view stores nothing and is controlled.

## Catalogue states

The catalogue's states for the kind, drawn at 80 and at 40 columns at their natural height. They follow the reference's `empty` (`center`, `inline`, `drop`, `frame`, `over`, tones). Icons draw the glyphs of the [icon catalog](../tokens.md#icon-catalog): `inbox` ⌸, `plus` +, `repeat` ↻, `file-plus` ▯ and `warn` ⚠. The `search` icon has no Unicode glyph, so it draws none. Buttons are drawn as [Button](button.md) draws them: a primary button `▐Label▌`, with a key after the label when it has a shortcut; a quiet button as its bare label.

An icon the sample omits takes its look's default: `inbox` for `center`, `file-plus` for `drop`, and the tone's [mark](../tokens.md#tone-marks) with a `warning` or `error` tone, `⚠` or `✘`. Tern draws `warn` for both tones; this page draws the error tone's own mark so that every status glyph in the catalogue agrees with the tone marks. The preview's centre and drop states draw those defaults.

- `center` centres a column: the icon, a blank row, the title bold, the text secondary, a blank row, the actions. It is a `VStack` centred in its width.
- `inline` is a row: icon, title, text, and the actions, flush right; where they do not all fit, the actions move down a row. The title and text are content, so where the columns beside the icon cannot hold them they wrap, each set in past the icon, which stays on the first row; the actions then take the row under them. `framed` puts it in a rounded [Border](../primitives/border.md).
- `drop` is `center` in a dashed border (`╌` across, `╎` down, dashes at the corners too) with one blank row inside top and bottom; the text and the action share a row when they fit. `over` makes the border heavy dashed (`╍╍╍ ╏`) as well as accent, so a held file shows with colour off. While a control in the zone has focus, its ring takes [focus within](../primitives/border.md#focus-border) (rule 2); with a file held over it, the ring stays in the accent.
- A tone colours the icon; the title stays `primary`. With colour off the icon carries the state (`⚠` for warn).

`center` and `inline` are styles: `.emptyStyle(.inline)` draws an empty state as one row, or every empty state in a view, and `.automatic`, the default, centres it as `center` does. A drop zone is not a style: `.dropZone()` says that files can be dropped on this empty state, so it stays one under every style.

The dashed border is the one thing here beyond stacks, text and borders: [Border](../primitives/border.md) needs a light dashed and a heavy dashed style.

### default

Centred with an action, inline and framed, inline in the error tone, and a warning tone with no icon, which takes the default `⚠`; the states are [`md`](../tokens.md#spacing-scale) apart.

```wireframe 80x17 id=default-80
                                       ⌸

                                No bookings yet
                         Add a slot or load a calendar.

                                ▐+ New booking▌

╭──────────────────────────────────────────────────────────────────────────────╮
│ Nothing matches “vale”                                            Clear  esc │
╰──────────────────────────────────────────────────────────────────────────────╯

⚠ Offline  Could not reach vale-api                                    ▐↻ Retry▌

                                       ⚠

                                Nothing indexed
                             Run the indexer first.
```

```text
Callouts (80x17, 0-based):
1. r0-r5             Centre -- `inbox` icon, `No bookings yet` bold, the text, and the primary `New booking` with its `plus` icon
2. r7-r9             Inline, framed -- the text with no icon (`search` has no Unicode glyph), and the quiet `Clear` with its key `esc` at the right
3. r11               Inline, error -- `⚠` in error, `Offline` bold, the text, and the default `Retry` with its `repeat` icon at the right
4. r13-r16           Warning tone, no icon -- the default `⚠` draws above the title, which stays `primary`; with colour off the mark carries the state
```

```wireframe 40x18 id=default-40
                   ⌸

            No bookings yet
     Add a slot or load a calendar.

            ▐+ New booking▌

╭──────────────────────────────────────╮
│ Nothing matches “vale”    Clear  esc │
╰──────────────────────────────────────╯

⚠ Offline  Could not reach vale-api
                               ▐↻ Retry▌

                   ⚠

            Nothing indexed
         Run the indexer first.
```

```text
Callouts (40x18, 0-based):
1. r11-r12           Inline, error -- 46 cells do not fit 40, so `Retry` drops to its own row at the right edge
2. r14-r17           Warning tone, no icon -- the default `⚠` draws above the title, which stays `primary`
```

### drop

A drop target before a file is held over it.

```wireframe 80x8 id=drop-80
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╎                                                                              ╎
╎                                      ▯                                       ╎
╎                                                                              ╎
╎                                No config yet                                 ╎
╎                    Drop a .toml file here, or ▐Create  n▌                    ╎
╎                                                                              ╎
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
```

```text
Callouts (80x8, 0-based):
1. r0-r7             Dashed border, in the border role
2. r4                Title -- `No config yet` bold
3. r5                Text and action -- the sentence ends on `or`, so the primary `Create` (key `n`) follows it on the row
```

```wireframe 40x9 id=drop-40
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╎                                      ╎
╎                  ▯                   ╎
╎                                      ╎
╎            No config yet             ╎
╎      Drop a .toml file here, or      ╎
╎             ▐Create  n▌              ╎
╎                                      ╎
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
```

```text
Callouts (40x9, 0-based):
1. r5-r6             The text and the action do not fit 36 columns together; the action goes under it
```

### drop-step-1

The same target while a file is held over it.

```wireframe 80x8 id=drop-step-1-80
╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍
╏                                                                              ╏
╏                                      ▯                                       ╏
╏                                                                              ╏
╏                                No config yet                                 ╏
╏                         Let go to import ▐Create  n▌                         ╏
╏                                                                              ╏
╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍
```

```text
Callouts (80x8, 0-based):
1. r0-r7             Heavy dashed border, in the accent; the heavy weight marks `over` with colour off
2. r5                The text the app gives for the held state, and the action
```

```wireframe 40x8 id=drop-step-1-40
╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍
╏                                      ╏
╏                  ▯                   ╏
╏                                      ╏
╏            No config yet             ╏
╏     Let go to import ▐Create  n▌     ╏
╏                                      ╏
╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍
```

```text
Callouts (40x8, 0-based):
1. r5                Text and action still share a row at 40 columns
```

### blank-pane

An error pane that takes the height it is offered (`grow 1`), drawn here 12 rows tall, the centred column in its middle.

```wireframe 80x12 id=blank-pane-80



                                       ⚠

                            Could not load releases
                      The API said 503 Service Unavailable

                             ▐Try again▌  Open logs



```

```text
Callouts (80x12, 0-based):
1. r3                `⚠` in error
2. r5-r6             Title bold in `primary`, the text in `secondary`
3. r8                The primary `Try again`, then the quiet `Open logs`, [`sm`](../tokens.md#spacing-scale) apart
```

```wireframe 40x12 id=blank-pane-40



                   ⚠

        Could not load releases
  The API said 503 Service Unavailable

         ▐Try again▌  Open logs



```

```text
Callouts (40x12, 0-based):
1. r3-r8             The same column at 40 columns: every line fits
```

### preview

The three looks of an empty state and the error pane, stacked with no gap: centre, inline framed, drop, and centre in the error tone.

```wireframe 80x23 id=preview-80
                                       ⌸

                               No bookings so far
                        Add a slot or import a calendar.

                               ▐+ New event slot▌
╭──────────────────────────────────────────────────────────────────────────────╮
│ No dishes match “zzz”                                                  Clear │
╰──────────────────────────────────────────────────────────────────────────────╯
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╎                                                                              ╎
╎                                      ▯                                       ╎
╎                                                                              ╎
╎                              No menu loaded yet                              ╎
╎                      Drop a .csv file here, or ▐Create▌                      ╎
╎                                                                              ╎
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
                                       ✘

                           Could not load the catalog
                      The API said 503 Service Unavailable

                                  ▐Try again▌
```

```text
Callouts (80x23, 0-based):
1. r0-r5             Centre -- the default `inbox` icon (⌸) above the title, then the text and the primary `New event slot` with its `plus` icon
2. r6-r8             Inline, framed -- the text with no icon, since `search` has no Unicode glyph, and the quiet `Clear` at the right
3. r9-r16            Drop -- the default `file-plus` icon (▯) above the title; the text and `Create` still share a row
4. r17-r22           Error -- the default `✘` draws above the title, in error; the title stays `primary`
```

```wireframe 40x23 id=preview-40
                   ⌸

           No bookings so far
    Add a slot or import a calendar.

           ▐+ New event slot▌
╭──────────────────────────────────────╮
│ No dishes match “zzz”          Clear │
╰──────────────────────────────────────╯
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╎                                      ╎
╎                  ▯                   ╎
╎                                      ╎
╎          No menu loaded yet          ╎
╎  Drop a .csv file here, or ▐Create▌  ╎
╎                                      ╎
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
                   ✘

       Could not load the catalog
  The API said 503 Service Unavailable

              ▐Try again▌
```

```text
Callouts (40x23, 0-based):
1. r0-r5             Centre -- the default `inbox` icon (⌸) above the title, then the text and the primary `New event slot` with its `plus` icon
2. r9-r16            Drop -- the default `file-plus` icon (▯) above the title; the text and `Create` still share a row
3. r17-r22           Error -- the default `✘` draws above the title, in error; the text fits 40 columns
```

## Prior art

Cite concrete sources with paths or links, and say what to copy and what to reject.

- SwiftUI [`ContentUnavailableView`](https://developer.apple.com/documentation/swiftui/contentunavailableview) -- copy the shape: an icon, a bold title, a description, and optional actions, centred. Copy the built-in [`search(text:)`](https://developer.apple.com/documentation/swiftui/contentunavailableview/search(text:)) no-results view and its wording. Reject a loading case.
- omp2 `Loader` ([loader.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/loader.rs#L20-L134)) -- reject as a reference for this widget. Its bordered wait panel is a centred `ProgressView` instead, so its spinner frames, clock and wake scheduling (keys K11, L1, L2, L3) belong to [ProgressView](progress.md). Apps that want an omp2-style wait panel compose their own view.
- omp2 `Select` filter flow ([select.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/select.rs#L464-L486)) -- the empty filter result is one of the empty states this view covers. Copy the single view for empty states rather than a per-widget line of text. The filtering itself is outside this kind (keys C7, M2): an app that filters its own data shows `ContentUnavailableView.search(text:)` when nothing matches.

## API direction

SwiftUI's shape, with the icon named from the [icon catalog](../tokens.md#icon-catalog) instead of an SF Symbol (key K2). The title is a `String` and the description and actions are named `@ViewBuilder` slots (keys B11, A7); the actions are Buttons with their own closures (key C2). Every value is app-owned and redeclared on every update (key D2).

```swift
ContentUnavailableView("No messages", icon: "mail") {
    Text("Messages from your team appear here.")
} actions: {
    Button("New Message") { compose() }
}

// The built-in no-results view: the framework's title and description, no icon under
// .unicode, and no actions.
ContentUnavailableView.search(text: "deploy")
```

SwiftUI takes the title and icon as a `Label` builder and stacks them with a label style. Tessera's [Label](../primitives/label.md) is a one-row icon and title pair with no label styles, so the view takes the title and the icon name and stacks them itself. The first action is `.filled` as the default action and the others are `.quiet`. The icon takes `secondary`; a tone icon (`warning`, `error`, `success`, `info`) takes its tone's role. There is no loading case: a loading region is a centred [ProgressView](progress.md).

## Anatomy

One wireframe at a natural component size, followed by callouts. Callout region names are the vocabulary for the mouse table. Schemas and conventions: [README](../../design.md#wireframe-conventions).

The empty state is shown because it uses every region. The 40-column frame is the mobile width, where the column is the whole proposal; the mobile state at natural height is under States. Title and description are content and wrap; the icon and the action Buttons are chrome and stay on one row.

### Empty

```wireframe 40x12
┌──────────────────────────────────────┐
│                                      │
│                                      │
│                  ✉                   │
│                                      │
│             No messages              │
│ Messages from your team appear here. │
│                                      │
│            ▐New Message▌             │
│                                      │
│                                      │
└──────────────────────────────────────┘
```

```text
Callouts (40x12, 0-based):
1. r0-r11 c0-c39   Viewport -- the 40-column design frame, outside the view; styled `border`
2. r3-r8 c2-c37    Content stack -- VStack in the readable column (the whole 40 columns here), centred horizontally and vertically in the proposal
3. r3 c19          Icon -- `Label` icon `mail` from the [icon catalog](../tokens.md#icon-catalog); styled `secondary`; chrome, one row
4. r5 c14-c24      Title -- Text, `primary` bold; content, wraps
5. r6 c2-c37       Description -- Text, `secondary`; content, wraps, each line centred
6. r8 c13-c25      Action -- Button ([button.md](button.md)); chrome, one row; the first action is `.filled`
                   as the default action (`accent` fill, `contrast` text, bold)
```

Colour and weight matter here, so the styled grid follows. Roles `secondary`, `contrast` and `border` are defined in [tokens.md](../tokens.md#roles).

```text
── chars ──
┌──────────────────────────────────────┐
│                                      │
│                                      │
│                  ✉                   │
│                                      │
│             No messages              │
│ Messages from your team appear here. │
│                                      │
│            ▐New Message▌             │
│                                      │
│                                      │
└──────────────────────────────────────┘
── style ──
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R......................................R
R......................................R
R..................I...................R
R......................................R
R.............TTTTTTTTTTT..............R
R.DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD.R
R......................................R
R............PpppppppppppP.............R
R......................................R
R......................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
I  fg=secondary
T  fg=primary bold
D  fg=secondary
p  fg=contrast bg=accent bold
P  fg=accent
R  fg=border
```

## States

The states below cover the kind at its narrow and minimum sizes, and its search and error states.

Three states cover the unavailable regions: empty, search with no results, and error. Loading is not one of them.

### Search

`ContentUnavailableView.search(text: "deploy")`, the built-in no-results view. The title and description are the framework's wording, as in SwiftUI. There are no actions.

Under `.unicode` the `search` icon has no glyph ([icon catalog](../tokens.md#icon-catalog)). The icon row and the gap row under it collapse, and the shorter stack recentres, as [Label](../primitives/label.md) draws a glyphless icon as no icon and no gap. Under `.nerdFont` and `.ascii` (`[/]`) the icon row draws, as in the Empty state.

```wireframe 40x12
┌──────────────────────────────────────┐
│                                      │
│                                      │
│                                      │
│       No results for "deploy"        │
│   Check the spelling or try a new    │
│               search.                │
│                                      │
│                                      │
│                                      │
│                                      │
└──────────────────────────────────────┘
```

```text
Callouts (40x12, 0-based):
1. r4-r6 c4-c34    Content stack -- title and description only; the glyphless icon row and its gap collapse, and the stack recentres
2. r4 c8-c30       Title -- Text, `primary` bold; framework wording; content, wraps
3. r5-r6 c4-c34    Description -- Text, `secondary`; content, wraps at 38 cells; two centred lines
```

```text
── chars ──
┌──────────────────────────────────────┐
│                                      │
│                                      │
│                                      │
│       No results for "deploy"        │
│   Check the spelling or try a new    │
│               search.                │
│                                      │
│                                      │
│                                      │
│                                      │
└──────────────────────────────────────┘
── style ──
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R......................................R
R......................................R
R......................................R
R.......TTTTTTTTTTTTTTTTTTTTTTT........R
R...DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD....R
R...............DDDDDDD................R
R......................................R
R......................................R
R......................................R
R......................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
T  fg=primary bold
D  fg=secondary
R  fg=border
```

### Error

An unavailable state with two actions and a `warn` icon in the error tone.

```wireframe 40x12
┌──────────────────────────────────────┐
│                                      │
│                  ⚠                   │
│                                      │
│        Can't reach the server        │
│ Changes are saved here and sent when │
│       the connection returns.        │
│                                      │
│          ▐Retry▌  Settings           │
│                                      │
│                                      │
└──────────────────────────────────────┘
```

```text
Callouts (40x12, 0-based):
1. r2 c19          Icon -- `warn` icon, `error` tone, drawn in `warning` (its catalog role); chrome, one row
2. r4 c9-c30       Title -- Text, `primary` bold; content, wraps
3. r5-r6 c2-c37    Description -- Text, `secondary`; content, wraps at 36 cells (the 38-cell column less 2); two centred lines
4. r8 c11-c17      Action -- Button, first action, `.filled` as the default action; chrome, one row
5. r8 c20-c27      Action -- Button, second action, `.quiet`, drawn as its bare label; chrome, one row
```

```text
── chars ──
┌──────────────────────────────────────┐
│                                      │
│                  ⚠                   │
│                                      │
│        Can't reach the server        │
│ Changes are saved here and sent when │
│       the connection returns.        │
│                                      │
│          ▐Retry▌  Settings           │
│                                      │
│                                      │
└──────────────────────────────────────┘
── style ──
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R......................................R
R..................W...................R
R......................................R
R........TTTTTTTTTTTTTTTTTTTTTT........R
R.DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD.R
R.......DDDDDDDDDDDDDDDDDDDDDDD........R
R......................................R
R..........PpppppP.....................R
R......................................R
R......................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
T  fg=primary bold
D  fg=secondary
p  fg=contrast bg=accent bold
P  fg=accent
W  fg=warning
R  fg=border
```

### Mobile (40 columns)

The mobile state is the empty content at 40 columns and natural height: six rows, with no blank rows above or below, since components are wireframed at their natural height. The viewport outline is not drawn.

```wireframe 40x6
                   ✉

              No messages
  Messages from your team appear here.

             ▐New Message▌
```

```text
Callouts (40x6, 0-based):
1. r0 c19           Icon -- `mail` icon, styled `secondary`; chrome, one row
2. r2 c14-c24       Title -- Text, `primary` bold; content, wraps
3. r3 c2-c37        Description -- Text, `secondary`; content, wraps
4. r5 c13-c25       Action -- Button, `.filled` as the default action; chrome, one row
5. r0-r5 c0-c39     Content stack -- VStack at natural height; no rows added
```

### Narrow (24 columns)

At 24 columns and a nil height the description wraps to the column width less one-cell margins (22 cells) and the stack grows by a row; nothing is truncated.

```wireframe 24x7
           ✉

      No messages
   Messages from your
   team appear here.

     ▐New Message▌
```

```text
Callouts (24x7, 0-based):
1. r0 c11          Icon -- `mail` icon, styled `secondary`; chrome, one row
2. r2 c6-c16       Title -- Text, `primary` bold; content, wraps
3. r3-r4 c3-c20    Description -- Text, `secondary`; content, wraps; each line centred
4. r6 c5-c17       Action -- Button, `.filled` as the default action; chrome, one row
```

### Min (13x3)

The floor is 13x3. The first action is the widest atomic run, a 13-cell Button (label `New Message` plus caps, chrome that never wraps), and the title's widest word, `messages`, is 8, so 13 is the floor. At 3 rows the title and the first action keep their rows. Under a fixed row budget the description gives up rows first (its last visible row ends in `…`; zero rows means absent), then the icon, then actions after the first. The viewport frame is omitted here so the content gets the full floor.

Styling follows the grid below.

```wireframe 13x3
 No messages

▐New Message▌
```

```text
Callouts (13x3, 0-based):
1. r0 c1-c11       Title -- Text, `primary` bold; content, wraps; the icon and description are dropped
2. r2 c0-c12       Action -- Button, `.filled` as the default action; chrome, one row; the only action shown
```

```text
── chars ──
 No messages

▐New Message▌
── style ──
.TTTTTTTTTTT.
.............
PpppppppppppP
── legend ──
.  default
T  fg=primary bold
p  fg=contrast bg=accent bold
P  fg=accent
```

## State model

Schema: [README](../../design.md#state-model-table). Every `Binding` row is app-owned display data, a plain initializer parameter redeclared on every update (key D2). The view stores nothing: it has no `NodeState` row and no responder of its own.

| State          | Owner       | Type                   | Reset or clamp rule                                                                                                                  |
| -------------- | ----------- | ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| title          | Binding     | `String`               | app-owned display data, redeclared on every update (key D2); `.search(text:)` supplies the framework's wording                       |
| icon           | Binding     | `IconName?`            | app-owned (key D2); nil, or a name with no glyph in the active charset, collapses the icon row and its gap                           |
| description    | Binding     | `@ViewBuilder` content | app content, redeclared on every update; wraps, each line centred in the `center` look and set in past the icon in the `inline` look |
| actions        | Binding     | `@ViewBuilder` Buttons | app content; each Button owns its own action and focus (key C2)                                                                      |
| readable width | Environment | cells                  | caps the content column; 72 by default                                                                                               |

## Key table

Schema: [README](../../design.md#key-table). None. The view owns no keys; its actions are Buttons with their own key tables ([Button](button.md#key-table)).

## Mouse table

Schema: [README](../../design.md#mouse-table). None. The view owns no pointer regions; the action Buttons handle activation ([Button](button.md#mouse-table)).

## Sizing

Schema: [README](../../design.md#sizing-table). Mandatory rows: nil x nil, tight, under-minimum, over-maximum. The view fills a finite proposal and centres its content column in it; the column is `min(width, readableWidth)` cells wide, since `.readableWidth(_:)` is a maximum only.

| Proposal              | Result | Rule                                                                                                                                                                                                                           |
| --------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| nil x nil             | 36x6   | Empty state. A nil width proposes the 72-cell readable width to the column; width is the widest row (the description, 36), and height is every row: icon, gap, title, description, gap, actions.                               |
| 40x12 (tight)         | 40x12  | Empty anatomy, as drawn: content centred in the proposal; the column is the whole 40 columns and the description wraps to the width less one-cell margins.                                                                     |
| 40 x nil (mobile)     | 40x6   | Empty state: the content stack at natural height; no blank rows above or below.                                                                                                                                                |
| 24 x nil              | 24x7   | Empty state: the description wraps to 22 cells and takes two rows; nothing is truncated (Narrow).                                                                                                                              |
| 12x2 (under-minimum)  | 12x2   | Floor as in Min. Nothing clips silently: the title wraps, the Button follows its own one-row truncate rule, and the two rows go to the title and the first action; the description, icon and later actions give up rows first. |
| 100x30 (over-maximum) | 100x30 | The view fills the proposal: the content column is capped at 72 cells, the view's own centring places it at c14-c85 with the content centred vertically, and the description wraps to 70 cells.                                |

## Environment

Tokens consumed, each defined in [tokens.md](../tokens.md).

- `primary`: title (bold).
- `secondary`: description.
- `accent` fill with `contrast` text (`solid(accent)`, [composite styles](../tokens.md#composite-styles)): the `.filled` default action.
- `secondary`: the icon, except that a tone icon keeps its catalog role (see API direction).
- `warning`: the warning icon in the error state, its catalog role ([icon catalog](../tokens.md#icon-catalog)).
- `.quiet` action (the other actions): the bare label in the default foreground, with its key after it when it has a shortcut ([Button](button.md)).
- `border`: viewport outline and the grid frame.
- `readableWidth` (environment): caps the content column's width (maximum only), default 72; see [Readable width](../primitives/readable-width.md).

## Primitive dependencies

- [Text](../primitives/text.md): title and description.
- [Button](button.md): actions.
- [Stacks](../primitives/stacks.md): the centred vertical content stack.
- [Frame](../primitives/frame.md): centring within the proposal.
- [Readable width](../primitives/readable-width.md): `.readableWidth(_:)` caps the content column's width; the environment value `readableWidth` (default 72) is read here.
- [Label](../primitives/label.md): the icon, named from the [icon catalog](../tokens.md#icon-catalog).

## Requirements

Backticked sentence-style test names, each traced to a table row or wireframe state. Schema: [README](../../design.md#requirements-list).

- `empty state centres the icon, title, description, and actions in the proposal` (Anatomy: Empty; Sizing)
- `first action is filled as the default action; other actions are quiet` (Anatomy: Empty; Error)
- `search state shows the framework no-results title and description` (States: Search)
- `error state draws a warning-toned icon above two actions` (States: Error)
- `description wraps to the width less one-cell margins and stays centred` (Sizing: tight; Narrow)
- `content column is capped at the readable width and the view centres it when the proposal is wider` (Sizing: over-maximum)
- `view fills a finite proposal` (Sizing: over-maximum)
- `mobile state draws the content at 40 columns and natural height, with no blank rows` (States: Mobile)
- `under the 13x3 floor the title wraps and the description, icon, then later actions give up rows first` (States: Min; Sizing)
- `icons render their ASCII text forms when the icon catalog is ASCII` (Degradation)
- `search state collapses the glyphless icon row and its gap under the unicode charset` (States: Search; state model: icon; Label precedent)
- `search state draws the search icon row under the ascii and nerd font charsets` (States: Search; Degradation)

### Pointer

- `content unavailable view owns no keys, responder or pointer regions` (Key table; Mouse table; State model (delegation))
- `content unavailable view action buttons keep their own focus, key and click behaviour` (Key table; Mouse table; State model (delegation))

## Degradation

What changes at `NO_COLOR`, 16-color, ascii-only, and below `min`. Reference the [degradation ladder](../tokens.md#degradation-ladder).

- ASCII: icons render their text forms on the icon row, centred: `[@]` for `mail`, `[/]` for `search` and `[!]` for `warning` ([icon catalog](../tokens.md#icon-catalog)). Button caps follow [Button degradation](button.md#degradation). The border follows the `ascii` border set.
- The default `inbox` icon of the `center` look has no ASCII form (`tokens.md#icon-catalog`), so its icon row and gap collapse under `.ascii`; `file-plus` is `+`.
- `NO_COLOR` and 16-color: the filled action keeps bold and loses the accent fill, and the warning icon loses its tone; both follow the ladder's colour rows.
- Below the 13x3 floor: the title wraps (breaking between graphemes under 8 cells), the Button keeps its own one-row truncation, and under a fixed height the description gives up rows first, then the icon, then actions after the first.

The design follows the [Phase 4 theses](../../spec/phase-4.md): every string, icon and action is an app-owned value redeclared on every update; the view stores nothing, owns no keys or pointer regions, and leaves activation to its Buttons; and the centred column is deterministic integer-cell layout through stacks, Frame and the readable-width cap.

## Open questions

- **Swift spellings.** The initializer in API direction is a sketch: its parameter names and the `.search(text:)` spelling are open. Alternative: the title and icon as a `Label` builder, as SwiftUI takes them, stacked by a label style.
- **The other action of a failure.** The Error state draws its second action quiet, as the catalogue draws `Open logs`. The alternative is a tinted second action, as an earlier design drew it. Quiet first, tinted second:

```text
│         ▐Retry▌  Settings            │
│         ▐Retry▌  ▐Settings▌          │
```

- **Saying no icon.** An omitted `icon` takes its look's default, so each look that omits one draws its default icon in the drawings above. The initializer has no spelling for no icon. Alternative: an explicit none value on `icon`, so a look can draw without one.

## Inspiration

Triage destination for inbox entries about this component.
