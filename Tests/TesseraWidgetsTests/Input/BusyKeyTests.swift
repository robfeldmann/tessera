import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// What holds the `Refresh` button (key `r`) that the legend below it reads.
enum RefreshHolder: CaseIterable {
  /// The button on its own.
  case alone
  /// The button in a `Status` segment the strip drops.
  case droppedSegment
  /// The button in a `Buttons` group wide enough to draw it.
  case group
}

private let profiles: [(name: String, profile: TerminalProfile)] = [
  ("ascii", TerminalProfile(colors: .none, glyphs: .ascii)),
  ("nerd font", TerminalProfile(colors: .none, glyphs: .nerdFont)),
  ("unicode", TerminalProfile(colors: .none)),
]

/// An app with the `Refresh` button in `holder` over a `KeyLegend`.
@MainActor
private final class RefreshApp: @MainActor Application {
  let holder: RefreshHolder
  let isBusy: Bool
  var runs = 0
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      switch holder {
      case .alone:
        refresh
      case .group:
        Buttons {
          refresh
          Button("Other")
        }
      case .droppedSegment:
        Status {
          Seg("Deploy the whole fleet to production now?", priority: 9)
          Seg(priority: 9) { refresh }
        }
      }
      Status { KeyLegend() }
    }
  }

  private var refresh: some View {
    Button("Refresh", icon: .repeat) { self.runs += 1 }
      .keyboardShortcut("r").busy(isBusy)
  }

  init(holder: RefreshHolder, isBusy: Bool) {
    self.holder = holder
    self.isBusy = isBusy
  }

  func apply(_ event: InputEvent) {
    if case .key = event {
      applied.append(event)
    }
  }
}

/// What the screen's legend row and the keys' effects show after `r` is pressed.
private struct Outcome {
  var legend: [String] = []
  var runs = 0
  var applied: [InputEvent] = []
  var unhandled: [String] = []
}

@MainActor
private func outcome(
  _ holder: RefreshHolder, busy: Bool, profile: TerminalProfile, pressing: Bool = true
) async throws -> Outcome {
  let app = RefreshApp(holder: holder, isBusy: busy)
  var registry = ApplicationRegistry()
  registry.register("refresh", viewports: [.desktop]) { app }
  var seen = Outcome()
  try await registry.withHeadlessHost(
    "refresh",
    at: .custom(TerminalSize(columns: 44, rows: holder == .droppedSegment ? 4 : 3)),
    terminal: profile
  ) { host in
    let grid = host.screen
    seen.legend = grid.textRows[grid.textRows.count - 1].split(
      whereSeparator: \.isWhitespace
    )
    .map(String.init)
    seen.unhandled = Checker.run([.legendKeysHandled], on: host.projection).map(\.text)
    if pressing {
      try await host.send(.key(Key(code: .character("r"))), queued: [])
    }
  }
  seen.runs = app.runs
  seen.applied = app.applied
  return seen
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Busy button keys` {
  @Test(arguments: RefreshHolder.allCases)
  func `a busy button's key is not listed in any charset and an idle one is as before`(
    holder: RefreshHolder
  ) async throws {
    for (name, profile) in profiles {
      let busy = try await outcome(holder, busy: true, profile: profile, pressing: false)
      let idle = try await outcome(holder, busy: false, profile: profile, pressing: false)

      #expect(!busy.legend.contains("refresh"), "\(holder) busy \(name): \(busy.legend)")
      #expect(
        idle.legend.contains("refresh") == (holder == .droppedSegment),
        "\(holder) idle \(name): \(idle.legend)")
    }
  }

  @Test(arguments: RefreshHolder.allCases)
  func `a busy button takes its key and runs nothing and an idle one runs once`(
    holder: RefreshHolder
  ) async throws {
    for (name, profile) in profiles {
      let busy = try await outcome(holder, busy: true, profile: profile)
      let idle = try await outcome(holder, busy: false, profile: profile)

      #expect(busy.runs == 0, "\(holder) busy \(name)")
      #expect(busy.applied.isEmpty, "\(holder) busy \(name)")
      #expect(idle.runs == 1, "\(holder) idle \(name)")
      #expect(idle.applied.isEmpty, "\(holder) idle \(name)")
    }
  }

  @Test(arguments: RefreshHolder.allCases)
  func `the legend of a busy button passes the legend-keys-handled check`(
    holder: RefreshHolder
  ) async throws {
    for (name, profile) in profiles {
      let busy = try await outcome(holder, busy: true, profile: profile, pressing: false)

      #expect(busy.unhandled.isEmpty, "\(holder) \(name): \(busy.unhandled)")
    }
  }
}
