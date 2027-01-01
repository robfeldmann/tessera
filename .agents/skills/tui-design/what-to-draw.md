# What to draw

A lookup table for the [`tui-design` skill](SKILL.md): for each thing a screen shows, what to draw and what not to. The reasons are in the rules, [1 to 6](rules-layout.md) and [7 to 13](rules-behaviour.md).

| To show | Draw | Not |
| --- | --- | --- |
| What the screen is and how it is doing | A head row: name, quiet facts, status at the right end | A title over a full-width rule; a framed header that holds everything |
| What the screen is about | The subject, largest and boldest | A "what to watch" sentence; a caption that explains the picture |
| A few headline numbers | Up to four side by side, each a quiet label and a bold value | A sentence that packs them together; a frame round them |
| More than two panels | Tabs, showing one of them | All of them together in a few rows apiece; a grid of boxes |
| Things that share fields | A table across the view, with one stretching column | A frame round it; a rule between every row; blocks of different shapes |
| What is known about the selected row, and what can be done to it | A detail pane beside the table, behind one line | The action repeated on every row |
| A few labelled facts | Two aligned columns, the labels quiet | A run of `label value · label value`; a label and its value at opposite edges |
| A state | Its word in its tone, or a one-cell mark before the name | A tinted row; colour alone; a status line that narrates it (`focus=catalog`) |
| Free space, bounds, a share, a size | The extent itself, drawn quietly, with its measured number | A sentence or a percentage alone; alignment or padding shown without the edges that make it visible |
| Selection and focus | Reverse and a gutter bar for selection; weight for focus | One attribute for both; focus nobody can see, or focus on something off screen |
| A key | Inside its control, or in the one key row for what has focus | `[r] refresh` in running text; every key in the content's ink; keys for things that are not on screen |
| A name | What the thing means to the user | Code (`fill(1)`, `pad+frame`); `Item 0`, `foo`, `A B C` |
| A component's variants, in [a demo](tessera.md#demos-are-showcases) | One subject whose settings step through them in place | A specimen sheet: every variant at once, with nothing they serve |
| Layers | A frame round the upper one, so the overlap reads as intended | Text over text that reads as a typo (`OKatus`) |
