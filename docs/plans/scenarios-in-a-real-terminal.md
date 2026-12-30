---
type: plan
stage: proposed
created: 2026-12-27
order: 44
description: The scenario files that test Tessera's demos also play in the real Ghostty app, checking pictures, selection, the clipboard, and colors.
---

# Scenarios play in a real terminal

`tessera run` plays a scenario against a simulated terminal. With a live mode it plays the same file in the real Ghostty app too, inside a virtual Mac, so that nothing opens on the contributor's screen. It checks what a simulation cannot: that pictures appear and go, that the mouse selects text, that a copy reaches the clipboard, and that colors look as intended. It is for contributors first.

## Steps

- [ ] Screens compare reliably: ten rounds of ten on each of the twelve document and work demos
- [ ] `tessera run --live` plays one scenario in Ghostty and reports like a simulated run
- [ ] Pictures, mouse selection, and the clipboard are checked from the scenario file
- [ ] The whole corpus runs live, and each scenario that is skipped says why
- [ ] One task sets up the virtual Mac, and a guide says when to run the live mode

## Done when

- One command plays the corpus in Ghostty and ends with a pass, a failure with a screenshot, or a reason for each scenario skipped.
- A fault put in on purpose fails: pictures turned off in Ghostty, clipboard writes denied, one wrong color.
- No scenario file has a second version for the live mode.

## Not doing

- A separate command: the owner chose a mode of `tessera run`, so that there is one set of scenarios.
- Reading focus, state, or the view tree from the real terminal: a screenshot cannot show them, so the simulated run checks them.
- Kitty and WezTerm for now. They are wanted later, so what is specific to Ghostty stays behind one seam.
- Running it in the gate: it needs a virtual Mac.

## Approach

Both runs start from the same parsed scenario. The simulated run goes first and turns each locator into cells, so the live run needs only cell positions, keys, and expected cells.

The live run opens Ghostty at the scenario's size in a virtual Mac, finds the size of a cell from a calibration screen, sends real keys and pointer moves from outside through the virtual screen, and compares each cell's background, and whether it holds ink, with the expected grid. A trial on three demos (pictures, selecting words, copying) passed ten rounds of ten, and its controls failed as they should.

A scenario is skipped when it sets its own theme, terminal colors, or ticks of the clock, which a real terminal does not let a test decide.

A newcomer opens `Sources/TesseraHarness/Scenarios/{ScenarioParser,ScenarioPlayer,ScenarioRunner}.swift`, `Sources/TesseraHarness/HarnessCLI.swift`, `scripts/vm.py`, and [Developer tooling](../architecture/developer-tooling.md).

## Step notes

### Screens compare reliably: ten rounds of ten on each of the twelve document and work demos

This decides whether the rest is worth building, so it comes first and may stay a script. Start from the trial's scripts, which the owner has, and commit them with this step. The demos are `Code`, `Diff`, `DocumentView`, `MarkdownView`, `ANSIText`, `Image`, `JSON`, `Attachment`, `Checklist`, `Message`, `Questions`, and `Stacktrace`. Ghostty runs with a fixed font, size, and theme. Compare after the screen has stopped changing, not after a fixed wait. If text cannot be compared, colors and pictures alone may be enough; say so here before going on.

### `tessera run --live` plays one scenario in Ghostty and reports like a simulated run

The part that knows Ghostty (launch arguments, configuration, how to find the window) is one type behind a protocol, so another terminal is a second type.

### One task sets up the virtual Mac, and a guide says when to run the live mode

When to run it: after changes to pictures, the mouse, the clipboard, or keyboard input, and before the owner is asked to try something. The guide also lists what still needs a person: input methods, Terminal.app, Windows Terminal, tmux, and SSH. In each: mouse reporting, a paste into a field and an editor, and which copy and cut keys arrive. In Windows Terminal also a row with joined emoji and a flag, and whether Ctrl-Break ends a hung program.
