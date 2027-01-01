---
type: plan
stage: active
created: 2026-12-30
order: 54
description: One page shows for every view whether it has a documentation page, a demo, and a component in the design kit.
---

# One table shows what each view still lacks

The owner wants every view to have a documentation page with pictures, a demo, and a component in the design kit, wherever each makes sense. One generated page shows how far that is: counts first, then what is missing, then a row for each view. What a script can find out is never typed in, so the page cannot claim what is not there.

## Steps

- [x] The page lists every view with its documentation page, and the checks keep it current
- [x] Each view shows the demos that are about it, or says why it has none
- [ ] The design kit fills its own column
- [x] The rules for contributors and agents name the page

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

`scripts/view_coverage.py` renders the page as `scripts/kinds.py` renders the kind table: from records in the repository, with `--check` in `mise run quality:coverage`, which `quality:lint` runs.

| Column             | Read from                                                                                                       |
| ------------------ | --------------------------------------------------------------------------------------------------------------- |
| View               | the `View` structs of `api/<Module>.txt`, and the `swift` field (or `component`) of the pages in `docs/design/` |
| Documentation page | the DocC sources, through `scripts/check-docs-coverage.py`: the page, its card, the gallery                     |
| Demos              | `static let views` of the demos that `Demos.swift` registers                                                    |
| Kit                | `docs/design/tessera-kit.txt`, the names of the components of `docs/design/tessera-kit.fig`                     |

"Does not apply" is `no_demo` or `no_kit` on the view's design page, with its reason. Views without a design page are few, so theirs are lines of `scripts/view-coverage-exceptions.txt`, which also names the public views that get no row. A newcomer opens `scripts/view_coverage.py`, the schemas in `docs/.iwe/schemas/`, and [Design catalog](../design.md).

## Step notes

### The design kit fills its own column

It waits until the kit file is on `main`. The script already reads `docs/design/tessera-kit.txt` once there is one: UTF-8, one component name per line, each a component set or a plain component; blank lines and lines that start with `#` are skipped, and so is a helper, whose name has a slash, as `Icon/check` does. Any other name that is no view fails the check, and so does the name of a view that says `no_kit`. Until the file is there the column shows `-`.

What is left is writing that listing from the kit, sorted. `openpencil find <file> --type COMPONENT_SET` lists the sets in about two seconds. It reads one page of the file, so go through every page that `openpencil pages` names (`--page`); raise its limit of 100 results; read `--json`; and compare whole names, because its own search by name matches parts and ignores case. A view with a single look is a plain component (`--type COMPONENT`), a type that also returns each variant inside a set (`Look=Plain, Fold=Open`). A machine without that tool, CI among them, only reads the listing, so settle what keeps the listing true to the kit file: the listing written and compared where the tool is, or the tool pinned in `mise.toml`.

## Decided

- A component set in the kit is named exactly after the view's Swift type, as `Card` is, and so is the plain component of a view with a single look. The name is the only link between the two.
