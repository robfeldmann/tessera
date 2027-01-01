---
kind: primitive
status: sketch
swift: []
---

# Text selection

Two kinds select their own text today: see [In an input and an editor](#in-an-input-and-an-editor). The rest of this page is the sketch for the text no field holds.

Text selection is Tessera's application-owned interaction system for selecting rendered text without inheriting the terminal emulator's layout-unaware row selection. It will map pointer and keyboard gestures through `ViewGraph` frames, clips, wrapping, and scrolling to semantic text ranges owned by the application. Adjacent `SplitView`, Grid, and Table columns must remain independent selection regions even when they occupy the same terminal rows.

This system does not make `Text` retain state or consume pointer events directly. It is expected to compose selection scopes, controlled range state, rendering highlights, and copy actions around otherwise stateless text. Terminal-native selection remains a separate capability with an explicitly documented coexistence policy.

## In an input and an editor

An [Input](../kinds/input.md#mouse-table) and an [Editor](../kinds/editor.md#mouse-table) own the selection of their text, as an anchor and a cursor counted in characters. A drag selects, a double click takes a word, a triple click the whole text of an input or a logical line of an editor, and a press with Shift extends. The field captures the pointer for the length of a drag and scrolls to the cursor, and a selection never splits a grapheme, a wide character or hidden text.

Cmd-c, Alt-w, Ctrl-Shift-c and Ctrl-Insert copy it, and Ctrl-c does while there is a selection; Cmd-x, Ctrl-x and Shift-Delete cut it. In a `mode` other than `INSERT` the keys that copy still do, and the keys that cut are the program's. A copy holds the text as it shows, with the line breaks the text has and none where a line wraps. A secret is never copied.

A terminal may keep Cmd-c or Ctrl-Shift-c for itself, and may ignore the request to set the clipboard (Terminal.app does). While a program tracks the mouse, a terminal's own selection is behind a modifier of its choosing, often Shift, and such a press does not reach the program.

Nothing else on the screen is selected this way: text outside a field is the terminal's to select.

## Prior art

- omp2 has no selection component; its counterpart is the `noselect` attribute ([vocab/lib.rs#L49-L50](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/vocab/src/lib.rs#L49-L50)) and the host-owned clipboard. `noselect` records a subtree's chrome as excluded from host-driven selection ([frame.rs#L901-L920](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/frame.rs#L901-L920)), a hint the terminal renderer ignores because native selection cannot honour it. Key B15 brings that concept here: selection and copy are application-owned. Copy the idea of regions that opt out of selection; reject a hint no terminal honours. omp2 widgets hand copied text to the host as `UiEvent::Copied` ([input.rs#L1889-L1892](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/input.rs#L1889-L1892)), which is rejected for 1.0 (key C11): no widget copies, and copy policy belongs to this doc. A copy writes through the Spec's policy-gated [OSC 52 clipboard](../../spec/phase-3/slice-09-osc-52-clipboard.md).
- Ratatui Paragraph: `~/Developer/ratatui/ratatui/main/ratatui-widgets/src/paragraph.rs` — retain its stateless rendering boundary as a negative example: rendered terminal cells do not retain enough source information to reconstruct semantic selection after layout.
- Crossterm mouse events: `~/.local/share/cargo/registry/src/index.crates.io-1949cf8c6b5b557f/crossterm-0.29.0/src/event.rs` — consume button, drag, modifier, column, and row input, but do not mistake raw screen coordinates for application layout or text offsets.
- Tessera [Text](text.md) — preserve immutable, pointer-free text values; selection must compose without adding business or ephemeral state to `Text` nodes.
- Tessera [Slice 5](../../spec/phase-4/slice-05-mouse-and-hit-testing.md) — build on clipped, ordered hit testing and responder routing rather than adding terminal authority to views.

## Anatomy

The candidate system has five conceptual regions rather than settled visible chrome:

1. **Selection scope** — the layout-local boundary that owns or delegates a range.
2. **Selectable fragment** — semantic source text plus a mapping from whatever draws it, after wrapping, truncation, clipping, and scrolling. The mapping answers two questions: which place in the text is nearest to a point, and which areas a range covers.
3. **Anchor and head** — controlled semantic endpoints; drag direction does not reorder application state implicitly.
4. **Rendered segments** — visible highlights derived from the semantic range during a completed layout pass.
5. **Copy action** — an explicit application command that resolves selected semantic text and requests policy-gated clipboard output.

Anchor, head, and range are places in the source text, never cells. Every drawing answers the two questions in whole cells today, and the mapping needs no type that is general over other units until a drawing answers in one.

Wireframes and callout coordinates are deferred to plan 032 step 11.3, which decides whether [Slice 5](../../spec/phase-4/slice-05-mouse-and-hit-testing.md) adopts this contract, as a modifier, scope container, environment facility, or view-layer service, or records its deferral.

## Variants

The first specification must decide whether read-only text selection shares the range model of the fields or only coordinate-mapping primitives. Word, line, and select-all gestures over rendered text are candidate interaction variants, not accepted behavior at sketch status.

## Sizing

Text selection has no independent size. It derives geometry from selected text fragments inside their resolved frame and clip. Selection must not expand a view, alter stack or Grid allocation, or make intrinsic text measurement depend on interaction state.

## Environment

The specification must decide how selection scope identity, enabled state, active/inactive presentation, and copy policy flow through the environment. Existing `selection.fill` and `selection.inactive` tokens are candidates, but this sketch does not assume row-selection styles are sufficient for partial text ranges.

## Requirements

Normative requirement names are intentionally deferred until the selection state model, pointer tables, keyboard tables, and wireframes are specified in plan 032 step 11.3. Promotion beyond `sketch` is blocked on requirements for adjacent columns, clipped and scrolled text, wrapped and wide graphemes, drag capture, selection replacement, and copy output.

## Degradation

Selection must remain geometrically correct without color and must not depend on [OSC 52](../../spec/phase-3/slice-09-osc-52-clipboard.md) availability. When clipboard output is unavailable or denied by session policy, the selected semantic range and its visible highlight remain valid; the copy action is told that the text was refused, so a cut leaves it in place, as [copying from a view](../../spec/phase-3/slice-09-osc-52-clipboard.md#copying-from-a-view) says. ASCII-only presentation must use an accepted shared token rather than altering selected text.

## Open questions

Every question below is deferred to plan 032 step 11.3, which answers it in the Slice 5 contract or records the deferral in the Spec ([Slice 5](../../spec/phase-4/slice-05-mouse-and-hit-testing.md); [the 1.0 surface](../../spec/phase-4/prerequisites-and-scheduling.md#the-10-surface)).

- What public type represents a semantic selection range, and is it always controlled by a binding?
- Is selection ownership application-wide, window-wide, focus-scoped, or explicitly nested through selection-scope identities?
- Can a drag cross sibling fragments inside one scope, and can it ever cross a `SplitView`, Grid, Table, overlay, or clipping boundary?
- Which responder captures a drag after the pointer leaves the originating fragment or viewport?
- How do wrapped rows, truncation, tabs, combining sequences, emoji clusters, and double-width cells map back to source offsets?
- How do ScrollView content offsets and clipped-away fragments participate in range extension and autoscroll?
- Do double-click word selection, triple-click line selection, select-all, and shift-extended keyboard selection reach rendered text?
- How does application-owned selection coexist with the terminal emulator's native selection modifier while mouse tracking is effective?
- Does a copy of rendered text preserve source newlines and spacing, as a field's does, or reconstruct visual rows after layout?
- Can the range and highlight of rendered text be the model the fields use?
- Which immutable diagnostics are safe to expose without leaking selected text content?
- Can a subtree opt out of selection, as omp2's `noselect` marks chrome (key B15), and is that a scope boundary or a per-fragment flag?

## Inspiration

- Terminal emulators separate native screen-cell selection from application mouse reporting; Tessera must make that policy explicit rather than relying on terminal defaults.
- Browser selection demonstrates semantic ranges rendered across layout fragments, but Tessera should reject DOM-specific implicit cross-container behavior and define explicit selection scopes.
