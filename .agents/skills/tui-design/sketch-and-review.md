# Sketch and review

The two modes of the [`tui-design` skill](SKILL.md) in full, and the checklist both run. The rules they apply are in [rules-layout.md](rules-layout.md) (1 to 6) and [rules-behaviour.md](rules-behaviour.md) (7 to 13). For a Tessera screen, [tessera.md](tessera.md) says where a demo's sketch is recorded and how to get a built screen's shots and styles.

## Sketch mode

Run before a screen is built. The output is short enough for the owner to take in at a glance and precise enough to review the built screen against. Record it where the work is reviewed, so the owner can glance at it and the review can compare against it; [Sketching and reviewing a demo](tessera.md#sketching-and-reviewing-a-demo) names the place for a Tessera slice. The owner's glance never blocks the build: when the owner is away, build against the sketch, and the owner approves or redirects it when reviewing the work.

1. Write the goal in one sentence, for yourself and the owner, not for the screen: who is doing what, and what they need to see ("someone arranging an editor window, watching how wide each pane ends up").
2. Lay out the page: which of head, headline numbers, tabs, view, and foot the screen needs, and what the one view shows. Most small screens are a view and a key row.
3. List the interactions, and name the primary action if there is one. Prefer one control that drives the subject through all its states (dragging a window edge, stepping a value) over a key per variant. For each interaction write the key and what visibly changes where.
4. List the states: for every interaction its extremes (the minimum, the maximum, and the absent case: zero size, nothing selected, a value that no longer fits), and for every view that loads or can fail its loading, empty, and failed states. These are drawn, not listed; "states not drawn" is only for states nothing can reach, because the extremes are where first builds fail.
5. Draw the smallest viewport first, then the largest, as `wireframe WxH` fences at the real sizes, with real content. Where the screen shows computed values (sizes, totals, positions), take them from the rules the toolkit documents and compute them (a throwaway script is fine), so the sketch's numbers can become the tests' expected values; if you cannot, mark them approximate and take the exact ones from the build.
6. Add a styled grid for each wireframe that carries emphasis: which cells are the subject, which recede, which are structure, which carry a tone, which mark selection and focus.
7. Write the eye path: the first three things the eye lands on, in order, by region and cell (`r1 c17`). The subject must be first.
8. Write the interaction table. Every "where" must be the subject, the region the eye is on, or the control the key is drawn in; a "where" in a status line elsewhere is a design bug.
9. Run the checklist below against the sketch, then record it.

Output:

````markdown
## Sketch: NAME

Goal: one sentence.

### mobile (40 columns, natural height)

```wireframe 40x7 id=mobile
...
```

(styled grid)

Eye path: 1. r1 c17 the time left; 2. r2 what it belongs to; 3. r4 the keys.

### desktop (80x24)

(wireframe, styled grid, eye path)

### States and extremes

(a wireframe per interaction extreme: minimum, maximum, absent; and per view state that can occur: loading, empty, failed)

| Key | What changes | Where |
| --- | --- | --- |
| `space` | the time stops; `paused` replaces the round | the time, r1, and the line under it, r2 |

States not drawn: none (or the states nothing reaches, and why).
````

## Review mode

Run after the screen is built, on the built screen, and before the work is handed off for review, so the findings are fixed or listed when a reviewer first sees it. Inputs: the sketch, the screen at every viewport, the screen after each interaction, at each extreme, and in each state, the styles, and a picture of the real terminal when one is available.

1. **Glance test.** Look at the shot for a moment, cover the key row, and write down what you are looking at and the three things the eye lands on, in order. Compare with the sketch's goal and eye path. If you cannot name the subject from the screen alone, that is the first finding. Weight and colour decide the eye path, and text cannot fully show them: confirm it on a picture when one exists, and say so when none does.
2. **Interaction test.** For each row of the interaction table, compare the screen before and after the key, and at each extreme. Which cells changed? Are they the subject or the control, and is the change large enough to notice without comparing row by row? A key whose only visible effect is in a status line, or that has none, is a finding. So is a destructive key that acts without asking.
3. **State test.** Put the view in each state it can reach (loading, empty, failed) and look at each. Is it drawn in the view's place, does it say what is happening and which key helps, and did the rest of the screen stay put?
4. **Colour test.** Read the styles with colour removed. Does every distinction still hold through bold, dim, reverse, underline, position, or a glyph? Are selection and focus still told apart? Then, with colour: does each colour report a state, and does the screen read on a light and on a dark background?
5. **Viewport test.** At the smallest size, is anything clipped mid-word that is not the point of the screen, or does chrome crowd out the subject? At the largest, is the space used for the subject?
6. **Checklist pass.**
7. **Report**, ranked:
   - **Blocker:** the subject cannot be named from the screen; an interaction has no visible effect where it acts; a destructive action acts without asking; something reads as a bug (an overlap that looks like a typo, a focus nobody can see, a thing that vanished without trace).
   - **Major:** the eye lands on chrome first; state narrated instead of shown; keys not tied to what they act on; meaning carried by colour alone; filler instead of real content; a state the view can reach that nobody drew; more than one primary action; a frame round a frame, or round the only thing on screen.
   - **Minor:** weight, spacing, wording, density.

   Each finding gives the evidence (the viewport, the rows and columns, the before and after), the rule it breaks, and the change, as a wireframe fragment when it is not obvious. Judge the screen, not the code; when the cause is in the toolkit rather than the screen, say so.

## Checklist

- [ ] The subject can be named from the screen in a few seconds, and it is the loudest thing on it; chrome is the quietest ink.
- [ ] Reading downwards there is a head that reports, or none; four headline numbers or fewer; tabs once there are three views; a single view across the width; questions and keys at the foot.
- [ ] Only panes where one drives the other sit side by side, with one line between them.
- [ ] Each frame holds one object and names it in its border; no frame holds a table that fills the view, the head, or another frame.
- [ ] Space, bounds, focus, and selection that matter are drawn, and sizes are shown as numbers.
- [ ] Colour appears only as a state's tone, on a word or a mark; every distinction survives monochrome; no literal colours; one accent.
- [ ] Selection and focus use different attributes.
- [ ] Like things share one shape and differ where they really differ.
- [ ] Each table has one stretching column, its main text; numbers align right with their units; long paths are cut in the middle.
- [ ] Every interaction changes something visible where it acts; no state lives only in a status line; nothing that happens constantly animates.
- [ ] The screen offers one primary action at most, aimed at the selection, with its key; anything destructive asks where it stands, `esc` cancelling and `⏎` confirming.
- [ ] Every action has a key and the key shows: inside its control (key letters underlined), or in one quiet key row for the focused thing, the key bolder than its description.
- [ ] Each `esc` undoes one layer, and the selection survives it.
- [ ] Loading, empty, failed, and done are each drawn in the view's place; zero-size and absent things stay named.
- [ ] The smallest viewport drops whole things (or cuts honestly where the cut is the point); the largest uses its space for the subject.
- [ ] Content is real; names are words, not code; labels are sentence case and actions are verbs.
- [ ] Components the toolkit has are used as they are, not redrawn.
