---
type: plan
stage: planned
created: 2026-12-30
order: 54
description: One page shows for every view whether it has a documentation page, a demo, and a component in the design kit.
---

# One table shows what each view still lacks

The owner wants every view to have a documentation page with pictures, a demo, and a component in the design kit, wherever each makes sense. One generated page shows how far that is: counts first, then what is missing, then a row for each view. What a script can find out is never typed in, so the page cannot claim what is not there.

## Steps

- [ ] The page lists every view with its documentation page, and the checks keep it current
- [ ] Each view names the demos that are about it, or says why it has none
- [ ] The design kit fills its own column
- [ ] The rules for contributors and agents name the page

## Calls

- A gap does not fail the checks, only a page that is out of date does. The other way: fail on a gap, which would stop every new view until its demo and its component exist. Once a column is full, it can become a requirement.
- A demo counts for a view only when it is about that view. The other way: count every demo that uses it, which would tick `Text` everywhere and say nothing.

## Done when

- `docs/design/coverage.md` has a row for every public view, and for every view with a design page that is not public yet.
- Removing a view's documentation page, renaming its component in the kit, or naming a demo that does not exist makes `mise run quality:lint` fail until the page is rendered again or the name is right.
- Every "does not apply" has a reason on the page.

## Not doing

- The missing pages, demos, and components themselves: [Every finished view is public](public-views.md) brings the pages and demos, and the design kit is work of its own.
- A judgement of quality, such as whether a page is good: the table says only what exists.

## Approach

The page is rendered by a script beside `scripts/kinds.py`, in the same way: from records in the repository, with `--check` in the gate. It waits for the views that are being made public now, because their names still change.

| Column             | Read from                                                                                         |
| ------------------ | ------------------------------------------------------------------------------------------------- |
| View               | `api/<Module>.txt`, and the pages in `docs/design/` for views not public yet                      |
| Documentation page | what `scripts/check-docs-coverage.py` finds: a page, its picture in the gallery, and no exception |
| Demos              | `demos:` in the frontmatter of the view's design page                                             |
| Kit                | the component sets and plain components of `docs/design/tessera-kit.fig`, by name                 |

"Does not apply" is a field in the same frontmatter, with its reason, for a demo or for the kit. A newcomer opens `scripts/kinds.py`, `scripts/check-docs-coverage.py`, the schemas in `docs/.iwe/schemas/`, and [Design catalog](../design.md).

## Step notes

### The page lists every view with its documentation page, and the checks keep it current

Some public views have no design page, among them `ForEach` and `NavigationStack`. Give each a short one, or list it once with its reasons; settle which by how many there are. The gate's lint must not need a built DocC archive if it does not today; if it would, compare that column where the archives already are, in `docs:lint`. Check: delete a page in a copy and see the check fail.

### Each view names the demos that are about it, or says why it has none

The names are those `mise run dev:launch` takes, and the check compares them with what `Examples/Sources/DemoSupport/Demos.swift` registers.

### The design kit fills its own column

It waits until the kit file is on `main`. `openpencil find <file> --type COMPONENT_SET` lists the sets in about two seconds. It reads one page of the file, so go through every page that `openpencil pages` names (`--page`); raise its limit of 100 results; read `--json`; and compare whole names, because its own search by name matches parts and ignores case. A view with a single look is a plain component (`--type COMPONENT`), a type that also returns each variant inside a set (`Look=Plain, Fold=Open`). Helpers carry a slash, as `Icon/check` does, and are not views. A machine without that tool, CI among them, must still pass: read the file directly, pin the tool in `mise.toml`, or keep a small listing of the names beside the kit that is written where the tool is and compared there.

## Decided

- A component set in the kit is named exactly after the view's Swift type, as `Card` is, and so is the plain component of a view with a single look. The name is the only link between the two.
