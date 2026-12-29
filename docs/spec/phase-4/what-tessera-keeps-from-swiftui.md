---
type: spec
description: What Tessera keeps from SwiftUI, and what it deliberately rejects
---

# What Tessera keeps from SwiftUI, and what it deliberately rejects

| SwiftUI concept              | Tessera counterpart                                                         |
| ---------------------------- | --------------------------------------------------------------------------- |
| `body` + result builders     | Kept. `View.body`, `@ViewBuilder`, `ForEach`, conditionals.                 |
| Modifier chains              | Kept. `.padding(2).border(.rounded).onKey { … }` lower to wrapper nodes.    |
| Environment                  | Kept. `EnvironmentValues` + `EnvironmentKey`, propagated through the tree.  |
| Two-pass `Layout` protocol   | Kept, integer-cell flavored. `sizeThatFits` / `placeSubviews`.              |
| Structural identity          | Kept, but **documented and dumpable** instead of implicit folklore.         |
| AttributeGraph / hidden deps | Rejected. Reconciliation is a plain tree diff you can read in one file.     |
| `@State` / `@StateObject`    | Rejected in composite views. Widgets use explicit `NodeState`; apps BYO.    |
| Implicit invalidation        | Rejected. The app calls `graph.update()`; widgets call `setNeedsDisplay()`. |
| Opaque layout failures       | Rejected. Layout is integer math with documented rounding; `dump()` shows   |
|                              | every node's proposal, size, and frame.                                     |

Design note from SwiftUI's actual machinery: Tessera copies the useful mental model, not the hidden implementation. View values are disposable descriptions; the persistent state is the runtime graph. A runtime node is semantic/debug structure, not a terminal resource. Many nodes coalesce into one buffer render, and the terminal session remains the only owner of modes and bytes.

## How kinds are named

A kind of the [kind layer](the-kind-layer.md) has a full name an app author would look for, in SwiftUI's words where SwiftUI has the view (`Button`, `Table`, `Toggle`, `ProgressView`). The host's kind name is separate and unchanged: `KeyCaps` is sent as `kbd`, `MarkdownView` as `md`, `Pagination` as `pager`, and `TabBar` is one view for the reference's `nav` and `tabs`. `SpacerView` is so named since `TesseraLayout` already has a `Spacer`. A styled run of text is a `TextSpan`. A kind whose builder is not in the pinned tag stays `package` until it is. Where a kind shares a name with a SwiftUI view, it shares the role and not the parameters: a kind's parameters are the reference's props. Handlers stay Tessera's own `Binding` and closures ([state model](state-model.md)), so an app reads alike in Tessera and swift-tern-sdk, names and props included, without being source-compatible between them. The two libraries read alike in names and props, but an app is not source-compatible between them. Taking the SDK's actions in Tessera would put a type parameter on `View` everywhere.

## What Tessera takes from Tern's design guide

Tessera's [design guide](../../design/guide.md) for the kinds and the demos began from [Designing Views](https://docs.stencil.so/tern/guides/design.html), Stencil's guide for Tern, and has its own wording and example. Both ask for a flat screen, colour that reports state, a single main button, a drawing for each of a view's states, and keys that can be read on the screen. Tessera's leaves out what a terminal cannot do: "open in sans" and the two control densities, and the rest of [what cells cannot carry](the-kind-layer.md#what-cells-cannot-carry).
