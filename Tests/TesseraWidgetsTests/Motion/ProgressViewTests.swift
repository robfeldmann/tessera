import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The bar's glyphs in each profile: `NO_COLOR` keeps the Unicode glyphs, which are what
/// tell the fill from the track there.
private let profiles: [(PictureProfile, fill: Character, track: Character)] = [
  (.unicode, "█", "░"),
  (.noColor, "█", "░"),
  (.ascii, "#", "."),
]

/// A value, and the fraction the bar fills for it: 0 and 1, a fraction that lands between
/// cells, and a value below 0 and one above 1, which clamp.
private let values: [(value: Double, fraction: Double)] = [
  (0, 0), (1, 1), (0.37, 0.37), (-0.5, 0), (1.5, 1),
]

/// The row the page draws: a bar of `columns` less the label and its blank cell, filling
/// `round(fraction × cells)` cells, then the label.
private func expectedRow(
  columns: Int, fraction: Double, label: String?, fill: Character, track: Character
) -> String {
  let gap = label.map { $0.count + 1 } ?? 0
  let cells = columns - gap
  let filled = Int((fraction * Double(cells)).rounded())
  return String(repeating: fill, count: filled)
    + String(repeating: track, count: cells - filled)
    + (label.map { " " + $0 } ?? "")
}

@MainActor
@Suite
struct `Progress kind` {
  @Test
  func `draws the bar first and the label after one blank cell in secondary`()
    async throws
  {
    let picture = try await drawnPicture(
      ProgressView("40%", value: 0.5), columns: 20, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ████████░░░░░░░░ 40%
      ── style ──
      AAAAAAAABBBBBBBB.CCC
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=secondary

      """
    }
  }

  @Test
  func `keeps the tokens of the label's spans`() async throws {
    let label = [
      TextSpan("40% ", tokens: [.strong]), TextSpan("12 MB", tokens: [.muted]),
    ]
    let picture = try await drawnPicture(
      ProgressView(label, value: 0.5), columns: 20, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      █████░░░░░ 40% 12 MB
      ── style ──
      AAAAABBBBB.CCCCDDDDD
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=primary bold
      D  fg=secondary

      """
    }
  }

  @Test(arguments: [80, 40], profiles)
  func `fills round(value × cells) cells and clamps the value to 0 through 1`(
    columns: Int, profile: (PictureProfile, fill: Character, track: Character)
  ) async throws {
    for (value, fraction) in values {
      for label in [nil, "40%"] {
        let picture = try await drawnPicture(
          label.map { ProgressView($0, value: value) } ?? ProgressView(value: value),
          columns: columns, rows: 1, profile: profile.0
        )
        #expect(
          picture.text
            == expectedRow(
              columns: columns, fraction: fraction, label: label, fill: profile.fill,
              track: profile.track),
          "\(value) of \(columns)")
      }
    }
  }

  @Test
  func `draws a bar with no label across the whole row`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        ProgressView(value: 0.5), columns: columns, rows: 1)
      #expect(picture.text.count == columns)
      #expect(!picture.text.contains(" "))
    }
  }

  @Test
  func `keeps at least four track cells`() async throws {
    // Beside the bar's four cells and the gap, a row of five has no cell for the label.
    for (columns, bar) in [(5, "███░░"), (6, "██░░ 4"), (7, "██░░ 40")] {
      let picture = try await drawnPicture(
        ProgressView("40%", value: 0.5), columns: columns, rows: 3)
      #expect(picture.rows.first == bar, "\(columns) columns")
    }
    #expect(
      measuredSize(ProgressView(value: 0.5), ProposedSize(width: 0, height: nil)).columns
        == 4)
    #expect(
      measuredSize(ProgressView(value: 0.5), ProposedSize(width: 0, height: nil)).rows
        == 1)
  }

  @Test
  func `draws without a value the first spinner frame before the label`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        ProgressView("Preparing…"), columns: columns, rows: 1)
      #expect(picture.text == "⠋ Preparing…", "\(columns) columns")
    }
  }

  @Test
  func `draws the spinner in accent and the label in secondary, and a line in ASCII`()
    async throws
  {
    let picture = try await drawnPicture(
      ProgressView("Preparing…"), columns: 40, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ⠋ Preparing…
      ── style ──
      A.BBBBBBBBBB
      ── legend ──
      .  default
      A  fg=accent
      B  fg=secondary

      """
    }
    let plain = try await drawnPicture(
      ProgressView("Preparing…"), columns: 40, rows: 1, profile: .noColor)
    assertInlineSnapshot(of: plain.styles, as: .lines) {
      """
      ── chars ──
      ⠋ Preparing…
      ── style ──
      A.BBBBBBBBBB
      ── legend ──
      .  default
      A  bold
      B  dim

      """
    }
    let ascii = try await drawnPicture(
      ProgressView("Preparing…"), columns: 40, rows: 1, profile: .ascii)
    #expect(ascii.text == "| Preparing…")
  }

  @Test
  func
    `starts a wrapped label two cells in, keeps the spinner when the label does not fit, and draws the spinner alone with no label`()
    async throws
  {
    let wrapped = try await drawnPicture(
      ProgressView("Preparing the backup archive"), columns: 16, rows: 3)
    assertInlineSnapshot(of: wrapped.text, as: .lines) {
      """
      ⠋ Preparing the
        backup archive

      """
    }
    let narrow = try await drawnPicture(
      ProgressView("Preparing…"), columns: 6, rows: 3)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      ⠋ Prep
        arin
        g…
      """
    }
    let bare = try await drawnPicture(ProgressView(), columns: 40, rows: 1)
    #expect(bare.text == "⠋")
  }

  @Test
  func `breaks no invariant without a value at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { ProgressView("Preparing…") }, columns: columns, rows: 1)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }

  @Test
  func `colours the fill by tone, and neutral and no tone fill in accent`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        ProgressView(value: 0.5).tone(.success)
        ProgressView(value: 0.5).tone(.warning)
        ProgressView(value: 0.5).tone(.error)
        ProgressView(value: 0.5).tone(.info)
        ProgressView(value: 0.5).tone(.neutral)
        ProgressView(value: 0.5)
      },
      columns: 8, rows: 6)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ████░░░░
      ████░░░░
      ████░░░░
      ████░░░░
      ████░░░░
      ████░░░░
      ── style ──
      AAAABBBB
      CCCCBBBB
      DDDDBBBB
      EEEEBBBB
      FFFFBBBB
      FFFFBBBB
      ── legend ──
      .  default
      A  fg=success
      B  fg=border
      C  fg=warning
      D  fg=error
      E  fg=info
      F  fg=accent

      """
    }
  }

  @Test
  func `tells fill from track by glyph and draws the fill bold under NO_COLOR`()
    async throws
  {
    let picture = try await drawnPicture(
      ProgressView("40%", value: 0.5), columns: 12, rows: 1, profile: .noColor)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ████░░░░ 40%
      ── style ──
      AAAABBBB.BBB
      ── legend ──
      .  default
      A  bold
      B  dim

      """
    }
  }

  @Test
  func `measures as the sizing table says`() {
    let row = ProgressView("40% 12 MB", value: 0.4)
    for (width, expected) in [(nil, 14), (14, 14), (40, 40), (80, 80)] as [(Int?, Int)] {
      let size = measuredSize(row, ProposedSize(width: width, height: nil))
      #expect(size.columns == expected, "\(String(describing: width))")
      #expect(size.rows == 1)
    }
  }

  @Test
  func `draws the first cells of the bar at a width of 1`() async throws {
    for (value, expected) in [(0.0, "░"), (1.0, "█"), (0.5, "█"), (-1.0, "░")] {
      let picture = try await drawnPicture(
        ProgressView("x", value: value), columns: 1, rows: 1)
      #expect(picture.text == expected, "\(value)")
    }
  }

  @Test
  func `a value is a share of its total, and nothing of a total that is not above zero`()
    async throws
  {
    let quarter = try await drawnPicture(ProgressView(value: 0.25), columns: 8, rows: 1)
    let of12 = try await drawnPicture(
      ProgressView(value: 3, total: 12), columns: 8, rows: 1)
    #expect(of12.text == quarter.text)
    // Two negatives would divide to a share.
    let belowZero = drawnText(ProgressView(value: -5, total: -10), columns: 4, rows: 1)
    #expect(belowZero == "░░░░")
    for total in [0.0, -4, .nan] {
      let picture = try await drawnPicture(
        ProgressView(value: 3, total: total), columns: 4, rows: 1)
      #expect(picture.text == "░░░░", "\(total)")
    }
  }

  @Test(arguments: [SpinnerStyle.braille, .dots, .orbit, .starburst])
  func `with no value it turns in the frames of the spinner style`(
    style: SpinnerStyle
  ) async throws {
    let progress = try await drawnPicture(
      ProgressView("Building").spinnerStyle(style), columns: 20, rows: 1)
    let spinner = try await drawnPicture(
      Spinner("Building").spinnerStyle(style), columns: 20, rows: 1)
    #expect(progress.text == spinner.text)
  }

  @Test(arguments: [80, 40], profiles)
  func `NaN fills nothing and infinity fills everything`(
    columns: Int, profile: (PictureProfile, fill: Character, track: Character)
  ) async throws {
    for (value, fraction) in [
      (Double.nan, 0.0), (.infinity, 1.0), (-.infinity, 0.0),
    ] {
      let picture = try await drawnPicture(
        ProgressView("x", value: value), columns: columns, rows: 1, profile: profile.0)
      #expect(
        picture.text
          == expectedRow(
            columns: columns, fraction: fraction, label: "x", fill: profile.fill,
            track: profile.track),
        "\(value)")
    }
  }

  @Test
  func `takes no focus, keys or pointer input`() async throws {
    var registry = ApplicationRegistry()
    registry.register("progress", viewports: [.desktop]) { BarApp() }
    try await registry.withHeadlessHost(
      "progress", at: .custom(TerminalSize(columns: 20, rows: 2))
    ) { host in
      let before = host.screenRows
      let events: [InputEvent] = [
        .key(Key(code: .tab)), .key(Key(code: .enter)), .key(Key(code: .character(" "))),
        .key(Key(code: .right)),
        .mouse(
          MouseEvent(kind: .press(.left), position: TerminalPosition(column: 3, row: 0))),
      ]
      for event in events {
        try await host.send(event)
      }
      #expect(host.screenRows == before)
      #expect(host.diagnostics.statistics.focusChanges == 0)
    }
  }
}

/// A screen of one bar with a label, which has nothing else to take input.
private final class BarApp: @MainActor Application {
  var body: some View {
    ProgressView("half", value: 0.5)
  }

  func apply(_ event: InputEvent) {}
}

private let spinnerWindow = TerminalSize(columns: 16, rows: 3)

/// Renders the graph and answers its rows without their trailing blanks.
@MainActor
private func spinnerRows(_ graph: ViewGraph) -> [String] {
  var buffer = Buffer(size: spinnerWindow)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<spinnerWindow.rows).map { row in
    var line = ""
    for column in 0..<spinnerWindow.columns {
      if case .grapheme(let grapheme) = buffer[row, column].content {
        line += grapheme
      } else {
        line += " "
      }
    }
    while line.hasSuffix(" ") {
      line.removeLast()
    }
    return line
  }
}

@MainActor
private func spinnerGraph<Content: View>(
  @ViewBuilder _ content: @escaping () -> Content
) -> (graph: ViewGraph, rows: [String]) {
  let graph = ViewGraph(root: content, size: spinnerWindow)
  let rows = spinnerRows(graph)
  return (graph, rows)
}

private final class SpinnerPage {
  var hasSecond = false
  var offset = TerminalPosition(column: 0, row: 0)
}

@MainActor
@Suite
struct `Spinner time` {
  @Test
  func `a beat draws the next frame and nothing is evaluated, measured, or placed`() {
    let (graph, rows) = spinnerGraph { ProgressView("Building") }
    var frames = rows
    for time in [80, 160, 720, 800] {
      #expect(graph.advance(to: .milliseconds(time)), "\(time)")
      frames += spinnerRows(graph)
      #expect(graph.statistics.bodyEvaluations == 0)
      #expect(graph.statistics.measurements == 0)
      #expect(graph.statistics.placements == 0)
    }

    #expect(graph.nextTick == .milliseconds(880))
    assertInlineSnapshot(of: frames.filter { !$0.isEmpty }, as: .dump) {
      """
      ▿ 5 elements
        - "⠋ Building"
        - "⠙ Building"
        - "⠹ Building"
        - "⠏ Building"
        - "⠋ Building"

      """
    }
  }

  @Test
  func `two spinners show one frame, one that appears later too`() {
    let page = SpinnerPage()
    let (graph, _) = spinnerGraph {
      VStack(alignment: .leading, spacing: 0) {
        ProgressView()
        if page.hasSecond {
          ProgressView()
        }
      }
    }
    graph.advance(to: .milliseconds(250))
    page.hasSecond = true
    graph.update()

    #expect(spinnerRows(graph) == ["⠸", "⠸", ""])
    #expect(graph.nextTick == .milliseconds(320))
    graph.advance(to: .milliseconds(320))
    #expect(spinnerRows(graph) == ["⠼", "⠼", ""])
  }

  @Test
  func `a spinner scrolled out of sight asks for no tick`() {
    let page = SpinnerPage()
    let (graph, _) = spinnerGraph {
      ScrollView(
        offset: Binding(get: { page.offset }, set: { page.offset = $0 })
      ) {
        VStack(alignment: .leading, spacing: 0) {
          ProgressView()
          ForEach(1..<6, id: \.self) { TextRows("line \($0)") }
        }
      }
    }
    #expect(graph.nextTick == .milliseconds(80))

    page.offset = TerminalPosition(column: 0, row: 2)
    graph.update()
    _ = spinnerRows(graph)
    #expect(graph.nextTick == nil)

    graph.advance(to: .milliseconds(250))
    page.offset = TerminalPosition(column: 0, row: 0)
    graph.update()
    #expect(spinnerRows(graph).first?.hasPrefix("⠸") == true)
    #expect(graph.nextTick == .milliseconds(320))
  }

  @Test
  func `a charset that cannot draw the set keeps the beat of the set it draws`() {
    let (graph, _) = spinnerGraph { ProgressView() }
    var environment = EnvironmentValues()
    environment.charset = .ascii
    graph.setEnvironment(environment)
    graph.update()

    #expect(spinnerRows(graph).first == "|")
    #expect(graph.nextTick == .milliseconds(120))
    graph.advance(to: .milliseconds(120))
    #expect(spinnerRows(graph).first == "/")
  }

  @Test
  func `a running card's chip turns in place`() {
    let (graph, first) = spinnerGraph {
      Card("Deploy") { TextRows("live") }.status(.running)
    }
    graph.advance(to: .milliseconds(80))

    assertInlineSnapshot(of: first + spinnerRows(graph), as: .dump) {
      """
      ▿ 6 elements
        - "╭─ Deploy ─ ⠋ ─╮"
        - "│ live         │"
        - "╰──────────────╯"
        - "╭─ Deploy ─ ⠙ ─╮"
        - "│ live         │"
        - "╰──────────────╯"

      """
    }
  }

  @Test
  func `a described surface is asked for no tick`() {
    let (graph, _) = spinnerGraph {
      VStack {
        ProgressView("Building")
        Card("Deploy") { TextRows("live") }.status(.running)
      }
    }
    #expect(graph.nextTick != nil)

    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    graph.setEnvironment(environment)
    graph.update()
    _ = spinnerRows(graph)

    #expect(graph.nextTick == nil)
  }
}
