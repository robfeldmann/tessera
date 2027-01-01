import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// One changed line between two that did not change. `let b = ` puts the changed word in
/// column 12 of a row with a one-digit number.
private let changedLine = """
  @@ -1,3 +1,3 @@
   let a = 1
  -let b = 2
  +let b = 3
   let c = 4
  """

/// The rows drawn, told of on the task that draws.
private final class Count: @unchecked Sendable {
  var value = 0
}

/// Colours a whole source as the name of a function.
private struct FunctionHighlighter: SyntaxHighlighter {
  func tokens(for source: String, language: String) -> [SyntaxToken] {
    [SyntaxToken(range: 0..<source.utf8.count, role: .function)]
  }
}

/// The state of `diff` laid out `width` cells wide after `state`, then moved `columns`
/// sideways.
private func placed(
  _ diff: Diff, width: Int, scrolledBy columns: Int = 0,
  after state: DiffState = DiffState()
) -> DiffState {
  var state = state
  state.reconcile(with: diff, highlighter: nil, tabWidth: 2, width: width)
  for _ in 0..<columns {
    _ = state.moveSideways(DescribedEvent(name: "scroll", value: .string("right")))
  }
  return state
}

/// A short line on the left, and on the right one of over 150 cells.
private let longOnTheRight = """
  @@ -1,2 +1,2 @@
   abcdefghijklmnopqrstuvwxyz
  -old
  +\(String(repeating: "a long harbour line ", count: 8))at all
  """

/// A diff in a graph 40 cells wide, driven event by event.
@MainActor
private final class Session {
  let graph: ViewGraph

  /// How far the lines are moved to the left.
  var sideways: DescriptionValue? {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "diff" }?
      .viewState["sideways"]
  }

  init(_ diff: Diff) {
    graph = ViewGraph(root: { diff }, size: TerminalSize(columns: 40, rows: 12))
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ event: InputEvent) -> EventDisposition {
    let disposition = graph.dispatch(event)
    graph.layoutIfNeeded()
    return disposition
  }
}

/// A turn of the wheel over the first changed line.
private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
  .mouse(
    MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 8, row: 1)))
}

/// A terminal's default colours and its own 16, as it would report them.
private struct Palette: CustomTestStringConvertible, Sendable {
  static let codeDark = Self(
    testDescription: "VS Code Dark", foreground: 0xCCCCCC, background: 0x1E1E1E,
    slots: [
      0x000000, 0xCD3131, 0x0DBC79, 0xE5E510, 0x2472C8, 0xBC3FBC, 0x11A8CD, 0xE5E5E5,
      0x666666, 0xF14C4C, 0x23D18B, 0xF5F543, 0x3B8EEA, 0xD670D6, 0x29B8DB, 0xE5E5E5,
    ])

  /// The colours of Solarized are text of little contrast to begin with.
  private static let solarized = [
    0x073642, 0xDC322F, 0x859900, 0xB58900, 0x268BD2, 0xD33682, 0x2AA198, 0xEEE8D5,
    0x002B36, 0xCB4B16, 0x586E75, 0x657B83, 0x839496, 0x6C71C4, 0x93A1A1, 0xFDF6E3,
  ]

  static let solarizedDark = Self(
    testDescription: "Solarized Dark", foreground: 0x839496, background: 0x002B36,
    slots: solarized)

  static let solarizedLight = Self(
    testDescription: "Solarized Light", foreground: 0x657B83, background: 0xFDF6E3,
    slots: solarized)

  static let xterm = Self(
    testDescription: "xterm", foreground: 0xE5E5E5, background: 0x000000,
    slots: [
      0x000000, 0xCD0000, 0x00CD00, 0xCDCD00, 0x0000EE, 0xCD00CD, 0x00CDCD, 0xE5E5E5,
      0x7F7F7F, 0xFF0000, 0x00FF00, 0xFFFF00, 0x5C5CFF, 0xFF00FF, 0x00FFFF, 0xFFFFFF,
    ])

  let testDescription: String
  let foreground: Int
  let background: Int
  let slots: [Int]

  func roles(depth: ColorCapability) -> StyleRoles {
    func colour(_ hex: Int) -> TerminalRGBColor {
      TerminalRGBColor(
        red: UInt8(hex >> 16), green: UInt8(hex >> 8 & 0xFF), blue: UInt8(hex & 0xFF))
    }
    return StyleRoles(
      TerminalColorInputs(
        depth: depth, foreground: colour(foreground), background: colour(background),
        slots: Dictionary(
          uniqueKeysWithValues: slots.enumerated().map { ($0, colour($1)) })))
  }
}

/// The colour a terminal with the colours of `roles` shows for a cell's `colour`, its
/// foreground standing for the default.
private func rgb(_ colour: RenderedColor, in roles: StyleRoles) -> TerminalRGBColor? {
  switch colour {
  case .default:
    return roles.inputs.foreground
  case .indexed(let index) where index < 16:
    return roles.inputs.slots[Int(index)]
  case .indexed(let index):
    let entry = rgbForXterm256Index(index)
    return TerminalRGBColor(red: entry.red, green: entry.green, blue: entry.blue)
  case .rgb(let red, let green, let blue):
    return TerminalRGBColor(red: red, green: green, blue: blue)
  }
}

/// Gives each character the next of all the roles there are.
private struct EveryRoleHighlighter: SyntaxHighlighter {
  func tokens(for source: String, language: String) -> [SyntaxToken] {
    let roles: [SyntaxRole] = [
      .comment, .constant, .function, .keyword, .plain, .punctuation, .string, .type,
    ]
    return (0..<source.utf8.count).map {
      SyntaxToken(range: $0..<$0 + 1, role: roles[$0 % roles.count])
    }
  }
}

/// Colours everything from `#` to the end of its line as a comment.
private struct CommentHighlighter: SyntaxHighlighter {
  func tokens(for source: String, language: String) -> [SyntaxToken] {
    var tokens: [SyntaxToken] = []
    var start: Int?
    for (offset, byte) in source.utf8.enumerated() {
      if byte == UInt8(ascii: "#") {
        start = start ?? offset
      } else if byte == UInt8(ascii: "\n"), let opened = start {
        tokens.append(SyntaxToken(range: opened..<offset, role: .comment))
        start = nil
      }
    }
    return tokens
  }
}

/// The screen `diff` draws in `columns`, after `keys`.
@MainActor
private func screen(
  _ diff: some View, columns: Int, rows: Int, profile: TerminalProfile = listProbe,
  keys: [InputEvent] = []
) async throws -> ScreenGrid {
  try await listScreen(
    of: { ListViewApp { diff.syntaxHighlighter(CommentHighlighter()) } },
    columns: columns, rows: rows, profile: profile, keys: keys)
}

/// The style of each cell of `row`, as a styled grid spells it.
private func styles(_ screen: ScreenGrid, row: Int) -> [String] {
  screen.rows[row].map { ScreenGrid.style(of: $0.cell, palette: screen.palette) }
}

/// The glyphs of `row`, without the blanks at its end.
private func text(_ screen: ScreenGrid, row: Int) -> String {
  var text = String(screen.rows[row].map(\.cell.character))
  while text.last == " " {
    text.removeLast()
  }
  return text
}

/// The columns of `row` whose cells are spelled with `style`.
private func columns(_ screen: ScreenGrid, row: Int, with style: String) -> [Int] {
  styles(screen, row: row).indices.filter { styles(screen, row: row)[$0].contains(style) }
}

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct `A diff` {
  @Test
  func `fills a changed line to the edge and its changed word more strongly`()
    async throws
  {
    let screen = try await screen(Diff(changedLine), columns: 30, rows: 4)

    for (row, role, word) in [(1, "error", "2"), (2, "success", "3")] {
      #expect(String(screen.rows[row][12].cell.character) == word)
      expectStyle(screen, row: row, column: 12, "fg=contrast bg=\(role) bold")
      #expect(
        columns(screen, row: row, with: "bg=faint(\(role))")
          == (0..<30).filter { $0 != 12 })
    }
    #expect(columns(screen, row: 0, with: "bg=").isEmpty)
    #expect(columns(screen, row: 3, with: "bg=").isEmpty)
  }

  @Test
  func `fills short, empty and scrolled lines to the edge`() async throws {
    let patch = """
      @@ -0,0 +1,3 @@
      +x
      +
      +a line too long for twenty columns
      """
    let screen = try await screen(
      Diff(patch).longLines(.scroll), columns: 20, rows: 4,
      keys: Array(repeating: listKey("l"), count: 8))

    #expect(text(screen, row: 0) == "1 +")
    #expect(text(screen, row: 2) == "3 + oo long for twen")
    for row in 0..<3 {
      #expect(columns(screen, row: row, with: "bg=faint(success)") == Array(0..<20))
    }
  }

  @Test
  func `marks a changed word on the row it wraps to`() async throws {
    let patch = """
      @@ -1 +1 @@
      -let harbour = lamps(red)
      +let harbour = lamps(green)
      """
    let screen = try await screen(Diff(patch), columns: 20, rows: 4)

    #expect(text(screen, row: 3) == "      lamps(green)")
    #expect(columns(screen, row: 3, with: "bg=success bold") == Array(12..<17))
    #expect(columns(screen, row: 2, with: "bg=success bold").isEmpty)
  }

  @Test
  func `fills every cell of a tab that changed`() async throws {
    let patch = """
      @@ -1 +1 @@
      -value
      +\tvalue
      """
    let screen = try await screen(Diff(patch), columns: 20, rows: 2)

    #expect(text(screen, row: 1) == "1 +   value")
    #expect(columns(screen, row: 1, with: "bg=success bold") == [4, 5])
  }

  @Test
  func `moves both columns together, however short one of them is`() async throws {
    let patch = """
      @@ -1,2 +1,2 @@
       abcdefghijklmnopqrstuvwxyz
      -old
      +a new line that is much longer than the old column has room for at all
      """
    let screen = try await screen(
      Diff(patch).sent(mode: .split).longLines(.scroll), columns: 80, rows: 3,
      keys: Array(repeating: listKey("l"), count: 30))

    // The offset is past the end of everything on the left.
    #expect(text(screen, row: 0).hasPrefix("1 │"))
    #expect(!text(screen, row: 0).contains("z"))
    #expect(text(screen, row: 1).contains("│ 2 +  than the old column"))
  }

  @Test
  func `keeps one place sideways in both columns when the view grows`() {
    let diff = Diff(longOnTheRight).sent(mode: .split).longLines(.scroll)

    // 30 columns is past the end of everything on the left.
    let narrow = placed(diff, width: 80, scrolledBy: 30)
    let wide = placed(diff, width: 82, after: narrow)

    #expect(wide.sideways.offset == 30)
    #expect(wide.blocks.map(\.sideways.offset) == [30, 30])
  }

  @Test
  func `keeps its place sideways for a new patch and across a change of columns`() {
    let diff = Diff(longOnTheRight).sent(mode: .split).longLines(.scroll)
    let changed = Diff(longOnTheRight.replacingOccurrences(of: "at all", with: "at most"))
      .sent(mode: .split).longLines(.scroll)
    let scrolled = placed(diff, width: 100, scrolledBy: 10)

    let replaced = placed(changed, width: 100, after: scrolled)
    let unified = placed(changed.sent(mode: .auto), width: 100, after: replaced)
    let split = placed(changed, width: 100, after: unified)

    #expect(replaced.blocks.map(\.sideways.offset) == [10, 10])
    #expect(unified.blocks.map(\.sideways.offset) == [10])
    #expect(split.blocks.map(\.sideways.offset) == [10, 10])
  }

  @Test
  func `takes no key where there is no room for a cell of source`() {
    var state = placed(Diff(longOnTheRight).longLines(.scroll), width: 4)

    #expect(!state.sideways.canMove)
    let moved = state.moveSideways(
      DescribedEvent(name: "scroll", value: .string("right")))
    #expect(moved == nil)
  }

  @Test
  func `lists only an arrow that has somewhere to move the lines`() {
    let graph = ViewGraph(
      root: { Diff(longOnTheRight).longLines(.scroll) },
      size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()
    func listed() -> [KeyPattern] {
      KeyLegendEntry.entries(from: graph.keyDeclarations()).flatMap(\.keys)
    }
    let atStart = listed()

    for _ in 0..<200 {
      _ = graph.dispatch(.key(Key(code: .right)))
      graph.update()
      graph.layoutIfNeeded()
    }

    #expect(atStart == [KeyPattern(.right)])
    #expect(listed() == [KeyPattern(.left)])
  }

  @Test(arguments: [TerminalTheme.dark, .light])
  func `in 16 colours has no fill, a bold sign and number, and a reversed word`(
    theme: TerminalTheme
  ) async throws {
    let screen = try await screen(
      Diff(changedLine), columns: 30, rows: 4,
      profile: TerminalProfile(colors: .ansi16, theme: theme))

    for row in 1...2 {
      let cells = screen.rows[row].map(\.cell)
      #expect(cells.allSatisfy { $0.background == .default })
      #expect(cells[0].bold && cells[2].bold)
      #expect(cells.indices.filter { cells[$0].reverse } == [12])
    }
  }

  @Test(arguments: [
    (TerminalTheme.dark, UInt8(52), UInt8(22)), (.light, UInt8(224), UInt8(194)),
  ])
  func `in 256 colours fills a line with a tinted entry of the palette`(
    theme: TerminalTheme, removed: UInt8, added: UInt8
  ) async throws {
    let screen = try await screen(
      Diff(changedLine), columns: 30, rows: 4,
      profile: TerminalProfile(colors: .indexed256, theme: theme))

    for (row, fill) in [(1, removed), (2, added)] {
      #expect(screen.rows[row][0].cell.background == .indexed(fill))
      let word = screen.rows[row][12].cell.background
      #expect(word != .default && word != .indexed(fill))
    }
  }

  @Test(arguments: [Palette.codeDark, .solarizedDark, .solarizedLight, .xterm])
  fileprivate func `in 256 colours keeps sign and source readable on the rounded fill`(
    palette: Palette
  ) async throws {
    let roles = palette.roles(depth: .indexed256)
    // Two lines with no word in common, so no cell stands on the solid fill.
    let patch = "@@ -1 +1 @@\n-abcdefghijklmnop\n+qrstuvwxyzabcdef"

    let screen = try await listScreen(
      of: {
        ListViewApp {
          Diff(patch).language("py").syntaxHighlighter(EveryRoleHighlighter())
            .environment(\.styleRoles, roles)
        }
      }, columns: 30, rows: 2,
      profile: TerminalProfile(colors: .indexed256, theme: .dark))

    for row in 0...1 {
      for column in 0..<30 where screen.rows[row][column].cell.character != " " {
        let cell = screen.rows[row][column].cell
        let fill = try #require(rgb(cell.background, in: roles))
        let text = try #require(rgb(cell.foreground, in: roles))
        #expect(text.contrast(with: fill) >= 4.5, "row \(row), column \(column)")
      }
    }
  }

  @Test
  func `keeps a syntax colour that reads better on the fill than primary does`()
    async throws
  {
    let roles = Palette.solarizedLight.roles(depth: .truecolor)
    let function = roles[.syntaxFunction].foreground
    guard case .rgb(let red, let green, let blue) = function else {
      Issue.record("the colour of a function is \(function)")
      return
    }
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Diff("@@ -1 +1 @@\n-lamps\n+harbours").language("py")
            .syntaxHighlighter(FunctionHighlighter())
            .environment(\.styleRoles, roles)
        }
      }, columns: 30, rows: 2)

    let cell = screen.rows[0][4].cell
    let fill = try #require(rgb(cell.background, in: roles))
    let kept = TerminalRGBColor(red: red, green: green, blue: blue)
    #expect(kept.contrast(with: fill) < 4.5)
    #expect(cell.foreground == .rgb(red, green, blue))
  }

  @Test
  func `draws only the rows in sight in a scroll view`() {
    let patch = "@@ -0,0 +1,5000 @@\n" + String(repeating: "+lamp\n", count: 5_000)
    let count = Count()
    let counted: @Sendable () -> Void = { count.value += 1 }

    let graph = ViewGraph(
      root: { ScrollView { Diff(patch) } }, size: TerminalSize(columns: 30, rows: 10))
    DiffDrawing.$onRow.withValue(counted) {
      _ = drawnText(of: graph, columns: 30, rows: 10)
    }

    #expect(count.value == 10)
  }

  @Test(arguments: [
    ("Binary files a/map.png and b/map.png differ", "Binary files differ"),
    (
      "@@ -1 +1 @@\n-a\n+b\n@@ -40 +40 @@ func eveningRound(harbour)\n-c\n+d",
      "38 unchanged lines · func eveningRound(harbour)"
    ),
    (
      "--- a/a\n+++ b/a\n@@ -1 +1 @@\n-a\n+b\n--- a/harbour/tides/evening.py\n"
        + "+++ b/harbour/tides/evening.py\n@@ -1 +1 @@\n-c\n+d",
      "harbour/tides/evening.py"
    ),
    ("@@ -1 +1 @@\n-a\n+b\n\\ No newline at end of file", "No newline at end of file"),
  ])
  func `takes the width of a row that is not a line of the patch`(
    patch: String, words: String
  ) async throws {
    let screen = try await screen(
      ScrollView(.horizontal) { Diff(patch) }, columns: 70, rows: 8)

    #expect((0..<8).contains { text(screen, row: $0).hasSuffix(words) })
  }

  @Test
  func `takes the width of the note in each of two columns`() async throws {
    let note = "\n\\ No newline at end of file"
    let patch = "@@ -1 +1 @@\n-a\(note)\n+b\(note)"
    let screen = try await screen(
      ScrollView(.horizontal) { Diff(patch).diffStyle(.split) }, columns: 70, rows: 3)

    #expect(text(screen, row: 1).ranges(of: "No newline at end of file").count == 2)
  }

  @Test
  func `says in a row that a file was renamed or copied`() async throws {
    let patch = """
      diff --git a/draw.py b/map.py
      similarity index 100%
      rename from draw.py
      rename to map.py
      diff --git a/tide.py b/neap.py
      similarity index 100%
      copy from tide.py
      copy to neap.py
      """
    let screen = try await screen(Diff(patch), columns: 40, rows: 2)

    #expect(text(screen, row: 0) == "…   Renamed draw.py → map.py")
    #expect(text(screen, row: 1) == "…   Copied tide.py → neap.py")
  }

  @Test
  func `says in a row that a changed file was renamed or copied`() async throws {
    let patch = """
      diff --git a/draw.py b/map.py
      similarity index 50%
      rename from draw.py
      rename to map.py
      --- a/draw.py
      +++ b/map.py
      @@ -1 +1 @@
      -lamp
      +sky
      diff --git a/tide.py b/neap.py
      similarity index 50%
      copy from tide.py
      copy to neap.py
      --- a/tide.py
      +++ b/neap.py
      @@ -1 +1 @@
      -low
      +high
      """

    let screen = try await screen(Diff(patch), columns: 40, rows: 6)

    #expect(text(screen, row: 0) == "…   Renamed draw.py → map.py")
    #expect(text(screen, row: 1) == "1 - lamp")
    #expect(text(screen, row: 3) == "…   Copied tide.py → neap.py")
    #expect(text(screen, row: 4) == "1 - low")
  }

  @Test
  func `is laid out as auto when the program names no mode, and says so`() throws {
    let graph = ViewGraph(
      root: { Diff(changedLine) }, size: TerminalSize(columns: 40, rows: 4))
    graph.layoutIfNeeded()
    let description = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "diff" }?
        .viewDescription)

    #expect(description.props["mode"] == .name("auto"))
  }

  @Test(arguments: [(111, false), (112, true)])
  func `draws two columns under auto from 112 cells`(
    width: Int, isSplit: Bool
  ) async throws {
    let screen = try await screen(Diff(changedLine), columns: width, rows: 4)

    #expect(text(screen, row: 1).contains("│ 2 + let b = 3") == isSplit)
    #expect((text(screen, row: 2) == "2 + let b = 3") == !isSplit)
  }

  @Test(arguments: [79, 40, 20])
  func `draws two columns under split at any width`(width: Int) async throws {
    let screen = try await screen(
      Diff(changedLine).sent(mode: .split).longLines(.scroll), columns: width, rows: 4)
    let divider = (width - 1) / 2

    #expect(text(screen, row: 1).hasPrefix("2 - let"))
    #expect(screen.rows[1][divider].cell.character == "│")
    #expect(
      String(screen.rows[1].dropFirst(divider + 2).prefix(4).map(\.cell.character))
        == "2 + ")
    // The changed word has the stronger fill.
    let removed = columns(screen, row: 1, with: "bg=faint(error)")
    let added = columns(screen, row: 1, with: "bg=faint(success)")
    #expect(removed.first == 0 && removed.last == divider - 1)
    #expect(added.first == divider + 1 && added.last == width - 1)
  }

  @Test
  func `cuts each of two columns too narrow for its gutter at its edge`() async throws {
    let screen = try await screen(
      Diff(changedLine).sent(mode: .split), columns: 5, rows: 4)

    #expect(text(screen, row: 1) == "2 │ 2")
  }

  @Test(arguments: 0...20, [true, false])
  func `lays two columns out in a block of a few cells`(
    width: Int, wraps: Bool
  ) async throws {
    let patch = """
      @@ -9,3 +9,3 @@
       kept
      -\told and long enough to wrap
      +new 漢字
      \\ No newline at end of file
      @@ -90,1 +90,1 @@
       later
      """
    let state = placed(
      Diff(patch).sent(mode: .split).longLines(wraps ? .wrap : .scroll), width: width)

    #expect(state.columns.count == 2)
    #expect(state.columns.allSatisfy { $0.cells.upperBound <= width })
    _ = try await screen(
      Diff(patch).sent(mode: .split).longLines(wraps ? .wrap : .scroll),
      columns: max(width, 1),
      rows: 8)
  }

  @Test(arguments: [DiffMode.auto, .split, .unified], [true, false])
  func `is as tall with no width as at the width it takes`(
    mode: DiffMode, wraps: Bool
  ) {
    let long = String(repeating: "a long harbour line ", count: 6)
    let patch = """
      @@ -1,3 +1,3 @@
       \(long)
      -old \(long)
      +new \(long)
       LAST
      """
    let diff = Diff(patch).sent(mode: mode).longLines(wraps ? .wrap : .scroll)
    let natural = DiffState().size(
      of: diff, highlighter: nil, tabWidth: 2, charset: .unicode, width: nil)
    let taken = DiffState().size(
      of: diff, highlighter: nil, tabWidth: 2, charset: .unicode,
      width: natural.columns)

    #expect(natural.columns >= 112)
    #expect(natural == taken)
    // At its natural width a split diff wraps and cuts nothing.
    if mode == .split {
      #expect(natural.rows == 3)
    }
  }

  @Test
  func `shows its last line in a scroll view that goes sideways`() async throws {
    let long = String(repeating: "a long harbour line ", count: 6)
    let patch = """
      @@ -1,3 +1,3 @@
       \(long)
      -old \(long)
      +new \(long)
       LAST
      """
    let screen = try await listScreen(
      of: { ListViewApp { ScrollView(.horizontal) { Diff(patch) } } },
      columns: 60, rows: 10, profile: listProbe, keys: [])

    #expect((0..<10).contains { text(screen, row: $0).contains("LAST") })
  }

  @Test
  func `keeps a lone removed line out of the other column of a narrow block`()
    async throws
  {
    let screen = try await screen(
      Diff("@@ -1,2 +1 @@\n-old\n-harbour lights\n+new").sent(mode: .split).longLines(
        .scroll),
      columns: 6, rows: 3)
    let divider = (6 - 1) / 2

    // The second removed line has no added line beside it.
    #expect(screen.rows[1][divider].cell.character == "│")
    #expect(screen.rows[1].dropFirst(divider + 1).allSatisfy { $0.cell.character == " " })
    #expect(columns(screen, row: 1, with: "bg=faint(error)").allSatisfy { $0 < divider })
  }

  @Test
  func `draws one column for a file that is all new`() async throws {
    let added = try await screen(
      Diff("@@ -0,0 +1 @@\n+x").sent(mode: .split), columns: 80, rows: 2)

    #expect(text(added, row: 0) == "1 + x")
    #expect(columns(added, row: 0, with: "bg=faint(success)") == Array(0..<80))
  }

  @Test
  func `takes the nearest diff style and keeps the sent layout under the automatic one`()
    async throws
  {
    let diff = Diff("@@ -1 +1 @@\n-old\n+new")
    let split = try await screen(
      diff.diffStyle(.split).diffStyle(.unified), columns: 40, rows: 2)
    let sent = try await screen(
      diff.sent(mode: .split).diffStyle(.automatic), columns: 40, rows: 2)

    #expect(text(split, row: 1).isEmpty)
    #expect(text(split, row: 0).contains("old"))
    #expect(text(split, row: 0).contains("new"))
    #expect(text(sent, row: 0) == text(split, row: 0))
  }

  @Test(arguments: [(DiffMode.unified, 24), (.auto, 24), (.split, 40)])
  func `signs a wrapped line on its first row only and fills every row`(
    mode: DiffMode, width: Int
  ) async throws {
    let patch = """
      @@ -1 +1 @@
      -old words that run past the edge
      +new words that run past the edge
      """
    let screen = try await screen(Diff(patch).sent(mode: mode), columns: width, rows: 6)
    let rows = (0..<6).map { text(screen, row: $0) }

    #expect(rows.count { $0.contains("-") } == 1)
    #expect(rows.count { $0.contains("+") } == 1)
    #expect(rows[0].hasPrefix("1 - old words"))
    #expect(!rows[1].isEmpty)
    #expect(columns(screen, row: 1, with: "bg=faint(error)").first == 0)
  }

  @Test(arguments: [TerminalProfile(colors: .ansi16), TerminalProfile(colors: .none)])
  func `indents a wrapped row under its line without a sign`(
    profile: TerminalProfile
  ) async throws {
    let screen = try await screen(
      Diff("@@ -1 +1 @@\n+words that run past the edge"), columns: 20, rows: 3,
      profile: profile)

    #expect(text(screen, row: 0).hasPrefix("1 + words"))
    #expect(text(screen, row: 1).hasPrefix("      "))
    #expect(!text(screen, row: 1).contains("+"))
  }

  @Test
  func `leaves the side without a partner blank and fills the shorter of a pair`()
    async throws
  {
    let patch = """
      @@ -1,2 +1,3 @@
      -old
      +a new line long enough to wrap onto a second row
      +one more
       kept
      """
    let screen = try await screen(Diff(patch).sent(mode: .split), columns: 80, rows: 4)
    let left = Array(0..<39)

    #expect(columns(screen, row: 1, with: "bg=faint(error)") == left)
    #expect(columns(screen, row: 2, with: "bg=faint(error)").isEmpty)
    #expect(columns(screen, row: 2, with: "bg=faint(success)") == Array(40..<80))
  }

  @Test
  func `draws a comment on a filled line in primary and elsewhere as a comment`()
    async throws
  {
    let patch = """
      @@ -1,2 +1,2 @@
       # kept
      -# old
      +# new
      """
    let screen = try await screen(
      Diff(patch).language("py"), columns: 30, rows: 3)

    expectStyle(screen, row: 0, column: 4, "fg=syntax.comment")
    expectStyle(screen, row: 1, column: 4, "fg=primary bg=faint(error)")
  }

  @Test
  func `without colour marks the sign bold and a changed word in reverse video`()
    async throws
  {
    let screen = try await screen(
      Diff(changedLine), columns: 30, rows: 4, profile: listNoColour)

    #expect(screen.rows[1][2].cell.bold)
    #expect(
      screen.rows[1].indices.filter { screen.rows[1][$0].cell.reverse } == [12])
    #expect(screen.rows.joined().allSatisfy { $0.cell.underlineStyle == .none })
    #expect(screen.rows[0].allSatisfy { !$0.cell.reverse })
  }

  @Test(arguments: [[], [DiffHunk(oldStart: 4, lines: [])]])
  func `an empty diff has no copy button and takes no focus`(
    hunks: [DiffHunk]
  ) async throws {
    let diff = Diff(hunks: hunks)
    let drawn = try await screen(diff.copyable(), columns: 30, rows: 3)

    #expect(text(drawn, row: 0).contains("No changes"))
    #expect(Session(diff.copyable()).graph.focusOrder.isEmpty)
  }

  @Test
  func `the last word on long lines is the one followed`() {
    let cut = Diff(longOnTheRight).longLines(.cut).longLines(.wrap)
    let scrolled = Diff(longOnTheRight).longLines(.wrap).longLines(.scroll)

    #expect(Session(cut).graph.focusOrder.isEmpty)
    #expect(Session(scrolled).graph.focusOrder.count == 1)
  }

  @Test
  func `takes the focus while it has lines to move or can be copied`() {
    func focusStops(_ diff: Diff) -> Int {
      Session(diff).graph.focusOrder.count
    }

    #expect(focusStops(Diff(longOnTheRight).longLines(.scroll)) == 1)
    #expect(focusStops(Diff(longOnTheRight).longLines(.wrap)) == 0)
    #expect(focusStops(Diff(changedLine).longLines(.scroll)) == 0)
    #expect(focusStops(Diff(changedLine).copyable()) == 1)
  }

  @Test(arguments: [
    (back: KeyCode.left, on: KeyCode.right),
    (back: KeyCode.character("h"), on: KeyCode.character("l")),
  ])
  func `the arrows and their letters move the lines and pass on at both edges`(
    keys: (back: KeyCode, on: KeyCode)
  ) {
    let session = Session(Diff(longOnTheRight).longLines(.scroll))
    session.send(listKey(.tab))

    #expect(session.send(listKey(keys.back)) == .ignored)
    #expect(session.send(listKey(keys.on)) == .handled)
    #expect(session.send(listKey(keys.on)) == .handled)
    #expect(session.sideways == .integer(2))
    #expect(session.send(listKey(keys.back)) == .handled)
    #expect(session.sideways == .integer(1))

    // No line is as long as this many cells.
    for _ in 0..<200 {
      session.send(listKey(keys.on))
    }

    #expect(session.send(listKey(keys.on)) == .ignored)
    #expect(session.send(listKey(keys.back)) == .handled)
  }

  @Test
  func `the wheel turned sideways moves the lines both ways`() {
    let session = Session(Diff(longOnTheRight).longLines(.scroll))

    #expect(session.send(wheel(.left)) == .ignored)
    #expect(session.send(wheel(.right)) == .handled)
    #expect(session.sideways == .integer(1))
    #expect(session.send(wheel(.left)) == .handled)
    #expect(session.sideways == .integer(0))
  }

  @Test
  func `copies a patch given as text as it was given`() {
    let patch = "@@ -10,2 +10,2 @@\n def water(tide):\n-    low()\n+    high()"
    let session = Session(Diff(patch).copyable())

    session.send(listKey("c"))

    #expect(session.graph.takeCopyRequest()?.text == patch)
  }

  @Test(arguments: [
    (["-a\nz", "+b", " tail"], ["-a", "-z", "+b", " tail"]),
    (["-a\n", "+b\r\n", " tail\n"], ["-a", "+b", " tail"]),
    (["+a\n\nz", "", "tail"], ["+a", "+", "+z", " ", " tail"]),
  ])
  func `reads each line of a hunk as one line of its kind`(
    given: [String], read: [String]
  ) async throws {
    let hunk = DiffHunk(oldStart: 1, newStart: 1, lines: given)
    let drawn = try await screen(Diff(hunks: [hunk]), columns: 30, rows: 8)
    let expected = try await screen(
      Diff(hunks: [DiffHunk(oldStart: 1, newStart: 1, lines: read)]), columns: 30,
      rows: 8)

    #expect(hunk.signedLines == read)
    for row in 0..<8 {
      #expect(text(drawn, row: row) == text(expected, row: row))
    }
    #expect((0..<8).contains { text(drawn, row: $0).hasSuffix("tail") })
  }

  @Test(arguments: [
    (nil, nil, [" a", "-b", "+c"], "@@ -1,2 +1,2 @@"),
    (5, nil, [" a"], "@@ -5,1 +1,1 @@"),
    (nil, 7, [" a"], "@@ -1,1 +7,1 @@"),
    (nil, nil, ["+x"], "@@ -0,0 +1,1 @@"),
    (nil, 7, ["+x"], "@@ -6,0 +7,1 @@"),
    (4, nil, ["-x"], "@@ -4,1 +3,0 @@"),
    (Int.min, 0, [" a"], "@@ -1,1 +1,1 @@"),
  ])
  func `copies a hunk with the starts it is drawn with`(
    oldStart: Int?, newStart: Int?, lines: [String], head: String
  ) {
    let hunk = DiffHunk(oldStart: oldStart, newStart: newStart, lines: lines)

    #expect(DiffState.text(of: [hunk]).hasPrefix(head + "\n"))
  }

  @Test
  func `counts the lines left out before a hunk that only adds`() async throws {
    let diff = Diff(hunks: [
      DiffHunk(oldStart: 1, newStart: 1, lines: [" a"]),
      DiffHunk(oldStart: 5, newStart: 6, lines: ["+x"]),
    ])
    let screen = try await screen(diff, columns: 30, rows: 3)

    #expect(text(screen, row: 1).hasSuffix("4 unchanged lines"))
    #expect(text(screen, row: 2) == "6 + x")
  }

  @Test(arguments: [
    (nil, [" a", "-b", "+c"], "--- a/src/x.c\n+++ b/src/x.c\n"),
    (nil, ["+a"], "--- /dev/null\n+++ b/src/x.c\n"),
    (nil, ["-a"], "--- a/src/x.c\n+++ /dev/null\n"),
    (7, ["+a"], "--- a/src/x.c\n+++ b/src/x.c\n"),
    (4, ["-a"], "--- a/src/x.c\n+++ b/src/x.c\n"),
  ])
  func `names the file of copied hunks, or no file for a side that does not exist`(
    start: Int?, lines: [String], names: String
  ) {
    let hunk = DiffHunk(oldStart: start, newStart: start, lines: lines)

    #expect(DiffState.text(of: [hunk], path: "src/x.c").hasPrefix(names + "@@ "))
  }

  @Test(arguments: [
    ("a b.txt", "--- a/a b.txt\t\n"),
    ("\u{e9}.txt", #"--- "a/\303\251.txt""# + "\n"),
    ("say \"hi\"\t\\.txt", #"--- "a/say \"hi\"\t\\.txt""# + "\t\n"),
    ("/tmp/x", "--- a/tmp/x\n"),
  ])
  func `writes a name with spaces or special characters as git does`(
    path: String, line: String
  ) {
    let hunk = DiffHunk(oldStart: 1, newStart: 1, lines: [" a", "+b"])

    #expect(DiffState.text(of: [hunk], path: path).hasPrefix(line))
  }

  @Test
  func `copies a text unchanged whatever its path, and names no file without hunks`() {
    let text = "@@ -1 +1 @@\n-a\n+b\n"

    #expect(Diff(text).path("x").copyableText == text)
    #expect(Diff(hunks: []).path("x").copyableText.isEmpty)
  }

  @Test
  func `copies the patch of hunks given directly as a unified diff`() {
    let graph = ViewGraph(
      root: {
        Diff(
          hunks: [
            DiffHunk(oldStart: 3, newStart: 3, lines: [" a", "-b", "+c", "+d"])
          ]
        )
        .copyable()
      }, size: TerminalSize(columns: 30, rows: 8))
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
    _ = graph.dispatch(listKey("c"))

    #expect(graph.takeCopyRequest()?.text == "@@ -3,2 +3,3 @@\n a\n-b\n+c\n+d\n")
  }
}

/// Fails unless the cell at `column` and `row` is spelled with `style`.
private func expectStyle(
  _ screen: ScreenGrid, row: Int, column: Int, _ style: String,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  let found = styles(screen, row: row)[column]
  #expect(found.contains(style), "\(found)", sourceLocation: sourceLocation)
}

extension Diff {
  /// This diff with the layout a host sends it.
  func sent(mode: DiffMode) -> Self {
    var copy = self
    copy.mode = mode
    return copy
  }
}
