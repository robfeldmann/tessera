---
name: design-catalog
description: Work with the Tessera design catalog in docs/design/ -- component design docs for view kinds, view-layer primitives, and widgets, the design guide, and the kind table. Use when creating, extending, reviewing, or promoting a component design (wireframes, interaction tables, state models), when asking which kinds are still drawn as boxes, when triaging docs/design/inbox.md, or when migrating an implemented component's design into DocC.
version: 0.3.0
---

# Design catalog

The catalog in `docs/design/` (hub `docs/design.md`) holds per-component design docs for Tessera's Phase 4 view layer. `docs/spec.md` stays the architectural constitution; the catalog owns appearance, interaction tables, state models, and requirements per component.

`docs/design.md` defines every rule. This skill tells you when to read which part; it never duplicates the rules, so the hub always wins on conflict.

## Before any catalog work

1. Read `docs/design.md` in full the first time; afterwards at least the section relevant to your task.
2. Before writing or editing any behavior table, re-read `docs/design.md#table-schemas`. Tables have fixed columns and closed vocabularies; a precondition may only reference declared state-model rows, and a mouse Region only anatomy callout regions.
3. Check `docs/design/tokens.md` before inventing any glyph, color role, or viewport size.

## Creating a component doc

- Copy `docs/design/templates/widget.md` or `docs/design/templates/primitive.md` into `docs/design/widgets/` or `docs/design/primitives/`; lowercase-hyphen filename.
- Set frontmatter `status: sketch`. Statuses and promotion gates: `docs/design.md#status-ladder`. Never skip a gate silently.
- Cite prior art with concrete paths (local ratatui checkout first: `~/Developer/ratatui/ratatui/main/ratatui-widgets/src/`).
- Add the component to the index table in `docs/design.md#index`.
- A view kind has its page in `docs/design/kinds/<wire>.md`, with the frontmatter of `docs/.iwe/schemas/kind-page.yaml` (`kind: view`, `wire`, `swift`, `page`, `group`, `milestone`, `cells`, `described`); a view sent as one of several elements has one page, named for the view, whose `wire` lists them; it is not in the index table, because `docs/design/kinds.md` lists it. After changing a kind page's frontmatter, re-render the table with `python3 scripts/kinds.py`; `python3 scripts/kinds.py --check` fails while `docs/design/kinds.md` is stale.
- `docs/design/coverage.md` lists what each view still lacks (documentation page, demo, kit component), and a widget or primitive page names its views in `swift` to get its row; after changing that, a view, its DocC page, or a demo's `views`, re-render it with `python3 scripts/view_coverage.py`.
- Before composing a screen from kinds, read `docs/design/guide.md`; `docs/design/tokens.md` holds the roles.

## Which kinds are still boxes

A kind's `cells` is `fallback` while it has no drawing of its own, `stand-in` while its drawing is a recorded labelled box, and `drawn` once it draws for real. Ask the workspace, from `docs/`:

```fish
iwe find --filter 'cells: fallback' --limit 0 -f keys          # every kind still a box
iwe find --filter 'cells: fallback, milestone: 2' -f keys      # those one milestone builds
iwe find --filter 'cells: stand-in' --limit 0 -f keys          # recorded stand-ins
iwe find --filter 'described: false, cells: drawn' -f keys     # drawn but not yet described
iwe find --filter 'kind: view, status: wireframed' -f keys     # pages with wireframes, before the owner approves them
iwe find --filter 'cells: fallback, milestone: 2' --project wire,swift -f yaml
```

`-f keys` prints one page key per line; `--project` names the frontmatter fields to print. The counts by milestone and by `cells` are the head of `docs/design/kinds.md`.

## Wireframes

- Fenced blocks tagged `wireframe WxH`; exactly H rows, display width <= W, trailing-trimmed, no tabs. Full rules: `docs/design.md#wireframe-conventions`.
- Do not hand-count widths. Generate or verify grids programmatically, then run `scripts/check-wireframes.py docs/design/` before considering the doc done.
- Keep the grid pristine; explanation goes in the callout list. Callouts name the regions the mouse table may reference.

## Requirements

Each requirement is a backticked sentence-style Swift Testing name (matches the project's test-naming convention) with a trace to a table row or wireframe state. When the component is implemented, this list is the test plan; write it so a test file could be transcribed from it.

## Validation before yielding

```fish
scripts/check-wireframes.py docs/design/
mise exec -- rumdl check docs/design.md docs/design
mise exec -- hk fix docs/design/<page>.md
```

The wireframe check and the hk `rumdl` and `iwe` steps also run in `mise run quality:lint` (the `quality:wireframes` task and `hk check --all`). Normalize only the pages you edited, with `hk fix <path>` (or `python3 scripts/check-iwe.py --fix docs/<page>.md`); never run `iwe normalize` in `docs/` yourself, which the dedicated formatting commit alone does. Pages carry the `kind`/`status` frontmatter of `docs/.iwe/schemas/design.yaml`; `iwe schema validate` from `docs/` checks it. One paragraph per line outside wireframes; no raw HTML.

## Graduation

When implementing a component from a `ready` doc, the definition of done includes the migration in `docs/design.md#graduation`: DocC extension file, snapshot fixtures from the wireframes, and shrinking the catalog doc to a stub. Do not leave the catalog doc as a stale duplicate of shipped docs.
