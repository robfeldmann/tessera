---
type: spec
description: Proposed module and file layout
---

# Proposed module and file layout

This is a proposed landing shape for the package as the spec is implemented. It is not a promise that every file must exist on day one, and it should not prevent small files from being merged or split when the implementation reveals a better seam. Its purpose is to make ownership and dependency direction obvious before code starts accumulating.

The package should use multiple SwiftPM targets, not just folders inside two large modules. That keeps builds focused, lets tests run against individual layers, and lets SwiftPM itself enforce architectural boundaries. The public user experience should still be simple: most users import `TesseraTerminal` or `Tessera`, while the package internally keeps ANSI, buffer, input, rendering, IO, layout, widgets, and runtime separate. Every target declares each package module its sources import. SwiftPM rebuilds a target only when a declared module changes, so a missing declaration leaves stale objects that read the wrong fields; the `target-imports` hk step checks it. A type too large for one file splits by who owns its state, each owner a type of its own with its own file, not into extension files, which shorten the file and open its private state to the module.

Two rules matter more than the exact filenames:

1. `TesseraTerminal`-level targets must not depend on `Tessera`-level targets. The terminal substrate is the lower layer.
2. Platform-specific code should stay behind narrow targets/files and public abstractions. Most of the encoder, parser, buffer, renderer, and tests should be platform-independent.

Recommended product/target shape:

```text
Products:
  Tessera                  // public view/runtime product
  TesseraTerminal          // public terminal-foundation product
  TesseraTerminalInMemory  // public in-memory terminal device and session; links no test framework
  TesseraTestSupport       // public view-layer test and snapshot support
  TesseraHarness           // public harness: registry, scenarios, CLI; for test and dev targets
  TesseraLocales           // optional words of dates and marks in numbers for a locale, and days from and to `Date`, from Foundation
  TesseraTern              // optional emitter: sends described views as TSP through swift-tern-sdk
  _KindCatalogue           // internal to this repository, no promise: the catalogue of states, for Examples
  _ReplayBench             // internal to this repository, no promise: the replay bench's decoder, for Examples

Targets:
  Tessera                  // re-export target for the view/runtime product
  TesseraCore              // view protocol, graph, environment, focus (Phase 4 slices 1, 4)
  TesseraLayout            // Layout protocol, stacks, grid, decoration (slices 2, 3, 5, 6)
  TesseraWidgets           // the kind library: one public view per kind of the kind table
  TesseraTestSupport       // graph/layout/widget snapshots; re-exports terminal test support
  TesseraRuntime           // Application contract (Phase 4); optional @MainActor convenience loop (Phase 5)
  TesseraHarness           // drives an app headlessly and live: registry, viewports, scenarios, CLI entry point
  TesseraLocales           // fills the dates and the number marks of `Wording` for a `Locale`, and turns a `Date` into a `CalendarDay` and back; imported by no other target
  TesseraTern              // the walk's tree lowered to TSP; imported by no other target
  TesseraDocs              // the front page of the documentation, without code; in no product

  TesseraTerminal          // re-export target for the terminal product
  TesseraTerminalANSI
  TesseraTerminalBuffer
  TesseraTerminalCore
  TesseraTerminalInMemory  // in-memory device and session; no snapshot or test-framework dependency
  TesseraTerminalIO
  TesseraTerminalInput
  TesseraTerminalRendering
  TesseraTerminalSnapshotSupport
  TesseraTerminalTestSupport

  _KindCatalogue           // compiled from Examples/Sources/KindCatalogue
  _ReplayBench             // compiled from Examples/Sources/ReplayBench
```

The two targets with an underscore use names that only this package can see, and the apps that show them are in the Examples package. So this package compiles them, from the sources beside those apps, and Examples takes them as products. No other product depends on them, so an app that uses Tessera builds neither.

The `tessera` executable in the Examples package and the `Tessera` library share a name but for its case, so their build products must stay distinct on the case-insensitive file systems of macOS and Windows.

The `TesseraTerminal` targets are relatively concrete because Phases 1–3 define their responsibilities in detail. `TesseraTerminalInMemory` owns the in-memory terminal device and session (`InMemoryTerminalDevice`, `InMemoryTerminalSession`) and depends only on `TesseraTerminal`, `TesseraTerminalCore`, and `TesseraTerminalIO`, so an executable can link it. `TesseraTerminalTestSupport` re-exports it and owns terminal-specific fixtures, virtual-terminal snapshot helpers, and renderer diagnostics without making live-terminal escape hatches public. `TesseraTestSupport` is the elevated testing surface for view graphs, layouts, and widgets. It depends on `TesseraCore`, re-exports `TesseraTerminalTestSupport`, and owns stable high-level snapshot strategies rather than placing them in individual test files. The production `Tessera` targets follow the Phase 4 slice plan: `TesseraCore` for the view protocol, graph, environment, and responder system; `TesseraLayout` for the layout protocol, containers, and decoration; `TesseraWidgets` for the standard widget set; and `TesseraRuntime` for the app contract (`Application`, created in Phase 4 and re-exported by `Tessera`) and, in Phase 5, the optional convenience loop. `TesseraHarness` drives an app headlessly and live for tests and dev executables; app authors import it from those targets, never from production code, and it does not re-export `TesseraRuntime`. The isolation rules for the contract, the runtime, and the harness are the [Runtime isolation](phase-5-runtime-and-polish.md#runtime-isolation) section of Phase 5.

Swift SPI may be used sparingly when SwiftPM visibility is not expressive enough:

```swift
@_spi(TestSupport) public func rendererDiagnostics() -> RendererDiagnostics
```

SPI is an explicit opt-in for diagnostics, test hooks, and narrow cross-target seams. It must not become a production-facing way to bypass terminal ownership, leak raw handles, or write arbitrary bytes to a live terminal.

The `TesseraTerminal` and `Tessera` targets are intentionally thin public import surfaces. They should contain little more than re-exports:

```swift
@_exported import TesseraTerminalCore
@_exported import TesseraTerminalANSI
@_exported import TesseraTerminalBuffer
@_exported import TesseraTerminalRendering
@_exported import TesseraTerminalInput
@_exported import TesseraTerminalIO
```

Likewise, `Tessera` re-exports the view-layer targets and `TesseraTerminal` so app authors can usually write:

```swift
import Tessera
```

instead of importing a long list of implementation modules. Internal implementation code can still import the narrower target it actually needs.

Proposed source layout:

```text
Sources/
  TesseraTerminalCore/
    TerminalGeometry.swift        // TerminalSize, TerminalPosition, Rect-like helpers
    PackageInternals.swift        // shared package-level helpers, if needed

  TesseraTerminalANSI/          // Phase 2 encoder; Phase 3 protocol toggles
    ANSIEncoder.swift
    ControlSequence.swift
    EraseMode.swift
    Color.swift
    RawTerminalPayload.swift
    TextAttributes.swift

  TesseraTerminalBuffer/        // Phase 2 buffer/style; Phase 3 hyperlinks
    Buffer.swift
    Cell.swift
    CellDiffPolicy.swift
    CellWidth.swift
    Style.swift
    Hyperlink.swift

  TesseraTerminalRendering/     // Phase 2 damage renderer; Phase 3 OSC 8 output
    Renderer.swift
    Damage.swift
    RenderFrame.swift
    StyleDiff.swift

  TesseraTerminalInput/         // Phase 2 legacy input; Phase 3 modern protocols
    InputEvent.swift
    InputParser.swift
    Key.swift
    KeyCode.swift
    Modifiers.swift
    MouseEvent.swift
    TerminalCapabilities.swift

  TesseraTerminalInMemory/      // in-memory terminal for tests and development executables
    InMemoryTerminalDevice.swift
    InMemoryTerminalSession.swift

  TesseraTerminalIO/            // Phase 2 platform/lifecycle; Phase 3 mode cleanup
    PlatformIO.swift
    PlatformIO+POSIX.swift
    PlatformIO+Windows.swift
    ModeLifecycle.swift
    CleanupRegistry.swift
    SignalHandling+POSIX.swift
    SignalHandling+Windows.swift
    ProcessInterrupt.swift

  TesseraTerminalSnapshotSupport/ // Phase 1+ test harness support
    VirtualTerminal.swift
    SnapshotRenderer.swift
    SnapshotFixtures.swift

  TesseraTerminalTestSupport/
    TesseraTerminalTestSupport.swift  // re-exports TesseraTerminalInMemory
    PTYFixture.swift
    BufferSnapshotting.swift
    VirtualTerminalSnapshotting.swift

  TesseraTestSupport/
    TesseraTestSupport.swift       // re-exports terminal test support
    GraphDiagnosticsSnapshotting.swift

  TesseraTerminal/
    TesseraTerminal.swift         // @_exported imports only

  Tessera/
    Tessera.swift                 // @_exported imports only

  TesseraRuntime/
    Application.swift             // the app contract (Phase 4)
    Step.swift                    // the canonical step, package-visible; hosts call it (Phase 4)
    ApplicationRuntime.swift      // optional @MainActor convenience loop (Phase 5)

  TesseraHarness/
    ApplicationRegistry.swift     // ApplicationRegistry (public) and its fail-closed reads (package)
    Viewport.swift                // Viewport (public)
    HarnessCLI.swift              // HarnessCLI.main(registry:) (public): parsing, dispatch, exit codes
    HarnessCLI+Commands.swift     // apps, launch, and the ArgumentParser declarations they share (internal)
    HarnessCLI+Scenarios.swift    // run, shot, tree, check, and replay (internal)
    Driver.swift                  // main-actor shell over the step (internal)
    HeadlessHost.swift            // a session over an in-memory device into one virtual terminal (internal)
    TerminalProfile.swift         // what a scenario's `term` header names: colour level and theme (internal)
    TerminalAnswerer.swift        // answers OSC 10, 11, 4 and DA1 queries from the theme (internal)
    LiveHost.swift                // a session over the real terminal (internal)
    ActorHost.swift               // per-test actor shell over the same step (internal)
    NaturalHeight.swift           // the mobile natural-height probe (internal)
    StandardStreams.swift         // the one platform question the CLI asks: are stdin and stdout terminals (internal)
    Scenarios/                    // statement types, tokenizer, parser, player, goldens, file discovery, report; ScenarioRunner, ScenarioReport, and ScenarioFailure are public

  TesseraCore/                  // declarative view values and explicit graph runtime
    Views/
      View.swift                  // View protocol and Never primitive body
      ViewBuilder.swift           // result builder
      EmptyView.swift
      TupleView.swift
      ConditionalView.swift
      OptionalView.swift
      AnyView.swift               // AnyView and its identity barrier
      EquatableView.swift         // EquatableView and .equatable()
      IdentifiedView.swift        // .id() and its structural wrapper
      StructuralView.swift        // structural slots and child lowering
      ForEach.swift
      Layer.swift                 // the layer above the page that a kind opens, and its policies (package)
      LeafView.swift              // third-party primitive seam
      ProposedSize.swift
      Binding.swift
      Text.swift
    Environment/
      EnvironmentKey.swift
      EnvironmentValues.swift
      EnvironmentModifier.swift
      EnvironmentReader.swift
    Runtime/
      ViewGraph.swift              // update/layout/render passes, the settle order, the input target walk, dispatch, dump
      FocusRouter.swift            // where focus is and moves, routing of keys and pastes (internal)
      PointerRouter.swift          // the held press, hit testing, routing of mouse events (internal)
      LayerPlacement.swift         // where a layer goes beside its anchor or on the surface (package)
      ScrollSettler.swift          // revealing the focused view, reporting scroll ports (internal)
      RuntimeNode.swift            // node storage, NodeState, and dirty flags
      NodeIdentity.swift
      TerminalRequirements.swift   // declarative requirements aggregation
    Diagnostics/
      GraphStatistics.swift
      NodeDiagnostics.swift
      GraphDiagnostics.swift
    Input/
      EventDisposition.swift
      ResponderContext.swift
      Focus.swift                  // FocusID, FocusManager, focusable/focused
      Responder.swift              // onKey and responder routing
      HitTesting.swift             // pointer handlers and hit-test policy
    Rendering/
      RenderRegion.swift

  TesseraLayout/                // Phase 4 slices 2, 2.5, 3, 5, 6
    Layout.swift                  // Layout protocol, Subviews, LayoutValueKey
    Stacks.swift                  // HStack, VStack, ZStack, Spacer, alignment
    FrameModifiers.swift          // frame, padding, layoutPriority
    Styling.swift                 // foreground/bold/style modifiers, defaultStyle key
    Decoration.swift              // border, overlay, background, Divider, Box
    SpaceResolver.swift // Phase 2.5 sharing a length among items
    Grid.swift                    // Slice 6 Grid, GridRow

  TesseraWidgets/               // the kind library
    Shared/                       // pieces several kinds build on
    <Page>/                       // one directory per reference page: Layout, Text, Data,
      <Kind>.swift                //   Lists, Motion, Input, Chrome, Work, El; one file per
                                  //   kind with its public view, cell body, and description

  TesseraLocales/               // the words of dates, the marks in numbers and the day of a `Date`, from Foundation
    CalendarDay+Date.swift
    DatePattern.swift
    Locale+Environment.swift
    Wording+Locale.swift

  TesseraTern/                  // the emitter
    Lowering/
      <Page>.swift                // the lowering table's wire exceptions for one reference page
```

Within a target, source directories group durable responsibilities rather than delivery stages. Prefer one primary public concept per file, keep an underscored implementation beside the public API it supports, and retain tightly coupled helper types together when splitting them would widen access or obscure an ownership boundary. New source files must extend this structure instead of restoring a flat target root.

Proposed test layout mirrors the targets so each layer can be built and tested directly:

```text
Tests/
  TesseraTerminalANSITests/
    ANSIEncoderTests.swift
    ControlSequenceGoldenTests.swift

  TesseraTerminalBufferTests/
    BufferTests.swift
    CellWidthTests.swift
    StyleTests.swift
    HyperlinkTests.swift

  TesseraTerminalRenderingTests/
    RendererTests.swift
    DamageTests.swift
    SnapshotTests.swift

  TesseraTerminalInputTests/
    InputParserTests.swift
    InputParserLegacySequenceTests.swift
    InputParserBracketedPasteTests.swift
    InputParserFocusTests.swift
    InputParserMouseTests.swift
    InputParserKittyKeyboardTests.swift

  TesseraTerminalIOTests/
    ModeLifecycleTests.swift
    CleanupRegistryTests.swift
    PlatformIOTests.swift

  TesseraCoreTests/
    ReconciliationTests.swift     // identity rules, statistics, dump golden snapshots
    NodeStateLifetimeTests.swift
    EnvironmentTests.swift
    FocusRoutingTests.swift
    HitTestingTests.swift
  TesseraLayoutTests/
    StackDistributionTests.swift  // normative table tests
    SpaceResolverTests.swift  // Phase 2.5 normative constraint tables
    GridTests.swift              // Slice 6 shared-solver integration
    DecorationSnapshotTests.swift
    TextWrappingTests.swift       // measure/render agreement property tests
  TesseraWidgetsTests/
    <Page>/                       // a kind's behaviour tests, one directory per reference page
  TesseraLocalesTests/
    LocaleEnvironmentTests.swift  // the locale the shell's variables name
    WordingLocaleTests.swift      // names, titles, dates, ranges and number marks, one table of languages
  TesseraTernTests/
    CatalogueTests.swift          // every role and prop of every state lowered or dropped; every state's surface accepted by the reconciler
    CellsNodeTests.swift          // a cells node sent as ANSI rows
    SpacingLoweringTests.swift    // a named gap read back as the cells it was sent with
    SurfaceWalkTests.swift        // the walk to regions: keys, ids, slots, and cells nodes
    TernHostTests.swift           // a host over a session: hello, events, resize
    TernRecordingTests.swift      // a scripted session of a catalogue page, recorded
    WireEventTests.swift          // a wire event as the described event a scenario sends
  TesseraRuntimeTests/
    ApplicationTests.swift        // adoption shapes written against `import Tessera`
```

A kind's states live in the catalogue of states under `Examples/Sources/KindCatalogue/<Page>.swift`, one file per reference page, compiled once as `_KindCatalogue`, so the elements app, scenarios, goldens, and the emitter's round trip read the same list ([testing posture](phase-4/testing-posture.md)).

Optional examples can sit outside the module graph and import the public products:

```text
Examples/
  TerminalLab/                  // Low-level TesseraTerminal playground, optional
  Counter/
  FileBrowser/
  ChatClient/
```

Suggested dependency direction inside `TesseraTerminal`:

- `TesseraTerminalCore` should contain tiny shared value types and helpers with no dependency on terminal IO.
- `TesseraTerminalANSI` should be pure and depend only on core value types.
- `TesseraTerminalBuffer` may depend on core geometry and style values, but not on IO.
- `TesseraTerminalRendering` may depend on buffer and ANSI targets, but not on platform-specific files.
- `TesseraTerminalInput` should be pure parser/event code; it should not own file descriptors or tasks.
- `TesseraTerminalIO` owns file descriptors, console handles, lifecycle, cleanup, and async streams. It may depend on ANSI and Input but should keep OS-specific code local.
- `TesseraTerminalSnapshotSupport` may depend on ANSI, Buffer, and Rendering, but production targets should not depend on snapshot helpers.
- `TesseraTerminalInMemory` may depend on `TesseraTerminal`, Core, and IO, and nothing that links a test framework (no swift-snapshot-testing, no CustomDump), so executables such as the harness can link it. `TesseraTerminalTestSupport` depends on it and re-exports it.

Dependency direction inside `Tessera`:

- `TesseraCore` defines the `View` protocol, graph, environment, focus/responder system, and `Text`. It directly depends only on `TesseraTerminalCore`, `TesseraTerminalBuffer` (the borrowed `Frame`/`Buffer`/`Style` seam), and `TesseraTerminalInput`; it never imports `TesseraTerminal`, `TesseraTerminalIO`, platform shims, or UI frameworks.
- `TesseraLayout` builds only on `TesseraCore`: the `Layout` protocol, containers, styling modifiers, and decoration.
- `TesseraWidgets` builds only on `TesseraCore` + `TesseraLayout`. It is the kind library: one file per kind under the directory of its reference page, each holding the kind's public view, its cell body, and its description; `Shared/` holds what several kinds build on. No file in it holds a TSP type, prop name, or id rule.
- `TesseraRuntime` depends on `TesseraCore` and `TesseraTerminalInput` for the contract in Phase 4, and on the whole view layer plus `TesseraTerminal` once the Phase 5 runtime lands.
- `TesseraHarness` depends on `TesseraRuntime`, `TesseraCore`, `TesseraTerminal`, and the narrow terminal modules it imports (`TesseraTerminalInMemory` for the device under a headless session, `TesseraTerminalSnapshotSupport` for its virtual terminal), and may use their `package` seams; it re-exports none of them. It also takes swift-argument-parser's `ArgumentParser` for the command line, and no other target does. It never depends on `TesseraTerminalTestSupport` or `TesseraTestSupport`: those link the snapshot-testing library, and an executable that links it cannot launch (`dyld` cannot load `Testing.framework`), while the harness is linked into development executables.
- `TesseraLocales` is an optional product: nothing in the package imports it but its own tests (`TesseraDocs` depends on it and has no code), and the `Tessera` target does not re-export it, so an app that does not ask for it takes on none of Foundation's language data. It depends on `TesseraCore` for `Wording` and on `TesseraWidgets` for `CalendarDay`, and it is the only target of the view layer that uses Foundation's `Calendar`, `Locale`, or `DateFormatter`.
- `TesseraTern` is an optional product: nothing in the package imports it but its own tests (`TesseraDocs` depends on it and has no code), and the `Tessera` target does not re-export it, so an app that never sends TSP links none of it. It depends on swift-tern-sdk's `TernCore` and `TernWire`, pinned with `exact:` to a tag, and on `TesseraCore` and `TesseraRuntime`, which it drives. It renders a cells node with the terminal leaves `TesseraTerminalBuffer`, `TesseraTerminalCore`, `TesseraTerminalANSI`, and `TesseraTerminalRendering`, and parses a raw key a surface sends with `TesseraTerminalInput`. It takes `Axis` from `TesseraLayout` and the `Spacing` table from `TesseraWidgets`, so a gap it names is read back from the kinds' own table and not restated. Every package that depends on Tessera still resolves swift-tern-sdk at that exact version. It owns every wire spelling ([the kind layer](phase-4/the-kind-layer.md#the-emitter)).
- `TesseraDocs` holds the front page of the documentation and no code. It depends on every module the page links, because DocC links only the modules a target depends on. It is in no product and nothing depends on it, so a package that uses Tessera never builds it.
- The `Tessera` target re-exports the public view-layer modules, `TesseraRuntime`, and `TesseraTerminal` for app authors.

Prefer Swift's access control to model intent:

- `public` for API that app authors should use.
- `package` for cross-target implementation details inside the Tessera package.
- `internal` for details local to one target.
- `private` / `fileprivate` for ordinary implementation hiding.

This modular target structure is more ceremony in `Package.swift`, but that ceremony buys faster focused tests, clearer compiler-enforced boundaries, and better context control for future implementation work.
