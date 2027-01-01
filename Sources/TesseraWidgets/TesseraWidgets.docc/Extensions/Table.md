# ``TesseraWidgets/Table``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "table-card", alt: "Four animals in rows, with their homes and weights in columns, Owl selected.")
}

Rows of cells in columns under a header, of which a person selects one or picks several.

## Overview

![Otter, Owl, Badger and Hippo, one to a row, under the titles Animal, Home and Weight. Owl is selected, with a bar before it.](table-rows)

Use a table when each thing has several facts that a person compares from row to row. For one line about each, use a ``List``. Give the table your data and a ``TableColumn`` for each fact:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "rows")

The table knows a row by its id, so no two rows should have the same one. Data that is not `Identifiable` takes a key path, `id: \.self` for example.

The binding holds the id of the selected row. The arrow keys select the row before or after, the page keys one a screenful away, Home and End the first and the last, and a click the row under the pointer. When the selected row leaves the data, the table selects the one after it, or the one before when it was the last.

A table given a plain value selects another row only when your app answers `onSelect(_:)` with a new one. One over a constant binding shows its selection and cannot be changed, though the buttons in it still work. `onActivate(_:)` runs on Enter or a double click.

### Put more than text in a cell

![Three animals with their health in badges, a small chart of naps and a Treat button. Owl is grumpy, and its naps are shorter each day.](table-cells)

A cell is a ``TableCell``: text, a badge, a small chart, a gauge or a button.

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "cells")

A click on the button treats its animal and leaves the selection alone. The key it shows treats the selected one. A press acts once: a key held down or a double click treats one animal, even when that animal leaves the table and another takes its row. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

The table keeps the arrow keys, Home, End, Page Up, Page Down, Enter, Space and Escape for itself, so give a button another key. A letter is free, also `h`, `j`, `k`, `l`, `g` and `G`, which move as the arrow keys, Home and End do until a button shows them. Give a chart's `min` and `max`, or each row's bars are drawn to a scale of their own.

### Show how full something is

![Four animals with a bar for how fed each is and one for how many visitors it has. Badger's feeding bar is dashed, Otter's visitors carry a warning mark and Hippo's an error mark.](table-gauge)

`.gauge` draws a small bar in a cell, of a level from 0 to 1 or in a range you give with `in:`. A level of `nil` is not known, and draws dashed. With `thresholds`, in the units of the range, a level that reaches one turns to the warning or the error color and adds a mark, so it reads without color. A `tone` colors the bar instead:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "gauge")

The bar is 8 cells. In a column that grows it fills the column.

### Pick several rows

![Otter and Owl are picked, each with a dot before it. The bar under the rows says 2 selected, with a Feed button and Clear.](table-picks)

Over a set of ids the arrow keys only move a cursor. Space or a click picks a row or lets go of it, and a click with Shift picks every row from the one picked last:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "picks")

The bar shows while the set holds an id. Its Clear, or Escape, empties the set. When a button in the bar and one in the row have the same key, the row's button has it and the bar's shows none.

The table never takes an id out of the set because its row is gone. A row that a filter hides is still picked when it comes back, and the bar counts it meanwhile. So when your app deletes rows, take their ids out too:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "delete")

### Sort by a column

![The animals from Hippo down to Owl. The title Weight has an arrow down and a bar before it, where the keys are.](table-sort)

Say which columns sort, and by what name, and give the table a binding to the order. The table asks for an order and your app puts the rows in it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "sort")

A click on a title sorts by it, and another turns the order around. From the keyboard, Up from the first row goes to the titles, Left and Right move along those that sort, Enter sorts, and Down goes back to the rows. In the picture the person has pressed Up, Right, and Enter twice.

### Fit a narrow window

![The animals with their homes and weights in 40 columns of the terminal.](table-wide)

![The same table in 20 columns shows the animals and their weights, and no homes.](table-narrow)

A column is as wide as its widest cell, and one that grows takes the room that is left. When not all of them fit, whole columns go, those of the lowest `priority(_:)` first and, among equals, from the right. After that, text is cut:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "narrow")

This table has no selection, so its rows are only read. The keys and the wheel scroll them when they don't all fit.

A table scrolls under its header by itself, so it needs no ``ScrollView``. It makes the cells of the rows in sight, and goes over all of them to find the widths when the data changes. With thousands of rows, keep the array in your app and don't make a new one for every frame. If you do make a new one, let the rows be `Equatable`: an array equal to the last costs no cells. A change in one row still makes every cell again, about a tenth of a second for 10,000 rows of three columns in a debug build.

### Say that nothing is there

![The titles Animal and Last seen, and under them the dimmed words Everybody is home.](table-empty)

`empty(_:)` is what a table without rows shows:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "empty")

### Disable a row

![Four animals. Owl is dimmed, and Otter is selected.](table-disabled)

The keys and clicks pass over a row that `rowDisabled(_:)` is true for, and its buttons do nothing. `disabled(_:)` on the table stops all of it.

@Snippet(path: "tessera/Snippets/TesseraWidgets/TableViews", slice: "disabled")

## Topics

### Creating a table

- ``init(_:columns:)``
- ``init(_:selection:columns:)-(_,ID?,_)``
- ``init(_:selection:columns:)-(_,Binding<ID>,_)``
- ``init(_:selection:columns:)-(_,Binding<ID?>,_)``
- ``init(_:selection:columns:)-(_,Binding<Set<ID>>,_)``
- ``init(_:id:columns:)``
- ``init(_:id:selection:columns:)-(_,_,ID?,_)``
- ``init(_:id:selection:columns:)-(_,_,Binding<ID>,_)``
- ``init(_:id:selection:columns:)-(_,_,Binding<ID?>,_)``
- ``init(_:id:selection:columns:)-(_,_,Binding<Set<ID>>,_)``

### Its columns and cells

- ``TableColumn``
- ``TableCell``
- ``ColumnBuilder``

### Sorting

- ``sortOrder(_:)``
- ``TableSort``
- ``TableSortOrder``

### Answering a row

- ``onSelect(_:)``
- ``onActivate(_:)``
- ``rowDisabled(_:)``
- ``selectionBar(hint:_:)``

### Its words

- ``empty(_:)``
