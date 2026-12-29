import Tessera
import TesseraHarness

/// `Text` under `lineLimit(1)`: styled spans in one leaf, and truncation in each mode.
///
/// Every sample sits in a frame of the width `-` and `+` change, and takes one line. A sample
/// wider than its frame shrinks to it by cutting at a grapheme boundary and drawing `…` where
/// the truncation mode says: `m` cycles the tail, the head, and the middle. The first sample
/// is one `Text` of three spans, plain, bold, and italic, measured and cut as one string. The
/// others show a path, a sentence, two-cell graphemes, combining marks, and a second source
/// line that the limit hides. `q` quits.
final class TextTruncationDemo: Demo {
  static let name = "text-truncation"
  static let minimum = TerminalSize(columns: 40, rows: 11)
  static let viewports: [Viewport] = [.desktop, .mobile]
  static let fixtures: [DemoFixture<TextTruncationDemo>] = []

  private static let modes: [(name: String, value: TruncationMode)] = [
    ("tail", .tail), ("head", .head), ("middle", .middle),
  ]

  /// The widest frame that still fits the `mobile` viewport beside the label gutter.
  private static let widest = 31

  private var width = 24
  private var modeIndex = 0
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  private var mode: (name: String, value: TruncationMode) {
    Self.modes[modeIndex]
  }

  var body: some View {
    VStack(spacing: 0) {
      Text("Text truncation")
      Divider()
      VStack(spacing: 0) {
        row("spans") {
          Text(
            TextSpan("Deploy "),
            TextSpan("prod", style: Style(attributes: [.bold])),
            TextSpan(" to "),
            TextSpan("eu-west-1", style: Style(attributes: [.italic])),
            TextSpan(" at 14:02")
          )
        }
        row("path") {
          Text("crates/tui/src/components/markdown/render/table_layout_solver.rs")
        }
        row("status") {
          Text("Long status text that would otherwise wrap across several rows")
        }
        row("wide") { Text("東京 中文 한글 日本語の見出し") }
        row("marks") {
          Text(
            "Ti\u{0065}\u{0302}\u{0301}ng Vi\u{0065}\u{0302}\u{0323}t — cảm ơn rất nhiều")
        }
        row("lines") { Text("release\nnotes") }
      }
      .lineLimit(1)
      .truncationMode(mode.value)
      Divider()
      Text("width \(width)   mode \(mode.name)")
      Text("- narrower   + wider   m mode   q quit")
    }
  }

  init() {}

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.kind != .release else {
      return
    }
    if isQuitKey(key) {
      quitRequested = true
      return
    }
    switch key.code {
    case .character("-"): width = max(width - 1, 0)
    case .character("+"), .character("="): width = min(width + 1, Self.widest)
    case .character("m"): modeIndex = (modeIndex + 1) % Self.modes.count
    default: break
    }
  }

  /// A label in an eight-column gutter and a sample in a frame of the current width.
  private func row(
    _ label: String,
    @ViewBuilder _ sample: () -> some View
  ) -> some View {
    HStack(alignment: .top, spacing: 1) {
      Text(label).frame(width: 8)
      sample().frame(width: width)
    }
  }
}
