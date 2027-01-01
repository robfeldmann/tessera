---
kind: widget
status: implemented
swift: KeyLegend
no_demo: every demo ends with one
---

# KeyLegend

`KeyLegend` is Tessera's one-row strip of key hints: `⏎ change · ⇥ next tab · esc close`. It is built from the focused responders' key bindings and their descriptions, so the legend always matches what the keys actually do. It draws only: it takes no focus and consumes no keys. Entries are chrome (owner decision, 2026-10-18): each key and description is a `Text` with `.lineLimit(1)` applied by KeyLegend itself, so an app's inherited `lineLimit` never reaches it. When the row is too narrow, it drops whole entries, lowest priority first, and never cuts an entry in half or wraps it onto a second row.

Owner decision, omp2 review, 2026-10: `plain` is the default look, and `keycaps` also ships in 1.0 as an option. ASCII spells the keys out.

## Prior art

- omp2 has no legend component (key E8). Each screen writes its own muted footer string by hand; the settings panel's footer constants in [`crates/chat/src/overlays/settings.rs`](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/chat/src/overlays/settings.rs#L23-L28) (`Enter to save · Esc to cancel`) show the layout Tessera keeps: key first, then its description, entries separated by `·`. Tessera rejects the hand-written strings. A string cannot follow the bindings that actually handle the keys, and it cannot drop entries by priority when the row is narrow. omp2's chord table (`Keymap`) has no counterpart in the graph either (key E5): a declaration describes a handler and remaps nothing.

## API

Swift in SwiftUI vocabulary. The declarations come from [declared key bindings](../../spec/phase-4/slice-04-focus-and-key-routing.md#focus-appearance-focus-scopes-and-declared-key-bindings): responders declare the keys their handlers consume (key E3), each with a short description. Plan 032 step 10.3 settles the Swift spellings of the declaration.

Owner decision, 2026-10-10: `KeyLegend` is an explicit view. The app or host places it where the legend belongs. It reads the focused responder chain's bindings from the environment; there is no magic overlay.

```swift
KeyLegend()
```

The look comes from the environment, as a button's does from `buttonStyle(_:)`. `keyLegendStyle(_:)` sets it for every legend under it, and the nearest one wins: `.automatic`, the default, is the `plain` look, and `.keycaps` is the `keycaps` look.

Each declared key has a priority, a `KeyLegendPriority`: the larger value is kept longer, and equal priorities drop as a unit (owner decision, 2026-10-10). The scale runs from 0 to 1000 with four named levels, and any number works as well as a level (owner decision, 2026-12-30). `.standard` is the priority of a key given none.

```swift
struct KeyLegendPriority: Comparable, Hashable, RawRepresentable, Sendable,
  ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral
{
  let rawValue: Double
  static let required: Self = 1000
  static let high: Self = 750
  static let standard: Self = 500
  static let low: Self = 250
}
```

The named values use UIKit's autolayout scale; omp2's footers have no priorities. A `.required` key is dropped last, which promises it no place on a screen too narrow for the entries of that priority.

A program puts its own keys on the legend with `keyBinding` on a view, usually the root. The key and its action are one declaration, so the legend cannot list a key that does nothing. The kinds' own entries rank from 490 to 550, listed under the state model, so a program places a key among them with a number, such as 540 for `quit`, or outside them with a level. `when` is `.always` unless the program scopes the key to focus.

```swift
extension View {
    func keyBinding(
        _ first: String, _ more: String..., label: String, priority: KeyLegendPriority = .standard,
        when scope: KeyBindingScope = .always, isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View
}

enum KeyBindingScope {
    case always
    case focused
}
```

## Anatomy

A single row of the `plain` look at its design width of 60 columns. Each entry is a key and a description in `Text`, chrome, one row; the legend composes the entries in one row.

```wireframe 60x1
↑↓ move · ⏎ change · ⇥ next tab · / search · esc close
```

```text
Callouts (60x1, 0-based):
1. r0 c0-c6    Move entry, priority `standard` -- key `↑↓` bold `secondary`; description `secondary`; chrome, one row
2. r0 c10-c17  Change entry, priority `required` -- key `⏎`; description `secondary`
3. r0 c21-c30  Next tab entry, priority `high` -- key `⇥`; description `secondary`
4. r0 c34-c41  Search entry, priority `low` -- key `/`; description `secondary`
5. r0 c45-c53  Close entry, priority `required` -- key `esc`; description `secondary`
6. r0 c7-c9, c18-c20, c31-c33, c42-c44  Separators ` · ` -- `border`
```

```text
── chars ──
↑↓ move · ⏎ change · ⇥ next tab · / search · esc close
── style ──
KKDDDDDSSSKDDDDDDDSSSKDDDDDDDDDSSSKDDDDDDDSSSKKKDDDDDD
── legend ──
.  default
K  fg=secondary bold
D  fg=secondary
S  fg=border
```

## States

### Keycaps

`keycaps` puts each key on a filled keycap. It is the same entries in the same order, at the same 60-column design width. It ships in 1.0 as an option.

```wireframe 60x1
 ↑↓  move   ⏎  change   ⇥  next tab   /  search   esc  close
```

```text
Callouts (60x1, 0-based):
1. r0 c0-c3, c11-c13, c23-c25, c37-c39, c49-c53  Keycaps -- one per key, padded one cell
   each side; `primary` text on the `surface` fill
2. r0 c4-c8, c14-c20, c26-c34, c40-c46, c54-c59  Descriptions -- `secondary`, outside the keycaps
```

```text
── chars ──
 ↑↓  move   ⏎  change   ⇥  next tab   /  search   esc  close
── style ──
CCCCDDDDD..CCCDDDDDDD..CCCDDDDDDDDD..CCCDDDDDDD..CCCCCDDDDDD
── legend ──
.  default
D  fg=secondary
C  fg=primary bg=surface
```

### Tab to a named stop

Focus is on a list beside a [SplitView](../kinds/split.md) divider, the next Tab stop. Tab is listed after the list's keys, under the divider's name.

```wireframe 40x1 id=tab-stop
↑↓ move · ⏎ open · ⇥ divider
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c6    Move entry, the list's
2. r0 c10-c15  Open entry, the list's
3. r0 c19-c27  Tab entry, priority 510 -- key `⇥`; the stop's name, `secondary`
4. r0 c7-c9, c16-c18  Separators -- `border`
```

```text
── chars ──
↑↓ move · ⏎ open · ⇥ divider
── style ──
KKDDDDDSSSKDDDDDSSSKDDDDDDDD
── legend ──
.  default
K  fg=secondary bold
D  fg=secondary
S  fg=border
```

### Mobile (40 columns)

When the legend does not fit, it drops whole entries, lowest priority first. Priorities are declared per binding: change and close are `required`, next tab is `high`, move is given none (`standard`), and search is `low`. At 40 columns, move and search drop. The legend is 33 cells wide here, inside its 40-column design width.

```wireframe 40x1
⏎ change · ⇥ next tab · esc close
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c7    Change entry, priority `required` -- key `⏎`; description `secondary`
2. r0 c11-c20  Next tab entry, priority `high` -- key `⇥`; description `secondary`
3. r0 c24-c32  Close entry, priority `required` -- key `esc`; description `secondary`
4. r0 c8-c10, c21-c23  Separators -- `border`
```

```text
── chars ──
⏎ change · ⇥ next tab · esc close
── style ──
KDDDDDDDSSSKDDDDDDDDDSSSKKKDDDDDD
── legend ──
.  default
K  fg=secondary bold
D  fg=secondary
S  fg=border
```

### ASCII

ASCII spells the keys out, so the same entries need more columns. At the 60-column design width, the full set would take 65 cells, so search drops out and the legend is 54 cells wide.

```wireframe 60x1
up/down move | enter change | tab next tab | esc close
```

```text
Callouts (60x1, 0-based):
1. r0 c0-c11   Move entry, priority `standard` -- key `up/down`; description `secondary`
2. r0 c15-c26  Change entry, priority `required` -- key `enter`
3. r0 c30-c41  Next tab entry, priority `high` -- key `tab`
4. r0 c45-c53  Close entry, priority `required` -- key `esc`
5. r0 c12-c14, c27-c29, c42-c44  Separators -- `border`
```

```text
── chars ──
up/down move | enter change | tab next tab | esc close
── style ──
KKKKKKKDDDDDSSSKKKKKDDDDDDDSSSKKKDDDDDDDDDSSSKKKDDDDDD
── legend ──
.  default
K  fg=secondary bold
D  fg=secondary
S  fg=border
```

### Screen context (40x16)

Screen context, labelled as such (owner decision, 2026-10-10). This is the canonical `mobile` viewport: 40x16, with the legend on the bottom row under a [List](../kinds/list.md) in its mobile state, the second canonical use case. It is not the component's frame; the component's own mobile state is the 40-column wireframe above. Rows 0-14 are the List's rows, shown only for placement; the legend is the bottom row. The legend's last cell keeps the List's trailing scroll indicator in column 39.

```wireframe 40x16
 Maya Chen                       09:41 │
  Fixed the split view divider drag    │
▌Build Bot                       09:37 │
▌ tessera CI: 734 tests passed on main █
 Rob                             09:12 █
  Can List sections collapse in v1?    █
 Priya Patel                     08:58 █
  Monodraw snippet library feedback    █
 Deploy Bot                      08:30 █
  demo app preview deployed to staging │
 Maya Chen                       07:55 │
  Scroll indicator thumb rounding      │
 Linh Tran                       07:41 │
  Table column solver notes            │
 Rob                             07:02 │
⏎ change · ⇥ next tab · esc close      │
```

```text
Callouts (40x16, 0-based):
1. r15 c0-c32  Key legend, narrow entries -- change, next tab, and close; move and search
   drop at 40 columns (see Mobile (40 columns) above)
2. r0-r14      List rows -- composed under the legend for placement only; not KeyLegend output
3. c39         Scroll indicator -- List-owned; the legend leaves column 39 for it
```

### Min (20x1)

The declared floor is 20 columns: the `required` entries only, change and close. Derivation (replaces the earlier inconsistent 20-versus-24 values, one value now): the change entry is 8 cells (`⏎ change`), the separator 3 (`·`), and the close entry 9 (`esc close`), so the two `required` entries take 20 cells. Both have `required` priority, so they drop together or stay together; below 20 cells the legend draws nothing (owner decision, 2026-10-10).

```wireframe 20x1
⏎ change · esc close
```

```text
Callouts (20x1, 0-based):
1. r0 c0-c7    Change entry, priority `required` -- key `⏎`; description `secondary`
2. r0 c11-c19  Close entry, priority `required` -- key `esc`; description `secondary`
3. r0 c8-c10   Separator -- `border`; next tab (`high`), move (`standard`), and search (`low`) have dropped
```

```text
── chars ──
⏎ change · esc close
── style ──
KDDDDDDDSSSKKKDDDDDD
── legend ──
.  default
K  fg=secondary bold
D  fg=secondary
S  fg=border
```

## Key table

None. The legend takes no focus and consumes no keys; a program's key is taken by the view that declares it, not by the legend. It reads the bindings the focused responders and the visible kinds that take no focus, such as a Button or a TabBar, already declare, and those of each button a scroll view alone has scrolled out of sight, after every visible view's, per [declared key bindings](../../spec/phase-4/slice-04-focus-and-key-routing.md#focus-appearance-focus-scopes-and-declared-key-bindings).

## Mouse table

None. The legend takes no pointer input.

## State model

Schema: [README](../../design.md#state-model-table). Focus is graph-owned, so both rows are `derived` and nothing is mirrored into `NodeState` (key ownership rule 4; key E8).

| State    | Owner   | Type                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | Reset or clamp rule                                                                                                                                                          |
| -------- | ------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| bindings | derived | key, description, and priority from the focused chain's declarations, the declared keys of the visible kinds that take no focus, the keys a visible button group or `Status` declares for the buttons it dropped, then those of each button or button group a scroll view alone has scrolled out of sight, but for a key a scroll view that holds it declares, the keys the program declares on its views, the entry of a scroll view whose content overflows, Tab under the name of the stop it leads to, and the arrows that move focus in a focus group | recomputed on every focus change and render; never stored                                                                                                                    |
| entries  | derived | the bindings that fit, in declared order                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   | drop whole entries, lowest priority first, until the row fits; equal priorities drop as a unit; while a view has focus, a scroll view's key has only the room the rest leave |

The legend shows each key once, whatever declares it: a key declared by more than one source is one entry, the first in declared order. Keys that share a label merge into one entry only within one declaring view: one view's `↑` and `↓` declared as `move` read `↑↓ move`, while two views that each declare `delete` give two entries. The keys that scroll are the exception: Right in a focused block and Page Down in the page around it are one entry, `→/⇟ scroll`, since the word says the same of both; where the row is too narrow for both, the page's key goes first and the entry reads `→ scroll`. Ctrl-`_` is left out when another listed key of the same view has its label: it is the second key for a terminal that cannot send the first, and the entry that is shown stands for it. A key already drawn on screen, on a visible button, as an item's hint, or beside a selection bar's action, is left out, unless the focused view or a view that holds it declares that key: the key reaches that view first, so the legend shows it. When a button is dropped or clipped, so that its key is no longer on screen, the legend takes its key back, unless the button is busy; a button group or a `Status` that drops a child declares the child's key, so the legend lists it.

A kind can leave a key out of the legend when another entry stands for it: `j` and `k` under `↑↓ move`, Home, End, `g` and `G` under `move`, and Enter and Space under a tree's `open`. Such a key still routes as declared; the legend only does not list it. A busy button's key is left out too, whether or not it is drawn: the button takes the key and does nothing, so the legend does not list a key that does nothing. So it still takes the key: an outer view's or the program's declaration of the same key is not listed either. An unlisted key is not listed at the lowest tier instead, because it would take room to repeat what another entry says.

While a view's copy button reads `Copied`, a listed `c` reads `c copied`, the program's word for it in lower case. The word starts and ends with the button's, from the same stored moment, so the row changes without another key press, also while the view is scrolled out of sight. No other entry moves or goes for it: a row without the two cells more has `copied` where `c copy` stood, and a row with no room for that either keeps `c copy`. A row that does not list `c`, with the button in sight or the row full, stays as it is.

A program declares keys of its own, such as `q` to quit, on a view with `keyBinding`, usually the root, each with its label, its priority and the action it runs. They join the declared keys: the legend lists them, `legend-keys-handled` holds them to being handled, and they drop with the rest as the row narrows. A declared key and its action are one thing, so a key the legend lists is a key the program's action takes, with the exceptions below, which the legend leaves out instead of listing, and one: a row of a closed menu takes its key before the program does. The legend lists such a key only where the row has a word for it, set with `keyLegend(_:priority:)` on the `MenuItem`, and never under the binding's label, since the row is what runs. It stands in the place of the binding, and before all of the program's keys where there is no binding. A scroll view whose content overflows declares its own keys as the library's fallback, listed as one `scroll` entry; they come after every key the program declares with `keyBinding`, so a program's key of the same key hides the entry. The legend lists the entry before the program's keys all the same, so the way to quit stays last: `⇟ scroll · q quit`. Routing offers a program's key after every other view has passed on it: the focused view, the views that hold it, and every visible view that declares the key come first, so a kind's or a button's key beats a program's key of the same key, whether the view that declares it has focus or not, and a key a button takes, a busy button included, runs nothing of the program's. The legend does not list a program's key that a kind's key beats; one that a button draws on screen is the button's entry. Two keys are never a program's: Tab and Shift-Tab, which move focus while any view takes it, and a key the focused view or a view that holds it takes as typed text, such as a character typed into a field; the legend does not list a program's key of either. A focused view that takes a key as an event but ignores it in its handler also leaves the program's key out of the legend while the key still runs the program's action: the legend can omit a key, never list one that does nothing. While a view captures input, as an open menu does, the program's keys are not offered and not listed; Ctrl-C stays the terminal's. A program's keys are listed after the kinds', in one order: the keys of the views that hold the focused view first, the innermost view first, then the rest, each view's keys before those of the views around it and views side by side in document order, and the keys of one view in the order its modifiers are written. A key two views declare is offered to the first and listed once. A program's key that has the same label as a key a kind declares on the same view merges into the kind's entry, which keeps the kind's priority: the program adds an alias, such as `x` beside `j` under `move`, and `x` does not change where `move` drops. A program's key is offered whenever its view is visible, or, when the program asks, only while the view holds the focused view, so a pane carries keys that show only while it has focus; while no view has focus, a key scoped to focus is not offered. A scroll view's keys are the library's and follow [a rule of their own](../kinds/scroll.md#key-table): they are on offer and listed wherever focus is, for the scroll views around it, and for the first in sight that has a key none of those has. The key they are listed under is Page Down, or Page Up once the view is at its end. While a view that takes focus has it, that key has no priority on the scale: the legend first settles which of the others fit, then lists it if there is room left, so it never pushes out one of the focused view or the program. When nothing takes focus, scrolling is what the page does, and the key is `.standard` (owner to weigh); where it drops with other keys of that priority, it is still listed if there is room left beside the keys that stay. A view with no room on screen offers no key, and a key of a spelling no key has is never on offer. A capital and Shift with its small letter are one key, and the legend writes it as the capital (`R`), with no `⇧`.

Tab is an entry no one declares. The graph answers it by moving focus, and the legend lists it only while the stop it leads to has a name, as `⇥ name`, `tab name` in ASCII, at priority 510, just above `.standard`, so that it never pushes a `page` or `open` entry out of a narrow legend: a [SplitView](../kinds/split.md) divider is `divider`, and a program names a stop of its own with `tabStopName(_:)`. It is meant for one stop: on a view that holds several, each takes the name, the nearest name winning, so Tab is also listed while focus is already among them. The name does not reach the stops that a stop itself holds, and a kind's own name wins over it. The entry is derived from the focus order, so it is never stale: a divider that takes no input and a collapsed pane are no stops, a layer that takes the keys leads Tab only among its own, and there is no entry while a view captures input or a popup beside the focused view takes Tab. A stop without a name gives no entry. While the legend lists it, it lists no other entry of Tab, a button's or a view's, since the graph takes the key; a popup's own Tab is the exception, and it takes the key instead. The entry never merges with another. It comes after the views' keys and before the program's, since routing answers Tab before any key of the program's. The legend never lists Shift-Tab.

The arrows that move focus in a [`focusGroup()`](../../spec/phase-4/slice-04-focus-and-key-routing.md#focus-model) are the other. They are one entry after the focused view's keys, `↑↓ move`, with only the arrows that lead somewhere from the focused view, or scroll toward it. Its priority is 490, below what a program's key has by default, so a narrow legend gives it up before Tab and before the way to quit. An arrow the group answers is listed for no view or program that declares it further out.

Each view declares its keys in the order they read, so a pair reads `↑↓`, `→←` and `[/]`, the lower or earlier key first. The kinds give their entries a priority from one small scale, a tier per label: in a list, a table and a tree `move` is 550, the `open` of Enter, which is what the rows are for, is 535, `page` is 530, and `out`, `pick` and the `open` of a branch are 520; a tab bar's `view` is 540 and a menubar's `menus` 530. Other kinds set their own tiers on the same scale, and an entry given none is `.standard`, 500, as a tab bar's `section`, a toggle's `choose`, and an input's `increase`, `decrease` and `clear` are; a toggle's `toggle` is 550. A button's key, labelled by its title, declares none either, except in a table, where the keys of the buttons in the cursor row and in the selection bar are 520. An open menu's and an open breadcrumb fold's keys are the only ones listed, ordered `choose` 540, `close` 530, `move` 520, `next` and `previous` 510. A program's own keys are declared with `keyBinding` on the same scale: the dashboard declares `quit`, and `cancel` while its editor shows, at 540. At 80 columns every entry of the dashboard's four tabs fits, save the keys of the buttons a card cut to its height hides, such as Deploys' `R` and `l` at 16 rows, which the Deploy menu lists; as the row narrows the 500s go first, then the 510s, then the 520s, then the 530s as a unit, so `move` stays longest, alone on a row that fits nothing else, and `view` and `quit` after it.

## Sizing

Schema: [README](../../design.md#sizing-table). Mandatory rows: nil x nil, tight, under-minimum, over-maximum.

| Proposal                 | Result | Rule                                                                                                                                                                                                                                                                               |
| ------------------------ | ------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| nil x nil                | 54x1   | Plain look at its ideal width; every entry fits (derived). Keycaps are 60x1 and ASCII 65x1 (derived).                                                                                                                                                                              |
| 54 x nil (tight)         | 54x1   | The proposal equals the ideal width; all entries fit, and the ideal width is the tight width.                                                                                                                                                                                      |
| 40 x nil                 | 33x1   | Drop whole entries, lowest priority first, until the row fits: search (`low`) and move (`standard`) drop; leading-aligned (Mobile (40 columns)).                                                                                                                                   |
| 20 x nil                 | 20x1   | The floor: only the `required` entries fit, `⏎ change · esc close`, leading-aligned (Min). Entries never wrap or cut.                                                                                                                                                              |
| 40 x nil, no entries     | 20x1   | From 20 cells the legend always takes its one row and at least the floor's 20 cells, drawn blank when no declared key remains or not even the `required` entries fit. Its height never depends on the declared keys, so the legend appearing or changing never moves another view. |
| 19 x nil (under-minimum) | 0x0    | Below the 20-cell floor the legend takes no row and draws nothing, whatever keys are declared (owner decision, 2026-10-10).                                                                                                                                                        |
| 80x1 (over-maximum)      | 54x1   | The legend keeps its ideal width and is leading-aligned; it does not stretch (owner decision, 2026-10-10).                                                                                                                                                                         |

## Environment

- Key glyphs and keys in `secondary`, bold: `secondary` is in [tokens.md](../tokens.md#text-roles); bold is its style.
- Descriptions: `secondary` ([text roles](../tokens.md#text-roles)).
- Separators and the `plain` key-to-description rule: `border` ([text roles](../tokens.md#text-roles)).
- `keycaps` glyphs: `primary`, which is in [tokens.md](../tokens.md#text-roles).
- `keycaps` fill: `surface` ([fill roles](../tokens.md#fill-roles)).

## Primitive dependencies

- [Text](../primitives/text.md) for each entry's key and description.
- [Style modifiers](../primitives/style-modifiers.md) for the bold key and the keycap fill.
- The focus and key routing that supplies the bindings, from [declared key bindings](../../spec/phase-4/slice-04-focus-and-key-routing.md#focus-appearance-focus-scopes-and-declared-key-bindings) (Slice 4; plan 032 step 10.3).

## Requirements

### Focus

- `legend shows all five entries at 60 columns` (anatomy)
- `plain legend keys are bold secondary and descriptions are secondary` (anatomy: callouts 1-5)
- `keycaps legend fills each key on a keycap` (states: keycaps)
- `narrow legend drops move and search at 40 columns` (states: Mobile (40 columns))
- `narrow legend drops whole entries lowest priority first` (states: Mobile (40 columns); sizing: 40 x nil)
- `legend at 20 columns keeps only change and close` (states: min)
- `legend never cuts an entry in half` (state model: entries)
- `legend drops equal-priority entries as a unit` (state model: entries; API: KeyLegendPriority)
- `legend draws nothing below 20 cells` (sizing: 19 x nil)
- `legend entries are one row and drop whole by priority instead of wrapping or truncating` (anatomy callouts 1-6; state model: entries; sizing: 40 x nil, 20 x nil)
- `NO_COLOR legend keys stay bold with no brackets or reverse video` (degradation: NO_COLOR)
- `over-maximum legend keeps its ideal width and leading alignment` (sizing: 80x1)
- `ascii legend spells keys out and drops search at 60 columns` (states: ASCII)
- `ascii legend separates entries with a pipe` (states: ASCII; degradation: ASCII)
- `NO_COLOR legend falls back to the plain look for keycaps` (degradation: NO_COLOR)
- `legend entries come from the focused responder's bindings` (state model: bindings)
- `legend takes no focus and consumes no keys` (key table: none)
- `tab is listed while it leads to a split divider` (states: Tab to a named stop; state model: bindings)
- `tab is spelled in words where there are no glyphs` (degradation: ASCII)
- `tab is listed under the name the program gave the next stop` (state model: bindings)
- `a stop's name is not the name of the stops it holds` (state model: bindings)
- `tab is not listed while the only stop with a name has focus` (state model: bindings)
- `tab passes the divider of a split that takes no input` (state model: bindings)
- `tab leads neither to the divider nor into a collapsed pane` (state model: bindings)
- `tab is not listed for a stop behind a layer that takes the keys` (state model: bindings)
- `tab is not listed while the focused view takes it` (state model: bindings)
- `tab is not listed while a popup takes it` (state model: bindings)
- `tab comes after the views' keys and before the program's` (state model: entries)
- `tab is dropped after a key of no tier and before one of tier two` (state model: entries)
- `tab never pushes a list's page or open key out` (state model: entries)
- `a button's tab is not listed while tab is listed for the next stop` (state model: bindings)
- `a view's tab that the graph takes is not listed for the next stop` (state model: bindings)
- `tab keeps an entry of its own beside a key with the stop's name` (state model: entries)
- `the legend lists the arrows that move focus after the focused view's keys` (state model: entries)
- `the legend lists no arrow for a view that does not get it` (state model: bindings)
- `a narrow legend gives up the arrows before Tab and the way out` (state model: entries)
- `light sixteen colour legend falls back to the plain look for keycaps` (degradation: 16-colour)
- `legend with no focused responder bindings is empty and adds no overlay` (state model: bindings; API)
- `legend bindings are recomputed on every focus change and stored nowhere` (state model: bindings)
- `declaring a key binding installs no behaviour and keys route as before` (state model: bindings)
- `the legend lists a program's keys after the views' keys, each at its priority` (state model: bindings; API: keyBinding)
- `the legend drops a program's keys with the others, lowest priority first` (state model: entries; API: keyBinding)
- `a view's own key is offered first and the program's key of it is not listed` (state model: bindings)
- `a key scoped to focus is on offer only while the view holds the focused view` (state model: bindings; API: keyBinding)
- `a program's key runs its action once and the program's own handler never sees it` (API: keyBinding)
- `a view that captures input takes the key and the legend lists its keys alone` (state model: bindings)
- `a key a view outside the focus path takes does not run the program's action` (state model: bindings; API: keyBinding)
- `a key a button takes runs the button and not the program's action` (state model: bindings)
- `a key a busy button takes does nothing and does not run the program's action` (state model: bindings)
- `a program's key is listed beside a visible button of the same key only as the button` (state model: bindings)
- `a key drawn by a view that is not offered it does not hide the program's key` (state model: bindings)
- `a program key that the graph answers by moving focus is neither listed nor flagged` (state model: bindings)
- `a program key a focused view takes as typed text is not listed and does not run` (state model: bindings)
- `views with the same key are offered it on the focus path first, innermost out` (state model: bindings)
- `views off the focus path are listed after those on it in innermost first order` (state model: bindings)
- `a view with no room neither lists nor runs its program key` (state model: bindings)
- `a key's label and action are the ones the model has now` (API: keyBinding)
- `a button's key beside a view that holds a program key runs the button alone` (state model: bindings)
- `a program key beside a button that draws another key is listed and the drawn one is not` (state model: bindings)
- `a program key on a collection names a node of the described tree` (state model: bindings)
- `a program key with a kind's label on the same view joins the kind's entry` (state model: entries)
- `two keys on one view send events that tell them apart` (API: keyBinding)

### Pointer

- `legend takes no pointer input` (Mouse table)

## Degradation

- `NO_COLOR`: colour is lost, and keycaps fall back to the plain look (owner decision, 2026-10-10). Keys stay bold: attributes survive `NO_COLOR`, so the bold key is the cue and nothing else is added: no brackets, no reverse video (owner decision, 2026-10-18).
- 16-colour: roles take their slots columns ([roles](../tokens.md#roles)). On a dark scheme `surface` is the ANSI 8 background (owner decision, 2026-10-10); on a light scheme `surface` has no fill, so keycaps fall back to the plain look, as under `NO_COLOR` (owner decision, 2026-10-19; [composite styles](../tokens.md#composite-styles)). Geometry is unchanged.
- ASCII: keys are spelled out (`up/down`, `enter`, `tab`), and entries are separated by `|` (owner decision, 2026-10-10).
- Below the floor (20 columns): entries drop whole, lowest priority first. Below 20 cells the legend draws nothing (owner decision, 2026-10-10).
- The floor is a property of the legend's measurement, not of the room it was first offered: a legend that takes a row reports at least 20 cells, so offered the width it reported it reports that width again and draws the same entries. A container that places it at the width it measured (a row, a card, padding, a stack) therefore never offers it less than 20 cells, and the rule holds in any room: one row at 20 cells and wider, nothing below 20.

This design was reviewed against the [Phase 4 theses](../../spec/phase-4.md): the legend is a value description that derives its entries from graph-owned focus and the responders' declarations at render, stores nothing, and takes no input; a declaration installs no behaviour, so the graph still routes without interpreting keys; and the row is deterministic integer-cell output.

## Open questions

- **Keys a button shows.** The legend leaves out a key that is drawn on screen and takes back the key of a dropped or clipped button. The alternative lists every declared key, which repeats a button's key but keeps the legend the same whatever fits.
- **Key glyphs (deferred to plan 032 step 10.3).** The legend draws `⏎`, `⇥`, `↑↓`, `/` and `esc`, and ASCII spells `enter`, `tab` and `up/down`. No table yet gives the glyph and the ASCII spelling of the other keys in the README's [key notation](../../design.md#key-table) (`Home`, `End`, `PgUp`, `PgDn`, `Backspace`, `Delete`, `Space`, and modifier chords). Step 10.3 settles them with the declaration's Swift spelling.

## Inspiration

None yet.
