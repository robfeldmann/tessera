# ``TesseraWidgets/Carousel``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "carousel-card", alt: "A framed slide about owls, the edge of the next one, and the count 1 of 2.")
}

Views shown one at a time, each as a slide.

## Overview

![A framed slide reading The owls wake at dusk, the edge of the next slide, and under them Owls, 1 of 3, and two arrows.](carousel-slides)

A carousel suits a few things of one kind that are looked at one by one, such as
screenshots. Give it a binding to the slide shown, counted from 0, and a view for each
slide:

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "slides")

It is one stop of the Tab order. The left and right arrows move one slide, Home and End go
to the first and the last, and a click on an arrow or on the slide peeking in, or one
horizontal swipe, moves too. The ends stop, unless `loop(_:)` is on.

![The next slide, about otters, under it Otters and 2 of 3.](carousel-next)

Every slide is as tall as the others, 11 rows unless `slideHeight(lines:)` says another
number, so a move never shifts what is under it. A slide stands in a frame; a picture fills
its slide, and a card keeps its own frame. `help(_:)` names a slide, or else its title or
alternative text does.

### Put an arrow on each side

![A framed slide with an arrow on each side and three dots under it, the second filled.](carousel-arrows)

`carouselStyle(.arrows)` marks the place with a dot for each slide:

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "arrows")

### Show the names of the slides

![A framed slide over the names Monday, Tuesday, and Friday, Tuesday marked.](carousel-strip)

`carouselStyle(.strip)` puts a named tile under the slide for each one, and numbers the
tiles when the names do not fit:

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "strip")

### Read it only

A carousel given a plain index with no `onChange(_:)`, or a `.constant` binding, takes no
focus, key, or press and draws no arrows. Inside `disabled()` it takes none either; it is
not drawn dimmed.

## Topics

### Creating a carousel

- ``init(index:content:)-(Int?,_)``
- ``init(index:content:)-(Binding<Int>,_)``

### Sizing and answering

- ``slideHeight(lines:)``
- ``loop(_:)``
- ``onChange(_:)``

### Changing its look

- ``TesseraCore/View/carouselStyle(_:)``
- ``CarouselStyle``
