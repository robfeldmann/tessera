import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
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
  _ diff: Diff, columns: Int, rows: Int, profile: TerminalProfile = listProbe,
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
      Diff(patch).wrap(false), columns: 20, rows: 4,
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

    #expect(text(screen, row: 3) == "  +   lamps(green)")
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
      Diff(patch).mode(.split).wrap(false), columns: 80, rows: 3,
      keys: Array(repeating: listKey("l"), count: 30))

    // The offset is past the end of everything on the left.
    #expect(text(screen, row: 0).hasPrefix("1 │"))
    #expect(!text(screen, row: 0).contains("z"))
    #expect(text(screen, row: 1).contains("│ 2 +  than the old column"))
  }

  @Test
  func `draws one column under 80 columns and for a file that is all new`() async throws {
    let split = Diff(changedLine).mode(.split)
    let wide = try await screen(split, columns: 80, rows: 4)
    let narrow = try await screen(split, columns: 79, rows: 4)
    let added = try await screen(
      Diff("@@ -0,0 +1 @@\n+x").mode(.split), columns: 80, rows: 2)

    #expect(text(wide, row: 1).hasPrefix("2 - let b = 2"))
    #expect(text(wide, row: 1).contains("│ 2 + let b = 3"))
    #expect(text(narrow, row: 2) == "2 + let b = 3")
    #expect(text(added, row: 0) == "1 + x")
    #expect(columns(added, row: 0, with: "bg=faint(success)") == Array(0..<80))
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
    let screen = try await screen(Diff(patch).mode(.split), columns: 80, rows: 4)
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
