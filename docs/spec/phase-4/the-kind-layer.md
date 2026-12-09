---
type: spec
description: The kind layer
---

# The kind layer

Tessera's view library is a library of kinds: one public view in `TesseraWidgets` for each kind of the Tern Surface Protocol (TSP) reference index, and one for `doc`, which swift-tern-sdk builds outside the index, each named as swift-tern-sdk names its builder. A kind is an ordinary Tessera view with two outputs. Its **cell drawing** is its `body`, built from Tessera's own primitives (stacks, `Flex`, the fitting layout, and `Text`), laid out and rendered into cells like any other view. Its **description** is a neutral value, a role and its props, that says what the view is rather than how it looks. An app that only runs in a terminal never reads a description; the optional `TesseraTern` product walks the graph, collects the descriptions, and sends them as TSP to a surface that draws the kinds itself, such as Tern or swift-tsp's viewer.

This page calls a terminal that Tessera draws into a **cells surface** and a surface that receives descriptions a **described surface**. The same app source runs on both. Swift spellings on this page name the parts of the contract; each module's DocC carries the final spelling. The order in which the kinds land is the [kind layer plan](../../plans/kind-layer.md); each kind's state, its drawing, and its approved wireframes live on its page in the [design catalog](../../design.md).

## The description

A description is a value in `TesseraCore`: a role name, props, named slots, and children. Props carry the kind's own parameter names and typed values: a width is a count of cells, a tone is a tone, and text is a list of `TextSpan` runs. A description never holds a wire encoding (`"44ch"`, `"sm"`, a wire id), so the same value can serve a second emitter for another protocol.

A view gives its description through a hook in `TesseraCore`. A view without the hook is undescribed. No type, prop name, or id rule of TSP appears in any target but `TesseraTern`, the emitter: not in the view targets, and not in `TesseraRuntime` or `TesseraHarness` either. The package boundary check holds the import half of that rule, since no other target may import swift-tern-sdk, and the emitter's lowering test holds the spelling half, since a role or prop gets its wire form only in the lowering table.

## Slots

A kind's cell body places the content its caller gave it through a slot marker, either the default slot or a named one (`end`, `head`, `actions`). The slot marker is the only place where the walk enters a kind's body.

The walk that builds the described tree stops at a described view's body and continues only through its slots. A kind's own cells are therefore never sent, and every kind it holds is always found, however deep in the kind's body the slot sits. The app's root is treated as a slot.

## What the walk makes of a view in a slot

Each view the walk meets in a slot becomes exactly one of these:

| View in a slot                                                                  | Becomes                                                                                                                                                                                                                                                                                                                                                |
| ------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| A described view                                                                | A node with its role, props, and slots.                                                                                                                                                                                                                                                                                                                |
| `HStack`, or a horizontal `Flex`                                                | A `row` node holding its children.                                                                                                                                                                                                                                                                                                                     |
| `VStack`, or a vertical `Flex`                                                  | A `col` node holding its children.                                                                                                                                                                                                                                                                                                                     |
| `Spacer`                                                                        | A `spacer` node.                                                                                                                                                                                                                                                                                                                                       |
| `Divider`                                                                       | A `rule` node.                                                                                                                                                                                                                                                                                                                                         |
| `padding`, a flexible `frame`                                                   | Passed through and dropped: the described surface owns spacing and size. A `col` of padded children arrives unpadded, and a cells node inside padding loses the inset.                                                                                                                                                                                 |
| A `frame` that fixes a width or a height                                        | Passed through, except that when everything it holds is cells, or it holds nothing, it is one cells node laid out at the frame's size. When it holds one node, the size it fixes reaches that node as layout; with several, the size is dropped.                                                                                                       |
| A view with a `body`, `ForEach`, `if`, `.id`, or a modifier                     | Passed through to what it holds. A `ForEach` key or `.id` above a node, one in a kind's body included, gives it its key. A `flex` constraint or a layout priority becomes part of the layout of the node the layout holding it reads it for: a value on a layout's only child, as in `VStack { Text("a").layoutPriority(5) }`, belongs to that layout. |
| A view the layout did not place, such as all but the first view `padding` holds | Nothing, as it draws nothing in cells.                                                                                                                                                                                                                                                                                                                 |
| A leaf such as `Text`; a `ZStack`, an app's own `Layout`, or any other layout   | An opaque cells node.                                                                                                                                                                                                                                                                                                                                  |

No view in a slot that draws is lost: a plain `Text` inside a described `col` is a cells node. A `ZStack` is one cells node with everything it layers, since a described surface has no layering of its own to place its layers with.

A `Flex` also carries its cross-axis alignment and whether it wraps, with its line spacing when it does. A node's key, the id the app gave it, follows its place, not its order, and is unique among its siblings. Under one keyed slot with key `X`, a node is `X` when the keyed item can hold only one node; when it can hold several, it is `X#p`, where `p` lists, joined by `.`, the node's position in each view below the slot that holds several views. So in `ForEach { if show { Divider() }; Text(…) }` the divider is `X#0` and the text is always `X#1`, shown divider or not. A keyed slot inside another joins the keys outer first with `/`: rows `x` in groups `p` and `q` are `p/x` and `q/x`. The SDK joins a child's key to its parent's id with `.`, so `/` keeps `p/x` apart from a node keyed `p` holding a child keyed `x`. Siblings that still share a key, as two `.id("b")` side by side do, keep it on the first, and each later one gets `b#n`, with the smallest `n` from 1 that no sibling has. A node also carries what the layout holding it gave it, in Tessera's own terms: its flex constraint, its layout priority, and the width and height a fixed frame gives it. Padding and a flexible frame are not carried, since spacing on a described surface is the surface's.

## Cells nodes

On a described surface an opaque cells node is laid out by Tessera's own layout pass at the surface's width in columns, which TSP reports in the `hello` reply and in `resize` events, then rendered and sent as `rows`: ANSI lines with their `cols`. A described surface therefore runs the update and layout passes on every step and renders only its cells nodes; the surface draws every described node itself.

An environment value tells a view which sort of surface it is on. A motion kind reads it and asks for no ticks where the surface animates for it.

## One event path

A kind changes app state in one place: its `receive` of a described event. A described event is a name (a kind chooses its own; `select`, `click`, and `change` are examples, not a closed list) and, when it carries one, a value in the description's own value type. `receive` is part of the hook. What it does is the kind's controlled contract: it writes through the app's `Binding` or calls the app's closure, and it answers whether the kind took the event. A kind that has no use for an event answers that it ignored it and changes nothing.

- **In cells**, a kind's key and pointer handlers only translate input into described events and pass them to `receive`.
- **On a described surface**, the emitter turns a wire event into the same described event and delivers it to the node by identity.

Delivery names the node by the identity the walk reports for it, which follows the node's place and key and not its position, so an event for a `ForEach` row reaches the same row after the rows reorder. The graph finds the node in the described tree as of its last update. A node that tree does not hold is an error that names the node, never a crash and never a dropped event, and the error says which of four cases it is. The node is gone: no node of the graph has that identity. The node exists but is drawn as cells and so takes no events: a cells node of the tree, a kind under an opaque layout (a `ZStack` or an app's own `Layout`), a kind inside another kind's own body and not in one of its slots, or a node the last layout did not place. Or the identity is shared: several nodes have it, as rows of a `ForEach` do when the app gave them the same id, and the event reaches none of them. A delivered event changes nothing in the graph by itself; the host runs an update after it, as after any input, so the change invalidates, lays out, and draws as any other does, and an event that changed nothing leaves the graph clean.

The scenario language's `event SEL NAME [VALUE]` delivers a described event to the node a locator finds, so one scenario drives either path headlessly. Only described nodes are candidates, so a kind that draws its own label as text is matched by its label alone. The locator must select exactly one described node. The step fails, naming the locator and the node, when it matches no described node or several, when it matches only nodes drawn as cells, when the node's identity is shared, when the node has left the tree, and when the kind ignored the event. The step is recorded in the trace with the identity of the node that received it and the event's name and value; it is not input, so a trace that holds one cannot be replayed. `Application.apply` stays the place for raw input that no kind took. That is the one difference between the surfaces, because a described surface owns the pointer and keeps some keys for itself.

## The fallback

A kind with no cell drawing draws as a dashed box holding the kind's name, its title, and its slots' content, so a page built from it still lays out and still shows what it holds. A test holds the count of fallback kinds per reference page and in all, each equal to the kinds that do not draw, so the number falls when a kind gains a drawing. A kind whose content cannot be cells at all draws a recorded stand-in instead, which its page describes; a stand-in is a cell drawing, not a fallback.

## The emitter

`TesseraTern` is an optional product of this package. It imports `TesseraCore`, `TesseraRuntime`, and swift-tern-sdk's `TernCore` and `TernWire`, and nothing in the package imports it, so an app that never uses a described surface links no TSP code.

- **Wire ids.** The emitter derives each node's wire id from its parent's wire id and the node's key, or without one its index among its siblings on the wire, by calling the SDK's public `SurfaceRegions.childID`, never by restating the rule. An unkeyed node's wire id therefore follows its position, not its identity ([Identity model](identity-model.md)). The emitter delivers a wire event to the node that held the event's id in the last frame it sent. The SDK is pinned with `exact:` to a tag.
- **Two wire conventions** live in the emitter and nowhere else: a region's root that is not a `col` is wrapped in one, and a named slot becomes the wire id of the child it holds, or is left out when it is empty.
- **The lowering table** turns each role and prop of a description into its wire form. A kind's wire exceptions live in the table's file for its reference page. A test fails on a role or prop of any catalogue state that is neither lowered nor listed as dropped, so a prop a kind gains cannot vanish on the wire unnoticed.

## What "right" means

Each output has its own oracle, in order of precedence:

- **A cell drawing** is right when it matches the approved wireframes on the kind's page; where they are silent, Tessera's design guide; where both are silent, the behaviour the TSP reference page gives the kind.
- **A description** is right when it matches the TSP reference page, checked against recordings of real programs and against swift-tsp's offscreen render of the same tree.

## What cells cannot carry

A described surface keeps these; a cell drawing drops them, however well the kind is drawn, and its page says what it does instead.

- **The sans font and the two densities.** A terminal has one font and one row height, so a cell drawing has one density, and Tessera's design guide leaves out the TSP guide's "open in sans" and its two control sizes.
- **The surface's layout.** On a described surface the program says `grow`, `min`, and `max` and the surface lays out. In cells Tessera decides every position, so each kind's cell layout is written down on its page.
- **The surface's clock and scroll.** A described surface animates a spinner and holds a scroll position with no help from the program. In cells the program's runtime does both: ticks and redraws for motion, and scroll offsets held as state.
- **The pointer's hover.** Clicks and the wheel work where the terminal reports the mouse; hover cards, the hand cursor, and context menus do not. A link survives as a terminal hyperlink.
- **Read-aloud and structured copy.** A cell drawing is read and copied as text.
- **CSS.** An `el` with CSS is approximated from its structure and text.
- **Typeset math.** `math` shows its source.
