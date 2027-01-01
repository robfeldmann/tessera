# ``TesseraWidgets/Image``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "image-card", alt: "A duck on a pond, drawn in half blocks.")
}

A picture of your own pixels, drawn in terminal cells.

## Overview

![A duck on a pond under a morning sky, drawn in half blocks.](image-picture)

Make a ``Picture`` from pixels your program has: its width, its height, and red, green, blue and alpha for each pixel, row after row. Tessera reads no image files. Give the image the picture and say in words what it shows:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ImageViews", slice: "picture")

The words stand in the box of a picture that is not drawn and are what a reader who cannot see it is told.

### Choose its size

![The same pond at half the size.](image-bounded)

A picture keeps its shape and fills the width it is offered, growing as well as shrinking. Bound it with ``TesseraCore/View/frame(minWidth:maxWidth:minHeight:maxHeight:)``:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ImageViews", slice: "bounded")

Only where no width is offered does a picture take its natural size, a column for each pixel of its width and a row for each two pixels of its height.

### What a terminal shows

A terminal that draws graphics is sent the pixels and shows the picture at its own resolution in the same cells. Any other terminal gets half blocks, two pixels to a cell, one above the other; with color and the ASCII character set, the cells are drawn with `#`. Without color there is no picture: a box of the same size holds the label. A Tern host shows the label only.

## Topics

### Creating an image

- ``init(_:label:)``
- ``Picture``
