# AGENTS.md

- Be concise; load only the context needed for the task.
- Prefer local project files and tool help before web searches.
- Node tooling is the repository's pinned npm setup (`npm ci`); tools come from `mise install` (`mise.toml`).
- Local references before web searches:
  - Ratatui: `~/Developer/ratatui/ratatui/main/`
  - Ratatui crossterm backend: `~/Developer/ratatui/ratatui/main/ratatui-crossterm/`
  - Crossterm sources: `~/.local/share/cargo/registry/src/index.crates.io-1949cf8c6b5b557f/crossterm-0.29.0/`
- Project memory is the IWE workspace in `docs/` (`docs/index.md` maps it): `plans/` (one plan per piece of work; `docs/plans.md` is rendered from their frontmatter by `scripts/plans.py`), `research/` (research records), `architecture/` (durable decisions), `design/` (the component catalog; `docs/design/kinds.md` is rendered from the kind pages' frontmatter by `scripts/kinds.py`), `spec/` (the spec, one page per section, hub `docs/spec.md`), and `guides/` (contributor how-tos). Search it at the start of a task and whenever unsure, from `docs/`: `iwe find --fuzzy <terms> --lexical <terms>`, then `iwe retrieve -k <key>` (`iwe` comes from `mise install`; run it as `mise exec -- iwe` when mise is not activated, and without it fall back to `docs/index.md`, the hub pages, and `grep` over `docs/`, which hold the same content as plain Markdown). Record what you learn where it belongs as part of the change (a plan's Progress, Decisions, or Discoveries; a research record; an architecture page), and fix stale entries you find.
- Plans and research records follow the `planning` and `investigations` skills in `.agents/skills/`; the design catalog follows `design-catalog`; driving and checking a Tessera app with the `tessera` command line follows the `tessera` skill, and running, launching, and snapshot-testing Tessera's own demos follows `tessera-contributing`, which extends it; sketching a screen or demo before it is built and reviewing it after follows `tui-design`. Writing or changing a view's DocC page follows [Writing a view's page](docs/guides/writing-a-view-page.md). Slash commands for the recurring workflows live in `.agents/commands/`.
- Markdown prose is one paragraph per line (no hard wrapping); relative `.md` links; no raw HTML (`iwe normalize` rewrites pages into that shape). Swift code keeps the formatter's 90-column width.
- After editing anything under `docs/`, normalize only the documents you edited: `hk fix <path>…` (or `python3 scripts/check-iwe.py --fix docs/<page>.md`), which writes each named page exactly as the `iwe` check expects and touches no other file. Never run `iwe normalize` in `docs/` yourself, with or without `-k`: a bare `-k` leaves frontmatter as written, which the check then rejects, and without it every page is rewritten, which only the dedicated formatting commit does. Don't write a heading inside a block quote or a comment in frontmatter: iwe re-levels the heading and drops the comment. A fenced `markdown` block keeps a quoted heading.
- Swift Testing tests should use backticked, sentence-style function names.
- Prefer snapshots for structured state humans inspect as a whole; prefer direct assertions for small scalar/API-shape behavior.
- Sort protocol conformances alphabetically, e.g. `Equatable, Sendable`.
- Sort declarations alphabetically inside the groups the linters enforce, between `// swiftformat:sort:begin` and `:end` where a file has those markers. Leave methods in reading order, and keep an order that means something: the fields of a memberwise initializer, an enum's iterated or compared cases, a snapshot's fields.
- A comment says what the name and the type cannot (a rule, a reason, a unit, an order, what `nil` means); otherwise leave it out.
- Confine platform divergence (`#if os(...)`) to leaf seams: a single syscall/import shim, small typed platform values, or whole-file `sources:` splits in `Package.swift`. Keep shared logic and call sites platform-free instead of wrapping file bodies in `#if`.
- After code changes, run the narrowest relevant validation first, e.g. `swift test --filter <TargetOrTestName>` or `swift build`.
- During iteration, run focused checks (`swift test --filter ...`; `hk check` for the file-level checks on changed files and `hk check --staged` on staged ones, as `mise exec -- hk check` when mise is not activated). The checks are hk steps declared in `hk.pkl`, which the pre-commit hook and `mise run quality:lint` run too.
- Before handing work off for review or committing, run this gate in order and make every step pass. It is required, not optional — never hand off or commit on the strength of focused checks alone:
  1. `mise run quality:format` to auto-apply fixes (`hk fix --all`: SwiftLint `--fix`, swift-format, sorting of marked declarations, Prettier for YAML and JSON, `rumdl check --fix` for Markdown, the `iwe` form for each page of `docs/`, codespell's corrections). Prefer this over hand-fixing individual lint findings. It is repo-wide and mutating; committing everything it touches is fine, including formatter-only changes unrelated to your work.
  2. `mise run ci:gate` (macOS), which builds the package and the Examples once with warnings as errors, then runs both test suites, the scenario corpus, `quality:lint`, `docs:lint`, and `docs:pictures --check`, each once. A lane that fails stops no other, but a failed build skips the lanes that run what it builds. `--only <lane>` runs one lane again; logs are in `.build/gate/`. On Linux, run `mise run core:test`, `mise run quality:lint`, `mise run docs:lint`, and `mise run docs:pictures --check` instead.
  - Discard any `Package.resolved` change a plain SwiftPM command makes: Swift 6.3 rewrites the Swift 6.4 file unless it is given `--only-use-versions-from-resolved-file`, as every task gives it.
- Pull request titles must use conventional commit style.
- After editing Markdown, validate with the hk `rumdl` step (rumdl is pinned in `mise.toml`), and under `docs/` the `iwe` step, which compares the whole workspace with an unscoped `iwe normalize` of a copy:

  ```fish
  mise exec -- hk check <path>
  ```

- Commit only after validation passes, unless explicitly asked otherwise.
