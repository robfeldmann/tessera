import Tessera
import TesseraHarness

/// `ViewThatFits`: three places where a view chooses among candidates by what fits.
///
/// The header is one row of three facts when the width holds all three, and a column of the
/// same three when it does not, so resizing the terminal swaps the arrangement. The progress
/// line chooses the longest of three wordings that fits on one row. The transfer row puts two
/// `ViewThatFits` side by side in an `HStack`, where the stack's allocation decides which one
/// gives way: at equal priority the right one shortens, and `p` raises the layout
/// priority of the right one, which then keeps its long wording and leaves the left one to
/// shorten. `q` quits.
final class ViewThatFitsDemo: Demo {
  static let name = "view-that-fits"
  static let summary = "Layouts that change with the room"
  static let views = ["ViewThatFits"]
  static let sources = ["DemoSupport/ViewThatFitsDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobile]
  static let fixtures: [DemoFixture<ViewThatFitsDemo>] = []

  private var priority = 0
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("ViewThatFits")
      Divider()
      header
      Divider()
      progress
      Divider()
      transfer
      Divider()
      Text("priority \(priority)")
      Text("p priority   q quit")
    }
  }

  /// One row of three facts, or a column of them.
  private var header: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 2) { facts }
      VStack(alignment: .leading, spacing: 0) { facts }
    }
  }

  @ViewBuilder private var facts: some View {
    Text("Region Frankfurt")
    Text("Release 2.4.1")
    Text("Deploying 3 of 5")
  }

  /// The longest wording of the progress that fits on one row.
  private var progress: some View {
    ViewThatFits(in: .horizontal) {
      Text("Deploying to Frankfurt: 3 of 5 services up")
      Text("Deploying: 3 of 5 up")
      Text("3/5")
    }
  }

  /// Two choices in one stack, which the stack's allocation settles.
  private var transfer: some View {
    HStack(spacing: 1) {
      ViewThatFits(in: .horizontal) {
        Text("Downloading")
        Text("DL")
      }
      ViewThatFits(in: .horizontal) {
        Text("model weights for the release build")
        Text("weights")
      }
      .layoutPriority(priority)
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
    guard key.modifiers.isEmpty else {
      return
    }
    if key.code == .character("p") {
      priority = 1 - priority
    }
  }
}
