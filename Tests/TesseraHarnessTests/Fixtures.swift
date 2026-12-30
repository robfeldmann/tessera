import Observation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraWidgets

@testable import TesseraHarness

final class WorkspaceApp: Application {
  private static let catalogRows = 30
  private static let catalogText = (0..<catalogRows).map { "Item \($0)" }.joined(
    separator: "\n")
  private static let compactColumns = 60

  private var size = TerminalSize(columns: 80, rows: 24)
  private var typed = ""
  private let paneNames = ["catalog", "inspector"]
  private var lastKey = "none"
  private var activations = 0
  private var focusedPane = 0
  private var quitRequested = false
  private var scrollOffset = TerminalPosition(column: 0, row: 0)
  private var panes = [
    SplitViewPane(
      id: "catalog", sizing: SplitViewPaneSizing(minimum: 16, ideal: 24)),
    SplitViewPane(
      id: "inspector", sizing: SplitViewPaneSizing(minimum: 16, ideal: 40)),
  ]

  private var visiblePanes: [SplitViewPane] {
    var panes = panes
    panes[0].isCollapsed = size.columns < Self.compactColumns
    return panes
  }

  var body: some View {
    let visiblePanes = visiblePanes
    return VStack(spacing: 0) {
      TextRows("Workspace \(size.columns)x\(size.rows)")
      Divider()
      SplitView(
        panes: .constant(visiblePanes)
      ) {
        ScrollView(
          offset: Binding(
            get: { self.scrollOffset },
            set: { self.scrollOffset = $0 }
          )
        ) {
          TextRows(Self.catalogText)
        }
        VStack(spacing: 0) {
          TextRows("Typed: \(typed)")
          TextRows("Key: \(lastKey)")
          TextRows("Count: \(activations)")
        }
      }
      Divider()
      TextRows(
        "focus=\(paneNames[focusedPane]) scroll=\(scrollOffset.row)"
          + (quitRequested ? " quit" : ""))
    }
  }

  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let newSize):
      size = newSize
    case .key(let key):
      lastKey = KeyName.describe(key)
      applyKey(key)
    default:
      break
    }
  }

  private func applyKey(_ key: Key) {
    if key.modifiers.contains(.control), key.code == .character("c") {
      quitRequested = true
      return
    }
    switch key.code {
    case .character(let character)
    where key.modifiers.isDisjoint(with: [.control, .alt, .meta]):
      typed.append(character)
    case .backspace:
      _ = typed.popLast()
    case .enter:
      activations += 1
    case .tab:
      let step = key.modifiers.contains(.shift) ? paneNames.count - 1 : 1
      focusedPane = (focusedPane + step) % paneNames.count
    case .down:
      scroll(by: 1)
    case .up:
      scroll(by: -1)
    case .pageDown:
      scroll(by: 10)
    case .pageUp:
      scroll(by: -10)
    default:
      break
    }
  }

  private func scroll(by delta: Int) {
    let row = min(max(scrollOffset.row + delta, 0), Self.catalogRows - 1)
    scrollOffset = TerminalPosition(column: 0, row: row)
  }
}

/// Natural-height content only: no greedy children, so a tall proposal does not stretch
/// the root.
final class StackApp: Application {
  private var size = TerminalSize(columns: 80, rows: 24)
  private var typed = ""

  var body: some View {
    VStack(spacing: 0) {
      TextRows("Stack demo")
      Divider()
      HStack(spacing: 1) {
        TextRows("Name:")
        TextRows(typed.isEmpty ? "-" : typed)
      }
      HStack(spacing: 0) {
        TextRows("left")
        Spacer()
        TextRows("right")
      }
      Divider()
      TextRows("\(size.columns) columns")
    }
  }

  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let newSize):
      size = newSize
    case .key(let key):
      switch key.code {
      case .character(let character):
        typed.append(character)
      case .backspace:
        _ = typed.popLast()
      default:
        break
      }
    default:
      break
    }
  }
}

/// A root that grows to any height it is offered: a vertical spacer takes what the content
/// leaves, so `size mobile` has no natural height to use.
final class GreedyApp: Application {
  var body: some View {
    VStack(spacing: 0) {
      TextRows("Greedy")
      Spacer()
      TextRows("footer")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A view whose equal replacement lets reconciliation skip the whole subtree.
private struct StillLabel: Equatable, View {
  var body: some View {
    TextRows("Still")
  }
}

/// An app whose body never changes, so no step leaves the graph needing a render.
final class StillApp: Application {
  var body: some View {
    let label = StillLabel()
    return label.equatable()
  }

  func apply(_ event: InputEvent) {}
}

/// An app that keeps the rows its layout was last offered and shows them when `p` is
/// pressed, the way a page works out a page-down from the layout before it.
final class PageProbeApp: Application {
  /// What the layout measured, written while the graph lays out.
  final class Measured {
    var rows = 0
  }

  private let measured = Measured()
  private var page = 0

  var body: some View {
    RowsProbe(measured: measured) {
      TextRows("page \(page)")
    }
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("p") {
      page = measured.rows
    }
  }
}

/// A layout that fills what it is offered and records the rows it is placed in.
private struct RowsProbe: Layout {
  let measured: PageProbeApp.Measured

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    measured.rows = bounds.size.rows
    subviews.first?.place(at: bounds.origin, proposal: proposal)
  }
}

/// A nonisolated counter: it runs on the main actor and on a per-test actor alike.
final class CounterApp: Application {
  private(set) var count = 0
  private(set) var finished = false

  var isFinished: Bool {
    finished
  }

  var body: some View {
    TextRows("Count: \(count)")
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.modifiers.isEmpty else {
      return
    }
    switch key.code {
    case .character("+"): count += 1
    case .character("q"): finished = true
    default: break
    }
  }
}

/// A counter whose model is main-actor isolated: it declares an isolated conformance, so
/// only a main-actor host can use it.
@MainActor
final class MainActorCounterApp: @MainActor Application {
  private(set) var count = 0

  var body: some View {
    TextRows("Main-actor count: \(count)")
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("+") {
      count += 1
    }
  }
}

/// An `@Observable` model with the contract declared where the type is declared.
@Observable
final class ObservedCounterApp: Application {
  private(set) var count = 0

  var body: some View {
    TextRows("Observed count: \(count)")
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("+") {
      count += 1
    }
  }
}

/// Shows the last events it received, one per line with the newest last, so a scenario can
/// assert what `key`, `type`, `paste`, and `bytes` delivered.
final class EventLogApp: Application {
  private var log: [String] = []

  var body: some View {
    TextRows(log.suffix(6).joined(separator: "\n"))
  }

  func apply(_ event: InputEvent) {
    switch event {
    case .key(let key): log.append("key \(KeyName.describe(key))")
    case .paste(let text): log.append("paste \(text)")
    case .resize(let size): log.append("resize \(size.columns)x\(size.rows)")
    default: log.append("other")
    }
  }
}

/// The characters a ``QuitterApp`` has been delivered, in order, across every instance.
@MainActor
enum Delivered {
  static var characters: [Character] = []
}

/// Records each character key it receives in ``Delivered`` and finishes on `q`, so a test can
/// see which of a statement's events reached an app that quit part-way through.
@MainActor
final class QuitterApp: @MainActor Application {
  private var quit = false

  var isFinished: Bool {
    quit
  }

  var body: some View {
    TextRows("Quitter")
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, case .character(let character) = key.code else {
      return
    }
    Delivered.characters.append(character)
    if character == "q" {
      quit = true
    }
  }
}

/// An app that reports itself finished before it has received anything.
final class FinishedApp: Application {
  var isFinished: Bool {
    true
  }

  var body: some View {
    TextRows("Finished")
  }

  func apply(_ event: InputEvent) {}
}

enum Fixtures {
  static let names = ["stack", "workspace", "greedy", "event-log", "counter"]

  /// Every fixture app, registered once under the name the scenario corpus uses.
  @MainActor
  static func registry() -> ApplicationRegistry {
    var registry = ApplicationRegistry()
    registry.register("stack", viewports: [.desktop, .mobile]) { StackApp() }
    registry.register("workspace", viewports: [.desktop, .mobileScreen]) {
      WorkspaceApp()
    }
    registry.register("greedy", viewports: [.desktop, .mobileScreen]) { GreedyApp() }
    registry.register(
      "counter", minimum: TerminalSize(columns: 20, rows: 1), viewports: [.desktop]
    ) {
      CounterApp()
    }
    registry.register("main-actor-counter", viewports: [.desktop]) {
      MainActorCounterApp()
    }
    registry.register("observed-counter", viewports: [.desktop]) { ObservedCounterApp() }
    registry.register("event-log", viewports: [.desktop, .mobileScreen]) { EventLogApp() }
    return registry
  }
}
