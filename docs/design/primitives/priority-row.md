---
kind: primitive
status: specified
---

# Priority row

The priority row is a stateless layout container that keeps its children on one line by dropping the least important of them whole. Each child reads its priority from `.layoutPriority(_:)`. While the children's ideal widths and the spacing between them exceed the proposed width, the child with the lowest priority is dropped and gets a zero frame; the rest keep their ideal widths, and whatever width is left over goes to the children that grow. It never wraps, truncates a child it keeps (except the last child standing), or shares a shortage among its children: a child is shown at its ideal width or not at all. `PriorityRow` is its working name; its public name is an open question.

The rule has two parts. The solver fits a list of items (width, priority, tie rank, growth) into a width and returns each item's width or nothing. The row measures its children, hands them to the solver, and places what it keeps. A table's columns use the same solver with their own tie ranks.

## Prior art

- omp2 Status ([status.rs#L48-L70](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/status.rs#L48-L70)) returns no layout when its segment groups do not fit, and its caller drops trailing segments whole. Copy dropping whole; reject dropping by position, which loses the most important segment when it is last.
- Apple SwiftUI `ViewThatFits` and `layoutPriority(_:)`. Tessera's [Linear stacks](stacks.md) and [Flex](flex.md) use `.layoutPriority(_:)` to decide who is offered space first; the priority row reuses the same modifier to decide who drops first, and adds no priority API of its own. [ViewThatFits](view-that-fits.md) chooses among whole arrangements; the priority row thins one arrangement.

## Anatomy

A key legend of seven segments and a quit segment after a `Spacer`, with spacing 2. At 80 columns two segments of priority 1 drop; the spacer takes the cells left over and pushes quit to the trailing edge. Every child sits on the row's top edge:

```wireframe 80x1
 tab  views   up+down  select   p  promote   l  logs   r  refresh        q  quit
```

```text
Callouts (80x1, 0-based):
1. c0-10    segment "tab views", priority 3
2. c13-28   segment "up+down select", priority 8, the highest of the leading group
3. c31-41   segment "p promote", priority 7
4. c44-51   segment "l logs", priority 2
5. c54-64   segment "r refresh", priority 4; "shift+r restart" and "b roll back", priority 1, drop before it
6. c65-69   spacer: the 5 cells left over, with no spacing of its own
7. c72-79   segment "q quit", priority 9, on the trailing edge, after the spacing
```

At 40 columns the legend keeps its three highest-priority segments, in their order:

```wireframe 40x1
 up+down  select   p  promote    q  quit
```

```text
Callouts (40x1, 0-based):
1. c0-15    segment "up+down select", priority 8
2. c18-28   segment "p promote", priority 7
3. c29      spacer: the 1 cell left over
4. c32-39   segment "q quit", priority 9
```

## Variants

- **Spacing:** the cells between two kept children, default 0. A `Spacer` takes no spacing on either side.
- **Growth:** a `Spacer` grows with weight 1 and never drops. A child marked `.flex(.fill(weight))` grows by its weight and drops by its priority like any other. A share never exceeds the width still left, whatever the weights. The row reads no other `.flex` constraint: a child marked `.length`, `.min`, `.max`, `.percentage`, or `.ratio` is sized at its ideal width and does not grow.

## Sizing

Three bars with ideal widths 4, 3, and 2 and priorities 2, 0, and 1, spacing 1. A bar takes any width it is proposed.

| Proposal  | Result | Rule                                                                                                |
| --------- | ------ | --------------------------------------------------------------------------------------------------- |
| nil x nil | 11x1   | a nil width drops nothing: the ideal widths and the spacing between them                            |
| 11x1      | 11x1   | a tight fit keeps every child                                                                       |
| 10x1      | 7x1    | the priority 0 child drops whole; the rest keep their ideal widths, 4 + 1 + 2                       |
| 3x1       | 3x1    | under the minimum, the last child standing is proposed what is left and clipped if it cannot narrow |
| 0x1       | 0x1    | at zero width the last child standing is proposed zero                                              |
| 20x1      | 11x1   | over the maximum, with nothing that grows, the row reports its kept width                           |
| 20x1      | 20x1   | over the maximum with a `Spacer` or a fill child, the growing children take the width left over     |

The height is the tallest kept child's height at the proposed height; a dropped child adds nothing to it, and takes no width and no spacing. The last child standing is proposed what is left, not shrunk. `Text` narrows to it: in a one-row height it ends its row in the truncation mark, and with no height it wraps onto more rows, which makes the row taller. A modifier such as `.layoutPriority` passes its whole proposal on to the `Text` under it, so a prioritized `Text` ends in the truncation mark in a one-row row too. A child that cannot narrow keeps its own width, and the row clips it to the width the row reports. A dropped child is hidden, so the keys its views declare are not offered or listed until it fits again; a `Status` or `Buttons` keeps the keys of what it drops.

## Environment

The row publishes the horizontal stack axis to its children, as `HStack` does, so a `Spacer` or `Divider` inside it takes the row's axis. It consumes no tokens.

## Requirements

- `priority fit tables drop whole items and grow what is left` (sizing: nil x nil and the rule's ties, growth, and spacing)
- `priority row drops the lowest priority child whole at every width` (sizing: 11x1, 10x1, 3x1, 0x1)
- `priority row ties drop the child farthest from its edge, trailing first` (anatomy: the leading group and the trailing group)
- `priority row gives the width left over to the child that grows` (sizing: 20x1 with a fill child)
- `priority row reports its kept width, or the whole proposal when a child grows` (sizing: 20x1, both rows)
- `the key legend status bar keeps its highest priority segments at 80 and 40 columns` (anatomy: both wireframes)
- `a dropped child adds nothing to the row's height` (sizing: the height rule)
- `the last text standing truncates to the width left in a one row frame` (sizing: the height rule and 3x1)
- `priority row reads only fill constraints and sizes other children at their ideal` (variants: growth)

Ties are broken by place. Children before the first `Spacer` form the leading group and the rest the trailing group; within each group the child farthest from its own edge drops first, and the two groups take turns from the middle out, the trailing group first on an exact tie, so the child nearest the middle of the row drops first. A dropped child is given a zero frame, as every child a layout does not place is: it has zero size at the row's origin, draws nothing, and its descendants have zero frames too.

## Degradation

The row draws nothing of its own, so it has no glyphs to degrade. At any width it shows the most important children that fit, and below the width of its most important child it shows that child cut to the width.

## Open questions

- Whether the row is public in 1.0 is the owner's to decide. Its name is `PriorityRow`, and until then it is `package` in `TesseraLayout`.

## Inspiration

- The key legend in the dock of [the design guide](../guide.md), and the `status`, `breadcrumb`, `pager`, `menubar`, and `buttons` kinds, whose segments drop by priority when the width runs short. Two kinds drop nothing by priority: `nav` keeps what does not fit in a `More` menu, and `tabs` slides along with its active tab.
