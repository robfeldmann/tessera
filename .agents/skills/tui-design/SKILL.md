---
name: tui-design
description: Design terminal applications that are useful, look good, and work well, so that what a screen shows, what state it is in, and what the keys do are obvious without explanatory text. Use before building or changing a screen of a TUI (an app, an example, or a Tessera demo) to sketch it, after building to review it from `tessera shot` output, styled grids, or screenshots, or when a screen feels ugly, unclear, or awkward to use.
version: 0.4.0
---

# TUI design

A terminal application is intuitive when someone who has never seen it can say, in a few seconds and without reading a sentence of explanation, what they are looking at, what state it is in, and what they can do next, and when doing it then feels direct. Good TUIs get there by drawing, not by describing: the screen reads from the top, the thing the user is working on is the most prominent thing on it, its invisible parts are made visible, state changes where the eye already is, and the keys sit beside what they act on. A title line, a "what to watch" sentence, or a bolted-on key list never repairs a screen that fails at this; it adds one more thing to read.

The look that results is quiet. Most of the screen is the terminal's default ink, one thing is bold, lines appear only where two things meet, colour appears only where it reports a state, every key that works is on screen, and every state the screen can be in has been drawn.

This skill has two modes. **Sketch** runs before a screen is built and produces a wireframe the owner can take in at a glance. **Review** runs after and judges the built screen against the sketch and the checklist. This file holds the rules in brief and each mode's steps; the detail is in the files beside it, listed under [References](#references). Read one when a rule or a step sends you to it.

## The rules

1. **Read from the top.** A screen says what it is and how it is doing, then where you can go, then shows the one thing being worked on; questions and keys stay at the bottom. ([Screen structure](rules-layout.md#screen-structure))
2. **One subject, and it is the loudest thing.** Emphasis is weight, and chrome gets the least. ([The subject](rules-layout.md#the-subject))
3. **Draw what is invisible.** Space, bounds, and shares are drawn and labelled with their measured value. ([Draw what is invisible](rules-layout.md#draw-what-is-invisible))
4. **Frames are for objects.** A frame holds one thing and names it; the screen already frames the rest. ([Frames](rules-layout.md#frames))
5. **Colour reports state, and nothing else.** A word or a mark says it first, so it survives monochrome. ([Colour](rules-layout.md#colour))
6. **Columns line up.** Like things share one shape, one column takes the spare width, and numbers align right. ([Columns](rules-layout.md#columns))
7. **State changes where the eye already is,** never in a sentence somewhere else. ([State](rules-behaviour.md#state))
8. **One primary action, on the selection.** A destructive one asks first, in place. ([Actions](rules-behaviour.md#actions))
9. **Every key shows, beside what it acts on,** and means what it means elsewhere. ([Keys](rules-behaviour.md#keys))
10. **Draw all four states of a view:** loading, empty, failed, and done, each where the view itself stands. ([The four states](rules-behaviour.md#the-four-states))
11. **Fit the viewport by dropping whole things,** least important first. ([Viewport](rules-behaviour.md#viewport))
12. **Real content, plain words.** ([Content](rules-behaviour.md#content))
13. **A component before cells of your own.** ([Components](rules-behaviour.md#components))

## References

| File | Holds | Read it |
| --- | --- | --- |
| [rules-layout.md](rules-layout.md) | Rules 1 to 6 in full, with wireframes: screen structure, the subject, what is invisible, frames, colour, columns | When laying out a screen or placing its weight and colour, and when a finding cites one of these rules |
| [rules-behaviour.md](rules-behaviour.md) | Rules 7 to 13 in full, with wireframes: state, actions, keys, the four states, the viewport, content, components | When listing a screen's interactions and states or fitting it to a size, and when a finding cites one of these rules |
| [what-to-draw.md](what-to-draw.md) | A table: for each thing a screen shows, what to draw and what not to | To look up one thing without reading a rule's section |
| [sketch-and-review.md](sketch-and-review.md) | Both modes in full, the sketch's output template, the review's report ranks, and the checklist | Before sketching and before reviewing |
| [tessera.md](tessera.md) | The wireframe dialect and the roles, what Tessera draws today, stand-ins, demos as worked applications, and the `tessera` commands for a review | For every screen built with Tessera, and for every demo |

Wireframes in these files use Tessera's catalog dialect: a `wireframe WxH` fence holds exactly the screen's cells, and a styled grid below it gives each cell a role (`primary`, `secondary`, `border`, `accent`, `focus`, …) or an attribute (`bold`, `dim`, `underline`, `reverse`).

## Sketch mode

Run before a screen is built. Read [Sketch mode](sketch-and-review.md#sketch-mode) first: it gives each step in full and the output template. For a Tessera screen, [tessera.md](tessera.md) gives the viewports, what can be drawn today, and where a demo's sketch is recorded.

To redesign a screen, sketch it from what it must do, without starting from the existing screen: starting over produces better designs than improving what is there.

1. Write the goal in one sentence: who is doing what, and what they need to see.
2. Lay out the page: which of head, headline numbers, tabs, view, and foot the screen needs. ([Screen structure](rules-layout.md#screen-structure))
3. List the interactions, each with its key and what visibly changes where, and name the primary action if there is one. ([Actions](rules-behaviour.md#actions), [Keys](rules-behaviour.md#keys))
4. List the states: every interaction's extremes, and the loading, empty, and failed states of every view that loads or can fail. ([The four states](rules-behaviour.md#the-four-states))
5. Draw the smallest viewport first, then the largest, at the real sizes, with real content and computed values. ([Viewport](rules-behaviour.md#viewport), [Content](rules-behaviour.md#content))
6. Add a styled grid for each wireframe that carries emphasis. ([The subject](rules-layout.md#the-subject), [Colour](rules-layout.md#colour))
7. Write the eye path: the first three things the eye lands on. The subject must be first.
8. Write the interaction table: each change shows on the subject, where the eye is, or in the control the key is drawn in. ([State](rules-behaviour.md#state))
9. Run the [checklist](sketch-and-review.md#checklist) against the sketch, then record it where the work is reviewed.

## Review mode

Run on the built screen, before the work is handed off for review. Read [Review mode](sketch-and-review.md#review-mode) first: it gives the inputs, each test in full, and what makes a finding a blocker, major, or minor. For a Tessera screen, [Reviewing with the `tessera` commands](tessera.md#reviewing-with-the-tessera-commands) says how to get the shots and the styles.

1. **Glance test.** Cover the key row; name the subject and the three things the eye lands on; compare with the sketch.
2. **Interaction test.** Compare the screen before and after each key, and at each extreme.
3. **State test.** Look at each state the view can reach: loading, empty, failed.
4. **Colour test.** Read the styles with colour removed, then with it.
5. **Viewport test.** Look at the smallest size and the largest.
6. **Checklist pass,** with the [checklist](sketch-and-review.md#checklist).
7. **Report** the findings, ranked, each with its evidence, the rule it breaks, and the change.

## Sources

- [Intuitive TUI design](../../../docs/research/intuitive-tui-design.md): the terminal applications the rules were drawn from, what Tessera's first demos got wrong, a blind trial of the skill, and what was taken from Tern's guide, adapted to cells, or left out.
- [Designing Views](https://docs.stencil.so/tern/guides/design.html), the design guide for Tern's native views: the source of the page structure, the one primary action, the four states, the table and colour rules, and the form of the What to draw table.
