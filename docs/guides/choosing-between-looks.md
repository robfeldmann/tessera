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
4. **The open question.** On `docs/design/kinds/<kind>.md`, add an entry to `## Open questions` (the page's last section; start it if the page has none), written as a bold name, the case and its data in a sentence, the look as drawn in a `text` fence, then the alternative in a sentence and in a `text` fence of its own on the same data. The page's wireframe fences keep the look as drawn; applying the picks redraws them from this entry.
5. **The page.** `Examples/` draws it, so the kind has to be [public](adding-a-kind.md#access). Add a `LooksPage` to `LooksPages+<Kind>.swift` in `Examples/Sources/DemoSupport/Looks/` with the id, the key path, the kind, a title of about 26 characters, and a sentence. The sample builds the kind and nothing else, on data where the difference shows. For the kind's first open look, create the file, holding `extension LooksPages { static let <kind>Pages: [LooksPage] = [...] }` and nothing else, under `@_spi(Looks) import TesseraWidgets` (and `import Tessera` when the sample needs it), and add `<kind>Pages` to `LooksPages.all` in `LooksPage.swift`, where the kinds stand in alphabetical order.
6. **The sentence.** Write it for a reader who has never seen the design page: what A does, then what B does, in plain words, with no role or token names unless the question is about them. "Without colour, a warning value stays bold like the rest, or gets a mark before it."
7. **The mode.** If the looks differ only without colour or only in ASCII, pass `drawing: .noColor` or `.ascii`; the page starts there and says so. If they differ in more than one mode, pass `showsModes: true` so `c` cycles them.
8. **The case.** Give the sample data that shows the case where the looks differ (a width, a cut, a tone), at 40 columns as well as 80. Where the design page draws that case, use its data, so the page and the program show the same thing.
9. **The tests.** Add `Tests/TesseraWidgetsTests/<Area>/<Kind>LooksTests.swift`, beside the kind's own tests (`Stats/StatsTests.swift` for `stats`): it draws the kind under `.environment(\.kindLooks, looks)` with the property set to `.alternative`, pins that drawing of the case with an inline snapshot, and checks that the two looks draw alike where the alternative should change nothing. The look as drawn must not move: the kind's own tests and the catalogue's goldens pass without recording.

Then run the checks. `swift test --package-path Examples --only-use-versions-from-resolved-file --filter Looks` checks that the id names exactly the property the key path changes, that the title fits the list of picks at 40 columns, and that A and B draw differently at 80 and 40 columns. `swift test --only-use-versions-from-resolved-file --filter <Kind>` runs the kind's tests in the root package, the new file's among them, and `swift test --package-path Examples --only-use-versions-from-resolved-file --filter GoldenTests` its catalogue goldens. `mise run dev:shot looks/<kebab-case id> 40x30` shows the page as the owner's phone does. A scenario that opens one of these pages asserts with `expect` and takes no `shot`: the footer counts every open question, so a picture of the whole screen would move with each one added or picked.

## How the owner runs it

`mise run dev:launch looks` opens the first open look. `a` and `b` pick and turn to the next page, whose bottom block says what was picked until the next key; `p` goes back, `u` clears a pick, space turns the page, `c` cycles colour, no colour and ASCII where that matters, `j` and `k`, the arrow keys, Page Up and Page Down, Home and End, or the mouse wheel scroll a page taller than the screen, and `q` quits. The samples are inert: they take no focus, key or click, so a sample list or tree never takes these keys. The last page lists every question with its pick. With no open look the program says so.

Every pick is written at once to `~/.local/state/tessera/looks-picks.json`, or to the file `TESSERA_LOOKS_PICKS` names, so quitting loses nothing and a relaunch starts where the picks left off. A pick that cannot be saved stays in the program, the footer says why in place of the progress line, and the next save that works writes it. A file that exists but cannot be read is never written over: the footer says it is unreadable, and before the first save the program moves it aside to `<name>.unreadable` (`<name>.unreadable-2` when that is taken) and says so.

## Applying the picks

The picks file is `{"picks": {"<id>": "a" | "b"}, "updated": "<ISO date>"}`. For each id:

1. **The kind.** The picked look becomes the kind's only drawing: keep that branch's code, delete the other and the read of `kindLooks`.
2. **The switch.** Delete the property from `KindLooks`, the enum, and the page from `LooksPages+<Kind>.swift`; delete the file and its line in `LooksPages.all` when it was the kind's last page (with no open look left, `all` is `[]`). No test or golden of the program changes: its own tests and scenarios turn `LooksTestPages`.
3. **The tests.** Where A was picked, delete the question's tests from `<Kind>LooksTests.swift`. Where B was picked, move them into the kind's own tests, drawing the kind with no `kindLooks`. Delete the file when no open question of the kind is left in it.
4. **The design page.** On `docs/design/kinds/<kind>.md`, where B was picked, redraw the wireframe fences and the prose that describes the look as the open question's alternative shows it; then remove the question's entry from `## Open questions`, and the section when it is empty.
5. **The goldens.** Re-record what the kind draws, then run each command again without recording and review the changed files:
   - the kind's tests in the root package: `SNAPSHOT_TESTING_RECORD=failed swift test --only-use-versions-from-resolved-file --filter <Kind>` re-records the inline snapshots that moved;
   - the catalogue: `TESSERA_RECORD_GOLDENS=1 swift test --package-path Examples --only-use-versions-from-resolved-file --filter GoldenTests` (as [Adding a catalogue page](adding-a-catalogue-page.md#goldens) says);
   - each scenario whose shots moved: `mise run dev:run Examples/Scenarios/<scenario>.scn --record`.

Leave a question open, and its page in place, when the owner has not picked it.

## What makes a page work

The rules for a page:

- **The same data twice.** A and B differ only in the look; anything else that differs is noise he has to discount.
- **A is always what the design page draws.** He never has to remember which side is the proposal.
- **One sentence.** If the difference needs a paragraph, the question is not visual, or the sample does not show it.
- **It fits 40 columns.** He reads the program on a phone, so a page, its title in the list of picks, and its sample must read at 40 columns without a word cut.
- **Picks saved as he goes,** and a last page that lists them all, so a session can stop anywhere.
