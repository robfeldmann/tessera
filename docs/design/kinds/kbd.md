---
kind: view
status: wireframed
wire: kbd
swift: Kbd
page: Data
group: text-and-marks
milestone: 1
cells: fallback
described: true
props:
- actions
- keys
---

# Kbd

Keycaps.

TSP reference: `elements/data.md#kbd`.

## Drawing

Each key of `keys` is a keycap: its glyph with one padding cell each side, `primary` on `surface`, the [keycap style](../primitives/style-modifiers.md). Keycaps sit one cell apart and break between keycaps, never inside one, when the combination is wider than the view; the next keycap starts the next row with no blank row between. A label follows two cells after the last keycap in `secondary` and is cut at the end with `…` when it does not fit.

A `key` span in running text is one keycap for its whole chord; [text](text.md#drawing) gives that rule. Here each key is its own keycap, as Tern draws a `kbd`.

A key id draws its glyph from this table; one character is upper-cased, an `f` key is upper-cased, and anything else draws as written. An `aria` label is the accessible name only and draws nothing.

| Key ids                                  | Glyph     | Key ids           | Glyph   |
| ---------------------------------------- | --------- | ----------------- | ------- |
| `ctrl`, `control`                        | `⌃`       | `enter`, `return` | `⏎`     |
| `alt`, `option`, `opt`                   | `⌥`       | `esc`, `escape`   | `esc`   |
| `shift`                                  | `⇧`       | `tab`             | `⇥`     |
| `cmd`, `command`, `meta`, `super`, `win` | `⌘`       | `backspace`       | `⌫`     |
| `up`, `down`, `left`, `right`            | `↑ ↓ ← →` | `delete`, `del`   | `⌦`     |
| `pageup`, `pagedown`                     | `⇞ ⇟`     | `space`           | `space` |
| `home`, `end`                            | `↖ ↘`     |                   |         |

In ASCII the glyphs are words: `ctrl`, `alt`, `shift`, `cmd`, `enter`, `tab`, `bksp`, `del`, `pgup`, `pgdn`, `home`, `end`, and `^ v < >` for the arrows. In monochrome the keycap's fill is gone and the padding cells stay, so keys read as words one gap apart.

Everything here is text with a foreground and background in a wrapping row.

## States

### default

At 80 columns:

```wireframe 80x5 id=default-80
 ⌘   ⇧   P   quick switcher
 ⌃   ⌃   ⌥   ⌥   ⌥   ⇧   ⌘   ⌘   ⌘   ⌘   ⌘
 ⏎   ⏎   esc   esc   ⇥   ⌫   ⌦   ⌦   space   ↑   ↓   ←   →   ⇞   ⇟   ↖   ↘
 O   /   F1   F5   F24   fn   ⌘
 ⌃   O
```

```text
── chars ──
 ⌘   ⇧   P   quick switcher
 ⌃   ⌃   ⌥   ⌥   ⌥   ⇧   ⌘   ⌘   ⌘   ⌘   ⌘
 ⏎   ⏎   esc   esc   ⇥   ⌫   ⌦   ⌦   space   ↑   ↓   ←   →   ⇞   ⇟   ↖   ↘
 O   /   F1   F5   F24   fn   ⌘
 ⌃   O
── style ──
KKK.KKK.KKK..mmmmmmmmmmmmmm
KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK
KKK.KKK.KKKKK.KKKKK.KKK.KKK.KKK.KKK.KKKKKKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK
KKK.KKK.KKKK.KKKK.KKKKK.KKKK.KKK
KKK.KKK
── legend ──
.  default
K  fg=primary bg=surface -- a keycap: its glyph and one padding cell each side
m  fg=secondary -- the muted label
```

```text
Callouts (80x5, 0-based):
1. r0       Combination and label -- `⌘ ⇧ P`, one keycap per key, one cell apart; `quick switcher` two cells after it in `secondary`
2. r1       Modifiers -- every alias of a modifier draws its macOS glyph: `⌃` control, `⌥` option, `⇧` shift, `⌘` command
3. r2       Named keys -- `⏎` return, `esc`, `⇥` tab, `⌫` backspace, `⌦` delete, `space`, arrows, `⇞ ⇟` page keys, `↖ ↘` home and end; a combination wider than the view breaks between keycaps, never inside one
4. r3       Letters and others -- one character upper-cased, `f` and digits upper-cased, anything else as written (`fn`, `⌘`)
5. r4       Accessible name -- `⌃ O`; the `aria` label `Control O` is in the description only and draws nothing
```

At 40 columns:

```wireframe 40x7 id=default-40
 ⌘   ⇧   P   quick switcher
 ⌃   ⌃   ⌥   ⌥   ⌥   ⇧   ⌘   ⌘   ⌘   ⌘
 ⌘
 ⏎   ⏎   esc   esc   ⇥   ⌫   ⌦   ⌦
 space   ↑   ↓   ←   →   ⇞   ⇟   ↖   ↘
 O   /   F1   F5   F24   fn   ⌘
 ⌃   O
```

```text
── chars ──
 ⌘   ⇧   P   quick switcher
 ⌃   ⌃   ⌥   ⌥   ⌥   ⇧   ⌘   ⌘   ⌘   ⌘
 ⌘
 ⏎   ⏎   esc   esc   ⇥   ⌫   ⌦   ⌦
 space   ↑   ↓   ←   →   ⇞   ⇟   ↖   ↘
 O   /   F1   F5   F24   fn   ⌘
 ⌃   O
── style ──
KKK.KKK.KKK..mmmmmmmmmmmmmm
KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK
KKK
KKK.KKK.KKKKK.KKKKK.KKK.KKK.KKK.KKK
KKKKKKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK.KKK
KKK.KKK.KKKK.KKKK.KKKKK.KKKK.KKK
KKK.KKK
── legend ──
.  default
K  fg=primary bg=surface -- a keycap: its glyph and one padding cell each side
m  fg=secondary -- the muted label
```

```text
Callouts (40x7, 0-based):
1. r0       Combination and label -- `⌘ ⇧ P`, one keycap per key, one cell apart; `quick switcher` two cells after it in `secondary`
2. r1-r2    Modifiers -- every alias of a modifier draws its macOS glyph: `⌃` control, `⌥` option, `⇧` shift, `⌘` command
3. r3-r4    Named keys -- `⏎` return, `esc`, `⇥` tab, `⌫` backspace, `⌦` delete, `space`, arrows, `⇞ ⇟` page keys, `↖ ↘` home and end; a combination wider than the view breaks between keycaps, never inside one
4. r5       Letters and others -- one character upper-cased, `f` and digits upper-cased, anything else as written (`fn`, `⌘`)
5. r6       Accessible name -- `⌃ O`; the `aria` label `Control O` is in the description only and draws nothing
```

## Open questions

- **ASCII key words.** Under the ASCII charset keys draw as `ctrl`, `alt`, `shift`, `cmd`, `enter`, `tab`, `bksp`, `del`, `pgup`, `pgdn`, `home`, `end`, chosen here because the reference gives no ASCII form. The alternative spells them out in full (`backspace`, `pageup`), which is clearer and wider.
