# ``TesseraWidgets/TabBar``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "tabbar-card", alt: "A row of three places, Mammals, Birds, and Fish, with Birds marked.")
}

A row of the places of an app or of a page, one of them current.

## Overview

![A row reading Animals 48, Feeding, and Vet new, Animals marked, above the words The animals page.](tabbar-places)

A tab bar says where a person is and takes them elsewhere. It draws the row and nothing
else: your app draws the page of the current value beside it. Give it a binding to that
value and, for each place, a ``Choice``, which is a `Text` tagged with the value:

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "places")

A click on an entry chooses it. The bar takes no focus: `[` and `]` go to the place before
and after from anywhere on the screen, past the last to the first.

![The same row with Feeding marked, above the words The feeding page.](tabbar-chosen)

To choose a value rather than a place, such as a filter, use a ``Picker`` with
``PickerStyle/segmented``.

### Hang a menu on an entry

![A filled row reading Aviary, Burrows, and Stores, the first two with icons and Stores with an open menu of Feed 12 and Straw low.](tabbar-menu)

An entry can have an icon, a count, and a menu of places. An entry with a menu goes nowhere
itself: pressing it opens the menu, where the arrows move, Enter chooses, and Escape
closes. A key held down chooses one place. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "filled")

Entries are built as the views of a stack are, with `if`, `switch`, `for`, and `ForEach`. A
bar draws no heading, so the entries of a ``Section`` stand among the others.

### Change its look

![The same row on a shallow well, Aviary filled solid.](tabbar-filled)

A bar with an icon or a menu is drawn ``TabBarStyle/filled``, and any other
``TabBarStyle/underlined``. `tabBarStyle(_:)` chooses one for the bars under a view.

### Choose with number keys

![A row reading Mammals, Reptiles marked, and More 3.](tabbar-folded)

`keys(.digits)` gives the first nine entries the keys `1` to `9`, and
``TabBarKeys/none`` gives the bar no key at all. Two bars on one screen take the same keys,
so give one of them others.

Entries there is no room for fold into a `More` entry, which opens a menu of them. The
current entry stays in the row.

@Snippet(path: "tessera/Snippets/TesseraWidgets/BarViews", slice: "folded")

### Choosing without a binding

A bar given a plain value changes only when your app answers `onSelect(_:)` with a new one.
A bar over a `.constant` binding shows its selection and takes no key or press. Inside
`disabled()` a bar takes no key or press either; it is not drawn dimmed.

## Topics

### Creating a tab bar

- ``init(selection:tabs:)-(Value?,_)``
- ``init(selection:tabs:)-(Binding<Value>,_)``
- ``init(selection:tabs:)-(Binding<Value?>,_)``
- ``Choice``
- ``ChoiceBuilder``

### Choosing

- ``onSelect(_:)``
- ``keys(_:)``
- ``TabBarKeys``

### Changing its look

- ``TesseraCore/View/tabBarStyle(_:)``
- ``TabBarStyle``
