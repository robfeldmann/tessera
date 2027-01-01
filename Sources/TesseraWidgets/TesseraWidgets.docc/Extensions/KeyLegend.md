# ``TesseraWidgets/KeyLegend``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "legend-card", alt: "A reminder, with the keys done, snooze, and quit in a row under it.")
}

A row that names the keys a screen answers to.

## Overview

![Feed the octopus, and under it a dim row: the return key for done, s for snooze, q for quit.](legend-reminder)

People can't guess which keys a program takes. Give each key a label where you declare it, and put a `KeyLegend` on the last row of the screen:

@Snippet(path: "tessera/Snippets/TesseraWidgets/KeyViews", slice: "legend")

You never write the row yourself. The legend reads the keys that work now: those of the focused view and the views around it, then those of the other views on screen. When focus moves or a key is disabled, its row changes with it. After a view copies with `c`, the entry reads `c copied` for as long as its button reads `Copied`.

### Say where Tab leads

Tab moves focus, and no view declares it, so the legend lists it only if you name where it goes. Put `tabStopName(_:)` on each view that takes focus:

![An owl toggle and a supper picker, with a legend that says Tab leads to supper.](legend-tab)

@Snippet(path: "tessera/Snippets/TesseraWidgets/KeyViews", slice: "tabstops")

The entry reads the name of the stop Tab goes to next, so here it says `supper` on the toggle and `owl` on the picker. It's gone while Tab doesn't move focus to a named stop: when the next stop has no name, when there's only one stop, and while the picker's menu is open. A view that holds several stops gives each of them its name, so the entry also shows while focus is already among them. Tab is one of the first entries a narrow row drops.

### Choose what a narrow terminal drops

The legend never wraps, and it never cuts an entry in half. When the row is too narrow it leaves out whole entries, those with the lowest `priority` first. Here is the same reminder in 22 columns:

![The same reminder with only two keys, done and quit.](legend-narrow)

Snoozing can wait, but nobody should have to guess how to quit, so `quit` has the highest priority. Entries with the same priority go together, and `.standard` is the default: if you set no priorities, a legend that is one column short is empty.

A priority is a `KeyLegendPriority`, on a scale from 0 to 1000. Name a level, `.required`, `.high`, `.standard`, or `.low`, or give a number to place your key between two of Tessera's, whose values the type lists.

Under 20 columns the legend draws nothing and takes no row.

### Draw the keys as keycaps

Give the legend the `keycaps` style to set the keys off from their labels with a fill:

![Aviary: the owl is awake. Under it, n for next door and b for back, each key on a filled cap.](legend-keycaps)

@Snippet(path: "tessera/Snippets/TesseraWidgets/KeyViews", slice: "keycaps")

A terminal that can't draw the fill, such as one without color, gets the plain look.

## Topics

### Creating a legend

- ``init()``

### Styling a legend

- ``TesseraCore/View/keyLegendStyle(_:)``
- ``KeyLegendStyle``

### Declaring keys

- ``TesseraCore/View/keyBinding(_:_:label:priority:when:isEnabled:action:)``
- ``KeyBindingScope``
- ``TesseraCore/View/tabStopName(_:)``
