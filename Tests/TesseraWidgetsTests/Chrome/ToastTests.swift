import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

@MainActor
@Suite
struct `Toast drawing` {
  @Test(
    arguments: [
      (Tone.info, "ℹ Build passed", "info"),
      (.accent, "ℹ Build passed", "accent"),
      (.warning, "⚠ Build passed", "warning"),
      (.error, "✘ Build passed", "error"),
      (.success, "✔ Build passed", "success"),
    ])
  func `the tone gives the mark and the colour of the ring`(
    tone: Tone, row: String, role: String
  ) async throws {
    let picture = try await drawnPicture(
      Toast("Build passed").tone(tone), columns: 20, rows: 4)

    #expect(picture.rows[2].contains(row))
    let styles = picture.styles.split(separator: "\n", omittingEmptySubsequences: false)
    #expect(styles.contains { $0.hasSuffix("fg=\(role)") })
    #expect(styles.contains { $0.hasSuffix("fg=primary") })
  }

  @Test
  func `a bold page does not make the notice bold`() async throws {
    let plain = try await drawnPicture(Toast("Saved"), columns: 20, rows: 4)
    let bold = try await drawnPicture(
      VStack { Toast("Saved") }.bold(), columns: 20, rows: 4)

    #expect(bold.styles == plain.styles)
  }

  @Test
  func `a message wraps to three rows at most, and the detail goes under it`() {
    let toast = Toast(
      "The deploy of the vale-api service to the whole fleet failed because the build"
        + " cache was lost and zero files could be restored from the last snapshot",
      sub: "exit 1")

    assertInlineSnapshot(of: drawnText(toast, columns: 40, rows: 8), as: .lines) {
      """


      ╭──────────────────────────────────────╮
      │ ✔ The deploy of the vale-api service │
      │   to the whole fleet failed because  │
      │   the build cache was lost and zero… │
      │   exit 1                             │
      ╰──────────────────────────────────────╯
      """
    }
  }

  @Test
  func `the notice is at most 70 columns wide`() throws {
    let graph = ViewGraph(
      root: { Toast(String(repeating: "x", count: 200)) },
      size: TerminalSize(columns: 100, rows: 12))
    graph.layoutIfNeeded()

    #expect(try #require(graph.openLayers.first?.frame).size.columns == 70)
  }

  @Test
  func `with no rows for a ring the notice is its content alone`() {
    #expect(drawnText(Toast("Saved"), columns: 20, rows: 2) == "\n      ✔ Saved")
  }

  @Test
  func `only the first line of a detail is drawn`() {
    let text = drawnText(
      Toast("Failed", sub: "exit 1\nsecond line"), columns: 40, rows: 3)

    #expect(text.contains("Failed  exit 1"))
    #expect(!text.contains("second"))
  }

  @Test
  func `an empty detail draws nothing`() {
    #expect(
      drawnText(Toast("Saved", sub: ""), columns: 40, rows: 5)
        == drawnText(Toast("Saved"), columns: 40, rows: 5))
  }

  @Test(arguments: [
    (rows: 4, footer: true), (rows: 3, footer: true), (rows: 3, footer: false),
  ])
  func `in a short window the notice stands without its ring above the footer`(
    rows: Int, footer: Bool
  ) {
    let lines = drawnText(
      VStack(alignment: .leading, spacing: 0) {
        Spacer()
        Toast("Saved")
      }
      .safeAreaInset(edge: .bottom) {
        if footer {
          TextRows("foot")
        }
      }, columns: 20, rows: rows
    )
    .split(separator: "\n", omittingEmptySubsequences: false)

    // The row above the footer, or the window's last.
    #expect(lines[rows - (footer ? 2 : 1)].contains("✔ Saved"))
    #expect(!lines.contains { $0.contains("╭") })
  }

  @Test(arguments: [(rows: 9, free: 8), (rows: 5, free: 4)])
  func `a button beside a message that wraps stays beside it, inside the ring`(
    rows: Int, free: Int
  ) {
    let toast = Toast("Region changed to us-east-1", button: Button("Undo") {})

    let lines = drawnText(toast, columns: 30, rows: rows)
      .split(separator: "\n", omittingEmptySubsequences: false)

    // The notice ends on the window's last row, and takes four of the free ones.
    #expect(lines.count == rows)
    #expect(lines.suffix(4).first?.contains("╭") == true)
    #expect(lines.dropLast(2).last?.contains("▐Undo▌ │") == true)
    #expect(lines.last?.contains("╯") == true)
  }

  @Test
  func `a button wider than the whole notice is cut`() {
    let toast = Toast("Saved", button: Button("Restore previous region") {})

    assertInlineSnapshot(
      of: drawnText(toast, columns: 24, rows: 6), as: .lines
    ) {
      """


      ╭──────────────────────╮
      │ ✔ Saved              │
      │ ▐Restore previous …▌ │
      ╰──────────────────────╯
      """
    }
  }

  @Test
  func `a toast in each of two views of which one is drawn shows`() {
    let text = drawnText(
      ViewThatFits {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("wide")
          Toast("Saved")
        }
        VStack(alignment: .leading, spacing: 0) {
          TextRows("n")
          Toast("Saved")
        }
      }, columns: 40, rows: 8)

    #expect(text.contains("Saved"))
  }

  @Test
  func `the node takes no cells of the page`() {
    let text = drawnText(
      VStack(alignment: .leading, spacing: 0) {
        Toast("Saved")
        TextRows("first")
      }, columns: 20, rows: 6)

    #expect(text.hasPrefix("first\n"))
  }
}

/// A page whose toast the layout hides while `title` is wider than the window.
private final class HiddenToastApp: Application {
  var title = String(repeating: "w", count: 50)
  private let time = ToastTime()

  var body: some View {
    ViewThatFits {
      VStack(alignment: .leading, spacing: 0) {
        TextRows(title)
        Toast("Saved", time: time)
      }
      TextRows("narrow")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// Whether the toast of `graph` shows.
@MainActor
private func shows(_ graph: ViewGraph) -> Bool {
  graph.openLayers.contains { $0.frame != nil }
}

@MainActor
@Suite
struct `Toast time` {
  private let app = HiddenToastApp()
  private let graph: ViewGraph

  init() {
    graph = ViewGraph(
      root: { [app] in app.body }, size: TerminalSize(columns: 40, rows: 10))
    graph.layoutIfNeeded()
  }

  private func title(_ title: String) {
    app.title = title
    graph.update()
    graph.layoutIfNeeded()
  }

  private func pass(to milliseconds: Int) {
    graph.advance(to: .milliseconds(milliseconds))
    graph.layoutIfNeeded()
  }

  @Test
  func `a toast's time starts when it is first in sight`() {
    #expect(!shows(graph))
    #expect(graph.nextTick == nil)

    pass(to: 6_000)
    title("w")
    #expect(shows(graph))
    #expect(graph.nextTick == .milliseconds(8_200))

    pass(to: 8_199)
    #expect(shows(graph))
    pass(to: 8_200)
    #expect(!shows(graph))
    #expect(graph.nextTick == nil)
  }

  @Test(arguments: [(back: 1_000, shows: true), (back: 3_000, shows: false)])
  func `a time that has started runs on while the toast is out of sight`(
    back: Int, isShown: Bool
  ) {
    title("w")
    title(String(repeating: "w", count: 50))
    pass(to: back)
    title("w")

    #expect(shows(graph) == isShown)
  }
}
