---
type: research
observed: 2026-10-27
status: resolved
description: How good terminal UIs make "what am I looking at, and what can I do" obvious without saying it, where Tessera's first demos fall short, what a blind trial of the resulting skill showed, and what the skill took from Tern's design guide for native views.
---

# Intuitive TUI design

## Question

The owner tried the first component demos (`stacks`, `flex`, `frame-padding`, `zstack`, `foreach`, `text`, `workspace`, `counter`) and found them ugly and unintuitive: it is not clear what you are looking at or what is being demonstrated. A title line or a "what to watch" sentence would not fix that. How do terminal UIs that do this well make the subject, its state, and the available keys obvious without spelling them out, and what does that say about Tessera's demos? The answer feeds the [`tui-design` skill](../../.agents/skills/tui-design/SKILL.md).

## Findings

### Method

- Ran, headless, in a pseudo-terminal rendered by [pyte](https://github.com/selectel/pyte) through a throwaway script (`/tmp/tui-research/capture.py`): ratatui's `flex`, `constraint-explorer`, `constraints`, and `demo2` examples, built from the local checkout `~/Developer/ratatui/ratatui/main/` at `a2ca2df5`, and lazygit 0.66.2 (the version `mise` installs) in a scratch repository with a modified and an untracked file and a fresh config directory. The captures below are pyte's text, trimmed to the rows that matter, with panel margins, scrollbars, and Nerd Font icons removed; colours were read from the code, not the capture.
- Read the source of shallow clones (commits in the links): Bubbles, Bubble Tea, gum, and Lip Gloss from Charm; btop; htop; lazygit; k9s; and Textual's demo app. htop, btop, k9s, gum, and Textual are not installed here and were not run; their screens come from code and README images, and are marked where that matters.
- Read Tessera's design catalog ([design hub](../design.md), [tokens](../design/tokens.md), [KeyLegend](../design/widgets/key-legend.md)) and the cancelled [omp2 reference plan](../plans/omp2-reference-gallery-and-phase-4-redesign.md), which is where the omp2 look reached Tessera. The oh-my-pi checkout itself holds no design catalog; omp2's own examples (`crates/tui/examples/footers.rs` and `gallery/`) were read on GitHub by a survey agent and are cited from its report only.
- Took text shots of every demo with `mise run dev:shot NAME desktop` and `NAME mobile` (`workspace` at `mobileScreen`) at `1e24260`, and read the demo sources in `Examples/Sources/DemoSupport/`.

### ratatui's layout examples draw the space itself

ratatui's `flex`, `constraints`, and `constraint-explorer` examples demonstrate the same thing as Tessera's `stacks` and `flex` demos: how a row of constraints divides a width. They never describe the result; they draw it. The `flex` example at 100x30, first rows of its body:

```text
 Legacy   Start   Center   End   SpaceAround   SpaceEvenly   SpaceBetween

 <----------------------------------------------99 px---------------------------------------------->
// Fill(u16) takes any excess space always
▛▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▜▛▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▜▛▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▜▛▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▜
▌    Length(20)    ▐▌  Percentage(20)  ▐▌    Ratio(1, 5)   ▐▌               Fill(1)               ▐
▌       20 px      ▐▌       20 px      ▐▌       20 px      ▐▌                39 px                ▐
▙▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▟▙▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▟▙▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▟▙▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▟
```

- Every child is a filled block that carries two labels: the constraint as written and the width it resolved to (`"{constraint}\n{width} px"`, `~/Developer/ratatui/ratatui/main/examples/apps/flex/src/main.rs:514-525`). The input and the solver's answer sit in the same cell, so the rule is learned by looking, not by reading a caption.
- Each constraint kind has its own fill colour (`color_for_constraint`, `main.rs:527-536`), so the eye groups `Length` blocks across rows without reading their labels.
- Leftover space is drawn as an object: a dim box with only its corners, labelled with its width when it is wide enough (`render_spacer`, `main.rs:469-511`). After switching the mode with `l`, the capture's last rows end in an empty cornered region labelled `69 px`: the free space is visible, where a plain row would only show blank cells.
- A ruler spans the true width, `<---- 99 px ---->`, and adds `(gap: N px)` when spacing is not zero (`main.rs:296-303`); `constraint-explorer` does the same (`examples/apps/constraint-explorer/src/main.rs:308-313`). Pressing `+` there changes the gap columns, the gap labels (`2` between blocks), and the ruler in the same frame.
- Variants are rows of identical height under one ruler, and the mode is a tab bar, so one variable changes per row and the rows compare like a table. `constraint-explorer` labels each mode row in bold, `Flex::Start` and so on (`constraint-explorer/src/main.rs:362`), and lets the user swap the selected constraint with `1`-`6`; its swap legend doubles as a colour key, since each chip is drawn in the colour of the constraint it produces (`main.rs:281-300`). Its live result after pressing `1` on the first block is the same row re-laid out, `Min(20)` now `60 px`, with no message.
- The one prose line per example is a comment-styled description (`// Fill(u16) takes any excess space always`, italic in a dim colour, `main.rs:447-455`). It states the rule once, above the picture, and never says what to watch.

### ratatui's demo2: an app, not a specimen

`demo2` is the README demo, a fixed 81x18 app with five tabs (`~/Developer/ratatui/ratatui/main/examples/apps/demo2/src/main.rs:43-44`). Its first screen is a mascot and a short About panel; the Email tab, reached with `l` twice:

```text
Ratatui                                Recipe  Email  Traceroute  Weather
▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
  Inbox    Sent    Drafts
>>Alice <alice@example.com>     Hello
  Bob <bob@example.com>         Re: Hello
  Charlie <charlie@example.com> Re: Hello
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  From: Alice <alice@example.com>
  Subject: Hello
     H/←  Left  L/→  Right  K/↑  Up  J/↓  Down  D/Del  Destroy  Q/Esc  Quit
```

- Realistic content does the explaining: a recipe, an inbox, a traceroute map, a weather gauge. Nobody needs to be told that the highlighted row is selected and the pane below shows that message.
- State shows where the eye already is. Moving the traceroute selection redraws the path on the map (`tabs/traceroute.rs`, `render_map`), the weather gauge's label turns from `Downloading: N%` into `Download Complete!` (`tabs/weather.rs:147-151`), and an inbox with nothing selected says `No email selected` (`tabs/email.rs:154`).
- The selected tab is the only reverse-video element in the title bar (`theme.rs:69-73`); one yellow marks selection; hues otherwise appear only as data (map endpoints).
- The key bar is one centred row of key chips and descriptions in two inks (`app.rs:172-190`): the key on a dark chip, the description in dark grey. It is the lowest-contrast band on screen, so it is found when wanted and ignored otherwise.
- The demo is authored as a tour of states: `examples/vhs/demo2.tape` presses keys with pauses on each interesting state.
- Counter-example in the same repository: the per-widget examples under `ratatui-widgets/examples/` open with a literal title line, `Block Widget (Press 'q' to quit)` (`ratatui-widgets/examples/block.rs:44-48`). They work because each variant underneath sits in its own bordered block titled with the variant it shows (`Bordered block`, `Styled block`), not because of that line.

### lazygit: numbered panels and a legend that follows focus

lazygit 0.66.2's first screen, after closing the welcome popup, at 100x28 (left column; the diff pane on the right is cut):

```text
╭─[1]─Status─────────────────────╮
│repo → main                     │
╰────────────────────────────────╯
╭─[2]─Files - Worktrees - Submod─╮
│▼  /                            │
│   M  a.txt                     │
│  ??  new.txt                   │
╰─────────────────────────1 of 3─╯
╭─[3]─Local branches - Remotes -─╮
│  * main                        │
╰─────────────────────────1 of 1─╯
Stage: <space> | Commit: c | Stash: s | Discard: d | Reset: D | …         Donate Ask Question 0.66.2
```

- Each panel names itself in its top border, with the key that jumps to it as a prefix (`[2]`, from `keyToTitlePrefix` in [views.go:254](https://github.com/jesseduffield/lazygit/blob/4e1eebe278790f257a875da6633234391a5a85b3/pkg/gui/views.go#L254)), and its sub-views as a title list (`Files - Worktrees - Submodules`). The bottom border carries the position, `1 of 3`. Navigation, identity, and state cost no rows.
- The bottom line is the focused panel's bindings, not a global list: after `Tab` moved focus to branches, it read `Checkout: <space> | New branch: n | Delete: d | Rebase: r | Reset: g | …`. It is built from the current context's bindings that are marked for display, have a key, and are not disabled ([options_map.go:37-58](https://github.com/jesseduffield/lazygit/blob/4e1eebe278790f257a875da6633234391a5a85b3/pkg/gui/options_map.go#L37-L58)), joined with `|` and cut with `…` when too long ([options_map.go:112-116](https://github.com/jesseduffield/lazygit/blob/4e1eebe278790f257a875da6633234391a5a85b3/pkg/gui/options_map.go#L112-L116)). The legend changing as focus moves is itself the proof that focus moved.
- Focus is the border colour: green and bold for the active panel ([user_config.go:907](https://github.com/jesseduffield/lazygit/blob/4e1eebe278790f257a875da6633234391a5a85b3/pkg/config/user_config.go#L907)); the focused side panel also grows while the others shrink to their titles.
- `?` opens a bordered `Keybindings` menu grouped by context (`─── Local`), with keys right-aligned against their descriptions; the bottom line switches to `Execute: <enter> | Close/Cancel: <esc>`.
- First run shows a one-time bordered popup with three numbered points and `Press <enter> to get started.` The popup is the only prose, and it is dismissed for good.

### btop, htop, and k9s: keys live in the chrome

- btop writes each box's title into its top border, bold, after a superscript box number ([btop_draw.cpp:316-322](https://github.com/aristocratos/btop/blob/af521aed05948627a56837f6953e6709a3ae812d/src/btop_draw.cpp#L316-L322)); its README screenshots show `¹cpu ²mem ³net ⁴proc` [UNVERIFIED: read from `Img/normal.png`, not run]. Buttons are words in the border with their hotkey letter in the highlight colour and the rest in the title colour: `m` + `enu` ([btop_draw.cpp:627](https://github.com/aristocratos/btop/blob/af521aed05948627a56837f6953e6709a3ae812d/src/btop_draw.cpp#L627)). The action row in the process box's bottom border (`↑ select ↓`, `info ↵`) turns to the inactive colour while nothing is selected ([btop_draw.cpp:1948-1954](https://github.com/aristocratos/btop/blob/af521aed05948627a56837f6953e6709a3ae812d/src/btop_draw.cpp#L1948-L1954)): an unavailable action is still visible, just quiet. Toggles in a title are bold while on (`proc_per_core`, [btop_draw.cpp:1928](https://github.com/aristocratos/btop/blob/af521aed05948627a56837f6953e6709a3ae812d/src/btop_draw.cpp#L1928)).
- htop's bottom row is a ten-slot function-key bar: each key in one colour pair and its label, padded to six cells, in another ([FunctionBar.c:99-107](https://github.com/htop-dev/htop/blob/394b4a3fc0df593a00be452a1862057b88b4eaf7/FunctionBar.c#L99-L107); white on black and black on cyan, [CRT.c:132-133](https://github.com/htop-dev/htop/blob/394b4a3fc0df593a00be452a1862057b88b4eaf7/CRT.c#L132-L133); labels [MainPanel.c:29](https://github.com/htop-dev/htop/blob/394b4a3fc0df593a00be452a1862057b88b4eaf7/MainPanel.c#L29)). Labels flip with mode rather than adding a status line: `Filter` becomes `FILTER` while a filter is active, and `Tree` becomes `List` in tree view ([MainPanel.c:34-35](https://github.com/htop-dev/htop/blob/394b4a3fc0df593a00be452a1862057b88b4eaf7/MainPanel.c#L34-L35)). In monochrome the bar is reverse video ([CRT.c:251-252](https://github.com/htop-dev/htop/blob/394b4a3fc0df593a00be452a1862057b88b4eaf7/CRT.c#L251-L252)).
- k9s puts its hints in a grid of at most six rows in the header, `<key>` in one style and the description in another ([menu.go:21-22](https://github.com/derailed/k9s/blob/e20d5eb66b5f4206b50acd5f4b944aaa3cf804bd/internal/ui/menu.go#L21-L22), columns grow with the hint count at [menu.go:83-84](https://github.com/derailed/k9s/blob/e20d5eb66b5f4206b50acd5f4b944aaa3cf804bd/internal/ui/menu.go#L83-L84)), rebuilt from the view stack as views are pushed and popped. The focused table's border takes the focus colour ([table.go:335](https://github.com/derailed/k9s/blob/e20d5eb66b5f4206b50acd5f4b944aaa3cf804bd/internal/ui/table.go#L335)). Its default skin spends many hues on chrome (header, crumbs, counters, hints) [UNVERIFIED: read from `assets/screen_po.png` and the default style code], which makes the pods screenshot busy; it is the counter-example for colour restraint.

### Charm: one accent, faint help, the user's own words

- Bubbles' help line is three greys: keys `#909090`, descriptions `#B2B2B2`, separators `#DADADA` on a light background, and three darker greys on a dark one ([help.go:51-53](https://github.com/charmbracelet/bubbles/blob/e04077d178b7752a88ad0f687966fd10e6effd3a/help/help.go#L51-L53)), joined with `•` ([help.go:95](https://github.com/charmbracelet/bubbles/blob/e04077d178b7752a88ad0f687966fd10e6effd3a/help/help.go#L95)). It has no hue at all, so it never competes with content. Short help truncates with an ellipsis to the width it is given.
- Bubble Tea's `help` example has one key map feeding a one-line short help and a multi-column full help; `?` toggles between them ([main.go:27-38](https://github.com/charmbracelet/bubbletea/blob/9c6c325f83348ee7215fb7a7aca3bc6316217056/examples/help/main.go#L27-L38), [main.go:105](https://github.com/charmbracelet/bubbletea/blob/9c6c325f83348ee7215fb7a7aca3bc6316217056/examples/help/main.go#L105)), and `?` advertises itself in the short line as `toggle help` ([main.go:59](https://github.com/charmbracelet/bubbletea/blob/9c6c325f83348ee7215fb7a7aca3bc6316217056/examples/help/main.go#L59)). Its empty state is a sentence in the content area, `Waiting for input...` ([main.go:122](https://github.com/charmbracelet/bubbletea/blob/9c6c325f83348ee7215fb7a7aca3bc6316217056/examples/help/main.go#L122)), replaced by the result.
- gum's commands are single-purpose screens: a prompt, the field or list, and at most one help line. `gum input` shows `>` and a grey placeholder, `Type something...` ([options.go:11-14](https://github.com/charmbracelet/gum/blob/879f048103adf0214b85943b52d8d65b08d772c5/input/options.go#L11-L14)); the placeholder is the empty state and the affordance at once. `gum choose` lists only the keys that apply (`toggle` appears only when several choices may be picked; [choose.go:49-53](https://github.com/charmbracelet/gum/blob/879f048103adf0214b85943b52d8d65b08d772c5/choose/choose.go#L49-L53), enabled for `--limit` above 1 at [command.go:114-116](https://github.com/charmbracelet/gum/blob/879f048103adf0214b85943b52d8d65b08d772c5/choose/command.go#L114-L116)). `gum confirm` labels its keys with the user's own button words ([confirm.go:31-50](https://github.com/charmbracelet/gum/blob/879f048103adf0214b85943b52d8d65b08d772c5/confirm/confirm.go#L31-L50)), so the hint and the buttons say the same thing.
- Lip Gloss's layout example is a composition showcase (tabs, a dialog, lists, a colour grid, a status bar) built from three named roles, `subtle`, `highlight`, and `special`, each with a light and a dark value ([main.go:49-51](https://github.com/charmbracelet/lipgloss/blob/19f011f1cc573e5d2bf9d7a9c4f14d429647759e/examples/layout/main.go#L49-L51)). Naming colours by role is the transferable part; the number of hues on its one screen is not a model of restraint.

### Textual's demo: generated footer, focus borders, and some prose

- The demo's footer is generated from the app's bindings (`Footer()`, [home.py:268](https://github.com/Textualize/textual/blob/5e5b7ef58b8c5572c13a3ff9027d756623661495/src/textual/demo/home.py#L268); bindings at [demo_app.py:36-72](https://github.com/Textualize/textual/blob/5e5b7ef58b8c5572c13a3ff9027d756623661495/src/textual/demo/demo_app.py#L36-L72)), so the shown keys are always the live ones.
- Focus is a border change: `border: wide $border-blurred` becomes `$border` on focus ([widgets.py:306-308](https://github.com/Textualize/textual/blob/5e5b7ef58b8c5572c13a3ff9027d756623661495/src/textual/demo/widgets.py#L306-L308)).
- Loading is designed: the home page sets `self.loading = True` and sleeps a second, commented "Time to admire the loading indicator" ([home.py:184-186](https://github.com/Textualize/textual/blob/5e5b7ef58b8c5572c13a3ff9027d756623661495/src/textual/demo/home.py#L184-L186)).
- It also does what the owner rejected: prose hints in the page, `**Hint:** press **C** to view the code for this page.` ([home.py:84](https://github.com/Textualize/textual/blob/5e5b7ef58b8c5572c13a3ff9027d756623661495/src/textual/demo/home.py#L84)) and `**Tip:** Focus the table and press ctrl+a` ([widgets.py:169](https://github.com/Textualize/textual/blob/5e5b7ef58b8c5572c13a3ff9027d756623661495/src/textual/demo/widgets.py#L169)). They read as documentation pasted into the UI.

### omp2 and Tessera's catalog

- The omp2 reference reached Tessera through the cancelled [omp2 reference plan](../plans/omp2-reference-gallery-and-phase-4-redesign.md) and the [translation key](../design/translation-key.md); the catalog is its distilled form. A survey agent read omp2's own examples on GitHub: its footers are one dim line, `↑/↓ scroll · PgUp/PgDn page · Home/End jump · q quits`, and its `footers` example runs six layout studies live, each with a bold title and a one-line note, "so spacing can be judged in motion" [UNVERIFIED: from the survey's report, not re-read].
- Tessera's catalog already encodes most of the restraint: text roles `primary`, `secondary` (receding text), `border` (structural lines), and `focus` (the default foreground in bold, never a background), one `accent`, and four tones ([tokens.md, Roles](../design/tokens.md#roles)). In the 16-colour `slots` tier and under `NO_COLOR`, `secondary` and `border` are dim; under `NO_COLOR`, `accent` is bold.
- The catalog's [KeyLegend](../design/widgets/key-legend.md) is the lazygit and Bubbles legend: one row, the key bold `secondary`, the description `secondary`, entries separated by a `border` `·`, entries dropped whole by priority when narrow, and its content taken from the focused responder chain's declared keys rather than written by hand ([translation key row E8](../design/translation-key.md)).
- [Box](../design/primitives/box.md) puts a title on the top border, as btop and lazygit do.
- The catalog's wireframe dialect (`wireframe WxH` fences, callouts with `rN cN` regions, styled grids with role legends, [design.md, Wireframe conventions](../design.md#wireframe-conventions)) can already express everything above: what is drawn, where the eye goes (a callout), and in which role.

### What the good ones share, by lens

| Lens                  | What the good ones do                                                                                  | Evidence                                                         |
| --------------------- | ------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------- |
| Where the eye lands   | The subject is the largest, brightest, or only saturated thing; chrome is the dimmest                  | ratatui `flex` fills; demo2's key bar; Bubbles' grey help        |
| Grouping and framing  | A frame per thing, its name in the frame; few rules                                                    | lazygit and btop border titles; ratatui-widgets' titled variants |
| State                 | Shown on the subject (selection, a label that flips, a re-laid-out row), never in a sentence elsewhere | demo2 traceroute; htop `FILTER`; constraint-explorer re-layout   |
| Keys                  | One quiet line in two inks, for the focused thing only; or the key inside the control's own label      | lazygit options bar; htop F-keys; btop `m` + `enu`               |
| Density               | Variants as identical rows or cells under one scale                                                    | ratatui `constraints` rows; constraint-explorer                  |
| Empty, loading, error | Designed and specific: a placeholder that is also the affordance; a sentence in the content area       | gum placeholder; `No email selected`; Textual's loading          |
| Colour                | Roles, not hues; one accent; greys for chrome; works in monochrome                                     | Bubbles help; htop's reverse-video bar; Tessera's roles          |
| Motion                | Only to show liveness or a change in progress                                                          | btop graphs; demo2's gauge; omp2's live studies                  |
| Demos                 | Real content, or the measured result drawn beside the input; an authored tour of states                | demo2; ratatui `flex`; demo2's VHS tape                          |

### Tessera's demos today

`mise run dev:shot stacks desktop`, the top half:

```text
Stacks
────────────────────────────────────────────────────────────────────────────────
A B C spacing 1
leading   center    trailing
a            a            a
bbbbbbb   bbbbbbb   bbbbbbb
cc          cc           cc
top   center   bottom   Spacer
M x     x        x      A
  y   M y        y
  z     z      M z      B
```

`counter` at desktop is five rows: `Counter`, a rule, `Count` at column 0 with `0` at column 79, a rule, and `+ up   - down   0 reset   q quit`.

- **Every demo has the same skeleton, and the skeleton is louder than the subject.** Title, full-width rule, samples, full-width rule, status line, legend (all eight sources in `Examples/Sources/DemoSupport/`). The rules are the longest marks on screen. No text uses any emphasis, although `Text(_:style:)` takes a `Style` with bold, dim, and reverse today (`Sources/TesseraCore/Views/Text.swift:14`, `Sources/TesseraTerminalBuffer/Style.swift:43-48`). Title, labels, values, and legend all have the same weight, so nothing says where to look.
- **The thing being demonstrated is invisible.** Alignment is only visible against the container's edges, and the `stacks` demo never draws a container: `a / bbbbbbb / cc` centred in an undrawn column looks like ragged text (`StacksDemo.swift:109-117`). The Spacer rows show `L`, `M`, `R` separated by blank cells; the space the Spacer took, its whole point, is drawn as nothing. ratatui draws exactly that space and labels it with its width.
- **Labels are API spellings, not meaning.** `length(4) fill(1) max(4)`, `two Spacers: earlier gets the odd cell`, `priority 1: first Spacer and neighbours`, `pad+frame`, `frame+pad`. The flex demo shows the constraint but never the width it resolved to, so the reader has to count `A`s (`FlexDemo.swift:59-90`); ratatui puts `Length(20)` and `20 px` in the same block.
- **State is narrated in a status line, away from what changed.** `spacing 1`, `alignment topLeading, bb on top`, `3 items`, `ascii: measures 5x1`, `focus=catalog scroll=0`. Pressing `a` in `frame-padding` moves `Go` inside the first sample and rewrites `alignment topLeading` below the closing rule; nothing at the sample says that it is the one the key acts on.
- **The legend lists keys, but nothing ties a key to its region.** `s spacing   v rows apart   q quit` sits under everything in the same ink as the content; `s` changes only the first row of `stacks`, `v` only the three alignment columns. lazygit's legend changes with focus, btop puts the key in the control's own label.
- **Some samples read as mistakes.** `zstack`'s anatomy sample renders `OKatus` (`OK` drawn over `status`, `ZStackDemo.swift:50-53`), the empty sample is `[]`, and the layers sample is `efcd`. `frame-padding`'s `max 4` sample is a four-cell Divider, `────`, with nothing to say it is a framed view. Without frames or emphasis, an overlap is indistinguishable from a typo.
- **Space is not used.** At 80 columns the counter's value sits 75 columns from its label at the right edge, the only thing that changes and the last place the eye goes; `stacks` and `zstack` leave the right half empty at desktop while cramming samples into the left 40 columns. `workspace` fills its catalog with `Item 0` to `Item 19`.
- **Focus is invisible.** `workspace` has two panes and a focus that `Tab` moves, shown only as `focus=catalog` in the status line. At `mobileScreen` the catalog pane collapses and the status line still says `focus=catalog`, so focus sits on a pane that is not on screen.
- **The `Demo` contract pushes toward specimen sheets.** "it shows every style and variant that can differ" (`Examples/Sources/DemoSupport/Demo.swift:11-13`) has produced screens that are inventories, with every variant at once and no hierarchy among them.
- **What works and should stay:** `frame-padding`'s dotted backdrop shows the size a modified view reports, which is the ratatui idea (draw the space) in Tessera's terms; `text`'s column ruler makes cell widths countable; `foreach`'s `r` reverses the list in place, which is state shown on the subject.

### A blind trial of the skill

On 2026-10-27 three agents were each given the skill (the version before this section was added) and asked to build a `flex` demo with it, without seeing each other's work: one revised the existing `FlexDemo`, two started from scratch. Each wrote a sketch before the code, built the demo with its scenarios, and ran review mode on the build. The write-ups were read for this record; the demos themselves are not in this repository.

- **What each built.** The revision drew rows of familiar interface strips (an editor status line, mail columns, a tab row, a search bar), each with its constraints written above it and its measured widths under it, under one width knob, with a footer of only `q quit`. The first scratch design was an editor window: four full-height panes (Files, Editor, Preview, Outline) whose widths were drawn as rulers with numbers under an offered-width ruler, a list of each pane's constraint, and a key-hint footer. The second scratch design repeated one three-pane row (Files, Editor, Output) at five widths, a ladder that shows the row shrinking, with a short key-hint footer.
- **What the owner preferred, and why.** The editor window. Its key-hint footer worked nearly as KeyLegend is designed, and its real panes made the kinds of layout constraint understandable. He wanted real content in place of its panes' rows of dots. Both scratch designs beat the revision of the existing demo.
- **What the skill drove.** All three credited principle 2 (draw the invisible and label it with its measured value) for their designs, principle 6 for the one-scale structure, the eye-path and interaction tests for the findings on their first builds, and the scratch-scenario recipe (a `shot` per state, `--record`, then `colors=none`) for reviewing without a terminal.
- **Gaps all three hit.**
  - No way to get the number principle 2 asks for: Tessera cannot report a view's size. All three wrote a small demo-local `LeafView` that renders the size it was offered, and asked whether that is allowed; the skill did not say.
  - "States not drawn" in the sketch template is where every first build failed: the minimum, maximum, and absent states of each interaction (a pane at 0 cells, at 4, spacing 0) were listed but not drawn.
  - Keys before colour roles: "the key letter in the accent" collapses to bold under today's attributes-only styling, and bold already marks the subject. Two used an underline, the menu-accelerator convention.
  - Principle 10 ("drop whole things rather than clip") conflicts with a screen whose subject is the cut.
  - Focus and selection under attributes only: the skill reserved reverse for selection and the tokens make focus bold, but did not say which attribute carries which when both appear.
  - The sketch template said `mobile (40x16)`, while the harness's `mobile` is 40 columns at natural height; the harness measures that height before the app's first resize, so an adaptive screen must start in its narrow layout.
  - Layout numbers: the sketch's widths had to be computed from the catalog's rules (two wrote a throwaway copy of the resolver, and the build matched it), or else be marked approximate and read from `tessera tree`.
  - Absence: a pane squeezed to zero cells has nothing to draw; the skill had no guidance for something that legitimately takes no space.
- **Scope (owner, 2026-10-27).** The skill is about building useful TUIs that look good and work well, not about demos. A demo is one use of it: a small, concrete application with a goal that the component serves, because agents told to "make a demo" fell back on abstract content (rows of dots, `A B C`).

The skill was revised for all of the above: applications first, demos as worked applications in its Tessera section, a stand-in rule for the measuring leaf and the key-hint footer, drawn extremes in sketch mode, underlined key letters, the clipping exception, focus and selection attributes, the natural-height template, computed sketch numbers, and absence.

### Tern's design guide

Read 2026-12-04, at the owner's direction: [Designing Views](https://docs.stencil.so/tern/guides/design.html) (also served as [Markdown](https://docs.stencil.so/tern/guides/design.md)), the design guide for Tern, whose views are trees of typed nodes (button, table, tabs, card, stats) that the host draws natively. The subject is the one this record studies, a dense keyboard-driven screen for a tool, but the medium is pixels: a UI typeface beside a monospaced one, control heights in pixels, hairlines that cost no space, a pointer, and CSS as a last resort. The skill was rewritten after this reading. It takes the guide's ideas where they hold for a grid of cells, in its own words and with its own figures, and this section records what was taken, what was changed for cells, and what was left out.

**What the guide says.** It opens with ten rules, each linked to a section: open apps in the UI typeface; "Build a page, not a pile of cards"; use a typed node before a generic element; colour carries meaning only; a single main action per screen, applied to the selection; two densities; each view must account for loading, emptiness, failure and success; the program handles every key and shows it; the host owns the pointer; CSS last. The sections that follow give:

- A page structure, top to bottom: a head row (title, quiet facts, status and page actions at the right), a strip of no more than four headline numbers, then tabs to change views, each view pairing a table across the width with a single card on whatever is selected, with a key legend docked below. A card describes a single thing, and no table, strip of figures or further card goes inside it.
- A "What to reach for" table with three columns (what to show, the node to use, what not to do), nearly sixty rows long.
- Colour as eight tones, each with one meaning, and the rule "Color the word or the dot, not the row"; a card is coloured only if everything in it shares that state.
- Table rules: one column takes the spare width and it is the main text; numbers align right; each column has a priority and the lowest leaves first when the table narrows; a path loses its middle; rows carry state and no actions; moving the selection scrolls it into view.
- Button rules: labels are verbs, `…` marks an action that asks for more, a busy button keeps its width, and a destructive action first shows a confirm strip in place, above the legend, with the consequence in a sentence.
- The four states, each with what to draw and what not to, and a keyboard section: usual keys, an Escape that undoes the innermost thing on each press and leaves the selection alone, and "Don't animate what happens a hundred times a day."
- Recipes in code, a list of anti-patterns with before and after pictures, and a review checklist.

**Taken as it stands.** These hold for cells without change, and each either agrees with something the applications above already do or fills a gap the first version of the skill had:

| Tern's idea                                                                                                                                         | In the skill                                                                                                                                                                                          |
| --------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| A screen has a fixed order from top to bottom, and panels beyond two become tabs                                                                    | Rule 1 and Screen structure, which the first version lacked: it said what a pane should look like and nothing about the whole screen                                                                  |
| One primary action, on the selection; rows carry no actions                                                                                         | Rule 8 and Actions, new                                                                                                                                                                               |
| A destructive action asks first, in place, with the consequence in a sentence; an undoable one offers undo                                          | Actions, new, with a `question` wireframe                                                                                                                                                             |
| Every view has four designed states                                                                                                                 | Rule 10, which replaces the first version's narrower "design the empty, first, and extreme states"; the extremes stay in sketch mode                                                                  |
| Each use of colour has a single meaning; tone on the word or the mark, not the row; a frame is coloured only if all of the object shares that state | Colour: the tone table and its first three bullets. This agrees with Charm's one accent and sharpens it                                                                                               |
| One stretching column, right-aligned numbers, columns that leave by priority, middle truncation                                                     | Columns, added to the first version's "like things look alike"                                                                                                                                        |
| Each Escape undoes one thing and leaves the selection alone; the usual keys                                                                         | Keys                                                                                                                                                                                                  |
| Nothing that happens all day animates                                                                                                               | State, which absorbs the first version's separate motion rule                                                                                                                                         |
| Sentence case, no colon after a label, verbs on actions                                                                                             | Content and Actions                                                                                                                                                                                   |
| A three-column table of what to show, what to draw, and what not to                                                                                 | The What to draw table, which replaces the first version's list of anti-patterns. The form is Tern's; the rows are the skill's own, a quarter as many, and name what to draw in cells, not node kinds |

**Changed for cells.** Where Tern's advice depends on native drawing, the skill keeps the intent and changes the means:

| Tern                                                                   | In cells                                                                                                                        | Why                                                                                                                                                                                         |
| ---------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Cards with hairline rings; "a page, not a pile of cards"               | Frames are for objects, and the rule is stricter: a table that fills the view, the head, and the headline numbers take no frame | A hairline costs nothing; a border costs two rows and two columns of a screen that may have 24 and 80                                                                                       |
| A card's head row holds title, meta, badges, and actions               | The title bar sits in the frame's top border                                                                                    | The first version already drew names in borders, as lazygit and btop do, and it costs no row                                                                                                |
| A stats strip of tiles, each with label, value, and delta              | One row of label and value pairs                                                                                                | A tile is at least three rows tall in cells                                                                                                                                                 |
| Badges and 6px status dots                                             | The state's word in its tone, or a one-cell mark before the name                                                                | A cell is the smallest mark there is, and the word is what survives monochrome                                                                                                              |
| Two densities, set as control sizes in pixels                          | The head and key row stay one row each; spacing is whole cells                                                                  | Every control is one row tall; no smaller size exists                                                                                                                                       |
| Text weights strong, default, muted, dim                               | Bold, the default ink, and the receding ink                                                                                     | A terminal has two weights and one size                                                                                                                                                     |
| Tones `pending`, `muted`, and `user`                                   | Waiting and idle states take the receding ink; the user's own value takes `info`                                                | [Tokens](../design/tokens.md#hue-roles) decided on 2026-10-19 that Tessera has no `pending` or `user` tone                                                                                  |
| Tones and tokens, never a hex value, so themes and screen readers work | Name a role, never a literal colour; every distinction must also survive monochrome                                             | Tern's hosts always have colour. A terminal may have none (`NO_COLOR`, 16 colours, a theme that maps two roles to one colour), so the first version's monochrome rule stays and comes first |
| A skeleton or shimmer shaped like the coming view                      | The view's place kept, with the work named beside a spinner, or the table's header over empty rows                              | Cells have no shimmer, and a block of placeholder glyphs reads as content                                                                                                                   |
| A toast for a passing confirmation                                     | A passing message only for an effect that is off screen                                                                         | Same rule; the skill names no component for it                                                                                                                                              |
| Reach for a typed node before a generic element; CSS last              | Rule 13: a component before cells of your own, and hand-placed cells take their inks from the roles                             | Tessera's equivalent of a generic element is a view that writes cells                                                                                                                       |
| A sheet over the page for a longer decision                            | One sentence: an overlay, placed so that it does not cover what it asks about                                                   | Overlays are in Tessera's catalog but not built, so the skill does not say more than it can show                                                                                            |

**Kept from the first version where Tern differs.**

- Tern shows a key on its button and again in the legend. The skill keeps "a key that is drawn in its control needs no entry in the row": the row is one line of a screen that may be 40 cells wide, and a key printed twice costs an entry that some other action then has to give up.
- In Tern, an Escape with nothing left to undo closes a full-screen app. The skill keeps `q` as the quit key, as Tessera's examples that bind `q` do, so that one press too many of `esc` never closes the application. The exception is a program that is one form, such as the settings demo, where `q` is a letter: it may also close on `esc`.
- Tern's Tab switches views. The skill says `⇥` steps between panes or views, because a Tessera screen with two focusable panes moves focus with it.
- Tern has nothing like "draw what is invisible" or the measuring stand-ins: its views do not teach layout. Rules 2 and 3, the viewport rule, and the sketch and review modes are unchanged in substance.

**Left out.**

- Typography: a UI typeface for prose and a monospaced one for machine strings, sizes in pixels, tabular figures. A terminal has one face at one size, and every figure is already tabular.
- The pointer: cursor shapes, hover, and the rule that the host owns the pointer. The skill is about keys; where Tessera handles the mouse, the catalog's component pages say how.
- CSS: scoping, tokens, and hairlines drawn as shadows. Nothing corresponds.
- Icons, avatars, images, carousels, and charts. For a trend Tern says to use its drawn sparkline and not `▁▂▃▅` glyphs; in cells those glyphs are the sparkline, so the advice reverses and the skill leaves charts to the catalog.
- The rule that the program owns every key and buttons are never focused. Tessera routes keys through focus, and a focused control is how its forms work.
- The catalogue of controls (select, switch, slider, date field, menu bar, pager, and most of the other rows of "What to reach for"). Which component to use for what belongs to Tessera's [design catalog](../design.md), not to a skill about judgment.
- The code recipes, which are written against Tern's node tree.

**The first version's numbering.** The blind trial above cites principles by the first version's numbers. Principle 2 (draw the invisible) is now rule 3, principle 6 (like things look alike) is the first paragraph of Columns under rule 6, and principle 10 (fit the viewport) is rule 11. The rest map as: 1 the subject, now 2; 3 frames, now 4; 4 state, now 7; 5 keys, now 9; 7 content, now 12; 8 emphasis, split between rule 2 and rule 5; 9 edge states, now 10; 11 motion, now part of 7. Rules 1, 8, and 13 are new.

## Conclusion

The demos are hard to read because they describe instead of show, and they give the description, the samples, and the chrome the same weight. Good TUIs do the opposite: the subject is the most prominent thing; the invisible part of it (space, bounds, focus, selection) is drawn and labelled with its measured value; each frame names itself in its border; state changes where the eye already is; keys sit in one quiet line, or inside the control they act on, and follow focus; colour comes from a few roles and still reads in monochrome; empty and loading states are designed. None of this needs a "what to watch" sentence.

These findings are written up as the [`tui-design` skill](../../.agents/skills/tui-design/SKILL.md), a skill for designing useful terminal applications: thirteen rules, a table of what to draw for each thing a screen shows, a sketch mode that produces a wireframe before a screen is built, and a review mode that judges the built screen from `tessera shot` and styled grids. The blind trial above confirmed that the rules produce better demos than the current ones and showed where the first version was silent; Tern's design guide supplied what the terminal applications studied here do not state outright: the order of a whole screen, the one primary action and the question before a destructive one, the four states of a view, and the table and colour rules. Tessera's demos use the skill by treating each demo as a small worked application.

Two constraints on applying them to the demos now. Tessera has emphasis today (`Text(_:style:)` with bold, dim, reverse, underline, and colours), but not yet the catalog's roles, Box, border styles, or KeyLegend, and no view can report its size, so a demo that follows the skill now uses attributes, layout, and the skill's small, named stand-ins, not frames or role colours. The demos also follow the `Demo` contract's "every style and variant" rule, which works against hierarchy; whether to keep it is for the owner.
