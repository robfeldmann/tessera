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

/// The icons the button draws: one the charset may lack a glyph for, and none.
private let icons: [IconName?] = [.repeat, nil]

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
  let icon: IconName?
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
          StatusItem("Deploy the whole fleet to production now?").layoutPriority(9)
          StatusItem { refresh }.layoutPriority(9)
        }
      }
      Status { KeyLegend() }
    }
  }

  private var refresh: some View {
    Button("Refresh", icon: icon) { self.runs += 1 }
      .keyboardShortcut("r").busy(isBusy)
  }

  init(holder: RefreshHolder, isBusy: Bool, icon: IconName?) {
    self.holder = holder
    self.isBusy = isBusy
    self.icon = icon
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
}

@MainActor
private func outcome(
  _ holder: RefreshHolder, icon: IconName?, busy: Bool, profile: TerminalProfile,
  pressing: Bool = true
) async throws -> Outcome {
  let app = RefreshApp(holder: holder, isBusy: busy, icon: icon)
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
    for icon in icons {
      for (name, profile) in profiles {
        let busy = try await outcome(
          holder, icon: icon, busy: true, profile: profile, pressing: false)
        let idle = try await outcome(
          holder, icon: icon, busy: false, profile: profile, pressing: false)

        #expect(
          !busy.legend.contains("refresh"),
          "\(holder) \(icon.map { _ in "icon" } ?? "no icon") busy \(name): \(busy.legend)"
        )
        #expect(
          idle.legend.contains("refresh") == (holder == .droppedSegment),
          "\(holder) \(icon.map { _ in "icon" } ?? "no icon") idle \(name): \(idle.legend)"
        )
      }
    }
  }

  @Test(arguments: RefreshHolder.allCases)
  func `a busy button takes its key and runs nothing and an idle one runs once`(
    holder: RefreshHolder
  ) async throws {
    for icon in icons {
      for (name, profile) in profiles {
        let busy = try await outcome(holder, icon: icon, busy: true, profile: profile)
        let idle = try await outcome(holder, icon: icon, busy: false, profile: profile)

        #expect(
          busy.runs == 0,
          "\(holder) \(icon.map { _ in "icon" } ?? "no icon") busy \(name)")
        #expect(
          busy.applied.isEmpty,
          "\(holder) \(icon.map { _ in "icon" } ?? "no icon") busy \(name)")
        #expect(
          idle.runs == 1,
          "\(holder) \(icon.map { _ in "icon" } ?? "no icon") idle \(name)")
        #expect(
          idle.applied.isEmpty,
          "\(holder) \(icon.map { _ in "icon" } ?? "no icon") idle \(name)")
      }
    }
  }
}
