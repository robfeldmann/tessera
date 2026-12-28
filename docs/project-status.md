# Project Status

Tessera is an early, pre-1.0 Swift foundation for terminal applications. It is useful for local experimentation, but it is not ready for production use. The terminal substrate (`TesseraTerminal`) is usable today; the view and application-programming layer (`Tessera`) is under active development and does not yet offer a stable public API.

This document is the canonical status, roadmap, and documentation-boundary reference. The root [README](../README.md) stays intentionally light and defers here for detail.

## Supported Today

Tessera targets macOS, Linux, and Windows with Swift 6.3 or later. `.swift-version` names the newest supported toolchain, and the one before it is supported too ([Supported toolchains](architecture/toolchain-lanes.md)). Current continuous testing covers only these environments:

| Platform | Tested configuration                                                                                                    | Toolchains               | Architecture       |
| -------- | ----------------------------------------------------------------------------------------------------------------------- | ------------------------ | ------------------ |
| macOS    | macOS 27 (CI); macOS 26.6 (CI and project macOS VM)                                                                     | Xcode 27.3; Xcode 26.6   | Apple silicon      |
| Linux    | Ubuntu 26.04 (CI); Ubuntu 24.04 (CI and project Linux VM)                                                               | Swift 6.4.4; Swift 6.3.3 | x86_64 (CI), ARM64 |
| Windows  | Windows Server 2025 (CI); Windows 11 ARM64 UTM guest, tested by hand (1322 tests passed with Swift 6.3.3 on 2026-12-08) | Swift 6.4.4 (CI)         | x86_64 (CI), ARM64 |

Continuous integration runs the full test suite on all three platforms with Ghostty-backed output snapshot coverage (via `libghostty-vt`), including Windows. `libghostty-vt` comes from a prebuilt artifact bundle that Tessera publishes for the libghostty-vt release it uses, so neither Tessera's builds nor an app that depends on Tessera by version need Zig; a CI job checks that by-version path on all three platforms. The Xcode 27 leg runs on GitHub's `xcode-27` preview image and is not yet a required check.

### Planned platform widening

As the view layer matures, Tessera will broaden the supported and _tested_ range along these axes. None of the following are guaranteed yet; each lands when it is verified in CI or by a contributor:

- Older and newer macOS releases beyond the single pinned version, and Intel (`x86_64`) coverage alongside Apple silicon.
- Additional Linux distributions and releases beyond the pinned Ubuntu VM, and `x86_64` alongside ARM64.
- Windows `x86_64` alongside ARM64.

Contributions that validate other OS versions, distributions, or architectures are welcome — see [CONTRIBUTING.md](../CONTRIBUTING.md).

## Component Demos

Each view component will ship with a small standalone demo that shows what it does and how to use it. The demos also render headlessly at fixed sizes, so they double as the snapshot fixtures that test each component, and they will later be assembled into an introductory demo app.

## View Components (in development)

The view layer is under active construction and has no stable public API yet. Foundations have landed, and all 64 kinds are drawn but still behind a hidden import.

**Landed foundations** (`TesseraCore`, `TesseraLayout`, `TesseraWidgets`):

- An explicit, inspectable `ViewGraph` with reconciliation, identity, environments, and immutable diagnostics.
- `View`, `ViewBuilder`, `ForEach`, `AnyView`, `EquatableView`, and `Text` (grapheme/width-aware).
- The integer-cell `Layout` protocol, `VStack`/`HStack`/`ZStack`, `Spacer`, `frame`, `padding`, `layoutPriority`, and the shared `Flex` solver.
- `ScrollView` and `SplitView` foundations with negotiated pane geometry.

**In 1.0:**

- Styling and decoration: inherited semantic `Style` values and tones, styled text, borders, `Box`, `overlay`, `background`, a focus border, and the shared `ScrollIndicator`.
- Focus and input: document-order focus, key routing, responder bubbling, a `KeyLegend` built from key bindings, and mouse hit testing with hover.
- Controls: the kinds `Button`, `Toggle`, `Picker`, `PickerSheet`, `Slider`, `Input`, `Field`, `Editor`, `Otp`, `CalendarView`, and `DateView`.
- Collections and layout: the kinds `List`, `Item`, `Section`, `Tree`, `Table`, `Scroll`, `Split`, `Row`, and `Col`, with the wrapping and `ViewThatFits` layouts that kinds use and no kind of their own. The `Grid` layout is on the 1.0 list and not built; [Tessera 1.0](plans/version-1-0.md) decides whether it stays.
- Status and content: the kinds `ProgressView`, `Meter`, `Badge`, `Tabs`, `Empty`, `KV`, `Md`, `Code`, `Image`, `Status`, and `Toast`, with a small animation path for spinners and elapsed time (`Spinner`, `Elapsed`).

`Stepper`, `MultiPicker`, and `NavigationSplitView` are not in 1.0. The [design catalog](design.md) (`docs/design/`) is the authoritative contract for each component's anatomy, state, sizing, input, and degradation.

## Roadmap

The view layer of spec Phase 4 is built as a kind library: one view for each kind it takes from the Tern Surface Protocol's inventory, drawn in cells and, through an optional product, sent to a surface that draws the kinds itself ([the kind layer](spec/phase-4/the-kind-layer.md)). All 64 kinds are drawn and tested in every state, and demo pages show them at work. They are still behind a hidden import.

What comes next, each with its plan:

- [Every finished view is public](plans/public-views.md), with a documentation page for each.
- [The calendar speaks other languages](plans/calendar-languages.md).
- [An app that introduces Tessera](plans/intro-app.md).
- [The first beta](plans/first-beta.md): the public call that runs an app, the guides, and the first tag.
- [Tessera 1.0](plans/version-1-0.md): example apps, tutorials, a performance pass, and names that stay.

[The plans](plans.md) list the rest.

That work will also broaden the OS versions Tessera supports and tests. The first public source release will follow the release gate. The complete design and implementation plan lives in [`docs/spec.md`](spec.md).

## Documentation Boundaries

- The root [README](../README.md) is the starting point for installation, product choice, and project maturity.
- The package's DocC catalogs describe source APIs. The combined site is hosted at [robfeldmann.com/tessera](https://robfeldmann.com/tessera/documentation/) and rebuilt from `main`; Swift Package Index publication is deferred. Generate it locally with `mise run docs:build`.
- The [spec](spec.md) and the [design catalog](design.md) are design and architecture references, not a supported API contract.
- [CONTRIBUTING.md](../CONTRIBUTING.md) and the [guides](guides.md) are for contributors and local development; [plans](plans.md), [research](research.md), and [architecture decisions](architecture.md) are the project's working memory, mapped by [`docs/index.md`](index.md).

## Communication

Use [Q&A](https://github.com/robfeldmann/tessera/discussions/new?category=q-a) for usage questions, [Feature Requests and Ideas](https://github.com/robfeldmann/tessera/discussions/new?category=feature-requests-ideas) for proposed behavior, and [Issue Triage](https://github.com/robfeldmann/tessera/discussions/new?category=issue-triage) for behavior that still needs confirmation. Open a [bug report](https://github.com/robfeldmann/tessera/issues/new?template=bug.yml) once a defect is reproducible. Do not open an unsolicited pull request: wait for maintainer agreement in an issue or Discussion.

Report vulnerabilities through the private process in the [Security Policy](../SECURITY.md), never through a public issue or Discussion.
