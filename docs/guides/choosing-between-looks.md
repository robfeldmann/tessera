---
type: guide
description: How an undecided look of a kind becomes a page of the looks program, how the owner picks between its two drawings, and how a pick is applied
---

# Choosing between looks

The `looks` program settles a visual choice by drawing it twice. Each open look is real kind code behind one switch, `KindLooks` in `Sources/TesseraWidgets/Shared/KindLooks.swift`, and the program (`Examples/Sources/DemoSupport/Looks/`) gives it a page: one sentence, then `A · as drawn` over `B · alternative`, both drawn by the kind itself on the same data at the width of the terminal. The owner presses `a` or `b`, and the pick is saved as he goes.

## When to use it

Use it when a design page leaves a look undecided, the owner will see the result, and two drawings on the same data settle it faster than a paragraph would: a mark or none, a fill, a gap, a glyph, an order. Do not use it for API shape, naming, scope, or behaviour; those are decisions to ask in prose. A question that only shows at one size or in one colour mode still fits, as long as the page draws that case.

## Adding a question

1. **The enum.** In `KindLooks.swift`, add `@_spi(Looks) public enum <Kind><Question>: KindLook` with two cases. The first case is the look the design page draws; the second is the alternative. The order is the meaning: `.drawn` and `.alternative` read it.
2. **The property.** Add `public var <kind><Question>: <Kind><Question> = .drawn` to `KindLooks`, with a one-line comment saying what it decides. The property's name is the question's id.
3. **The branch.** In the kind, read `environment.kindLooks.<kind><Question>` at the one place the two looks differ and draw one or the other. Nothing else in the kind changes.
4. **The page.** Add a `LooksPage` to `LooksPages+<Kind>.swift` (and the kind's line to `LooksPages.all` if it is the kind's first open look) with the id, the key path, the kind, a title of about 26 characters, and a sentence. The sample builds the kind and nothing else, on data where the difference shows.
5. **The sentence.** Write it for a reader who has never seen the design page: what A does, then what B does, in plain words, with no role or token names unless the question is about them. "Without colour, a warning value stays bold like the rest, or gets a mark before it."
6. **The mode.** If the looks differ only without colour or only in ASCII, pass `drawing: .noColor` or `.ascii`; the page starts there and says so. If they differ in more than one mode, pass `showsModes: true` so `c` cycles them.
7. **The case.** Give the sample data that shows the case where the looks differ (a width, a cut, a tone), at 40 columns as well as 80. Where the design page draws that case, use its data, so the page and the program show the same thing.

`swift test --package-path Examples --filter Looks` then checks that the id names exactly the property the key path changes, that the title fits the list of picks at 40 columns, and that A and B draw differently at 80 and 40 columns. `mise run dev:shot looks/<kebab-case id> 40x30` shows the page as the owner's phone does.

## How the owner runs it

`mise run dev:launch looks` opens the first open look. `a` and `b` pick and turn to the next page, whose bottom block says what was picked until the next key; `p` goes back, `u` clears a pick, space turns the page, `c` cycles colour, no colour and ASCII where that matters, `j` and `k` scroll a page taller than the screen, and `q` quits. The last page lists every question with its pick. Every pick is written at once to `~/.local/state/tessera/looks-picks.json`, or to the file `TESSERA_LOOKS_PICKS` names, so quitting loses nothing and a relaunch starts where the picks left off. With no open look the program says so.

## Applying the picks

The picks file is `{"picks": {"<id>": "a" | "b"}, "updated": "<ISO date>"}`. For each id:

1. **The kind.** The picked look becomes the kind's only drawing: keep that branch's code, delete the other and the read of `kindLooks`.
2. **The switch.** Delete the property from `KindLooks`, the enum, and the page from `LooksPages+<Kind>.swift`; delete the file and its line in `LooksPages.all` when it was the kind's last page (with no open look left, `all` is `[]`). No test or golden of the program changes: its own tests and scenarios turn `LooksTestPages`.
3. **The design page.** On `docs/design/kinds/<kind>.md`, redraw the wireframe fences and the prose that describes the look where B was picked, and remove the question's entry under Open questions.
4. **The goldens.** Re-record what the kind draws: in `Examples`, `TESSERA_RECORD_GOLDENS=1 swift test --only-use-versions-from-resolved-file --filter GoldenTests` for the catalogue (as [Adding a catalogue page](adding-a-catalogue-page.md#goldens) says), and `mise run dev:run <scenario> --record` for each scenario whose shots moved, then run both again without recording and review the changed files.

Leave a question open, and its page in place, when the owner has not picked it.

## What makes a page work

The owner's verdict on the program, kept as the rules for a page:

- **The same data twice.** A and B differ only in the look; anything else that differs is noise he has to discount.
- **A is always what the design page draws.** He never has to remember which side is the proposal.
- **One sentence.** If the difference needs a paragraph, the question is not visual, or the sample does not show it.
- **It fits 40 columns.** He reads the program on a phone, so a page, its title in the list of picks, and its sample must read at 40 columns without a word cut.
- **Picks saved as he goes,** and a last page that lists them all, so a session can stop anywhere.
