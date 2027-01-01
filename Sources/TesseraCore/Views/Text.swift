import TesseraTerminalBuffer
import TesseraTerminalCore

/// The rows of a text: one or more styled spans, measured, wrapped, and drawn as one string.
/// `Text` lays itself out with it, and views draw their own words with it.
///
/// `TextRows` measures in terminal cells at grapheme boundaries. Under a nil width proposal each
/// source line is one row. At any finite width each source line wraps at spaces: a word moves
/// to the next row when it fits there whole, and a word wider than the row breaks between
/// graphemes, never inside one. The spaces at a break are dropped, so a wrapped row neither
/// ends nor starts with them; a source line's leading spaces stay while its first word fits
/// after them. A grapheme wider than the whole width draws as `…` on a row of its own, and a
/// zero width draws nothing on one row per source line. It reports its widest row.
///
/// The rows it shows are bounded by a finite height and by ``View/lineLimit(_:)``, the
/// smaller of the two. When rows are hidden, the last shown row holds the rest of its source
/// line unwrapped and is cut at a grapheme boundary and marked with `…` (`~` in the ASCII
/// charset) where ``View/truncationMode(_:)`` says; when only later source lines are hidden,
/// the row ends in the mark. Hidden lines that are all empty, such as the row after a trailing newline, earn
/// no mark. It lays out again at the size it is given, so a smaller final rectangle than
/// the one it measured gets a marked cut, not a silent clip.
package struct TextRows: Equatable, LeafView {
  package typealias Body = Never

  /// The source text: every span's content, joined in order.
  package let content: String

  /// The styled spans the text is made of, in order.
  package let spans: [TextSpan]

  /// Whether a cut ends the way a kind that shows words ends it, where the default cut ends
  /// wherever the cells run out.
  ///
  /// A tail cut that falls inside a word ends after the last whole word before it, when that
  /// word fits a row whole and has another word before it; any cut drops the spaces beside
  /// its mark, so the mark stands against the words it joins (`shipping …next` draws as
  /// `shipping…next`) and the row takes the cells it draws; and the mark takes the style of
  /// the span that holds the first glyph the cut hides, not the style every span shares.
  package var cutsAtWords = false

  /// Whether a row may end inside any word, so the text can be as narrow as one cell.
  package var breaksAnywhere = false

  /// The words a view around it copies in place of ``content``, `nil` for the content. A
  /// text that draws decoration, such as a disclosure mark, gives `""`.
  package var copiedText: String?

  /// The cells of the content when it is one line of printable ASCII, whose characters take a
  /// cell each, and `nil` for any other. In a row that fits them nothing wraps and nothing is
  /// cut, so such a text is measured and drawn without looking at its characters.
  private var plainCells: Int? {
    let isPlain = content.utf8.withContiguousStorageIfAvailable { bytes in
      bytes.allSatisfy { (0x20..<0x7F).contains($0) }
    }
    return isPlain == true ? content.utf8.count : nil
  }

  /// The width of the longest run of cells the text never breaks inside while the run fits
  /// a row: what a text that may take several rows answers with when it is offered no width.
  private var longestWord: Int {
    var longest = 0
    guard !breaksAnywhere else {
      return longest
    }
    forEachLine { glyphs, _, _ in
      var word = 0
      for glyph in glyphs {
        if glyph.isSpace || glyph.breaksBefore {
          word = 0
        }
        word += glyph.isSpace ? 0 : glyph.width
        longest = max(longest, word)
      }
      return true
    }
    return longest
  }

  /// Creates text of one span, `content` drawn in `style`.
  package init(_ content: String, style: Style = Style()) {
    self.content = content
    spans = [TextSpan(content, style: style)]
  }

  /// Creates text that draws `spans` in order as one line of styled runs.
  package init(_ spans: TextSpan...) {
    self.init(spans)
  }

  /// Creates text that draws `spans` in order as one line of styled runs.
  package init(_ spans: [TextSpan]) {
    self.spans = spans
    content = spans.count == 1 ? spans[0].content : spans.map(\.content).joined()
  }

  package static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.spans == rhs.spans && lhs.cutsAtWords == rhs.cutsAtWords
      && lhs.breaksAnywhere == rhs.breaksAnywhere
  }

  /// The most rows it shows under `height` and the environment's line limit, `Int.max`
  /// when neither bounds it. Like a stack offered no room, it answers with at least one
  /// row under a zero height, and its parent clips it.
  private static func rowBudget(height: Int?, environment: EnvironmentValues) -> Int {
    min(environment.lineLimit ?? .max, max(height ?? .max, 1))
  }

  /// The `truncation.mark` token of the design catalog, in the charset the text draws in: one
  /// cell either way.
  private static func truncationMark(in charset: Charset) -> String {
    switch charset {
    case .ascii: "~"
    case .nerdFont, .unicode: "…"
    }
  }

  /// Breaks one source line of `width` cells into rows of at most `available` cells.
  ///
  /// A line that fits, or a zero width, is one row. Otherwise rows break at spaces: a word
  /// that does not fit after the row's content starts the next row, and the spaces before
  /// it are dropped. A word wider than `available` starts a row of its own and breaks between
  /// graphemes; a grapheme wider than `available` takes a row of its own. Spaces that end the
  /// line stay on its last row when they fit there. Every line yields at least one row.
  ///
  /// An icon keeps with the word after it, softly: when the icon, the space after it and
  /// that word fit one row together, they are one word, so the row breaks before the icon
  /// rather than between it and the word; a run of icons followed by a word chains the same
  /// way, pair by pair, while the whole run fits. When they fit no row together, the space
  /// after the icon is an ordinary break: the icon ends its row and the word starts the
  /// next, whole if it fits. An icon is a word, so it breaks by character only in a column
  /// narrower than itself.
  private static func wrap(
    _ glyphs: [Glyph],
    width: Int,
    in available: Int,
    into rows: inout [WrappedRow]
  ) {
    guard width > available, available > 0 else {
      rows.append(WrappedRow(range: glyphs.indices, width: width))
      return
    }

    // The row in progress is `start..<end`, `used` cells; `gap` cells of spaces follow it.
    var start = 0
    var end = 0
    var used = 0
    var gap = 0
    var index = 0
    while index < glyphs.count {
      if glyphs[index].isSpace {
        gap += glyphs[index].width
        index += 1
        continue
      }
      var next = index
      var cells = 0
      while next < glyphs.count, !glyphs[next].isSpace,
        next == index || !glyphs[next].breaksBefore
      {
        cells += glyphs[next].width
        next += 1
      }
      if glyphs[index].isIcon {
        // The icon and the words after it that fit one row with it are one word.
        var last = (start: index, end: next, cells: cells)
        while let reach = Self.wordAfterGap(
          in: glyphs, from: next, widthLimit: available - cells)
        {
          last = (reach.start, next, cells)
          cells += reach.gap + reach.cells
          next = reach.end
          guard glyphs[reach.start].isIcon else {
            break
          }
        }
        // A run that ends on an icon whose own word does not fit with it leaves that icon
        // to start the next unit, so it can keep with its word instead.
        if glyphs[last.start].isIcon, last.start > index,
          Self.wordAfterGap(in: glyphs, from: next, widthLimit: .max) != nil
        {
          next = last.end
          cells = last.cells
        }
      }
      defer { index = next }
      if used + gap + cells <= available {
        end = next
        used += gap + cells
        gap = 0
        continue
      }

      if end > start {
        rows.append(WrappedRow(range: start..<end, width: used))
      }
      start = index
      end = index
      used = 0
      gap = 0
      if cells <= available {
        end = next
        used = cells
        continue
      }

      for position in index..<next {
        let glyphWidth = glyphs[position].width
        if glyphWidth > available {
          if end > start {
            rows.append(WrappedRow(range: start..<end, width: used))
          }
          rows.append(WrappedRow(range: position..<(position + 1), width: glyphWidth))
          start = position + 1
          end = start
          used = 0
          continue
        }
        if used + glyphWidth > available {
          rows.append(WrappedRow(range: start..<end, width: used))
          start = position
          used = 0
        }
        used += glyphWidth
        end = position + 1
      }
    }

    if gap > 0, used + gap <= available {
      end = glyphs.count
      used += gap
    }
    if end > start || rows.isEmpty {
      rows.append(WrappedRow(range: start..<end, width: used))
    }
  }

  /// The word that follows the spaces at `index` in `glyphs`, when the spaces and the word
  /// together take at most `widthLimit` cells: where it starts and ends, the cells of the
  /// spaces before it, and its own. `nil` when no word follows the spaces or they do not fit.
  private static func wordAfterGap(
    in glyphs: [Glyph], from index: Int, widthLimit: Int
  ) -> (start: Int, end: Int, gap: Int, cells: Int)? {
    var start = index
    var gap = 0
    while start < glyphs.count, glyphs[start].isSpace {
      gap += glyphs[start].width
      start += 1
    }
    guard start > index, start < glyphs.count else {
      return nil
    }
    var end = start
    var cells = 0
    while end < glyphs.count, !glyphs[end].isSpace,
      end == start || !glyphs[end].breaksBefore
    {
      cells += glyphs[end].width
      end += 1
    }
    guard gap + cells <= widthLimit else {
      return nil
    }
    return (start, end, gap, cells)
  }

  /// Whether a row may break at `character`: a space other than the no-break spaces.
  private static func isBreakingSpace(_ character: Character) -> Bool {
    character.isWhitespace
      && !character.unicodeScalars.contains { scalar in
        scalar == "\u{A0}" || scalar == "\u{2007}" || scalar == "\u{202F}"
      }
  }

  /// The style every span shares, attribute by attribute; the mark draws in it, so one span's
  /// look never leaks onto the mark. The mark is text: it ends no fill.
  private func markStyle(at span: Int?, in roles: StyleRoles) -> Style {
    if cutsAtWords, let span {
      var style = spans[span].resolvedStyle(in: roles)
      style.fillEnd = nil
      return style
    }
    let drawn = spans.filter { !$0.content.isEmpty }
    guard var shared = drawn.first?.resolvedStyle(in: roles) else {
      return Style()
    }
    for span in drawn.dropFirst() {
      let style = span.resolvedStyle(in: roles)
      if shared.foreground != style.foreground { shared.foreground = .default }
      if shared.background != style.background { shared.background = .default }
      shared.attributes.formIntersection(style.attributes)
      if shared.underlineStyle != style.underlineStyle { shared.underlineStyle = .none }
      if shared.underlineColor != style.underlineColor {
        shared.underlineColor = .default
      }
      if shared.hyperlink != style.hyperlink { shared.hyperlink = nil }
    }
    shared.fillEnd = nil
    return shared
  }

  package func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    if let cells = plainCells, cells <= proposal.width ?? .max {
      return TerminalSize(columns: cells, rows: 1)
    }
    var widest = 0
    var rows = 0
    let rowBudget = Self.rowBudget(height: proposal.height, environment: environment)
    layOut(
      width: proposal.width == 0 && rowBudget > 1 ? longestWord : proposal.width,
      rowBudget: rowBudget,
      mode: environment.truncationMode
    ) { _, _, cut in
      widest = max(widest, cut.extent)
      rows += 1
    }
    return TerminalSize(columns: widest, rows: rows)
  }

  package func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    render(in: &region, environment: environment)
  }

  /// Draws the text with its spans over `inherited`, `nil` for the default style of
  /// `environment`.
  package func render(
    in region: inout RenderRegion,
    environment: EnvironmentValues,
    inheriting inherited: Style? = nil
  ) {
    render(in: &region, environment: environment, inheriting: inherited) { _, _, _ in }
  }

  /// Draws the text and gives `wrote` each stretch of columns it wrote on a row, once the
  /// stretch is in `region`; no other cell of the region is the text's.
  ///
  /// The spans are drawn over `inherited`, `nil` for the default style of `environment`.
  package func render(
    in region: inout RenderRegion,
    environment: EnvironmentValues,
    inheriting inherited: Style? = nil,
    wrote: (_ region: inout RenderRegion, _ row: Int, _ columns: Range<Int>) -> Void
  ) {
    var row = 0
    let inherited = inherited ?? environment.defaultStyle
    let size = region.bounds.size
    if let cells = plainCells, cells <= size.columns {
      var column = 0
      for span in spans where !span.content.isEmpty {
        region.write(
          span.content, at: TerminalPosition(column: column, row: 0),
          style: inherited.merging(span.resolvedStyle(in: environment.styleRoles)))
        column += span.content.utf8.count
      }
      wrote(&region, 0, 0..<column)
      return
    }
    layOut(
      width: size.columns,
      rowBudget: Self.rowBudget(height: size.rows, environment: environment),
      mode: environment.truncationMode
    ) { glyphs, range, cut in
      let leadingEnd = draw(
        glyphs[range.lowerBound..<(range.lowerBound + cut.leading)],
        column: 0,
        row: row,
        inheriting: inherited,
        roles: environment.styleRoles,
        in: &region
      )
      wrote(&region, row, 0..<leadingEnd)
      let trailingEnd = draw(
        glyphs[(range.upperBound - cut.trailing)..<range.upperBound],
        column: cut.trailingColumn,
        row: row,
        inheriting: inherited,
        roles: environment.styleRoles,
        in: &region
      )
      wrote(&region, row, cut.trailingColumn..<trailingEnd)
      if let markColumn = cut.markColumn {
        region.write(
          Self.truncationMark(in: environment.charset),
          at: TerminalPosition(column: markColumn, row: row),
          style: inherited.merging(
            markStyle(
              at: cut.markGlyph.map { glyphs[$0].span }, in: environment.styleRoles))
        )
        wrote(&region, row, markColumn..<(markColumn + 1))
      }
      row += 1
    }
  }

  /// Lays the text out in `width` cells, or one row per source line when `width` is `nil`,
  /// and visits each shown row in order, at most `rowBudget` of them.
  ///
  /// `body` receives the row's source line, the range of its glyphs the row draws from, and
  /// where in those glyphs the row is cut. Every row but the last shown one fits whole, or is
  /// a single grapheme wider than the width that draws as the mark. When rows are hidden,
  /// the last shown row's range runs to the end of its source line, so the truncation mode
  /// cuts the line's remainder.
  private func layOut(
    width: Int?,
    rowBudget: Int,
    mode: TruncationMode,
    _ body: (_ glyphs: [Glyph], _ range: Range<Int>, _ cut: TruncatedRow) -> Void
  ) {
    let available = width.map { max($0, 0) } ?? .max
    var shown = 0
    var wrapped: [WrappedRow] = []
    forEachLine { glyphs, lineWidth, rest in
      wrapped.removeAll(keepingCapacity: true)
      Self.wrap(glyphs, width: lineWidth, in: available, into: &wrapped)
      for (index, row) in wrapped.enumerated() {
        shown += 1
        let oversized = row.width > available
        guard shown == rowBudget else {
          body(
            glyphs,
            row.range,
            TruncatedRow(
              glyphs[row.range], width: row.width, available: available, mode: .tail,
              marksHiddenLines: false, cutsAtWords: cutsAtWords)
          )
          continue
        }
        guard index == wrapped.count - 1 else {
          var end = glyphs.count
          while end > row.range.lowerBound, glyphs[end - 1].isSpace {
            end -= 1
          }
          let remainder = row.range.lowerBound..<end
          body(
            glyphs,
            remainder,
            TruncatedRow(
              glyphs[remainder], width: glyphs[remainder].reduce(0) { $0 + $1.width },
              available: available, mode: mode, marksHiddenLines: true,
              cutsAtWords: cutsAtWords)
          )
          return false
        }
        body(
          glyphs,
          row.range,
          TruncatedRow(
            glyphs[row.range], width: row.width, available: available,
            mode: oversized ? .tail : mode, marksHiddenLines: hidesContent(after: rest),
            cutsAtWords: cutsAtWords)
        )
        return false
      }
      return true
    }
  }

  /// Writes `glyphs` from `column`, one write per stretch of the source that the glyphs cover
  /// without a gap and that one span holds, each in its span's style over `inherited`.
  ///
  /// A stretch ends where a character the buffer does not store was skipped, so the buffer
  /// segments each write as the source was segmented and never joins graphemes that the
  /// skipped character kept apart. Returns the column past the last glyph.
  private func draw(
    _ glyphs: ArraySlice<Glyph>,
    column: Int,
    row: Int,
    inheriting inherited: Style,
    roles: StyleRoles,
    in region: inout RenderRegion
  ) -> Int {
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
        style: inherited.merging(spans[span].resolvedStyle(in: roles))
      )
      column += runWidth
      start = end
    }
    return column
  }

  /// Whether the source from `rest` on, the lines a row limit hides, holds a drawable
  /// grapheme. Hidden lines that are all empty, such as the row after a trailing newline,
  /// hide nothing, so they earn no mark.
  private func hidesContent(after rest: String.Index?) -> Bool {
    guard let rest else {
      return false
    }
    return content[rest...].contains { storedCellWidth(of: String($0)) != nil }
  }

  /// The part of ``content`` each row draws when the text wraps in `columns` cells, top to
  /// bottom: the rows it shows at that width when no row budget hides any.
  ///
  /// The ranges are in order and never overlap, and every source line has at least one. What
  /// lies between two ranges draws no cell and belongs to neither: a line break, the spaces
  /// dropped at a wrap, and a line's leading spaces when its first word does not fit after
  /// them. A line's trailing spaces are in its last range when they fit there and in none
  /// when they do not. So a caret that stands in dropped spaces stands past the end of the
  /// row before them, or at the start of the source line's first row when no row of that
  /// line comes before them. A source line that draws nothing has an empty range at its start.
  package func wrappedRows(in columns: Int) -> [Range<String.Index>] {
    var ranges: [Range<String.Index>] = []
    var wrapped: [WrappedRow] = []
    var lineStart = content.startIndex
    forEachLine { glyphs, width, rest in
      wrapped.removeAll(keepingCapacity: true)
      Self.wrap(glyphs, width: width, in: max(columns, 0), into: &wrapped)
      for row in wrapped {
        guard let first = glyphs[row.range].first, let last = glyphs[row.range].last
        else {
          ranges.append(lineStart..<lineStart)
          continue
        }
        ranges.append(first.range.lowerBound..<last.range.upperBound)
      }
      lineStart = rest ?? lineStart
      return true
    }
    return ranges
  }

  /// Visits each source line's drawable graphemes until `body` returns `false`.
  ///
  /// A line ends after a character that `Character.endsTextLine`. Empty source lines,
  /// including the row after a trailing line end, are visited so intrinsic height remains
  /// the number of source rows. `body` receives the line's glyphs, its width in cells, and
  /// the index where the next source line starts, or `nil` for the last line. A space the
  /// buffer cannot store, such as a tab, draws nothing but still lets the row break before
  /// the glyph that follows it.
  private func forEachLine(
    _ body: (_ glyphs: [Glyph], _ width: Int, _ rest: String.Index?) -> Bool
  ) {
    var glyphs: [Glyph] = []
    var width = 0
    var span = 0
    var spanEnd = spans.first?.content.utf8.count ?? 0
    var offset = 0
    var breaksBefore = false

    for step in CharacterSteps(content) {
      while offset >= spanEnd, span < spans.count - 1 {
        span += 1
        spanEnd += spans[span].content.utf8.count
      }
      let keepsTogether = spans[span].form == .keycap
      if let ascii = step.ascii {
        offset += 1
        let isSpace = ascii == 0x20
        glyphs.append(
          Glyph(
            range: step.range, width: 1, span: span, isSpace: isSpace && !keepsTogether,
            isIcon: spans[span].form == .icon && !isSpace, breaksBefore: breaksBefore))
        breaksBefore = false
        width += 1
        continue
      }

      let character = content[step.range.lowerBound]
      offset += character.utf8.count

      if character.endsTextLine {
        guard body(glyphs, width, step.range.upperBound) else {
          return
        }
        glyphs.removeAll(keepingCapacity: true)
        width = 0
        breaksBefore = false
        continue
      }

      guard let glyphWidth = storedCellWidth(of: String(character)) else {
        breaksBefore = breaksBefore || (Self.isBreakingSpace(character) && !keepsTogether)
        continue
      }
      glyphs.append(
        Glyph(
          range: step.range, width: glyphWidth, span: span,
          isSpace: Self.isBreakingSpace(character) && !keepsTogether,
          isIcon: spans[span].form == .icon && !Self.isBreakingSpace(character),
          breaksBefore: breaksBefore))
      breaksBefore = false
      width += glyphWidth
    }

    _ = body(glyphs, width, nil)
  }
}

extension Character {
  /// Whether a text starts a new line after this character: a line feed, a CRLF pair, or
  /// the line or paragraph separator.
  package var endsTextLine: Bool {
    switch unicodeScalars.first {
    case "\n", "\u{2028}", "\u{2029}": true
    case "\r": self == "\r\n"
    default: false
    }
  }
}

extension String {
  /// This text as a view of one row draws it: a blank for each character that would start a
  /// new line, so the words around it stay apart.
  package var onOneRow: String {
    contains(where: \.endsTextLine) ? String(map { $0.endsTextLine ? " " : $0 }) : self
  }
}

/// One drawable grapheme of a source line: where it is in the content, its width in cells,
/// the span that holds its first scalar, whether a row may break at it, whether it is a cell
/// of an icon, and whether a row may break before it, where a space the buffer cannot store
/// was skipped.
private struct Glyph {
  var range: Range<String.Index>
  var width: Int
  var span: Int
  var isSpace: Bool
  var isIcon = false
  var breaksBefore = false
}

/// One row of a wrapped source line: the range of the line's glyphs it holds and its width
/// in cells.
private struct WrappedRow {
  var range: Range<Int>
  var width: Int
}

/// Where one row of a ``TextRows`` draws in `available` cells.
///
/// The row draws its first `leading` glyphs from column 0, its last `trailing` glyphs from
/// `trailingColumn`, and the mark at `markColumn` when there is one; `extent` is the cells it
/// spans. A row whose own content fits but that has no cell left for the hidden-lines mark
/// is cut as the tail mode cuts, in every mode but clip, so the mark ends the row. A cut
/// never splits a grapheme: a wide grapheme that would straddle it moves to the mark's
/// side. In the middle mode a cell the leading side cannot use goes to the trailing side;
/// any other freed cell stays blank. The clip mode keeps the leading glyphs that fit and
/// draws no mark. A text that ``TextRows/cutsAtWords`` ends the row after the cells it draws,
/// and the middle mode gives the trailing side the cells the leading side's dropped spaces
/// free.
private struct TruncatedRow {
  var leading: Int
  var trailing = 0
  var trailingColumn = 0
  var markColumn: Int?
  var extent: Int
  /// The index in the line's glyphs of the glyph the mark takes its style from under
  /// ``TextRows/cutsAtWords``: the first glyph the cut hides, or for a cut at the start the last
  /// one it hides, which is the one beside the mark; or the last one shown when the mark only
  /// ends the row.
  var markGlyph: Int?

  init(
    _ glyphs: ArraySlice<Glyph>,
    width: Int,
    available: Int,
    mode: TruncationMode,
    marksHiddenLines: Bool,
    cutsAtWords: Bool
  ) {
    let marks = marksHiddenLines && mode != .clip
    if width + (marks ? 1 : 0) <= available {
      leading = glyphs.count
      markColumn = marks ? width : nil
      extent = width + (marks ? 1 : 0)
      markGlyph = glyphs.isEmpty ? nil : glyphs.endIndex - 1
      return
    }
    guard available > 0 else {
      leading = 0
      extent = 0
      return
    }

    let budget = available - 1
    extent = available
    switch width <= available ? .tail : mode {
    case .clip:
      // The spaces the cut leaves at the end of the row draw nothing, so they take no width.
      let prefix = Self.prefix(of: glyphs, fitting: available)
      leading = prefix.count
      extent = prefix.cells
      while leading > 0, glyphs[glyphs.startIndex + leading - 1].isSpace {
        leading -= 1
        extent -= glyphs[glyphs.startIndex + leading].width
      }
    case .tail:
      var kept = Self.prefix(of: glyphs, fitting: budget)
      markColumn = budget
      if cutsAtWords {
        kept = Self.droppingTrailingSpaces(
          of: glyphs, Self.endingAtWord(of: glyphs, kept, available: available))
        markColumn = kept.cells
        extent = kept.cells + 1
      }
      leading = kept.count
      markGlyph = glyphs.startIndex + min(kept.count, glyphs.count - 1)
    case .head:
      leading = 0
      markColumn = 0
      var kept = Self.trailing(of: glyphs, fitting: budget, in: available)
      trailingColumn = available - kept.cells
      if cutsAtWords {
        kept = Self.droppingLeadingSpaces(of: glyphs, kept)
        trailingColumn = 1
        extent = kept.cells + 1
      }
      trailing = kept.count
      markGlyph = max(glyphs.startIndex, glyphs.endIndex - trailing - 1)
    case .middle:
      let prefix = Self.prefix(of: glyphs, fitting: (budget + 1) / 2)
      if cutsAtWords {
        let head = Self.droppingTrailingSpaces(of: glyphs, prefix)
        let tail = Self.droppingLeadingSpaces(
          of: glyphs,
          Self.trailing(of: glyphs, fitting: budget - head.cells, in: available))
        leading = head.count
        markColumn = head.cells
        trailing = tail.count
        // The width stays the one offered, so that the text laid out again at the size
        // it measured cuts as it did.
        trailingColumn = head.cells + 1
      } else {
        let tail = Self.trailing(
          of: glyphs, fitting: budget - prefix.cells, in: available)
        leading = prefix.count
        markColumn = prefix.cells
        trailing = tail.count
        trailingColumn = available - tail.cells
      }
      markGlyph = glyphs.startIndex + min(leading, glyphs.count - 1)
    }
  }

  /// `prefix`, the leading glyphs that fit before a mark, moved back to the end of the
  /// word before it when it ends inside a word: when the word is a whole word that fits
  /// `available` cells and has a word before it. Anything else is as it was.
  private static func endingAtWord(
    of glyphs: ArraySlice<Glyph>,
    _ prefix: (count: Int, cells: Int),
    available: Int
  ) -> (count: Int, cells: Int) {
    let base = glyphs.startIndex
    guard prefix.count >= 1, prefix.count < glyphs.count,
      !glyphs[base + prefix.count].isSpace, !glyphs[base + prefix.count - 1].isSpace
    else {
      return prefix
    }
    var start = prefix.count
    while start > 0, !glyphs[base + start - 1].isSpace {
      start -= 1
    }
    guard glyphs[base..<(base + start)].contains(where: { !$0.isSpace }) else {
      return prefix
    }
    var wordCells = 0
    var end = start
    while base + end < glyphs.endIndex, !glyphs[base + end].isSpace {
      wordCells += glyphs[base + end].width
      end += 1
    }
    guard wordCells <= available else {
      return prefix
    }
    return (start, glyphs[base..<(base + start)].reduce(0) { $0 + $1.width })
  }

  /// The leading glyphs of `prefix` without the spaces that end it, which a mark right
  /// after them would stand apart from.
  private static func droppingTrailingSpaces(
    of glyphs: ArraySlice<Glyph>,
    _ prefix: (count: Int, cells: Int)
  ) -> (count: Int, cells: Int) {
    var (count, cells) = prefix
    while count > 0, glyphs[glyphs.startIndex + count - 1].isSpace {
      count -= 1
      cells -= glyphs[glyphs.startIndex + count].width
    }
    return (count, cells)
  }

  /// The trailing glyphs of `tail` without the spaces that start them.
  private static func droppingLeadingSpaces(
    of glyphs: ArraySlice<Glyph>,
    _ tail: (count: Int, cells: Int)
  ) -> (count: Int, cells: Int) {
    var (count, cells) = tail
    while count > 0, glyphs[glyphs.endIndex - count].isSpace {
      cells -= glyphs[glyphs.endIndex - count].width
      count -= 1
    }
    return (count, cells)
  }

  /// The number of leading glyphs that fit in `cells`, and the cells they take; a cut never
  /// ends inside an icon, so an icon the cells would split is left out whole.
  private static func prefix(
    of glyphs: ArraySlice<Glyph>,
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
    let base = glyphs.startIndex
    while count > 0, count < glyphs.count, glyphs[base + count - 1].isIcon,
      glyphs[base + count].isIcon
    {
      count -= 1
      used -= glyphs[base + count].width
    }
    return (count, used)
  }

  /// The number of trailing glyphs that fit in `cells`, and the cells they take; a cut never
  /// begins inside an icon, so an icon the cells would split is left out whole.
  private static func trailing(
    of glyphs: ArraySlice<Glyph>,
    fitting cells: Int,
    in available: Int
  ) -> (count: Int, cells: Int) {
    var used = 0
    var count = 0
    for glyph in glyphs.reversed() {
      guard used + glyph.width <= cells else {
        break
      }
      used += glyph.width
      count += 1
    }
    while count > 0, count < glyphs.count, glyphs[glyphs.endIndex - count].isIcon,
      glyphs[glyphs.endIndex - count - 1].isIcon
    {
      used -= glyphs[glyphs.endIndex - count].width
      count -= 1
    }
    return (count, used)
  }
}

extension TextRows {
  /// This text with `words` as the words a view around it copies.
  package func copied(as words: String) -> Self {
    var text = self
    text.copiedText = words
    return text
  }
}

extension TextRows: _CopyableTextView {
  package var copyableText: String { copiedText ?? content }
}
