---
type: plan
stage: proposed
created: 2026-12-27
order: 45
description: One small app shows what Tessera can do. It is the first thing a newcomer runs, and every page of it is made of finished views.
---

# An app that introduces Tessera

A newcomer runs one command and gets an app that shows what Tessera can do, made of the finished views and nothing else. It is also the proof that they work together: stacks, borders, focus, the mouse, and controls in one program. It runs in a plain terminal first, and later in Tern from the same source.

## Steps

- [ ] Two or three drawings show what the app could be, at both sizes
- [ ] Owner: pick one (10 minutes)
- [ ] The frame of the app can be tried: navigation, keys, and one finished page
- [ ] Every page is finished and can be tried
- [ ] Scenarios play each page at desktop and phone size
- [ ] The README and the examples' list start with it

## Done when

- One command starts it from a fresh checkout on macOS, Linux, and Windows.
- Each page works with the keyboard alone, with the mouse alone, without color, and at 80x24 and 40x16.
- The app holds no component of its own: what it needs and a view lacks is fixed in the view.
- The same screens run on a plain model object and on an `@Observable` one, which shows that Tessera asks for no architecture.
- An idle screen draws nothing.

## Not doing

- Running in Tern: that is [its own plan](tessera-apps-in-tern.md), which starts with this app.
- A gallery of every view in every state: the elements app is that.

## Approach

It composes the demo pages in `Examples/`, adding navigation and words, not component behavior. Until the views are public it uses the hidden import, as the other examples do.

Sketch it with the `tui-design` skill before any code. Each page is tried by the owner when it lands, not when all are done.

A newcomer opens `Examples/Sources/`, `Examples/Scenarios/`, and the [definition of done for the view layer](../spec/phase-4/definition-of-done.md), which asks for this app.

## Step notes

### Two or three drawings show what the app could be, at both sizes

Each has a different idea of the app: a guided tour, a small useful tool, or a book of short chapters. Say what each would teach and what it would leave out.

### The frame of the app can be tried: navigation, keys, and one finished page

Choose the page that uses the most kinds of view, so that gaps show early.
