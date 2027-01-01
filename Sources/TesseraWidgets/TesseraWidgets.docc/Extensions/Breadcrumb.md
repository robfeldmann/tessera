# ``TesseraWidgets/Breadcrumb``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "breadcrumb-card", alt: "The path Zoo, Aviary, Barn owl, with chevrons between.")
}

The path to where a person is, the current place last.

## Overview

![The path Zoo, Aviary, Barn owl above the words Looking at Barn owl, with Aviary marked as focused.](breadcrumb-path)

A breadcrumb shows the places above the current one and goes back to them. Give it a crumb
for each place, root first, and answer `onSelect(_:)` with the shorter path:

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "path")

The trail is one stop of the Tab order, and starts on the nearest parent. The left and
right arrows move along the parents, and Enter, Space, or a click goes to one. A key held down goes up one step. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

![The path Zoo, Aviary above the words Looking at Aviary.](breadcrumb-up)

### Fold a long trail

![The path Zoo, a mark of three dots, Owls, Barn owl.](breadcrumb-fold)

A trail with no room for every crumb folds the ones in the middle behind a mark, and
pressing the mark opens a menu of them. `max(_:)` folds sooner:

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "fold")

### Write it as a file path

![The path records, 2026, owls.md, with slashes between.](breadcrumb-filepath)

`breadcrumbStyle(.path)` puts a slash between the crumbs and drops their icons. Its mark
opens no menu.

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "filepath")

### Walk up to the start

A focused trail walked up to its first crumb keeps the focus and shows it there, until you
move on.

### Read it only

A trail without `onSelect(_:)` only says where the person is. It takes no focus, key, or
press, it adds nothing to the key legend, and its fold does not open.

### Disable a trail

Inside `disabled()` a trail takes no focus, key, or press. It is not drawn dimmed.

## Topics

### Creating a breadcrumb

- ``init(_:)``
- ``BreadcrumbItem``

### Choosing and folding

- ``onSelect(_:)``
- ``max(_:)``

### Changing its look

- ``TesseraCore/View/breadcrumbStyle(_:)``
- ``BreadcrumbStyle``
