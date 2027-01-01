---
type: plan
stage: done
created: 2026-12-05
completed: 2026-12-27
order: 40
description: 64 views for terminal apps of any sort, each drawn in cells and described so that another program can draw it itself, shown in six demos.
---

# Build the kind layer

Tessera has the views an app needs, from text and buttons to tables, documents, and pictures. Each is written once, draws itself in a terminal, and can describe itself to a host that draws it natively.

## Outcome

64 of the 76 kinds of Tern's inventory are drawn, tested in every state, and tried by the owner in six milestones of demos, the last of them documents and work (#117). They are still behind a hidden import. The seventh milestone, an app on both surfaces, became plans of its own: [the public views](public-views.md), [the intro app](intro-app.md), [the calendar's languages](calendar-languages.md), [the first beta](first-beta.md), [apps in Tern](tessera-apps-in-tern.md), [live inspection](live-inspection.md), and [Tessera 1.0](version-1-0.md). Known faults are in [Known issues](../known-issues.md). Its steps, decisions, and discoveries are in git, at `718a9d89b`.

## Not doing

- 12 kinds, among them output that streams, that only a host's own apps need: the owner left them out on 2026-12-25.
- A grammar for highlighting code: a program brings its own, as [Highlighting code](../../Sources/TesseraWidgets/TesseraWidgets.docc/HighlightingCode.md) shows.

## Approach

[The kind layer](../spec/phase-4/the-kind-layer.md) describes how a kind works, [the kind table](../design/kinds.md) lists them, and [Adding a kind](../guides/adding-a-kind.md) says how to write one.
