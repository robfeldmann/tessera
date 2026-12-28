import Tessera
import TesseraHarness

/// A header, a split view of a scrolling catalog beside an inspector, and a status line: the
/// demo that fills any height it is offered, so it runs at `mobileScreen` and not `mobile`.
///
/// Typed characters, the last key, and `Enter` presses show in the inspector; `Tab` and
/// `Shift+Tab` move a pane marker in the status line, `ArrowDown`, `ArrowUp`, `PageDown`, and
/// `PageUp`, declared with `keyBinding`, scroll the catalog by a row or by ten rows, as does
/// the mouse wheel, a row a notch, when the terminal reports it; `Home` and `End`, declared
/// the same way, only show in the inspector, so the catalog's own scroll view never takes
/// them. `Ctrl+C` marks the status line `quit`. Below 60 columns the catalog pane collapses
/// and the inspector takes the width.
final class Workspace: Demo {
  static let name = "workspace"
  static let minimum = TerminalSize(columns: 40, rows: 10)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<Workspace>] = []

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
      Text("Workspace \(size.columns)x\(size.rows)")
        .keyBinding("down", label: "scroll") { self.scrollKey(.down, by: 1) }
        .keyBinding("up", label: "scroll") { self.scrollKey(.up, by: -1) }
        .keyBinding("pagedown", label: "scroll") { self.scrollKey(.pageDown, by: 10) }
        .keyBinding("pageup", label: "scroll") { self.scrollKey(.pageUp, by: -10) }
        .keyBinding("home", label: "key") { self.scrollKey(.home, by: 0) }
        .keyBinding("end", label: "key") { self.scrollKey(.end, by: 0) }
        // The catalogue's scroll view takes these as scroll keys unless the program does,
        // and here every letter is typed.
        .keyBinding("j", label: "type") { self.type("j") }
        .keyBinding("k", label: "type") { self.type("k") }
        .keyBinding("g", label: "type") { self.type("g") }
        .keyBinding("G", label: "type") { self.type("G") }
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
          Text(Self.catalogText)
        }
        .scrollIndicators(.hidden)
        VStack(spacing: 0) {
          Text("Typed: \(typed)")
          Text("Key: \(lastKey)")
          Text("Count: \(activations)")
        }
      }
      Divider()
      Text(
        "focus=\(paneNames[focusedPane]) scroll=\(scrollOffset.row)"
          + (quitRequested ? " quit" : ""))
    }
  }

  init() {}

  /// The inspector's name for a key: modifiers, then the key, as `Ctrl+c` or `ArrowDown`.
  private static func describe(_ key: Key) -> String {
    var parts: [String] = []
    for (name, flag) in [
      ("Ctrl", Modifiers.control), ("Alt", .alt), ("Meta", .meta), ("Shift", .shift),
    ] where key.modifiers.contains(flag) {
      parts.append(name)
    }
    switch key.code {
    case .character(let character):
      parts.append(character == " " ? "Space" : String(character))
    case .tab: parts.append("Tab")
    case .enter: parts.append("Enter")
    case .escape: parts.append("Escape")
    case .backspace: parts.append("Backspace")
    case .delete: parts.append("Delete")
    case .up: parts.append("ArrowUp")
    case .down: parts.append("ArrowDown")
    case .left: parts.append("ArrowLeft")
    case .right: parts.append("ArrowRight")
    case .home: parts.append("Home")
    case .end: parts.append("End")
    case .pageUp: parts.append("PageUp")
    case .pageDown: parts.append("PageDown")
    case .function(let number): parts.append("F\(number)")
    default: parts.append("?")
    }
    return parts.joined(separator: "+")
  }

  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let newSize):
      size = newSize
    case .key(let key) where key.kind != .release:
      lastKey = Self.describe(key)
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
    default:
      break
    }
  }

  /// The catalog's keys, declared on the header so that the nodes below keep their places.
  private func scrollKey(_ code: KeyCode, by delta: Int) {
    lastKey = Self.describe(Key(code: code))
    scroll(by: delta)
  }

  private func type(_ character: Character) {
    lastKey = String(character)
    typed.append(character)
  }

  private func scroll(by delta: Int) {
    let row = min(max(scrollOffset.row + delta, 0), Self.catalogRows - 1)
    scrollOffset = TerminalPosition(column: 0, row: row)
  }
}
