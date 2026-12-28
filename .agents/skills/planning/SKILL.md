---
name: planning
description: Use when the user commissions, resumes, or closes a plan in docs/plans/ ("plan X", "pick up the plan", "what's next on"), or commissions an investigation whose answer is a plan's Outcome. Keeps a plan short, true, and about what is still ahead.
version: 0.3.0
---

# Planning

A plan is one outcome the owner can try. He reads its top; the next session works from all of it. It holds what is still ahead: git keeps the rest. Plans live in `docs/plans/<slug>.md`, inside the `docs/` IWE workspace, and `docs/plans.md` is rendered from their frontmatter by `scripts/plans.py` (the quality gate fails while the hub is stale).

## When

- Only when the user asks. A bug you turn up goes to `docs/known-issues.md`; any other finding goes to the page it concerns, or to the user.
- One or two files with an obvious approach need no plan: say so and do the work.
- A commissioned question ("find out why X crashes") is a plan whose Outcome is the answer.

## File and frontmatter

Slug filename, no number. "Plan 034" in older text means the plan whose `order` is 34; `docs/plans.md` keeps the table. Slugs keep two branches from taking the same number.

```yaml
---
type: plan
stage: proposed # proposed | planned | active | done | cancelled
created: YYYY-MM-DD
completed: YYYY-MM-DD # only when done
order: 36 # next integer after the highest in docs/plans/
description: What the owner gets, in at most 25 plain words.
---
```

`proposed` waits for the owner's approval, `planned` has it, `active` is underway, `done` carries `completed`, and `cancelled` has an Outcome that says why and links what replaced it. `order` says when a plan was added, not what comes first; a plan names what it waits for in its Approach. The schema is `docs/.iwe/schemas/plan.yaml`. After changing any frontmatter field, run `scripts/plans.py` to re-render the hub.

## Shape

```markdown
# <What he gets>

<What he will be able to do, and why he wants it. At most 80 words.>

## Steps

- [x] <A finished result, by name>
- [ ] <The next result, by name>
- [ ] Owner: <what only he can do, and how long it takes>
- [ ] Waits: <what must happen that nobody here can hurry>, YYYY-MM-DD

## Calls

- <A choice of yours that he will see>. The other way: <what>.

## Done when

- <Something that can be checked>

## Not doing

- <What was refused or dropped>: <why>.

## Approach

<The shape of the solution, contracts the steps share, links to design pages, the files a newcomer opens first.>

## Step notes

### <An open step, by the same name>

<What it delivers and how to check it. Detail the next step or two; give later ones a sentence.>

## Decided

- <A rule that binds steps still open>.
```

- Leave out a heading with nothing under it.
- At most 3,000 words, 12 steps of 25 words, 5 calls, and 12 decided rules. More than that is two plans, or belongs on a design page.
- Steps are named by their result and carry no numbers. Each can be checked on its own, and the build stays green between them.
- One paragraph per line; relative `.md` links; no raw HTML. After editing, normalize only the plan you edited: `hk fix docs/plans/<name>.md` (or `python3 scripts/check-iwe.py --fix docs/plans/<name>.md`), never `iwe normalize` in `docs/` yourself; `hk check` (the `rumdl` and `iwe` steps) validates it.

## Build

- The next step is the first open one; there is no separate line for it. An open `Owner:` step holds every step below it, and so does a `Waits:` step until its date, so put independent work above them. Read the whole plan first, and do not reopen what is under `Decided`, `Not doing`, or `Calls` without new evidence.
- A step is finished in the commit with its work: tick it and delete its note. When a step lands in parts, delete each part from its note as it lands, so the note lists what is left. Pause after a step the owner asked to try; otherwise go on to the next. Evidence goes in the commit body, and in the pull request's body, since merges are squashed.
- What the owner can try reaches him as each piece lands, in one thread opened on the plan's first day, with a short message each time. Don't save the pieces up for a demo at the end.
- A choice the owner will see goes under `Calls`. One that binds an open step goes under `Decided`. One that outlives the plan goes, in the same commit, on the page that describes the system: `docs/spec/`, `docs/architecture/`, `docs/design/`, or `docs/guides/`. Any other goes in the commit body. Keep no log of decisions or discoveries in the plan.
- Dropped scope is deleted the same day, before building goes on, everywhere in the plan first, and in any plan that points to it; then it gets one line under `Not doing`. Text that stays gets built.
- When you stop midway, write `Where I stopped:` in that step's note.

## Close

In the commit that finishes the last step: set `stage: done` with `completed`; delete `Calls`, `Step notes`, and `Decided`, once each lasting rule in them is on its page; write `## Outcome` under the opening paragraph, at most 120 words on what shipped and what was left out; re-render the hub; and add a dated line to `docs/log.md`. Before text is deleted, everything in it that is still open has a place: another plan, `docs/known-issues.md`, or the owner's own list.

Older finished plans use other shapes (Progress, Slices, Decisions, Discoveries). They stay as they are. An unfinished one is rewritten into this shape before work on it goes on.
