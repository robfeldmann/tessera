# ``TesseraWidgets/Pagination``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "pagination-card", alt: "The words 21 to 30 of 148 visitors, and two arrows.")
}

The way through a long collection, one page at a time.

## Overview

![The words 21 to 30 of 148 visitors, with arrows to the page before and after.](pagination-range)

A pagination says which items are on screen and turns the page. Your app shows the items:
the pagination takes a binding to the page, counted from 1, and writes the page a person
asks for.

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "range")

It is one stop of the Tab order. The left and right arrows turn the page, Home and End go to
the first and the last, and a click on an arrow turns to it.

Give it `total` and `pageSize`, and it counts the pages and writes the range, with `noun`
for what is counted. `pages` gives the number of pages outright. With neither, it reads
`Page 4` and always offers a next page. A page outside the pages shows as the nearest one.

### List the page numbers

![Numbered pages between two arrows: 1, dots, 8, 9 marked as current, 10, dots, 26.](pagination-pages)

`paginationStyle(.pages)` lists the numbers, at most seven, with `…` for the ones skipped:

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "pages")

### Load more instead

![A line above a button reading Show 20 more sightings, and 25 left.](pagination-more)

At the foot of a list that grows, `more(_:)` shows a button for the next items in place of
page numbers. Answer it with `onMore(_:)`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "more")

When nothing is left it says so. If the button had focus, those words keep it until you
move on:

![A line above the words All 45 sightings shown, marked as focused.](pagination-done)

While the items are on their way, `loading(_:)` shows a spinner, and the button asks for
nothing.

### Read it only

A pagination given a plain page with no `onChange(_:)`, or a `.constant` binding, shows
where it is and takes no focus, key, or press. The button of `more(_:)` asks for items,
not for a page: with `onMore(_:)` it works beside a `.constant` binding too. Inside
`disabled()` a pagination takes none of these; it is not drawn dimmed.

## Topics

### Creating a pagination

- ``init(page:pages:total:pageSize:noun:)-(Int?,_,_,_,_)``
- ``init(page:pages:total:pageSize:noun:)-(Binding<Int>,_,_,_,_)``

### Loading and answering

- ``onChange(_:)``
- ``more(_:)``
- ``onMore(_:)``
- ``loading(_:)``

### Changing its look

- ``TesseraCore/View/paginationStyle(_:)``
- ``PaginationStyle``
