import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// The pieces of a page one below the next, as wide as the widest and cut at the height
/// given.
struct MarkdownColumn: Equatable, Layout {
  /// Which pieces are prose. Prose is offered the rows left, so that a cut one can mark it;
  /// every other piece is laid out whole and cut.
  var isProse: [Bool]

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    var columns = 0
    var rows = 0
    for (index, subview) in subviews.enumerated() {
      let size = subview.sizeThatFits(offer(index, proposal, used: rows))
      columns = max(columns, size.columns)
      rows += size.rows
    }
    return TerminalSize(columns: columns, rows: min(rows, proposal.height ?? rows))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let whole = ProposedSize(width: bounds.size.columns, height: bounds.size.rows)
    var rows = 0
    for (index, subview) in subviews.enumerated() {
      let offer = offer(index, whole, used: rows)
      subview.place(
        at: TerminalPosition(column: bounds.origin.column, row: bounds.origin.row + rows),
        proposal: offer, clip: bounds)
      rows += subview.sizeThatFits(offer).rows
    }
  }

  private func offer(_ index: Int, _ proposal: ProposedSize, used: Int) -> ProposedSize {
    ProposedSize(
      width: proposal.width,
      height: isProse[index] ? proposal.height.map { max($0 - used, 0) } : nil)
  }
}

/// A piece that stands in from the leading edge: its prefix, then the piece. The prefix's
/// outer marks give way to leave the piece two cells.
struct MarkdownIndent: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let lead = lead(subviews, within: proposal.width)
    let content = subviews[1].sizeThatFits(inner(proposal, lead: lead))
    // Narrower, it would be placed with a shorter prefix.
    let least = min(lead + 2, proposal.width ?? lead + 2)
    return TerminalSize(
      columns: max(lead + content.columns, least), rows: content.rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let lead = lead(subviews, within: bounds.size.columns)
    let whole = ProposedSize(width: bounds.size.columns, height: bounds.size.rows)
    subviews[0].place(
      at: bounds.origin, proposal: ProposedSize(width: lead, height: bounds.size.rows))
    subviews[1].place(
      at: TerminalPosition(column: bounds.origin.column + lead, row: bounds.origin.row),
      proposal: inner(whole, lead: lead))
  }

  private func lead(_ subviews: Subviews, within width: Int?) -> Int {
    let room = width.map { $0 - 2 }
    return subviews[0].sizeThatFits(ProposedSize(width: room, height: nil)).columns
  }

  private func inner(_ proposal: ProposedSize, lead: Int) -> ProposedSize {
    ProposedSize(
      width: proposal.width.map { max($0 - lead, 1) }, height: proposal.height)
  }
}

/// The prefix beside a block of code or a table: its marks on the first row, and what
/// continues of them below. Its outer marks give way where the width does not hold them.
struct MarkdownPrefixColumn: Equatable, LeafView {
  var prefix: [MarkdownPrefix]

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let charset = environment.charset
    let fitting = proposal.width.map { prefix.fitting($0, in: charset) } ?? prefix
    return TerminalSize(columns: fitting.cells(in: charset), rows: proposal.height ?? 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    var parts = prefix.fitting(region.bounds.size.columns, in: environment.charset)
    for row in 0..<region.bounds.size.rows {
      var line = RowLine()
      line.append(parts, in: environment)
      region.write(line, row: row)
      parts = parts.map(\.continued)
    }
  }
}

/// A stretch of prose, wrapped at the width it is given and no wider than the readable
/// width.
struct MarkdownProseRows: Equatable, LeafView {
  /// The wraps kept from the last few widths, since a layout can ask at more than one.
  struct NodeState {
    var page: MarkdownPage?
    var charset: Charset?
    var wraps: [MarkdownWrap] = []
  }

  let page: MarkdownPage
  let index: Int

  private var lines: [MarkdownPageLine] {
    guard case .prose(let lines) = page.pieces[index] else {
      return []
    }
    return lines
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.page == rhs.page && lhs.index == rhs.index
  }

  func makeState() -> NodeState {
    NodeState()
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout NodeState, environment: EnvironmentValues
  ) -> TerminalSize {
    let readable = environment.readableWidth
    let width = max(min(proposal.width ?? readable, readable), 1)
    let wrapped = wrapped(at: width, state: &state, charset: environment.charset)
    let rows = min(wrapped.rows.count, proposal.height ?? wrapped.rows.count)
    // A rule spans the room, and the mark of a cut row needs the room after its text.
    let fills = rows < wrapped.rows.count || wrapped.rows.contains(where: \.isRule)
    return TerminalSize(columns: fills ? width : wrapped.natural, rows: rows)
  }

  func render(
    in region: inout RenderRegion, state: inout NodeState, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let width = max(min(size.columns, environment.readableWidth), 1)
    let wrapped = wrapped(at: width, state: &state, charset: environment.charset)
    let roles = environment.styleRoles
    for (row, content) in wrapped.rows.prefix(size.rows).enumerated() {
      var line = RowLine()
      line.append(content.prefix, in: environment)
      if content.isRule {
        let hairline = GlyphMark.hairline.glyph(in: environment.charset).text
        line.append(
          String(repeating: hairline, count: max(size.columns - line.width, 0)),
          roles[.border])
      }
      for run in content.runs {
        line.append(run.text, run.look.style(in: roles))
      }
      if row == size.rows - 1, size.rows < wrapped.rows.count,
        let last = content.runs.last
      {
        let mark = environment.charset.truncationMark
        if line.width >= size.columns {
          line = line.cropped(to: size.columns - 1)
        }
        line.append(mark, last.look.style(in: roles))
      }
      region.write(line, row: row)
    }
  }

  private func wrapped(
    at width: Int, state: inout NodeState, charset: Charset
  ) -> MarkdownWrap {
    if state.page != page || state.charset != charset {
      state = NodeState(page: page, charset: charset)
    }
    if let kept = state.wraps.first(where: { $0.natural <= width && width <= $0.width }) {
      return kept
    }
    MarkdownView.onLayout?()
    let wrapped = MarkdownWrap(lines, width: width, charset: charset)
    if state.wraps.count == 3 {
      state.wraps.removeLast()
    }
    state.wraps.insert(wrapped, at: 0)
    return wrapped
  }
}

/// The rows of a stretch of prose wrapped at one width.
struct MarkdownWrap: Sendable {
  struct Row: Sendable {
    var prefix: [MarkdownPrefix]
    var runs: [MarkdownRun]
    var isRule: Bool
    /// Which of the lines the row is of.
    var line: Int
  }

  let width: Int
  private(set) var rows: [Row] = []
  /// The cells of the widest row. Any width from this to ``width`` wraps the same.
  private(set) var natural = 0

  init(_ lines: [MarkdownPageLine], width: Int, charset: Charset) {
    self.width = width
    for (index, line) in lines.enumerated() {
      // The outer marks of a prefix give way where the text after it would have no room
      // for a wide character.
      var cells = 0
      for run in line.runs where cells < 2 {
        cells += cellWidth(of: run.text)
      }
      let need = line.isRule ? 1 : min(cells, 2)
      var prefix = line.prefix.fitting(width - need, in: charset)
      let lead = prefix.cells(in: charset)
      let rows = line.isRule ? [[]] : line.runs.wrapped(in: max(width - lead, 1))
      // A narrower width would shorten the prefix, and so not wrap the same.
      if prefix.count < line.prefix.count {
        natural = width
      } else {
        natural = max(natural, min(lead + need, width))
      }
      for runs in rows {
        self.rows.append(
          Row(prefix: prefix, runs: runs, isRule: line.isRule, line: index))
        natural = max(natural, runs.reduce(lead) { $0 + cellWidth(of: $1.text) })
        prefix = prefix.map(\.continued)
      }
    }
    natural = min(natural, width)
  }
}

extension RowLine {
  /// Appends the marks of `prefix` as they are drawn in `environment`.
  mutating func append(_ prefix: [MarkdownPrefix], in environment: EnvironmentValues) {
    for part in prefix {
      append(part.text(in: environment.charset), part.style(in: environment.styleRoles))
    }
  }
}

extension [MarkdownRun] {
  /// The runs of each row when their text is wrapped at `width` cells.
  func wrapped(in width: Int) -> [[MarkdownRun]] {
    let content = reduce(into: "") { $0 += $1.text }
    var rows: [[MarkdownRun]] = []
    var index = content.startIndex
    var offset = 0
    var run = 0
    var runStart = 0
    for range in TextRows(content).wrappedRows(in: width) {
      let lower = offset + content.utf8.distance(from: index, to: range.lowerBound)
      let upper =
        lower + content.utf8.distance(from: range.lowerBound, to: range.upperBound)
      index = range.upperBound
      offset = upper
      while run < count, runStart + self[run].text.utf8.count <= lower {
        runStart += self[run].text.utf8.count
        run += 1
      }
      var row: [MarkdownRun] = []
      var next = run
      var start = runStart
      while next < count, start < upper {
        let utf8 = self[next].text.utf8
        let from = Swift.max(lower - start, 0)
        let to = Swift.min(upper - start, utf8.count)
        if from < to {
          var part = self[next]
          if from > 0 || to < utf8.count {
            let first = utf8.index(utf8.startIndex, offsetBy: from)
            let last = utf8.index(first, offsetBy: to - from)
            part.text = String(Substring(utf8[first..<last]))
            part.origin = part.origin?[from..<to]
          }
          row.append(part)
        }
        start += utf8.count
        next += 1
      }
      rows.append(row)
    }
    return rows
  }
}
