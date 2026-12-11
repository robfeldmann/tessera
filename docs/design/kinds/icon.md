---
kind: view
status: wireframed
wire: icon
swift: Icon
page: Data
group: text-and-marks
milestone: 1
cells: fallback
described: true
props:
- name
---

# Icon

A named icon.

TSP reference: `elements/data.md#icon`.

## Drawing

An icon is one glyph in one cell, in the current text colour: an icon inside a `badge` takes the badge's label colour, inside a `kv` value the value's. Three glyph sets draw it, by what the terminal has:

- **Nerd Font**, when the terminal's font is known to have one: the name's Nerd Font codepoint. The codepoints are chosen with the view and are not listed here.
- **Unicode**, the default: the glyph in the table below. Every glyph is one cell wide and has no emoji presentation, so no terminal draws it two cells wide.
- **ASCII**, under the ASCII glyph tier: the mark in the table's last column, one or two cells.

A name with no glyph in the set in use (the program icons `app-…`, `logo`, `tern`, and the brands outside a Nerd Font) draws nothing and takes no cell, so a row of icons closes up around it. The table belongs with the other glyph tables in the design tokens once the view draws it; it lives here until then.

| Name                | Unicode | ASCII |
| ------------------- | ------- | ----- |
| `app-btop`          | —       | —     |
| `app-bun`           | —       | —     |
| `app-claude`        | —       | —     |
| `app-codex`         | —       | —     |
| `app-deno`          | —       | —     |
| `app-docker`        | —       | —     |
| `app-go`            | —       | —     |
| `app-hammer`        | —       | —     |
| `app-helix`         | —       | —     |
| `app-hermes`        | —       | —     |
| `app-htop`          | —       | —     |
| `app-java`          | —       | —     |
| `app-node`          | —       | —     |
| `app-omp`           | —       | —     |
| `app-python`        | —       | —     |
| `app-ruby`          | —       | —     |
| `app-rust`          | —       | —     |
| `app-vim`           | —       | —     |
| `logo`              | —       | —     |
| `tern`              | —       | —     |
| `pi-mark`           | `π`     | —     |
| `arrow-up`          | `↑`     | `^`   |
| `arrow-down`        | `↓`     | `v`   |
| `arrow-left`        | `←`     | `<`   |
| `arrow-right`       | `→`     | `>`   |
| `back`              | `‹`     | `<`   |
| `forward`           | `›`     | `>`   |
| `chev`              | `˅`     | `v`   |
| `chev-r`            | `˃`     | `>`   |
| `chev-up`           | `˄`     | `^`   |
| `corner-down-right` | `↳`     | `>`   |
| `expand`            | `⤢`     | `+`   |
| `shrink`            | `⤡`     | `-`   |
| `minimize`          | `▁`     | `_`   |
| `fit`               | `⛶`     | `#`   |
| `zoom-in`           | `⊕`     | `+`   |
| `zoom-out`          | `⊖`     | `-`   |
| `more`              | `⋯`     | `...` |
| `grip`              | `⠿`     | `:`   |
| `compass`           | `⌖`     | `+`   |
| `check`             | `✔`     | `v`   |
| `x`                 | `✘`     | `x`   |
| `x-circle`          | `⊗`     | `x`   |
| `warn`              | `⚠`     | `!`   |
| `info`              | `ℹ`     | `i`   |
| `help`              | `?`     | `?`   |
| `bell`              | `⍾`     | `!`   |
| `shield`            | `⛉`     | —     |
| `shield-alert`      | `⛊`     | `!`   |
| `slash`             | `⁄`     | `/`   |
| `slash-circle`      | `⊘`     | `/`   |
| `lock`              | `⚿`     | —     |
| `key`               | `⚷`     | —     |
| `key-round`         | `⚷`     | —     |
| `plus`              | `+`     | `+`   |
| `minus`             | `−`     | `-`   |
| `clock`             | `◷`     | —     |
| `timer`             | `◴`     | —     |
| `doc`               | `▤`     | —     |
| `file`              | `▯`     | —     |
| `file-code`         | `▯`     | —     |
| `file-image`        | `▯`     | —     |
| `file-pdf`          | `▯`     | —     |
| `file-plus`         | `▯`     | `+`   |
| `files`             | `❐`     | —     |
| `folder`            | `▭`     | —     |
| `folder-go`         | `▭`     | `>`   |
| `folder-minus`      | `▭`     | `-`   |
| `folder-open`       | `▱`     | —     |
| `folder-plus`       | `▭`     | `+`   |
| `markdown`          | `↓`     | —     |
| `note`              | `▤`     | —     |
| `clipboard`         | `▤`     | —     |
| `save`              | `⎙`     | —     |
| `inbox`             | `⌸`     | —     |
| `image`             | `▨`     | —     |
| `newspaper`         | `▤`     | —     |
| `trash`             | `⌫`     | —     |
| `branch`            | `⎇`     | —     |
| `commit`            | `⊸`     | `o`   |
| `merge`             | `⑂`     | —     |
| `rebase`            | `⑂`     | —     |
| `pull`              | `⇣`     | `v`   |
| `push`              | `⇡`     | `^`   |
| `fetch`             | `⇣`     | `v`   |
| `stash`             | `⌸`     | —     |
| `cherry`            | `⊚`     | —     |
| `diff`              | `±`     | `±`   |
| `unified`           | `≡`     | `=`   |
| `split`             | `◫`     | `     |
| `split-down`        | `⊟`     | `=`   |
| `revert`            | `↶`     | `<`   |
| `history`           | `↺`     | —     |
| `play`              | `▶`     | `>`   |
| `pause`             | `⏸`     | `=`   |
| `stop`              | `■`     | `#`   |
| `rewind`            | `«`     | `<<`  |
| `fast-forward`      | `»`     | `>>`  |
| `frame-next`        | `⏭`     | `>    |
| `frame-prev`        | `⏮`     | `     |
| `repeat`            | `↻`     | —     |
| `redo`              | `↷`     | `>`   |
| `undo`              | `↶`     | `<`   |
| `run`               | `▶`     | `>`   |
| `reel`              | `⊚`     | —     |
| `mic`               | `⍝`     | —     |
| `wave`              | `∿`     | `~`   |
| `vibrate`           | `≋`     | `~`   |
| `power`             | `⏻`     | —     |
| `send`              | `➤`     | `>`   |
| `share`             | `⇪`     | `^`   |
| `open`              | `↗`     | `^`   |
| `download`          | `⇩`     | `v`   |
| `copy`              | `❐`     | —     |
| `scissors`          | `✂`     | —     |
| `bold`              | `B`     | `B`   |
| `italic`            | `I`     | `I`   |
| `underline`         | `U`     | `U`   |
| `type`              | `T`     | `T`   |
| `align-left`        | `⫷`     | —     |
| `align-center`      | `≡`     | `=`   |
| `align-right`       | `⫸`     | —     |
| `align-justify`     | `≣`     | `=`   |
| `pen`               | `✎`     | —     |
| `eraser`            | `⌫`     | —     |
| `wand`              | `⁂`     | `*`   |
| `cursor`            | `❯`     | `>`   |
| `selection`         | `⬚`     | —     |
| `path-insert`       | `⤷`     | `>`   |
| `prompt`            | `❯`     | `>`   |
| `vector`            | `⤡`     | —     |
| `blur`              | `░`     | `.`   |
| `ink`               | `◆`     | —     |
| `palette`           | `◑`     | —     |
| `columns`           | `◫`     | `     |
| `grid`              | `▦`     | `#`   |
| `sidebar`           | `◧`     | `     |
| `tabs-h`            | `⊓`     | —     |
| `tabs-v`            | `⊏`     | —     |
| `dock-up`           | `⬒`     | —     |
| `dock-down`         | `⬓`     | —     |
| `dock-left`         | `◧`     | —     |
| `dock-right`        | `◨`     | —     |
| `pip`               | `◳`     | —     |
| `pip-tl`            | `◰`     | —     |
| `pip-tr`            | `◳`     | —     |
| `pip-bl`            | `◱`     | —     |
| `pip-exit`          | `◲`     | —     |
| `layers`            | `≋`     | `=`   |
| `stack`             | `⧈`     | `=`   |
| `kanban`            | `▥`     | —     |
| `canvas`            | `▢`     | —     |
| `diagram`           | `⧉`     | —     |
| `flow`              | `⇢`     | `>`   |
| `peek`              | `◔`     | —     |
| `tree`              | `⊢`     | —     |
| `box`               | `☐`     | —     |
| `eye`               | `◉`     | `o`   |
| `eye-off`           | `⦸`     | —     |
| `terminal`          | `❯`     | `>`   |
| `code`              | `⟨`     | `<>`  |
| `braces`            | `❴`     | `{}`  |
| `binary`            | `⑊`     | `01`  |
| `bug`               | `✱`     | `*`   |
| `cpu`               | `▣`     | —     |
| `database`          | `⛁`     | —     |
| `server`            | `▤`     | —     |
| `laptop`            | `⌨`     | —     |
| `monitor`           | `▭`     | —     |
| `gauge`             | `◔`     | —     |
| `activity`          | `∿`     | `~`   |
| `chart`             | `▅`     | —     |
| `plug`              | `⏚`     | —     |
| `puzzle`            | `✣`     | —     |
| `wrench`            | `⚒`     | —     |
| `gear`              | `⚙`     | `*`   |
| `sliders`           | `⫶`     | —     |
| `stethoscope`       | `⚕`     | —     |
| `hash`              | `#`     | `#`   |
| `tag`               | `⌗`     | `#`   |
| `link`              | `⛓`     | `&`   |
| `globe`             | `◍`     | `@`   |
| `broadcast`         | `⦿`     | —     |
| `search`            | `⌕`     | `/`   |
| `funnel`            | `⏷`     | `v`   |
| `funnel-x`          | `⏷`     | `v`   |
| `sort-x`            | `⇅`     | —     |
| `swap`              | `⇄`     | —     |
| `list`              | `≡`     | `=`   |
| `list-checks`       | `☑`     | —     |
| `pin`               | `⚲`     | —     |
| `keyboard`          | `⌨`     | —     |
| `user`              | `◯`     | `@`   |
| `users`             | `⚇`     | `@`   |
| `message`           | `✉`     | `@`   |
| `brain`             | `⚛`     | —     |
| `sparkle`           | `✦`     | `*`   |
| `lightbulb`         | `☀`     | —     |
| `bolt`              | `ϟ`     | `!`   |
| `flame`             | `♨`     | —     |
| `rocket`            | `⇑`     | `^`   |
| `moon`              | `☾`     | —     |
| `sun`               | `☼`     | `*`   |
| `cart`              | `⊻`     | —     |
| `footprints`        | `⁘`     | —     |
| `scale`             | `⚖`     | —     |
| `log-in`            | `⇲`     | `>`   |
| `log-out`           | `⇱`     | `<`   |

## States

The catalogue's states `extras` and `preview-badges-and-elapsed` are gaps: `IconName` cannot hold a role-prefixed name (`icon.folder`, `status.error`), an alias (`success`, `git`, `path`) or an unknown name. Once it can, a prefixed or aliased name draws the glyph of the icon it names, and an unknown name draws nothing, as a name with no glyph does.

### glyphs

At 80 columns:

```wireframe 80x13 id=glyphs-80
π  ↑  ↓  ←  →  ‹  ›  ˅  ˃  ˄  ↳  ⤢  ⤡  ▁  ⛶  ⊕  ⊖  ⋯  ⠿  ⌖  ✔  ✘  ⊗  ⚠  ℹ  ?  ⍾

⛉  ⛊  ⁄  ⊘  ⚿  ⚷  ⚷  +  −  ◷  ◴  ▤  ▯  ▯  ▯  ▯  ▯  ❐  ▭  ▭  ▭  ▱  ▭  ↓  ▤  ▤  ⎙

⌸  ▨  ▤  ⌫  ⎇  ⊸  ⑂  ⑂  ⇣  ⇡  ⇣  ⌸  ⊚  ±  ≡  ◫  ⊟  ↶  ↺  ▶  ⏸  ■  «  »  ⏭  ⏮  ↻

↷  ↶  ▶  ⊚  ⍝  ∿  ≋  ⏻  ➤  ⇪  ↗  ⇩  ❐  ✂  B  I  U  T  ⫷  ≡  ⫸  ≣  ✎  ⌫  ⁂  ❯  ⬚

⤷  ❯  ⤡  ░  ◆  ◑  ◫  ▦  ◧  ⊓  ⊏  ⬒  ⬓  ◧  ◨  ◳  ◰  ◳  ◱  ◲  ≋  ⧈  ▥  ▢  ⧉  ⇢  ◔

⊢  ☐  ◉  ⦸  ❯  ⟨  ❴  ⑊  ✱  ▣  ⛁  ▤  ⌨  ▭  ◔  ∿  ▅  ⏚  ✣  ⚒  ⚙  ⫶  ⚕  #  ⌗  ⛓  ◍

⦿  ⌕  ⏷  ⏷  ⇅  ⇄  ≡  ☑  ⚲  ⌨  ◯  ⚇  ✉  ⚛  ✦  ☀  ϟ  ♨  ⇑  ☾  ☼  ⊻  ⁘  ⚖  ⇲  ⇱
```

```text
Callouts (80x13, 0-based):
1. r0-r12   Icons -- every listed name in the catalogue's order, a row with `gap: sm` that wraps, one blank row between lines; each draws its Unicode glyph in one cell in the current text colour; a name with no Unicode glyph draws its ASCII mark, and one with neither (the programs' icons, `logo`, `tern`) draws nothing and takes no cell
```

At 40 columns:

```wireframe 40x27 id=glyphs-40
π  ↑  ↓  ←  →  ‹  ›  ˅  ˃  ˄  ↳  ⤢  ⤡  ▁

⛶  ⊕  ⊖  ⋯  ⠿  ⌖  ✔  ✘  ⊗  ⚠  ℹ  ?  ⍾  ⛉

⛊  ⁄  ⊘  ⚿  ⚷  ⚷  +  −  ◷  ◴  ▤  ▯  ▯  ▯

▯  ▯  ❐  ▭  ▭  ▭  ▱  ▭  ↓  ▤  ▤  ⎙  ⌸  ▨

▤  ⌫  ⎇  ⊸  ⑂  ⑂  ⇣  ⇡  ⇣  ⌸  ⊚  ±  ≡  ◫

⊟  ↶  ↺  ▶  ⏸  ■  «  »  ⏭  ⏮  ↻  ↷  ↶  ▶

⊚  ⍝  ∿  ≋  ⏻  ➤  ⇪  ↗  ⇩  ❐  ✂  B  I  U

T  ⫷  ≡  ⫸  ≣  ✎  ⌫  ⁂  ❯  ⬚  ⤷  ❯  ⤡  ░

◆  ◑  ◫  ▦  ◧  ⊓  ⊏  ⬒  ⬓  ◧  ◨  ◳  ◰  ◳

◱  ◲  ≋  ⧈  ▥  ▢  ⧉  ⇢  ◔  ⊢  ☐  ◉  ⦸  ❯

⟨  ❴  ⑊  ✱  ▣  ⛁  ▤  ⌨  ▭  ◔  ∿  ▅  ⏚  ✣

⚒  ⚙  ⫶  ⚕  #  ⌗  ⛓  ◍  ⦿  ⌕  ⏷  ⏷  ⇅  ⇄

≡  ☑  ⚲  ⌨  ◯  ⚇  ✉  ⚛  ✦  ☀  ϟ  ♨  ⇑  ☾

☼  ⊻  ⁘  ⚖  ⇲  ⇱
```

```text
Callouts (40x27, 0-based):
1. r0-r26   Icons -- every listed name in the catalogue's order, a row with `gap: sm` that wraps, one blank row between lines; each draws its Unicode glyph in one cell in the current text colour; a name with no Unicode glyph draws its ASCII mark, and one with neither (the programs' icons, `logo`, `tern`) draws nothing and takes no cell
```
