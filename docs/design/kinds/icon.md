---
kind: view
status: implemented
wire: icon
swift: Icon
page: Data
group: text-and-marks
milestone: 1
cells: drawn
described: true
props:
- name
---

# Icon

A named icon.

TSP reference: `elements/data.md#icon`.

## Drawing

An icon is one glyph. With a `tone` it draws in the tone's colour, as a [Badge](badge.md) or a [Spinner](spinner.md) does, over whatever text style the views around it set; without one it draws in the current text colour: an icon inside a `badge` takes the badge's label colour, inside a `kv` value the value's. Content that is disabled leaves a toned icon in its tone, and a view that repaints the cells inside it, such as a carousel's side slide, a message still sending or a page dimmed under a layer, repaints the icon with them. Without colour an `accent` icon is bold and a `muted` one dim; the other tones are lost, so the glyph or the words beside it have to say what they mean. The [charset](../tokens.md#charset) picks one of three glyph sets, and the [icon catalog](../tokens.md#icon-catalog) gives each name's glyph in each:

- **Nerd Font**, under `.nerdFont`: the name's Nerd Font codepoint. A Nerd Font icon takes two cells, the glyph and one blank cell ([Nerd Font cells](../tokens.md#nerd-font-cells)). A name with no codepoint draws its Unicode glyph.
- **Unicode**, the default: the name's Unicode glyph. A Unicode glyph takes its own display width, which is one cell for every catalog glyph except `image`'s five-cell `[img]`.
- **ASCII**, under `.ascii`: the name's ASCII mark, which takes its own width.

A cell reading `none` in the charset in use draws no icon and takes no cell, so a row of icons closes up around it. The program icons (`app-…`), `logo` and `tern` have no glyph in any charset, so they draw nothing. The icon-to-label gap is one cell in every charset ([Nerd Font cells](../tokens.md#nerd-font-cells)); a container's own `gap` adds to it.

## States

The catalogue's states `extras` and `preview-badges-and-elapsed` are gaps. `IconName` cannot hold a role-prefixed name (`icon.folder`, `status.error`), an alias (`success`, `git`, `path`) or an unknown name; the [open questions](#open-questions) say whether it takes them.

### glyphs

At 80 columns:

```wireframe 80x13 id=glyphs-80
π  ↑  ↓  ←  →  ‹  ›  ˅  ˃  ˄  ↳  ⤢  ⤡  ▁  ⛶  ⊕  ⊖  ⋯  ⠿  ⌖  ✔  ✘  ⊗  ⚠  ℹ  ?  ⍾

⛉  ⛊  ⁄  ⊘  ⚿  ⚷  ⚷  +  −  ◷  ◴  ▤  ▯  ▯  ▯  ▯  ❐  ▭  ▭  ▭  ↓  ▤  ▤  ⎙  ⌸  [img]

▤  ⌫  ⎇  ⊸  ⑂  ⑂  ⇣  ⇡  ⇣  ⌸  ⊚  ±  ≡  ◫  ⊟  ↩  ↺  ▶  ⏸  ■  «  »  ⏭  ⏮  ↻  ↪  ↩

▶  ⊚  ⍝  ∿  ≋  ⏻  ➤  ⇪  ↗  ⇩  ❐  ✂  B  I  U  T  ⫷  ≡  ⫸  ≣  ✎  ⌫  ⁂  ❯  ⬚  ⤷  ❯

⤡  ░  ◆  ◑  ◫  ▦  ◧  ⊓  ⊏  ⬒  ⬓  ◧  ◨  ◳  ◰  ◳  ◱  ◲  ≋  ⧈  ▥  ▢  ⧉  ⇢  ◔  ⊢  ☐

◉  ⦸  ⟨  ❴  ⑊  ✱  ▣  ⛁  ▤  ⌨  ▭  ◔  ∿  ▅  ⏚  ✣  ⚒  ⚙  ⫶  ⚕  #  ⌗  ⛓  ◍  ⦿  ⏷  ⏷

⇅  ⇄  ≡  ☑  ⚲  ⌨  ◯  ⚇  ✉  ⚛  ✦  ☀  ϟ  ♨  ⇑  ☾  ☼  ⊻  ⁘  ⚖  ⇲  ⇱
```

```text
Callouts (80x13, 0-based):
1. r0-r12   Icons -- the catalogue's glyph sample in its order, a row with `gap: sm` that wraps, one blank row between lines; each name draws its Unicode glyph in one cell in the current text colour, and `image` draws its five-cell `[img]`; a name whose Unicode cell reads `none` draws nothing and takes no cell, so `app-*`, `logo`, `tern`, `file`, `folder`, `folder-open`, `terminal` and `search` are absent
```

At 40 columns:

```wireframe 40x27 id=glyphs-40
π  ↑  ↓  ←  →  ‹  ›  ˅  ˃  ˄  ↳  ⤢  ⤡  ▁

⛶  ⊕  ⊖  ⋯  ⠿  ⌖  ✔  ✘  ⊗  ⚠  ℹ  ?  ⍾  ⛉

⛊  ⁄  ⊘  ⚿  ⚷  ⚷  +  −  ◷  ◴  ▤  ▯  ▯  ▯

▯  ❐  ▭  ▭  ▭  ↓  ▤  ▤  ⎙  ⌸  [img]  ▤

⌫  ⎇  ⊸  ⑂  ⑂  ⇣  ⇡  ⇣  ⌸  ⊚  ±  ≡  ◫  ⊟

↩  ↺  ▶  ⏸  ■  «  »  ⏭  ⏮  ↻  ↪  ↩  ▶  ⊚

⍝  ∿  ≋  ⏻  ➤  ⇪  ↗  ⇩  ❐  ✂  B  I  U  T

⫷  ≡  ⫸  ≣  ✎  ⌫  ⁂  ❯  ⬚  ⤷  ❯  ⤡  ░  ◆

◑  ◫  ▦  ◧  ⊓  ⊏  ⬒  ⬓  ◧  ◨  ◳  ◰  ◳  ◱

◲  ≋  ⧈  ▥  ▢  ⧉  ⇢  ◔  ⊢  ☐  ◉  ⦸  ⟨  ❴

⑊  ✱  ▣  ⛁  ▤  ⌨  ▭  ◔  ∿  ▅  ⏚  ✣  ⚒  ⚙

⫶  ⚕  #  ⌗  ⛓  ◍  ⦿  ⏷  ⏷  ⇅  ⇄  ≡  ☑  ⚲

⌨  ◯  ⚇  ✉  ⚛  ✦  ☀  ϟ  ♨  ⇑  ☾  ☼  ⊻  ⁘

⚖  ⇲  ⇱
```

```text
Callouts (40x27, 0-based):
1. r0-r26   Icons -- the same sample as at 80 columns, wrapped at 40 with one blank row between lines; the names with no Unicode glyph draw nothing and take no cell, as they do at 80
```

## Open questions

- **Names the sample uses that `IconName` lacks.** The `extras` state draws the aliases `success`, `error`, `warning`, `pending`, `git`, `omp` and `path`, the prefixed `icon.folder` and the unknown `provider-anthropic`; `preview-badges-and-elapsed` draws `status.error`. Should `Icon` resolve Tern's aliases and take prefixed names? Drawing: neither; both states stay gaps and the grids draw only the listed cases. Alternative: resolve each alias to its icon's glyph, as Tern does (`success` draws `check`, ✔).
- **Program and brand names.** `app-*`, `logo` and `tern` have no codepoint in the catalog, so they draw nothing in any charset, as both grids show. Should each draw a Nerd Font glyph? Drawing: nothing. Alternative: a Nerd Font codepoint per program and brand, chosen with the view.
- **Codepoints no name lists.** The text kind's sample draws U+F121 before `build` (`Examples/Sources/KindCatalogue/Text.swift`), a codepoint no catalog row lists. Drawing: under `.nerdFont` the codepoint is drawn as written; outside it nothing. Alternative: list the codepoint under a name in the catalog, so an `icon` span resolves it everywhere.
