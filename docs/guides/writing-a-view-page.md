---
type: guide
description: Writing a view's DocC page, with compiled samples and pictures
---

# Writing a view's page

Every public view gets a DocC page that shows it, says when to use it, and shows the code that draws each picture. This guide is the process for writing one, and for changing one when its view changes. The model is Point-Free's catalogs: say why before what, one idea at a time, with code a reader can copy.

[`Box`](../../Sources/TesseraLayout/TesseraLayout.docc/Extensions/Box.md) and [`Flex`](../../Sources/TesseraLayout/TesseraLayout.docc/Extensions/Flex.md) are good pages to copy from.

## What gets a page

- A public view a reader places in a `body`, such as `Box` or `ScrollView`.
- Not the types that only make the view builder work, such as `TupleView` and `ConditionalView`. Their doc comments are enough.
- Not a kind that is still `@_spi(Kinds)`. DocC leaves SPI out, so a page for one shows nothing. Write its page in the change that makes it public, starting from its page in the [design catalog](../design.md).
- A modifier gets a page of its own only when it takes more than a sentence or two to explain. Otherwise it is listed under the views it goes with.

## How it fits together

| Piece                | Where                                                       | What keeps it right                             |
| -------------------- | ----------------------------------------------------------- | ----------------------------------------------- |
| The page             | `Sources/<Module>/<Module>.docc/Extensions/<View>.md`       | `mise run docs:lint` fails on a broken link     |
| The samples          | `Snippets/<Module>/<Name>.swift`                            | `swift build` compiles them                     |
| The code on the page | `@Snippet`, copied from the sample by DocC                  | Nothing to keep in step                         |
| The pictures         | `<Module>.docc/Resources/Pictures/`, drawn from the samples | `mise run docs:pictures --check`, which CI runs |

Nothing checks the words, or code typed into a page or a doc comment between code fences. Read those against the pictures.

## 1. Find out what the view does

Read its source, its doc comment, and its page in the design catalog. Then draw it before you describe it, because the three can disagree with what is on screen. The catalog can describe parts that are not built yet, and a doc comment's example may never have been run. Document what the code does, and report the difference.

Try the cases a reader will meet: no content, several children, too little room, too much room, and a view inside another. Look for what would surprise someone who knows SwiftUI.

## 2. Write the samples

A sample is one or more small views between `// snippet.<name>` and `// snippet.end`, in a file that registers each view with the harness. Copy the shape of [`StackViews.swift`](../../Snippets/TesseraLayout/StackViews.swift).

- **Tell the same story.** Every sample is a piece of one app: a keeper's reminders at a small menagerie, home to the animals of the module icons. Keep it light, and let the joke be in the text of the views and not in the explanation.
- **Show one thing.** Cut whatever the section is not about. Nest a second view only when the point needs it.
- **Name each view** for what it is in the story, such as `FeedingTime`, and not `Example1`.
- **Write `[x]` and `[ ]`** and not Unicode marks in plain text, which has no ASCII form to fall back to.
- **Fit the picture.** Register the smallest size that holds the view. Past about 45 columns the text gets small on a phone.
- **Group views** that belong together in one file. SwiftPM links a program for each file, so a file for each view would slow every build.

## 3. Draw the pictures

```sh
mise run docs:pictures            # every sample
mise run docs:pictures BoxViews   # one file
```

Each picture is drawn for light and dark pages, and DocC picks between them. The pictures use the gallery's Miniwinter themes. Look at every picture that changed, in both.

**Color** is for when color is the point: a red title because something is overdue. A picture that is about layout has none.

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

## 4. Write the page

```markdown
# ``TesseraLayout/Box``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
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

- **Start with the picture**, then when to use the view, then the simplest code.
- **Give each section one task**, and name it for the task: "Choose a border" and not "Border styles".
- **Say what happens when space runs out.** In a terminal it does.
- **Say what surprises people**, with numbers from the picture where they help, as `Flex` does for `fill`.
- **Describe every picture** in its alternative text. Say what it shows, and any color or shape the point depends on.
- **Use plain words.** "What is left over" and not "the positive remainder". Precise rules belong in the design catalog.
- **Keep the doc comment in the source** short and correct. The page replaces it on the site, but Xcode's Quick Help still shows it.
- **Document each initializer and case** in the source. The page only lists them.

`override` makes the page replace the doc comment. Without it, DocC puts the page's text after the comment.

### Topics

List the initializers first, then the types that configure the view, then **Related modifiers**: the few a reader is likely to want next, and not every modifier that works. They also appear under the view in the sidebar.

Topics cannot form a loop. If `HStack` lists `Spacer`, then `Spacer` cannot list `HStack`; link one of them from the text.

A modifier links only from the pages of the module that declares it. Elsewhere, write its name as code, as the `Box` page does for `scrollIndicatorPlacement(.border)`.

Add the view to a group in `<Module>.md`, the module's landing page, so it does not fall into DocC's default list.

## 5. Check it

```sh
mise run docs:lint                # links, pictures, and structure
mise run docs:pictures --check    # pictures match the samples
mise run docs:preview             # the site at http://localhost:8000/tessera/documentation/
```

Read the page in the preview, in light and dark, and at the width of a phone. Then ask:

- Would a reader know when to use this view, and when to use another?
- Does every sentence match what the picture shows?
- Does each picture show something the one before it does not?
- Could a section go without losing anything?

When a view changes how it draws, `docs:pictures --check` fails in CI. Redraw the pictures, and read the page again: the text may be wrong too.
