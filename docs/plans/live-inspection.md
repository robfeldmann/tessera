---
type: plan
stage: proposed
created: 2026-12-27
order: 51
description: Someone building a Tessera app can look into it while it runs, and press its keys from a second terminal.
---

# Look into a running app

While an app runs in one terminal, a contributor or an agent asks it from another what is on its screen, what has focus, and why, and can press its keys. Today that works only for a scenario played without a screen; a live session leaves a trace to read afterwards. Nothing else depends on this, so it can wait or be dropped.

## Steps

- [ ] A running demo answers what its screen and its view tree hold
- [ ] Keys, text, the mouse, and a resize can be sent to it
- [ ] Every scenario gives the same report over the socket as it does in the process
- [ ] The guide to the developer tools shows it on a real fault

## Done when

- With a demo in one terminal, a second one asks for the text, asks what has focus, and presses Tab.
- Without the variable set, an app opens nothing.
- A missing, stale, silent, or unsupported socket each ends `tessera attach` with exit status 3 and a sentence that says which.

## Not doing

- A network port, or access for any other user of the machine.
- Any of it in `TesseraCore`, which serializes nothing: it belongs to the runner that developers use.
- A promise that its protocol stays: it carries a version and is outside 1.0.
- Windows at first. Windows 10 and later have local sockets, so this can be looked at again.

## Approach

[Developer tooling](../architecture/developer-tooling.md#live-inspection) has the design: a local socket behind `TESSERA_DEBUG_SOCKET`, one request for each connection, readable only by the same user, that sends input through the same step as the keyboard. `tessera attach` is its client.

Compare it with [scenarios in a real terminal](scenarios-in-a-real-terminal.md) first. That checks what a terminal draws; this shows what the app thinks. If the first turns out to be enough, close this plan.
