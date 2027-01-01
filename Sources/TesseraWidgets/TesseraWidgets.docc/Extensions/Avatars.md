# ``TesseraWidgets/Avatars``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "avatars-card", alt: "Two rows of touching initialed tiles, the second ending in a count of three more.")
}

Several avatars side by side as one group.

## Overview

![Three touching tiles followed by the words on the otters, and below them three tiles, a +3 tile and the word keepers.](avatars-stack)

Use `Avatars` for who is in a group, such as everyone looking after the otters. Give it the avatars, front first, and a `label` that names the group:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AvatarViews", slice: "stack")

With `max`, the group shows that many and then says how many are left, grouped as in `+1,203`. When only one would be left, it shows that avatar instead, which takes no more room. The words come from `Wording.avatars`.

A group draws no status marks, and draws every tile at the group's size, set with ``controlSize(_:)``. Where there is too little room, the label is cut first and then the tiles.

## Topics

### Creating a group

- ``init(_:max:label:)``

### Changing its look

- ``controlSize(_:)``
