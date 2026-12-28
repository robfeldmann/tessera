---
type: plan
stage: proposed
created: 2026-12-27
order: 48
description: The same Tessera app that runs in a plain terminal also runs as a native block in Tern, starting with the intro app.
---

# A Tessera app runs in Tern

An app written once runs in a plain terminal and, unchanged, in a Tern block, where Tern draws its lists, buttons, and fields as its own. The parts exist: every view describes itself, and `TesseraTern` sends those descriptions. What is missing is a public way for an app to use it.

## Steps

- [ ] An app runs in Tern with one public call
- [ ] The intro app can be tried in Tern, from the source that runs in a terminal
- [ ] Every state of every view is drawn by Tern's own renderer without a fallback
- [ ] What Tern cannot show is listed, and each case is settled
- [ ] A guide shows how to offer an app in both places

## Done when

- One source of the intro app runs in both, with no condition on where it runs outside its `main`.
- For every control, keys in a terminal and events from Tern leave the app's model the same.
- An app's own view, which describes nothing, reaches Tern as rows at the block's width and reflows when that changes.
- `TesseraCore`, `TesseraLayout`, and `TesseraWidgets` still import nothing of Tern's SDK.

## Not doing

- Shaping Tessera's API after Tern's names: they are translated in `Sources/TesseraTern/Lowering/`.
- The 12 kinds of Tern's reference that the owner left out on 2026-12-25.

## Approach

It follows the first beta and [the intro app](intro-app.md). `TesseraTern` is a product already; its host, which runs an `Application` over a session of the Tern Surface Protocol, is `package`. Its public shape should match the runtime's one call, so that choosing between them is one line in `main`.

A newcomer opens `Sources/TesseraTern/`, `Tests/TesseraTernTests/`, and [The kind layer](../spec/phase-4/the-kind-layer.md).

## Step notes

### Every state of every view is drawn by Tern's own renderer without a fallback

The check draws each recorded state with Tern's reference renderer, `swift-tsp`, and counts fallbacks. It runs on the owner's Mac, because that package has no public home.

### What Tern cannot show is listed, and each case is settled

Known so far: a disabled `Input` or `Editor` looks enabled, because Tern's `input` and `editor` have no such setting. To settle beside it:

- A flexible `Spacer` is sent as Tern's fixed one, so it does not grow. The other way is an empty row or column that grows.
- A view that draws inside `hidden(false)` within `hidden(true)` is sent as hidden.
- A breadcrumb that the program opens (`isOpen`) is open in the description and closed in the cells of a host without input.
- A select says when it opens, but an incoming `toggle` does not open it.
- A scroll view cannot be moved by a `scroll` operation, which [its page](../design/kinds/scroll.md) designs.
- When a page is sent again whole, an `Elapsed` should send its age as shown.
- The faint fill of a selected row starts after the bar in lists, tables, and trees, and under it in menus.
