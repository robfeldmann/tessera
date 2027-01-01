<!-- LOGO -->

<p align="center">
  <img src="assets/tessera-logo.png" alt="Tessera logo: a terminal window containing an orange tessellated mark" width="220">
</p>

<h1 align="center">Tessera</h1>

<p align="center">
  <strong>A modern Swift foundation for building terminal applications.</strong>
  <br />
  Cell-buffer rendering and an emerging compositional view layer, built for Swift 6 strict concurrency.
  <br />
  <a href="#why-tessera">Why Tessera</a>
  ·
  <a href="#documentation">Documentation</a>
  ·
  <a href="#quick-start">Quick start</a>
  ·
  <a href="#contributing">Contributing</a>
  ·
  <a href="#community">Community</a>
</p>

<p align="center">
  <a href="https://github.com/robfeldmann/tessera/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://github.com/robfeldmann/tessera/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://robfeldmann.com/tessera/documentation/"><img src="https://img.shields.io/badge/documentation-gray?logo=swift&logoColor=white" alt="Documentation"></a>
  <a href="https://www.swift.org/"><img src="https://img.shields.io/badge/Swift-6.3-F05138.svg?logo=swift" alt="Swift 6.3"></a>
  <a href="#requirements-and-supported-platforms"><img src="https://img.shields.io/badge/platforms-macOS%20%7C%20Linux%20%7C%20Windows-lightgrey.svg" alt="Platforms: macOS, Linux, and Windows"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-Apache--2.0-blue.svg" alt="Apache 2.0 license"></a>
</p>

<!-- prettier-ignore -->
> [!WARNING]
> Tessera is new, actively developed, and incomplete — not ready for production use. The
> terminal substrate (`TesseraTerminal`) is usable today; the view and
> application-programming layer (`Tessera`) is still under construction and has no stable
> public API yet. APIs may change without notice before 1.0.

## Why Tessera

- **🔒 Safe by construction.** Illegal terminal operations are unrepresentable. Rendering happens inside scoped, non-escapable frame transactions (`~Copyable`/`~Escapable`); raw file descriptors and platform handles never leak into public API; and the terminal is restored on _every_ exit path — normal return, thrown error, or signal. The design goal is a SQLite-wrapper-grade seal around raw terminal authority.
- **⚡ Modern Swift 6, not a port.** Written for Swift 6 language mode and strict concurrency: actor-serialized output, semantic bounded input streams, and borrowed capabilities enforced by the compiler rather than by documentation.
- **🎨 Modern terminal protocols, done right.** Bracketed paste, focus events, SGR mouse tracking, the Kitty keyboard protocol, Kitty graphics, OSC 8 hyperlinks, OSC 52 clipboard, synchronized output, cursor styling, and extended underlines — with runtime capability detection and graceful degradation (`NO_COLOR`, `COLORTERM`, nested tmux/screen). Tessera aims to be a good terminal citizen: never the layer that strips a feature.
- **👻 Verified against a real terminal.** Output snapshots are rendered through Ghostty's VT engine (via `libghostty-vt`), so what Tessera emits is validated against a real emulator — not a hand-rolled model.
- **🖥️ Truly multi-platform.** macOS, Linux, and Windows (ConPTY), exercised in reproducible project VMs so cross-platform behavior is tested, not assumed.
- **🧱 Layered on purpose.** A hardened terminal _producer_ substrate (`TesseraTerminal`) sits beneath the emerging _view_ layer (`Tessera`), so you can build directly on the substrate today and adopt the higher-level API as it lands.

## Documentation

Start here — the DocC catalogs are the API reference and article home:

- 🌐 [Hosted API documentation](https://robfeldmann.com/tessera/documentation/) — combined module reference and articles.

- 📘 [**Tessera** DocC catalog](Sources/TesseraDocs/TesseraDocs.docc/TesseraDocs.md) — the front page of the documentation, with a first app and the map of the modules.
- 📗 [**TesseraTerminal** DocC catalog](Sources/TesseraTerminal/TesseraTerminal.docc/TesseraTerminal.md) — the terminal substrate, sessions, and [Modern Terminal Protocols](Sources/TesseraTerminal/TesseraTerminal.docc/Articles/Modern-Terminal-Protocols.md).
- 🗺️ [Project status](docs/project-status.md) — maturity, roadmap, and documentation boundaries.
- 🧭 [Project knowledge](docs/index.md) — the spec, plans, research, architecture decisions, the design catalog, and contributor guides, kept as an [IWE](https://iwe.md) workspace in `docs/`; `mise install` provides `iwe`, and `iwe find --fuzzy <terms>` from `docs/` is the fastest way in for contributors and agents alike.
- 🛠️ [Contributing](CONTRIBUTING.md) — dev loop, quality gates, and VM guides.

## Quick start

Add Tessera to your `Package.swift` (use the `main` branch while pre-1.0):

```swift
let package = Package(
  name: "MyApplication",
  platforms: [.macOS(.v26)],
  dependencies: [
    .package(url: "https://github.com/robfeldmann/tessera.git", branch: "main")
  ],
  targets: [
    .executableTarget(
      name: "MyApplication",
      dependencies: [
        .product(name: "TesseraTerminal", package: "tessera")
      ]
    )
  ]
)
```

This minimal program draws one line and restores the terminal when its scoped session ends:

```swift
import TesseraTerminal

@main
enum TerminalGreeting {
  static func main() async throws {
    try await TerminalSession.withApplicationTerminal(configuration: .default) { terminal in
      try await terminal.draw { frame in
        frame.write(
          "Hello, Tessera!",
          at: TerminalPosition(column: 0, row: 0)
        )
      }
    }
  }
}
```

Want to see more from a checkout? Run one of the examples:

```sh
mise run core:example         # pick an executable from the Examples package
```

## Architecture

Tessera is split into two cooperating layers:

- **`TesseraTerminal` — the producer substrate (available now).** Owns raw terminal authority: scoped sessions, mode lifecycle, semantic input, the cell buffer and damage-tracking renderer, ANSI/OSC encoding, and modern-protocol support. It turns application intent into bytes and coexists politely with the surrounding terminal session.
- **`Tessera` — the view and application layer (in progress).** A `View` protocol, layout primitives, and widgets in the Ratatui/Lip Gloss tradition, plus an optional architecture-agnostic runtime. Not yet a stable public API.

This mirrors the spec's two theses: **terminal citizenship** (be composable, never a compatibility ceiling) and **ownership/isolation** (safe usage is the natural usage).

## Modern terminal protocols

| Capability                               | Support |
| ---------------------------------------- | ------- |
| Bracketed paste, focus events            | ✅      |
| SGR mouse tracking                       | ✅      |
| Kitty keyboard protocol                  | ✅      |
| Kitty graphics protocol                  | ✅      |
| OSC 8 hyperlinks                         | ✅      |
| OSC 52 clipboard                         | ✅      |
| Synchronized output                      | ✅      |
| Cursor styling & extended underlines     | ✅      |
| Capability detection & color degradation | ✅      |

All protocol enablement is explicit session/runtime policy, and unmodeled sequences can be emitted through a scoped raw-payload escape hatch — no forking required.

## Requirements and supported platforms

Tessera needs Swift 6.3 or later (`swift-tools-version: 6.3`), and macOS 26 or later on a Mac. It runs on macOS, Linux, and Windows. The newest release of Swift and of each system is supported, and the one before it:

| Supported      | Newest                          | Older |
| -------------- | ------------------------------- | ----- |
| Swift          | 6.4.4                           | 6.3.3 |
| Xcode          | 27.3                            | 26.6  |
| macOS          | 27                              | 26    |
| Ubuntu         | 26.04                           | 24.04 |
| Windows Server | 2025                            | 2022  |
| Windows 11     | 26H2 (not tested automatically) | 25H2  |

Ubuntu stands for Linux. Reports from other distributions and system versions are welcome.

## Public products

| Product | Use it for |
| --- | --- |
| `TesseraTerminal` | Terminal session lifecycle, input, buffers, ANSI/OSC output, and modern protocols. |
| `Tessera` | Umbrella product for the emerging shared view/app abstractions (pre-API). |
| `TesseraLocales` | The names of months and days, the order of dates, and the marks in numbers for a `Locale`, and the day of a `Date`, from Foundation, to add beside `Tessera`. |
| `TesseraTerminalSnapshotSupport` | Ghostty-backed virtual-terminal support for output snapshot testing. |
| `TesseraTerminalInMemory` | An in-memory terminal device and session that record a terminal's lifecycle and output; links no test framework, so an executable can use it. |
| `TesseraTerminalTestSupport` | Fixtures and utilities for terminal-behavior tests; re-exports `TesseraTerminalInMemory`. |
| `TesseraTestSupport` | General Tessera test and snapshot support. |
| `TesseraHarness` | Register, launch, drive, and check Tessera apps from test and development targets: `ApplicationRegistry`, `Viewport`, `HarnessCLI`, and `ScenarioRunner`, which runs text scenarios and returns `ScenarioReport`s (`ScenarioFailure` describes each failed statement). |

## Roadmap

The next body of work completes the view and application-programming layer, then uses it to exercise the substrate in integrated applications. See [Project status](docs/project-status.md).

## Contributing

Contributions are welcome — please read [CONTRIBUTING.md](CONTRIBUTING.md) first. The dev loop is driven by [mise](https://mise.jdx.dev/) tasks (`mise install`, then):

```sh
mise run core:build       # build the package
mise run core:test        # full Swift test suite
mise run core:example     # run an example from the Examples package
mise run docs:preview     # build and serve DocC locally
mise run quality:format   # auto-apply formatting
mise run quality:lint     # strict format + lint gate
```

Cross-platform work runs in reproducible VMs:

- 🍎 [macOS VMs (Tart)](docs/guides/vms.md) with a clean Xcode per toolchain and `mise run vm:macos-…`
- 🐧 [Linux (Lima) test runs](CONTRIBUTING.md#linux) and `mise run vm:linux-…`
- 🪟 [Windows (UTM) VM](docs/guides/windows-vm.md) and `mise run vm:windows-…`

Start in the appropriate Discussion category before opening a pull request so we can agree on the problem and direction.

## Community

- ❓ [Q&A](https://github.com/robfeldmann/tessera/discussions/categories/q-a) — usage and development questions.
- 💡 [Feature Requests and Ideas](https://github.com/robfeldmann/tessera/discussions/categories/feature-requests-ideas) — user needs and proposed behavior before implementation.
- 🔎 [Issue Triage](https://github.com/robfeldmann/tessera/discussions/categories/issue-triage) — help confirming or minimizing behavior that may be a bug.
- 🐛 [Bug reports](https://github.com/robfeldmann/tessera/issues/new?template=bug.yml) — confirmed reproducible defects with environment and revision details.
- 📜 [Code of Conduct](CODE_OF_CONDUCT.md) — community standards and private incident reporting.
- 🔒 [Security Policy](SECURITY.md) — private vulnerability reporting. Never disclose a vulnerability in a public issue or Discussion.

Tessera is early and solo-maintained. Public questions and reports are welcome, but triage may be slow and the project does not provide guaranteed support.

## Terminal recovery

Tessera restores the terminal on normal exits, thrown errors, and supported signals. If a development build still leaves your terminal in a bad state, type the recovery command for your platform even if input is invisible, then press Enter.

macOS / Linux:

```sh
reset      # or, if echo is still broken: stty sane
```

Windows PowerShell (no native `reset`/`stty`):

```powershell
[Console]::Write([char]27 + '[?1049l' + [char]27 + '[?25h' + [char]27 + 'c')
```

## Releases

The [changelog](CHANGELOG.md) records unreleased development history. The first public source release will follow the release gate.

## Acknowledgements

Tessera's list of components and its [design guide](docs/design/guide.md) began from [Tern](https://docs.stencil.so/tern/), the terminal made by Stencil. Their [element reference](https://docs.stencil.so/tern/elements/) and their guide to [designing views](https://docs.stencil.so/tern/guides/design.html) gave us a thoughtful place to start, and we are grateful for the care they put into both. Tessera is an independent project, neither affiliated with Stencil nor endorsed by them.

## License

Tessera is licensed under the [Apache License 2.0](LICENSE). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for third-party component notices.
