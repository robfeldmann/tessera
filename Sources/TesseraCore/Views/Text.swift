import TesseraTerminalBuffer
import TesseraTerminalCore

/// A text leaf: one or more styled spans, measured and drawn as one string.
///
/// `Text` measures in terminal cells at grapheme boundaries and keeps each source line as one
/// row; it does not wrap. Without a line limit it reports its natural size and its region
/// clips it. Under ``View/lineLimit(_:)`` it shows at most that many rows and shrinks below
/// its natural width: a row that does not fit is cut at a grapheme boundary and marked with
/// `…` where ``View/truncationMode(_:)`` says, and the last shown row ends in the mark when
/// a hidden source line holds a drawable grapheme. Hidden lines that are all empty, such as
/// the row after a trailing newline, earn no mark.
public struct Text: Equatable, LeafView {
  public typealias Body = Never

  /// The `truncation.mark` token of the design catalog.
  private static let truncationMark = "…"

  /// The source text: every span's content, joined in order.
  public let content: String

  /// The styled spans the text is made of, in order.
  public let spans: [TextSpan]

  /// The style every span shares, attribute by attribute; the mark draws in it, so one span's
  /// look never leaks onto the mark.
  private var markStyle: Style {
    let drawn = spans.filter { !$0.content.isEmpty }
    guard var shared = drawn.first?.style else {
      return Style()
    }
    for span in drawn.dropFirst() {
      let style = span.style
      if shared.foreground != style.foreground { shared.foreground = .default }
      if shared.background != style.background { shared.background = .default }
      shared.attributes.formIntersection(style.attributes)
      if shared.underlineStyle != style.underlineStyle { shared.underlineStyle = .none }
      if shared.underlineColor != style.underlineColor {
        shared.underlineColor = .default
      }
      if shared.hyperlink != style.hyperlink { shared.hyperlink = nil }
    }
    return shared
  }

  /// Creates text of one span, `content` drawn in `style`.
  public init(_ content: String, style: Style = Style()) {
    self.content = content
    spans = [TextSpan(content, style: style)]
  }

  /// Creates text that draws `spans` in order as one line of styled runs.
  public init(_ spans: TextSpan...) {
    self.init(spans)
  }

  /// Creates text that draws `spans` in order as one line of styled runs.
  public init(_ spans: [TextSpan]) {
    self.spans = spans
    content = spans.count == 1 ? spans[0].content : spans.map(\.content).joined()
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.spans == rhs.spans
  }

  public func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    var widest = 0
    var rows = 0

    guard let limit = environment.lineLimit else {
      forEachLineWidth { width, _ in
        widest = max(widest, width)
        rows += 1
        return true
      }
      return TerminalSize(columns: widest, rows: rows)
    }

    forEachLineWidth { width, rest in
      let marksHiddenLines = rows == limit - 1 && hidesContent(after: rest)
      widest = max(widest, marksHiddenLines ? width + 1 : width)
      rows += 1
      return rows < limit
    }
    if let proposed = proposal.width {
      widest = min(widest, max(proposed, 0))
    }
    return TerminalSize(columns: widest, rows: rows)
  }

  public func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    var row = 0
    let inherited = environment.defaultStyle

    guard let limit = environment.lineLimit else {
      forEachLine { glyphs, _, _ in
        draw(glyphs[...], column: 0, row: row, inheriting: inherited, in: &region)
        row += 1
        return true
      }
      return
    }

    let available = region.bounds.size.columns
    let mode = environment.truncationMode
    forEachLine { glyphs, width, rest in
      let cut = TruncatedRow(
        glyphs,
        width: width,
        available: available,
        mode: mode,
        marksHiddenLines: row == limit - 1 && hidesContent(after: rest)
      )
      draw(
        glyphs[..<cut.leading], column: 0, row: row, inheriting: inherited, in: &region)
      draw(
        glyphs[(glyphs.count - cut.trailing)...],
        column: cut.trailingColumn,
        row: row,
        inheriting: inherited,
        in: &region
      )
      if let markColumn = cut.markColumn {
        region.write(
          Self.truncationMark,
          at: TerminalPosition(column: markColumn, row: row),
          style: inherited.merging(markStyle)
        )
      }
      row += 1
      return row < limit
    }
  }

  /// Writes `glyphs` from `column`, one write per stretch of the source that the glyphs cover
  /// without a gap and that one span holds, each in its span's style over `inherited`.
  ///
  /// A stretch ends where a character the buffer does not store was skipped, so the buffer
  /// segments each write as the source was segmented and never joins graphemes that the
  /// skipped character kept apart.
  private func draw(
    _ glyphs: ArraySlice<Glyph>,
    column: Int,
    row: Int,
    inheriting inherited: Style,
    in region: inout RenderRegion
  ) {
    var column = column
    var start = glyphs.startIndex
    while start < glyphs.endIndex {
      let span = glyphs[start].span
      var runWidth = glyphs[start].width
      var end = start + 1
      while end < glyphs.endIndex, glyphs[end].span == span,
        glyphs[end].range.lowerBound == glyphs[end - 1].range.upperBound
      {
        runWidth += glyphs[end].width
        end += 1
      }
      region.write(
        String(
          content[glyphs[start].range.lowerBound..<glyphs[end - 1].range.upperBound]),
        at: TerminalPosition(column: column, row: row),
        style: inherited.merging(spans[span].style)
      )
      column += runWidth
      start = end
    }
  }

  /// Whether the source from `rest` on, the lines a row limit hides, holds a drawable
  /// grapheme. Hidden lines that are all empty, such as the row after a trailing newline,
  /// hide nothing, so they earn no mark.
  private func hidesContent(after rest: String.Index?) -> Bool {
    guard let rest else {
      return false
    }
    return content[rest...].contains(where: isBufferStored)
  }

  /// Visits each source line's width in cells until `body` returns `false`, without
  /// collecting its graphemes.
  ///
  /// `body` receives the index where the next source line starts, or `nil` for the last line.
  private func forEachLineWidth(_ body: (_ width: Int, _ rest: String.Index?) -> Bool) {
    var width = 0
    var index = content.startIndex
    while index < content.endIndex {
      let character = content[index]
      index = content.index(after: index)
      if character == "\n" || character == "\r\n" {
        guard body(width, index) else {
          return
        }
        width = 0
      } else if isBufferStored(character) {
        width += Cell(character: character).width
      }
    }
    _ = body(width, nil)
  }

  /// Visits each source line's drawable graphemes until `body` returns `false`.
  ///
  /// A CRLF pair is one newline. Empty source lines, including the row after a trailing
  /// newline, are visited so intrinsic height remains the number of source rows. `body`
  /// receives the line's glyphs, its width in cells, and the index where the next source line
  /// starts, or `nil` for the last line.
  private func forEachLine(
    _ body: (_ glyphs: [Glyph], _ width: Int, _ rest: String.Index?) -> Bool
  ) {
    var glyphs: [Glyph] = []
    var width = 0
    var span = 0
    var spanEnd = spans.first?.content.utf8.count ?? 0
    var offset = 0
    var index = content.startIndex

    while index < content.endIndex {
      let character = content[index]
      let next = content.index(after: index)
      defer { index = next }
      while offset >= spanEnd, span < spans.count - 1 {
        span += 1
        spanEnd += spans[span].content.utf8.count
      }
      offset += character.utf8.count

      if character == "\n" || character == "\r\n" {
        guard body(glyphs, width, next) else {
          return
        }
        glyphs.removeAll(keepingCapacity: true)
        width = 0
        continue
      }

      guard isBufferStored(character) else {
        continue
      }
      let glyphWidth = Cell(character: character).width
      glyphs.append(Glyph(range: index..<next, width: glyphWidth, span: span))
      width += glyphWidth
    }

    _ = body(glyphs, width, nil)
  }

  /// Mirrors the buffer's supported-grapheme predicate while obtaining width from `Cell`.
  private func isBufferStored(_ character: Character) -> Bool {
    guard
      !character.unicodeScalars.contains(where: { scalar in
        scalar == "\t" || scalar.value < 0x20 || (0x80...0x9F).contains(scalar.value)
      })
    else {
      return false
    }

    let width = Cell(character: character).width
    return width > 0 && width <= 2
  }
}

/// One drawable grapheme of a source line: where it is in the content, its width in cells,
/// and the span that holds its first scalar.
private struct Glyph {
  var range: Range<String.Index>
  var width: Int
  var span: Int
}

/// Where one row of a ``Text`` under a line limit draws in `available` cells.
///
/// The row draws its first `leading` glyphs from column 0, its last `trailing` glyphs from
/// `trailingColumn`, and the mark at `markColumn` when there is one. A row whose own content
/// fits but that has no cell left for the hidden-lines mark is cut as the tail mode cuts, in
/// every mode, so the mark ends the row. A cut never splits a grapheme: a wide grapheme that
/// would straddle it moves to the mark's side. In the middle mode a cell the leading side
/// cannot use goes to the trailing side; any other freed cell stays blank.
private struct TruncatedRow {
  var leading: Int
  var trailing = 0
  var trailingColumn = 0
  var markColumn: Int?

  init(
    _ glyphs: [Glyph],
    width: Int,
    available: Int,
    mode: TruncationMode,
    marksHiddenLines: Bool
  ) {
    if width + (marksHiddenLines ? 1 : 0) <= available {
      leading = glyphs.count
      markColumn = marksHiddenLines ? width : nil
      return
    }
    guard available > 0 else {
      leading = 0
      return
    }

    let budget = available - 1
    switch width <= available ? .tail : mode {
    case .tail:
      leading = Self.prefix(of: glyphs, fitting: budget).count
      markColumn = budget
    case .head:
      leading = 0
      markColumn = 0
      (trailing, trailingColumn) = Self.trailing(
        of: glyphs, fitting: budget, in: available)
    case .middle:
      let prefix = Self.prefix(of: glyphs, fitting: (budget + 1) / 2)
      leading = prefix.count
      markColumn = prefix.cells
      (trailing, trailingColumn) = Self.trailing(
        of: glyphs, fitting: budget - prefix.cells, in: available)
    }
  }

  private static func prefix(
    of glyphs: [Glyph],
    fitting cells: Int
  ) -> (count: Int, cells: Int) {
    var used = 0
    var count = 0
    for glyph in glyphs {
      guard used + glyph.width <= cells else {
        break
      }
      used += glyph.width
      count += 1
    }
    return (count, used)
  }

  /// The number of trailing glyphs that fit in `cells`, and the column they start at when
  /// they end the row's `available` cells.
  private static func trailing(
    of glyphs: [Glyph],
    fitting cells: Int,
    in available: Int
  ) -> (count: Int, column: Int) {
    var used = 0
    var count = 0
    for glyph in glyphs.reversed() {
      guard used + glyph.width <= cells else {
        break
      }
      used += glyph.width
      count += 1
    }
    return (count, available - used)
  }
}
