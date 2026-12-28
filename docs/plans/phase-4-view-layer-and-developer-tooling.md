---
type: plan
stage: done
created: 2026-10-22
completed: 2026-12-05
order: 36
description: The tools that drive, picture, and check a Tessera app, with the first demos and a documentation workspace that checks itself.
---

# Build the Phase 4 view layer with the tooling that proves it

A person or an agent can run any demo, take its picture, play a scenario against it, and have rules check every screen, on a developer's machine and in CI.

## Outcome

Shipped: the `Application` contract, the harness and the `tessera` command, the scenario language with its recorded screens, the checks, the traces, and a documentation workspace kept in one form (#59 to #85). The view layer that this plan also meant to build came from [the kind layer](kind-layer.md) instead. What is left of the tooling is in [the first beta](first-beta.md) (a guide, and how an app gets the command) and [live inspection](live-inspection.md). Its steps, decisions, and discoveries are in git, at `718a9d89b`.

## Approach

[Developer tooling](../architecture/developer-tooling.md) describes the tools as they are.
