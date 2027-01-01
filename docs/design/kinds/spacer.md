---
kind: view
status: implemented
wire: spacer
swift: Spacer
page: Layout
group: layout
milestone: 1
cells: drawn
described: true
props:
- size
---

# Spacer

Empty space, of a set length or as much as is left.

TSP reference: `elements/layout.md#spacer`.

## States

The catalogue's states, drawn at 80 and at 40 columns. A spacer draws nothing. One of a named size, `Spacer(_:)`, takes as many cells as the [spacing scale](../tokens.md#spacing-scale) gives that size along the stack that holds it: columns in a row, rows in a column or outside a stack. A border, a layer or a navigation stack keeps the axis of the stack around it, as for a divider, so inside one in a row it still takes columns. It neither grows nor shrinks, but a row too short for what it holds takes it out before a text or a button is lost. The catalogue shows it in columns, so as rows. `Spacer()` and `Spacer(minLength:)` are flexible: they take what the stack has left, and are not drawn here. The default size on the wire is `md`; nothing rests on colour.

### default

A spacer of each size, and the default, between two labels, in columns `lg` apart.

```wireframe 80x4 id=default-80
none    xs    sm    md    lg    default
none    xs
              sm    md          default
                          lg
```

```text
Callouts (80x4, 0-based):
1. r0-r1             none, xs -- 0 rows: the two labels touch
2. r0-r2             sm, md, default -- 1 row
3. r0-r3 c26-c27     lg -- 2 rows
```

```wireframe 40x4 id=default-40
none    xs    sm    md    lg    default
none    xs
              sm    md          default
                          lg
```

```text
Callouts (40x4, 0-based):
1. r0-r3             The same at 40 columns: the row is 39 columns wide
```

### preview

A spacer of each size, under a line naming it.

```wireframe 80x7 id=preview-80
Above a spacer of size none
Above a spacer of size xs
Above a spacer of size sm

Above a spacer of size md

Above a spacer of size lg
```

```text
Callouts (80x7, 0-based):
1. r0-r1             none, xs -- no row between the lines
2. r2-r5             sm, md -- one blank row each
3. r6                lg -- the last line; its spacer's two blank rows follow it, past the wireframe's last drawn row
```

```wireframe 40x7 id=preview-40
Above a spacer of size none
Above a spacer of size xs
Above a spacer of size sm

Above a spacer of size md

Above a spacer of size lg
```

```text
Callouts (40x7, 0-based):
1. r0-r6             The same at 40 columns
```

The reference's `xs` is 2 pixels and draws as nothing at cell size; a screen that wants a visible small gap uses `sm`. The reference's `sm` (6 px) and `md` (12 px) both round to one row, so they draw alike, and `lg` is the one size that leaves two.
