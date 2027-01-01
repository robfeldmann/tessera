# ``TesseraWidgets/KeyValueView``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "kv-card", alt: "Three pairs: health good with a green check, weight a little low with a warning sign, and snack apples.")
}

A short list of keys and their values, such as the facts about one record.

## Overview

![Three pairs in two columns: the name Juniper, the species red panda, and the home, the upper branch of the bamboo house.](kv-facts)

Use a `KeyValueView` for the facts about one thing, one ``KeyValueItem`` to a pair:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PairViews", slice: "facts")

The keys share a column, and each value wraps in the column beside its key. Keep the list short: it isn't lazy, so it builds every pair you give it. For a collection that grows, use a ``List``.

### Fit a narrow place

![The same pairs, with each key on its own row and its value under it.](kv-stacked)

When there is no room for a value beside the keys, every value goes under its key. You don't ask for this.

### Mark a value

![A green check before Good, a warning sign before A little low, and apples in bold.](kv-marks)

Give a pair an `icon` and a `tone` to say how it stands. Without an icon, the tone colors the value itself. A value is rich text, so a part of it can be bold:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PairViews", slice: "marks")

### Run the pairs along a line

![Age 4, weight 5 kg, naps 3 today, and keeper Sam, one after another with dots between them, on two rows.](kv-inline)

`keyValueViewStyle(.inline)` sets the pairs side by side and wraps between them, for a line under a title:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PairViews", slice: "inline")

## Topics

### Creating a list

- ``init(_:)``
- ``KeyValueItem``

### Changing its look

- ``TesseraCore/View/keyValueViewStyle(_:)``
- ``KeyValueViewStyle``
