---
type: guide
description: Writing a view's DocC page, with compiled samples and pictures
---

# Writing a view's page

Every public view gets a DocC page that shows it, says when to use it, and shows the code that draws each picture. This guide is the process for writing one, and for changing one when its view changes. The model is Point-Free's catalogs: say why before what, one idea at a time, with code a reader can copy.

[`Box`](../../Sources/TesseraLayout/TesseraLayout.docc/Extensions/Box.md) and [`Card`](../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/Card.md) are good pages to copy from, and [`KeyLegend`](../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/KeyLegend.md) is a short one with its [sample](../../Snippets/TesseraWidgets/KeyViews.swift).

A finished page is five changes: the sample, the page, its pictures, a line in the module's landing page and in [`Gallery.md`](../../Sources/Tessera/Tessera.docc/Gallery.md), and the view's line deleted from [`docs-coverage-exceptions.txt`](../../scripts/docs-coverage-exceptions.txt). Then render [View coverage](../design/coverage.md) again with `scripts/view_coverage.py`, which shows what the view still lacks.

## What gets a page

- A public view a reader places in a `body`, such as `Box` or `ScrollView`.
- Not the types that only make the view builder work, such as `TupleView` and `ConditionalView`. Their doc comments are enough.
- Not a kind that is still `package`. DocC leaves it out, so a page for one shows nothing. Write its page in the change that makes it public, starting from its page in the [design catalog](../design.md).
- A modifier gets a page of its own only when it takes more than a sentence or two to explain. Otherwise it is listed under the views it goes with.

## How it fits together

| Piece                | Where                                                              | What keeps it right                                                                 |
| -------------------- | ------------------------------------------------------------------ | ----------------------------------------------------------------------------------- |
| The page             | `Sources/<Module>/<Module>.docc/Extensions/<View>.md`              | `mise run docs:lint` fails on a broken link                                         |
| Its being there      | `scripts/docs-coverage-exceptions.txt` lists the views without one | `docs:lint` fails when a view, an initializer, or a modifier has no place on a page |
| Its card             | `@PageImage` on the page, and a line in `Gallery.md`               | `docs:lint` fails when a view with a page has no card or is not in the gallery      |
| The samples          | `Snippets/<Module>/<Name>.swift`                                   | `swift build` compiles them; `docs:lint` fails on one no page quotes                |
| The code on the page | `@Snippet`, copied from the sample by DocC                         | `docs:lint` fails on code typed into the page                                       |
| The pictures         | `<Module>.docc/Resources/Pictures/`, drawn from the samples        | `mise run docs:pictures --check`, which CI runs                                     |

Nothing checks the words, or code typed into a doc comment. When a picture changed and its page did not, the pull request gets a warning that names the page; reading it is up to you.

## 1. Find out what the view does

Read its source, its doc comment, and its page in the design catalog. Then draw it before you describe it, because the three can disagree with what is on screen. The catalog can describe parts that are not built yet, and a doc comment's example may never have been run. Document what the code does, and report the difference.

Try the cases a reader will meet: no content, several children, too little room, too much room, and a view inside another. Look for what would surprise someone who knows SwiftUI.

## 2. Write the samples

A sample is one or more small views between `// snippet.<name>` and `// snippet.end`, in a file that registers each view with the harness. Copy the shape of [`KeyViews.swift`](../../Snippets/TesseraWidgets/KeyViews.swift): the views first, then the `picture()` and `card()` helpers, then one line for each picture. The part after the last `// snippet.end` is the same in every file.

- **Tell the same story.** Every sample is a piece of one app: a keeper's reminders at a small menagerie, home to the animals of the module icons. Keep it light, and let the joke be in the text of the views and not in the explanation.
- **Show one thing.** Cut whatever the section is not about. Nest a second view only when the point needs it.
- **Name each view** for what it is in the story, such as `FeedingTime`, and not `Example1`.
- **Write `[x]` and `[ ]`** and not Unicode marks in plain text, which has no ASCII form to fall back to.
- **Pass in what changes.** Tessera has no `@State`. An app keeps its state in an `Application`, so a sample takes a value as a `let`, an action as a closure, and a binding as `.constant(...)` where it is registered. Never invent a property wrapper to make a sample look like SwiftUI.
- **Name a picture for its view first**, such as `legend-narrow`. A name has to be the only one across all modules, because the gallery shows pictures of several.
- **Fit the picture.** Register the smallest size that holds the view. Past about 45 columns the text gets small on a phone.
- **Group views** that belong together in one file. SwiftPM links a program for each file, so a file for each view would slow every build.

### The card

Each view also has a small picture for the gallery, `<view>-card`, drawn by `card()` at 40 by 11 cells so that all cards have one shape. The helper centers the view: `card("box-card") { FeedingTime() }`. A view that fills the room it gets, such as one with a `Spacer` or a `Divider`, also needs its size in columns and rows: `card("spacer-card", 34, 4) { Schedule() }`. Without it, the view runs to the edges of the card. Look at the picture to see that the view is in the middle.

Use the sample that is easiest to recognize at a third of its size, which is mostly the first one.

## 3. Draw the pictures

```sh
mise run docs:pictures            # every sample
mise run docs:pictures BoxViews   # one file
```

Each picture is drawn for light and dark pages, and DocC picks between them. The pictures use the gallery's Miniwinter themes. Look at every picture that changed, in both. The script gives each one a margin and rounded corners, so a sample needs no padding of its own; a card is the exception, because its sample already centers the view.

An SVG file is not something every image viewer opens. This turns one into a PNG, on macOS and Linux:

```sh
mise x github:linebender/resvg@0.51.0 -- resvg --zoom 2 legend-reminder.svg /tmp/legend.png
```

It draws text with the fonts of the machine. On a Linux machine without them it warns `No match for ... font-family` and leaves the text out; install DejaVu Sans Mono, in Debian and Ubuntu the package `fonts-dejavu-core`.

**Color** is for when color is the point: a red title because something is overdue. A picture that is about layout has none. Use the terminal's own colors, as in `.foreground(.ansi(.red))`. They follow the theme, so they can be read on a light page and on a dark one; an `rgb` color can be read on only one of them.

**Tabs** show the same view in another kind of terminal. Add one only where the second picture tells the reader something, and say what in the text beside it:

- `Color` and `No color`, when the sample uses color and the reader should see what is left without it. Name the second picture `<name>-mono`.
- `Unicode` and `ASCII`, when the section is about a border, a mark, or another glyph with a fallback. Name the second picture `<name>-ascii`. A box that only holds the example is not a reason.

```markdown
@TabNavigator {
    @Tab("Unicode") {
        ![Three boxes with rounded, heavy, and double borders.](box-borders)
    }
    @Tab("ASCII") {
        ![The same three boxes, whose borders look alike.](box-borders-ascii)
    }
}
```

The script draws a second picture only when a page names it, and stops when it looks the same as the first.

**Pictures of whole apps** come from the apps in `Examples`, by a line in `APPS` in `scripts/docs-pictures.py`: the picture, the app, its size, and the steps to take before it is drawn. They belong on the front page of the documentation, [`TesseraDocs`](../../Sources/TesseraDocs/TesseraDocs.docc/TesseraDocs.md), and not on the page of a view.

### A state that takes input

Some views only make sense once someone has used them: a list that has scrolled, a field with focus, a menu that is open. Register the same view again under another name, and say what the person does first:

```swift
picture("scroll-rest", 34, 6) { Rounds() }
picture("scroll-end", 34, 6, after: ["key End"]) { Rounds() }
```

[`ScrollViews.swift`](../../Snippets/TesseraWidgets/ScrollViews.swift) has the `picture` function that takes `after:`; copy it from there. Both pictures come from one view, so the page quotes its code once.

The steps run in order. Each is a statement of the format that `tessera run` plays:

| Step                       | What the person does                               |
| -------------------------- | -------------------------------------------------- |
| `key End`, `key Tab`       | Presses a key                                      |
| `type "owl"`               | Types text                                         |
| `focus role=field`         | Moves focus to a view                              |
| `click label=Save`         | Clicks a view; `click 4,2` clicks a column and row |
| `wheel down 3 role=scroll` | Turns the wheel over a view                        |
| `wait 2s`                  | Waits, for a view that changes with time           |

The [`tessera` skill](../../.agents/skills/tessera/SKILL.md) lists the rest, and the ways to name a view. Prefer a label or a role to a position, which goes wrong when the layout changes.

- **Make every step count.** One that leaves the screen as it was stops the script, which names the picture and the step; so do steps that end on the screen they began with. Mostly the key has another name, the view does not have focus, or everything fits already.
- **Take the shortest way there**, with the keys a reader would press.
- **Show the view at rest first**, and say in the text what the person did: "After End, the last chore is in sight."
- **Skip a state that looks the same.** If focus moved and nothing on screen shows it, there is nothing to picture.

## 4. Write the page

```markdown
# ``TesseraLayout/Box``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "box-card", alt: "What the card shows.")
}

One sentence that says what the view is.

## Overview

![What the picture shows, for someone who cannot see it.](box-titled)

When to use it, in a sentence or two, leading into the code:

@Snippet(path: "tessera/Snippets/TesseraLayout/BoxViews", slice: "titled")

### Do one thing with it

Text, picture, code.

## Topics

### Creating a box

- ``init(title:border:content:)``

### Related modifiers

- ``TesseraCore/View/border(_:_:)``
```

- **Quote all code** from a sample, however short. `docs:lint` refuses code typed into a view's page, between fences or indented, unless the fence names one of a few other languages, such as `sh` or `text`. A name in a sentence, such as `spacing: 1`, is fine.
- **Start with the picture**, then when to use the view, then the simplest code.
- **Give each section one task**, and name it for the task: "Choose a border" and not "Border styles".
- **Say what happens when space runs out.** In a terminal it does.
- **Say what surprises people**, with numbers from the picture where they help, as `Spacer` does for a gap of a fixed size.
- **Describe every picture** in its alternative text. Say what it shows, and any color or shape the point depends on.
- **Use plain words.** "What is left over" and not "the positive remainder". Precise rules belong in the design catalog.
- **Keep the doc comment in the source** short and correct. The page replaces it on the site, but Xcode's Quick Help still shows it.
- **Document each initializer and case** in the source. The page only lists them.

`override` makes the page replace the doc comment. Without it, DocC puts the page's text after the comment.

### Topics

List the initializers first, then the types that configure the view, then **Related modifiers**: the few a reader is likely to want next, and not every modifier that works. They also appear under the view in the sidebar.

Topics cannot form a loop. If `HStack` lists `Spacer`, then `Spacer` cannot list `HStack`; link one of them from the text.

A page links to the names of its own module. A view or a modifier of another module is a broken link there, so write its name as code, as the `Box` page does for `scrollIndicatorPlacement(.border)`. There are two exceptions:

- A modifier that the module itself adds to `View` links as ``` ``TesseraCore/View/border(_:_:)`` ```, because `View` is declared in `TesseraCore`.
- The front page, the gallery, and the front page of `Tessera` link to other modules: ``` ``/TesseraWidgets/KeyLegend`` ```. On Swift Package Index such a link works only when the target depends on the module, so what links to a module that `Tessera` does not depend on, such as `TesseraHarness`, belongs on the front page.

### Put it on the other pages

- **The module's landing page**, `<Module>.md`: add the view to a group, so it does not fall into DocC's default list.
- **The gallery**, `Gallery.md`: add the view to the group for its task. This is where someone new to Tessera looks first. Start a group when none fits, named for what a person wants to do, such as "Show the keys".
- **The exceptions**, `docs-coverage-exceptions.txt`: delete the view's line. The check fails on a line it does not need. Add one only for something a page leaves out for good, with the reason; the top of the file shows the names.

## 5. Check it

```sh
mise run docs:lint                # links, pictures, structure, and what is missing
mise run docs:pictures --check    # pictures match the samples
hk check <files>                  # formatting, of the files you changed
mise run docs:preview             # the site at http://localhost:8000/tessera/documentation/
```

`docs:lint` and `docs:preview` need a checkout on a local disk. `docs:preview` keeps running until you stop it, so start it in the background if you have one terminal.

Read the page in the preview, in light and dark, and at the width of a phone. If you have no browser, skip the preview, turn each picture into a PNG as in step 3 and look at it, and say in the pull request that nobody has looked at the page itself.

Then ask:

- Would a reader know when to use this view, and when to use another?
- Does every sentence match what the picture shows?
- Does each picture show something the one before it does not?
- Could a section go without losing anything?

A new page needs no line in the changelog, which already says that views have pages with pictures. A change to what a view does needs one.

## When a view changes

A change to how a view draws makes `docs:pictures --check` fail in CI. Run `mise run docs:pictures`, look at each picture that changed, and then read again what was written from the old one:

- its alternative text, on every page that shows it (`rg '\(legend-narrow\)' Sources`)
- the sentences beside it, above all those with a number: a width, a count, what is dropped first
- the card, and the `alt` of its `PageImage`
- the pages of other views that use this one in their samples, whose pictures changed too

`mise run docs:pictures --reread main` names the pages that show a changed picture and were not touched. A page that is still right needs no change.

A new public initializer or method of a view fails `docs:lint` until `mise run quality:api` has written it into `api/<Module>.txt` and the page's Topics list it. A new modifier on `View` fails it until some page names it, as a link or as code. Ask then whether it needs a section too.
