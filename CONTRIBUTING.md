# Contributing to Tessera

Thanks for your interest in Tessera. This guide covers how to talk to the project, set up a development environment, and land a change that passes the quality gate.

Tessera is pre-1.0 and not ready for production use. The view and application-programming layer has no stable public API yet. Read [Project status](docs/project-status.md) for supported platforms, the roadmap, and documentation boundaries before proposing work.

By participating you agree to the [Code of Conduct](CODE_OF_CONDUCT.md).

## Talk first

Tessera is early and maintainer-led, so alignment before code saves everyone time.

- **Questions** → [open a Q&A Discussion](https://github.com/robfeldmann/tessera/discussions/new?category=q-a) with the relevant environment and what you are trying to understand.
- **Feature requests and design ideas** → [open an idea Discussion](https://github.com/robfeldmann/tessera/discussions/new?category=feature-requests-ideas) describing the user need, proposed behavior, benefit, alternatives, and scope.
- **Behavior that still needs confirmation** → [open an Issue Triage Discussion](https://github.com/robfeldmann/tessera/discussions/new?category=issue-triage) with the reproduction so far, expected and actual behavior, and environment details.
- **Confirmed reproducible bugs** → [open a bug report](https://github.com/robfeldmann/tessera/issues/new?template=bug.yml) with the minimal reproduction and redacted logs or snapshots when relevant.
- **Pull requests** → only after an issue or Discussion reaches agreement on the problem and direction. Unsolicited pull requests will be asked to start there.
- **Security-sensitive reports** → follow the private process in [SECURITY.md](SECURITY.md). Never disclose a vulnerability publicly.
- **Conduct incidents** → use the private reporting path in the [Code of Conduct](CODE_OF_CONDUCT.md), not a public issue.

Tessera is solo-maintained. Questions and reports are welcome, but triage may be slow and there is no guaranteed support response.

## Prerequisites

- The newest supported Swift, which `.swift-version` names: on macOS the Xcode that carries it, on Linux and Windows the swift.org release. The one before it is supported too; see [Toolchains](#toolchains).
- [mise](https://mise.jdx.dev/), which installs every other tool at the pinned versions in `mise.toml` (SwiftLint, rumdl, hk, codespell, Node, Python, and the rest) and runs the tasks in `mise-tasks/`; swift-format comes from the selected Xcode toolchain on macOS. It also installs Zig, which only a move to another libghostty-vt release uses: builds and tests link libghostty-vt from a prebuilt artifact bundle ([Updating Ghostty VT](docs/guides/updating-ghostty-vt.md))
- On Linux, `unzip`, which SwiftPM uses to unpack that bundle
- Python 3 (repository-local spelling tool and local documentation previews)

The quality checks and `mise run docs:lint` run on macOS and Linux, not on Windows. CI runs `mise run quality:lint` on both.

## Toolchains

The newest release and the one before it are supported, newest with newest and older with older ([Supported toolchains](docs/architecture/toolchain-lanes.md)). Each cell below names the check that tests it:

| Supported      | Newest | Newest checked by                                                            | Older | Older checked by                                                           |
| -------------- | ------ | ---------------------------------------------------------------------------- | ----- | -------------------------------------------------------------------------- |
| Swift          | 6.4.4  | every `newest / …` check                                                     | 6.3.3 | every `older / …` check                                                    |
| Xcode          | 27.3   | `newest / test (macOS)`, `newest / test (macOS, Examples)`                   | 26.6  | `older / test (macOS)`, `older / test (macOS, Examples)`                   |
| macOS          | 27     | `newest / test (macOS)`, `newest / test (macOS, Examples)`                   | 26    | `older / test (macOS)`, `older / test (macOS, Examples)`                   |
| Ubuntu         | 26.04  | `newest / test (Ubuntu)`, `newest / test (Ubuntu, Examples)`                 | 24.04 | `older / test (Ubuntu)`, `older / test (Ubuntu, Examples)`                 |
| Windows Server | 2025   | `newest / test (Windows Server)`, `newest / test (Windows Server, Examples)` | 2022  | `older / test (Windows Server)`, `older / test (Windows Server, Examples)` |
| Windows 11     | 26H2   | not tested automatically                                                     | 25H2  | `older / test (Windows 11)`, `older / test (Windows 11, Examples)`         |

A pull request runs the newest set, which the local gate, DocC, and Pages use too. The older set runs every night that `main` has changed, on a pull request labeled `test-older-versions`, on demand, and before a release is drafted. Each set also builds and runs a consumer that depends on Tessera by version (`<set> / version consumer (<system>)`, and `older / version consumer (macOS, Intel)`) and cross-builds the libraries with the Static Linux SDK (`<set> / static Linux SDK`). The macOS VMs, `tessera-macos-<major>`, run either set on a clean system.

`.swift-version` names the newest Swift, and [`supported-versions.json`](scripts/config/supported-versions.json) names every supported version; a quality check fails when another file disagrees with it, or when a table rendered from it is out of date (`hk fix` rewrites the tables). The floor for consumers stays `swift-tools-version: 6.3` and macOS 26: code must compile on both toolchains without raising either, and any API that needs the macOS 27 SDK goes behind `#available` at a leaf seam.

Select a toolchain locally:

- macOS: `mise` sets `DEVELOPER_DIR` to the newest set's Xcode when it is installed, and to the `xcode-select` choice otherwise. It replaces a `DEVELOPER_DIR` you set, so build with the older Xcode by running SwiftPM directly:

  ```sh
  DEVELOPER_DIR=/Applications/Xcode-26.6.0.app/Contents/Developer swift test --no-parallel --scratch-path .build/older --only-use-versions-from-resolved-file
  ```

  (Adjust the path to where the older set's Xcode is installed; `xcodes` names it by its full version.) CI selects `/Applications/Xcode_<version>.app` through `.github/actions/setup-swift`, whose `xcode` input defaults to Xcode 27.3.
- macOS VMs: `mise run vm:macos-base` builds a base for each set's macOS with that set's Xcode, so `mise run vm:macos-check` runs either toolchain on a clean system ([Tessera VMs](docs/guides/vms.md)).
- Lima: each supported Ubuntu has a guest with its set's Swift; `mise run vm:linux-test` runs the newest and `mise run vm:linux-test 24.04` the older. `TESSERA_LINUX_SWIFT_VERSION=<version>` runs a guest's suite on another release for one run, installing it with swiftly on first use.
- Windows: `mise run vm:windows-provision` installs the Swift release `.swift-version` names.
- Linux cross-compilation (`mise run linux:build`) picks the Static Linux SDK that matches the active compiler from `scripts/config/swift-sdks.json`, falling back to `.swift-version`'s.

The resolved files (`Package.resolved`, `Examples/Package.resolved`, and the workspace's) are as the newest Swift writes them, and a plain `swift build`, `swift test`, or `swift package` command on it leaves them alone. Only an older Swift rewrites them: a dependency's Swift 6.4 manifest adds swift-issue-reporting, and Swift 6.3 drops that pin, as does building the bare package in the older Xcode. The `mise run` tasks pass `--only-use-versions-from-resolved-file`, which leaves the files alone on both toolchains; pass it yourself when you run SwiftPM 6.3 directly, and discard any change a plain command makes (`git checkout -- Package.resolved`). Xcode's equivalent is the user default `defaults write com.apple.dt.Xcode IDEPackageOnlyUseVersionsFromResolvedFile -bool YES` (`xcodebuild -onlyUsePackageVersionsFromResolvedFile` for one command); it applies to every project, so Xcode uses each project's resolved file as written instead of updating it. Regenerate the files with the newest toolchain only, as [Supported toolchains](docs/architecture/toolchain-lanes.md) describes. CI fails a resolved file that is out of date for either toolchain.

## Setup

Install [mise](https://mise.jdx.dev/getting-started.html) first (`brew install mise`, or the installer on that page); it provides every other pinned tool. On macOS a `Brewfile` installs the host packages mise cannot (swiftly, Lima, UTM):

```sh
brew bundle install        # or install the tools above individually and put them on PATH
```

Then bootstrap the repository-local tooling and git hooks:

```sh
mise install               # every pinned tool in mise.toml (mise.lock records the versions)
npm ci                     # pinned Prettier (YAML and JSON)
mise run setup:hooks       # hk: the pre-commit quality steps and Conventional Commit checks
```

After changing a tool in `mise.toml`, run `mise lock` and commit `mise.lock` together with the sidecars under `.mise/locks/`: CI installs with `--locked` and fails without them. Node tools come through plain npm and the committed `package-lock.json`; npm ships with Node, so a Swift contributor needs no pnpm or Corepack.

Run tasks with `mise run <task>` (`mise tasks` lists them, grouped as `core:`, `quality:`, `docs:`, `ci:`, `linux:`, `vm:`, and `setup:`), or [activate mise](https://mise.jdx.dev/getting-started.html#activate-mise) in your shell so the tools are on `PATH` and your shell completes every task and its arguments.

Optional platform tooling for cross-platform testing:

- [Tart](https://tart.run/) (from `mise install`) — macOS VMs with a clean Xcode, driven by the `vm:macos-*` tasks.
- [Lima](https://lima-vm.io/) — Docker-free Linux test runs, driven by the `vm:linux-*` tasks.
- [UTM](https://mac.getutm.app/) — the Windows 11 ARM64 VM, driven by the `vm:windows-*` tasks.

## The development loop

Tasks are grouped by area; run `mise tasks` to list them. The fastest inner-loop commands while editing:

```sh
mise run core:build            # build the package
mise run core:test             # full Swift test suite (non-parallel, as CI runs it)
mise run core:test-parallel    # the same suite in parallel; must stay green
mise run core:example          # run an example from the Examples package
mise run dev:apps              # list the demos the tessera CLI can launch
mise run dev:launch counter    # run one demo in this terminal (q quits)
mise run dev:run Examples/Scenarios --repeat 2   # run the scenario corpus twice, as CI does (add --pretty for the text form)
mise run dev:shot counter mobile      # print one demo's screen as text
```

Run the narrowest relevant check first, then widen:

```sh
swift test --filter TesseraTerminalTests   # focused tests
hk check                                   # the file-level steps on changed files only (hk check --staged: the staged ones)
```

### The quality gate

Before opening a PR or handing work off, run this gate in order and make every step pass – focused checks alone are not sufficient:

```sh
mise run quality:format  # 1. auto-apply SwiftLint --fix, swift-format, and markup formatting (mutates)
mise run ci:gate         # 2. every check, each once (macOS)
```

`ci:gate` builds the package and the Examples with [warnings as errors](#compiler-warnings), then runs both test suites, the scenario corpus, `quality:lint`, `docs:lint`, and `docs:pictures --check`. A lane that fails stops no other, but a failed build skips the lanes that run what it builds. `mise run ci:gate --only lint` runs one lane and what it needs, `--list` names them, and each lane's log is in `.build/gate/`. It refuses to run in a checkout on a network volume, where builds and DocC fail at random: commit, and run it on that commit in a checkout on a local disk. A change to the gate itself also passes `mise run ci:gate-selftest`, which seeds one fault at a time and requires the lane that owns it to fail. `mise run ci:gate-times <before> <after>` compares the test events of two whole gates (not `--only` runs), each a copy of `.build/gate/`, and names new tests that take long together and suites that grew; it only advises. On Linux, run `mise run ci:check` and `mise run docs:lint` instead; CI's Documentation workflow validates DocC on Linux. After editing Markdown, validate it with `hk check <path>`.

### Compiler warnings

A Swift warning in the package or the Examples, tests included, fails CI. The `test` jobs of both sets, `test (Ubuntu, parallel)`, `lint` and `lint (Ubuntu)` where they compile, and the library build of `static Linux SDK` set `TESSERA_WARNINGS_AS_ERRORS=1`, which makes both manifests treat warnings as errors. `test (Ubuntu, parallel)` reports a failure without blocking a merge.

An everyday `swift build`, `mise run core:test`, and `mise run dev:*` only warn. To check before pushing, run `mise run ci:gate --only build`, which sets the variable for the package, the Examples, and their tests. `mise run ci:check` sets it for what it compiles, which leaves out the Examples' tests. You can also set it on a command; the VM tasks pass it into their guest, where they build and test the package but not the Examples:

```sh
TESSERA_WARNINGS_AS_ERRORS=1 swift build --build-tests --only-use-versions-from-resolved-file
TESSERA_WARNINGS_AS_ERRORS=1 swift build --build-tests --only-use-versions-from-resolved-file --package-path Examples
TESSERA_WARNINGS_AS_ERRORS=1 mise run vm:linux-test   # or vm:windows-test
```

Some warnings appear only on one platform or toolchain, so a clean macOS build does not rule out a failure on Linux, Windows, or the other [toolchain](docs/architecture/toolchain-lanes.md). Warnings from dependencies, the C targets, and the linker do not fail a build, and a package that depends on Tessera by version never sees Tessera's warnings.

The file-level checks are hk steps declared once in `hk.pkl`, each with the files it applies to: `swiftlint`, `swift-format`, and `sort-declarations` (Swift sources and tests of the package, the Examples package, and the DevTools package, and the manifests; `sort-declarations` runs the `sortDeclarations` rule of [SwiftFormat](https://github.com/swiftformat/SwiftFormat) alone, on what stands between `// swiftformat:sort:begin` and `:end`), `prettier` (YAML, JSON, and the few script and stylesheet files), `rumdl` (Markdown), `iwe` (the `docs/` workspace in `iwe normalize` form: its check compares the whole workspace with an unscoped normalize of a copy and validates links and anchors, and its fix writes only the pages it is given), `codespell` (every text file), `supported-versions` (every text file but the plans, research, and design records, against the [version file](scripts/config/supported-versions.json)), and `docc` (DocC catalogs, on macOS and Linux, one `mise run docs:lint` for however many files changed). The pre-commit hook runs them on the staged files, `hk check` on the changed files, `hk check --staged` on the staged files, and `hk check --all` on every file; `mise run quality:lint` and CI run that last form, without the `docc` step, beside the repository-wide checks (wireframes, architecture, the docs check's tests, plans hub, release notes, TOML). `mise run setup:hooks` installs the hook so that it runs `mise x -- hk run pre-commit` in your checkout: the tools resolve from its trusted `mise.toml` whether or not mise is activated in the shell that commits. Where mise is not activated, run `mise exec -- hk check` for the same checks by hand.

Only `mise run quality:format` (which runs `hk fix --all`, spelling corrections included) and `hk fix` mutate files — review their diffs. Committing everything the formatter touches is fine, including formatter-only changes. Hooks run non-mutating checks only and never autoformat. The `iwe` step's fix writes only the pages under `docs/` it is given, each in the form its check expects, and refuses an unscoped run, so a page you did not edit is never rewritten; `scripts/check-iwe.py --fix docs/<page>.md…` is the same command by hand.

[How the quality gate works](docs/architecture/quality-gate.md) says why it is built this way. When a build or a test fails in code you did not change, see [When a build or a test misbehaves](docs/guides/when-a-build-misbehaves.md). If a checkout or worktree behaves unexpectedly, run `mise run core:doctor` and see [Local development state](docs/guides/local-development-state.md), which explains which artifacts are per-checkout, machine-global, or VM-local.

## Pull request workflow

1. Reach agreement in an issue or Discussion.
2. Fork and branch (`git checkout -b feat/short-description`).
3. Make the change with tests and documentation.
4. Pass the [quality gate](#the-quality-gate).
5. Commit using [Conventional Commits](https://www.conventionalcommits.org/) — the same policy is enforced locally and in CI (`feat: add focus routing`, `fix: restore modes on SIGHUP`).
6. Push and open a PR describing intent, user-visible behavior, validation performed, and any compatibility or breaking-change notes. Do not include secrets.

PR titles must use Conventional Commit style.

## Changelog and commit tools

[`CHANGELOG.md`](CHANGELOG.md) is the canonical release history. Add one entry for each notable user- or contributor-visible change under `Unreleased`. Use only these headings: `Breaking Changes`, `Added`, `Changed`, `Deprecated`, `Removed`, `Fixed`, and `Security`. Choose the heading by effect rather than commit type; documentation and tooling changes belong under the standard heading whose behavior they affect. Omit internal planning and mechanical changes.

Each entry must be a concise, self-contained bullet on one physical line. The supported commit tools rebuild `Unreleased` with different valid blank-line layouts, so a file-level rumdl directive allows either layout while all other Markdown rules remain enforced.

Release-note labels are `breaking-change`, `enhancement`, `bug`, `documentation`, `dependencies`, and `maintenance`. Apply `skip-release-notes` only to changes that should not appear in GitHub-generated notes. These labels control the generated GitHub release presentation; they do not add headings to the canonical changelog.

## Documentation

The project's documents live in one [IWE](https://iwe.md) workspace, `docs/`, mapped by [`docs/index.md`](docs/index.md): the [spec](docs/spec.md) (one page per section), [plans](docs/plans.md), [research records](docs/research.md), [architecture decisions](docs/architecture.md), the [design catalog](docs/design.md), and [contributor guides](docs/guides.md). Each directory has a frontmatter schema in `docs/.iwe/schemas/`; `iwe schema validate` from `docs/` checks every page, and `iwe find --fuzzy <terms>` and `iwe retrieve -k <key>` search and read it. `docs/plans.md` is rendered from the plans' frontmatter by `scripts/plans.py` and the quality gate fails while it is stale, so edit a plan's `stage`, `order`, or `description` and re-run the script rather than the hub.

Two files in the repository hold the public surface, so that a change to it shows in the diff. `api/<Module>.txt` lists the public API of each of the five modules `Tessera` exports, one declaration per line, without what is SPI. A protocol's requirement is marked `requirement`, so a default implementation is a line of its own. A listing cannot show every break: review `~Copyable`, `~Escapable`, an enum case's raw value, and a public name that begins with `_` in the source. `mise run docs:lint` fails when a listing differs from the build, when two modules declare the same top-level name, or when `Tessera` itself declares something; `mise run quality:api` writes the listings again, from a checkout on a local disk. `scripts/spi-importers.txt` lists the files under `Examples/` and `Snippets/` that import a module with `@_spi(Kinds)`. The list is there to shrink: the `check-target-imports` hook fails for a file that imports so and is not listed, and for a listed file that no longer does, and `python3 scripts/check-target-imports.py --write-spi-importers` rewrites it.

DocC catalogs beside the sources (`Sources/*/*.docc`) stay the reference for the public API; `mise run docs:lint` validates them on macOS and Linux, and fails when a public view has no page, a page leaves out one of its view's initializers or methods, has code typed into it instead of quoted from a sample, or has no card in the gallery, or a modifier on `View` or a sample is on no page; `scripts/docs-coverage-exceptions.txt` lists the exceptions, each with its reason. It needs a checkout on a local disk; in one on a network volume the commit hook leaves the check to the gate. The pictures of views come from the compiled samples under `Snippets/<Module>/`, and those of whole apps from the list `APPS` in `scripts/docs-pictures.py`; after changing a sample or how a view draws, run `mise run docs:pictures` and look at what changed. When a picture changed and no page that shows it did, the documentation job of the pull request warns on the page, whose sentences and alternative text need another read; `mise run docs:pictures --reread origin/main` prints the same. [Writing a view's page](docs/guides/writing-a-view-page.md) covers the pages, the samples, and the pictures. Markdown prose is one paragraph per line (no hard wrapping) with relative `.md` links and no raw HTML, because `iwe normalize` rewrites pages into that shape; Swift code keeps the formatter's 90-column width. [rumdl](https://github.com/rvben/rumdl) lints every Markdown file (`.rumdl.toml`; `hk check <path>`, or `mise run quality:format` to apply its fixes) and rewraps no prose; in `docs/`, `iwe normalize` is the one formatter, and the `iwe` hk step holds the workspace in its form (`mise run quality:docs` runs the check's tests). After editing anything under `docs/`, normalize only the documents you edited: `hk fix <path>…` (or `python3 scripts/check-iwe.py --fix docs/<page>.md`), which writes each named page exactly as the check expects and touches no other file. Never run `iwe normalize` in `docs/` yourself, with or without `-k`: a bare `-k` leaves frontmatter as written, which the check then rejects, and without it every page is rewritten, which only the dedicated formatting commit does. Don't write a heading inside a block quote or a comment in frontmatter: iwe re-levels the heading and drops the comment. A fenced `markdown` block keeps a quoted heading. Prettier stays for YAML and JSON only, because nothing else in the repository formats those.

## Coding standards

Match the surrounding code and the repository conventions:

- **Formatting**: 2-space indentation, no tabs; 90-character lines (`.swift-format` wraps at that width); trailing commas in multi-line arrays and dictionaries. `mise run quality:format` is authoritative — prefer it over hand-fixing individual findings.
- **Ordering**: imports sorted alphabetically; declarations sorted alphabetically inside the groups the linters enforce ([`AGENTS.md`](AGENTS.md) names the exceptions); protocol conformances sorted alphabetically (e.g. `Equatable, Sendable`).
- **Naming**: follow the Swift API Design Guidelines — camelCase for values and functions, PascalCase for types.
- **Comments and docs**: document public APIs. Comments and DocC describe enduring behavior, ownership, and invariants — never plan/phase/slice/step numbers, temporary delivery status, or future timing. Roadmap sequencing belongs in planning and spec documents only.
- **Platform divergence**: confine `#if os(...)` to leaf seams — a single syscall/import shim, small typed platform values, or whole-file source splits in `Package.swift`. Keep shared logic and call sites platform-free.
- **Concurrency**: Swift 6 language mode with strict concurrency. Prefer structured concurrency and actors for shared mutable state. Do not blanket-apply `Sendable` to silence warnings — non-sendability is a feature when it prevents invalid cross-domain use.

## Testing

- Write tests with [Swift Testing](https://developer.apple.com/documentation/testing), using backticked, sentence-style function names, e.g. ``@Test func `restores modes on SIGHUP`()``.
- Prefer snapshots for structured state a human inspects as a whole (graph dumps, layout trees, buffers, styles, rendered output). Prefer direct `#expect`/`#require` assertions for small scalar values, API-shape checks, and identity/lifetime relationships.
- Keep tests deterministic and isolated: explicit input scripts, injected clocks, and bounded drains — never `Task.yield()` or wall-clock sleeps to "let the UI catch up." Tests must be safe under the full parallel suite: `mise run core:test-parallel` runs it, and a non-required CI job (`test (Ubuntu, parallel)`) guards it.
- [Writing a test](docs/guides/writing-a-test.md) has what makes a test hang or pass on one platform only.
- Cover edge cases and error conditions, and test behavior and invariants rather than incidental defaults or plumbing.

## Cross-platform testing

CI runs the full suite on the systems [Toolchains](#toolchains) names a check for, with Ghostty-backed snapshot coverage. Locally you can validate other platforms from macOS. The macOS and Linux VMs are Tessera's own `vm:` tasks; [Tessera VMs](docs/guides/vms.md) covers where their disks live, how they are named, and the SSH setup.

### macOS

A macOS VM runs the check matrix on a clean macOS with only one set's Xcode installed, which catches anything that passes only because of your host's setup. Build a base once per release (Tart pulls a Cirrus Labs vanilla image of tens of GB and installs Xcode into it), then clone a work instance from it:

```sh
mise run vm:macos-base 26 --xcode host   # copy this Mac's Xcode 26.6; --xcode xcodes downloads it with your Apple Account
mise run vm:macos-clone 26               # tessera-macos-26
mise run vm:macos-push tessera-macos-26  # deliver the working tree to ~/tessera in the guest
mise run vm:macos-check tessera-macos-26 # ci:check, docs:lint, and core:examples in the guest
mise run vm:macos-stop tessera-macos-26
```

Use `27` for the newest set.

### Linux

Compile-check the library targets against the Static Linux SDK (x86_64 and aarch64 musl) without a VM; it does not run tests:

```sh
mise run linux:build           # installs the SDK pinned in scripts/config/swift-sdks.json first
```

The SDK needs a swift.org toolchain; Xcode's compiler rejects its modules. With swiftly, either setup works on macOS: when swiftly is linked and its toolchain is the active `swift`, the task uses it as is, and when Xcode's compiler is active (swiftly unlinked, or no swiftly `swift` on `PATH`), the task runs swiftly's toolchain of the same version (`swiftly install` with the version in `.swift-version`). Without a swift.org toolchain it stops with that advice. CI's `static Linux SDK` job runs the same build on Linux, so a Mac without that toolchain can rely on CI.

Run the Linux test suite in a [Lima](https://lima-vm.io/) VM (no Docker):

```sh
mise run vm:linux-start        # create/start the VM; set TESSERA_LINUX_VM_NAME for parallel worktrees
mise run vm:linux-test         # full Linux suite from macOS; `vm:linux-test 24.04` for the older set
mise run vm:linux-test -- --filter PlatformHandlesTests   # focused; keeps --jobs 2 --no-parallel
mise run vm:linux-stop         # then `mise run vm:linux-delete` for a fresh environment
```

The older names (`linux:start`, `linux:test`, `linux:stop`, `linux:shell`, `linux:delete`) still run these tasks.

### Windows

Windows on Apple silicon runs in a [UTM](https://mac.getutm.app/) guest driven by the `vm:windows-*` tasks; [Windows VM with UTM](docs/guides/windows-vm.md) covers first-time setup from an ISO or an existing bundle, snapshots, SSH, and troubleshooting. After setup the loop is:

```sh
mise run vm:windows-push                # deliver the working tree to the guest
mise run vm:windows-test                # add `-- --filter WindowsInputLoopTests` to focus
mise run vm:windows-stop --quit         # shut the guest down and quit UTM
```

`vm:windows-test` links libghostty-vt from the published artifact bundle, as every build does; nothing in the guest builds it with Zig.

For manual GUI validation, run a Tessera demo in each host you support — Windows Terminal (PowerShell), PowerShell in classic conhost, and `cmd.exe` — and verify arrow keys, `q` clean exit, `Ctrl-C` cleanup, resize-driven redraw, and terminal restoration (prompt returns with normal echo, a visible cursor, and the primary screen active).

To spend fewer hosted CI minutes: validate locally before pushing, keep the `skip-ci` label on draft PRs until a hosted run is needed, push one fixup commit per attempt so concurrency cancels obsolete runs, and rerun only failed jobs.

## Repository governance

The `main` branch is protected by an active repository ruleset. Changes merge through squash pull requests with one approving review from the code owner, resolved review threads, linear history, and signed commits. The owner emergency bypass is limited to a pull request; direct pushes do not bypass the ruleset.

Every pull request must pass these required checks:

- `CI gate`
- `conventional commits`
- `lint`, `lint (Ubuntu)`
- `newest / test (macOS)`, `newest / test (macOS, Examples)`, `newest / test (Ubuntu)`, `newest / test (Ubuntu, Examples)`, `newest / test (Windows Server)`, `newest / test (Windows Server, Examples)`
- `Documentation gate`
- `DocC validation (Linux)`
- `newest / version consumer (macOS)`, `newest / version consumer (Ubuntu)`, `newest / version consumer (Windows Server)`
- `newest / static Linux SDK`

The `skip-ci` label deliberately fails the two gate checks. Remove it before requesting review or merge. GitHub Actions require full commit-SHA pins and are restricted to GitHub-owned actions plus the reviewed `SwiftyLab/setup-swift`, `jdx/mise-action`, and draft-release actions. Dependabot checks Swift, npm, and GitHub Actions dependencies monthly.

Discussions, automatic merge after requirements pass, and automatic deletion of merged head branches are enabled. Maintainers squash each pull request so `main` retains one reviewed, Conventional Commit-style subject per change.

## Terminal lifecycle verification

Terminal lifecycle, signal-handling, and renderer changes need manual verification in a real terminal in addition to unit tests. Use two panes — one running a fixture, one sending signals:

```sh
swift run --package-path Examples LifecycleModesDemo   # pane 1
pgrep -fl LifecycleModesDemo && kill -TERM <pid>       # pane 2
```

Verify before merging such changes:

- `Ctrl-C` returns the shell with normal echo and the primary screen visible.
- `SIGTERM` (and, if practical, `SIGHUP` via closing the pane) restores the terminal.
- Repeated resizes keep the fixture responding and repainting the full screen.
- Interrupting an active redraw leaves no half-rendered frame in supported terminals, and unsupported terminals still recover modes and the primary screen.
- After an injected write/flush failure, the next successful draw repaints conservatively rather than trusting partially written damage bytes.

If a development build ever wedges your terminal, use the recovery commands in the README's [Terminal recovery](README.md#terminal-recovery) section.

## Source-release checklist

Tessera releases source only from `main`. The first public release is `v0.1.0`; subsequent tags use `v<SemVer>`. Before 1.0, increment the minor version for breaking API changes or substantial new capability and the patch version for backward-compatible fixes. Never move or reuse a tag that has been published; a repository ruleset refuses to move or delete a tag that starts with `v`.

The dated version section in `CHANGELOG.md` is the canonical GitHub Release body and the content delivered to release-feed subscribers. `scripts/release_notes.py` extracts that section without rewriting it, adds a link to the tagged changelog, and fails on missing, duplicate, empty, wrapped, unsupported, or out-of-order content. GitHub-generated notes are appended afterward as supplementary pull-request links and contributor attribution.

For each release:

1. Start from an up-to-date, clean `main` checkout and choose the SemVer version.
2. Confirm the proposed tag is absent locally and remotely with `git tag --list v<version>` and `git ls-remote --tags origin refs/tags/v<version>`.
3. Finalize `CHANGELOG.md`: replace `Unreleased` content with a dated `[<version>]` section, add a new empty `[Unreleased]` section, and update comparison links. For the first release, compare `Unreleased` from `v0.1.0`; for later releases, link the new version to the previous tag.
4. If the release contains `Breaking Changes`, put reviewed migration guidance directly in that changelog section so the extracted release body and RSS/Atom entry include it.
5. Update the README dependency example from `main` to the exact released version and add or refresh a release badge only after its destination exists.
6. Run `python3 scripts/release_notes.py v<version>`, inspect `.build/release-notes.md`, and confirm every category and bullet exactly matches the dated changelog section.
7. Pass the [quality gate](#the-quality-gate), and read [Known issues](docs/known-issues.md): each is fixed, or the maintainer accepts it and the changelog section says so.
8. Merge the finalized release changes to `main` and test the older set on that commit with `gh workflow run older.yml --ref main`, since a pushed tag that fails costs a version number. When it passes, create an annotated tag with `git tag -a v<version> -m "Tessera v<version>"`.
9. Push only the tag, then immediately verify that a fresh external Swift package resolves the tagged dependency declaration shown in the README.
10. Run the **Draft release** workflow from the tag: `gh workflow run release.yml --ref v<version>`, or pick the tag under **Use workflow from** in the Actions tab. A run from anything but a `v<SemVer>` tag is refused. It runs the older set on the tag's commit, and only when every job of it passes regenerates `.build/release-notes.md` and creates or updates a draft titled `Tessera v<version>`. A failed or canceled run, or one whose tag moved while it ran, drafts nothing and leaves an earlier draft of that tag as it was, so delete that draft. The curated changelog text remains first; [`.github/release.yml`](.github/release.yml) controls the generated pull-request list appended beneath it.
11. Review the rendered draft for exact changelog wording, migration guidance, PR categories, contributor attribution, comparison links, and Markdown layout. The workflow must never publish automatically.
12. Publish only after the tag, comparison links, draft body, generated notes, and anonymous package resolution all pass. Verify the release page, README links, and the release's entry in `https://github.com/robfeldmann/tessera/releases.atom` after publication.

Any failed check is a release hold. Before tagging, fix the release commit and rerun the gate. After a tag is visible remotely, do not force-move it: keep the release unpublished, fix `main`, and choose a new SemVer version. After publication, correct the problem with a new release rather than rewriting published history.

## Review process

All submissions require review. Reviewers check correctness and completeness, adherence to the coding standards above, test coverage, documentation, and performance implications.

## License

By contributing, you agree that your contributions will be licensed under the [Apache License 2.0](LICENSE).
