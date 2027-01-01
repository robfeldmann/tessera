@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

// MARK: - Rows

/// The rows of a document's body as they are drawn.
struct DocumentBodyDrawing {
  /// Words that are drawn in another way than the text around them.
  struct Highlight {
    /// In UTF-8 units of the source.
    var words: Range<Int>
    var change: (Style) -> Style

    /// The words a comment is on.
    static func comment(on words: Range<Int>) -> Self {
      Self(words: words) { style in
        var style = style
        style.underlineStyle = .single
        return style
      }
    }
  }

  let body: DocumentBody
  var highlights: [Highlight]
  let environment: EnvironmentValues

  private var roles: StyleRoles { environment.styleRoles }

  /// The cells of a row of prose, which a rule fills.
  private var proseWidth: Int { min(environment.readableWidth, body.width) }

  /// The row at `index`, whose block of code or table is scrolled by `scroll`.
  func line(
    _ index: Int, scroll: (_ block: Int) -> SidewaysScroll, isFocused: Bool = false
  ) -> RowLine {
    let row = body.rows[index]
    var line = RowLine()
    line.append(row.prefix, in: environment)
    var content = RowLine()
    switch row.content {
    case .bar(let block):
      // The rows of a table are drawn on no fill, and the bar with them.
      let isUnderTable =
        if case .table = body.blocks[block].content { true } else { false }
      let fill = isUnderTable ? .default : environment.defaultStyle.background
      line.append(scroll(block).bar(isFocused: isFocused, on: fill, in: environment))
      return line
    case .code(let block, let codeLine):
      if case .code(let code) = body.blocks[block].content {
        content = CodeDrawing(state: code, environment: environment).source(codeLine)
      }
    case .prose(let runs):
      for run in runs {
        content.append(run.text, run.look.style(in: roles))
      }
    case .rule:
      content.append(
        String(
          repeating: GlyphMark.hairline.glyph(in: environment.charset).text,
          count: max(proseWidth - row.lead, 0)), roles[.border])
    case .table(let block, let tableLine):
      if case .table(let wrap) = body.blocks[block].content {
        content = wrap.row(of: tableLine, in: environment)
      }
    }
    for highlight in highlights {
      for run in row.runs {
        if let columns = run.columns(of: highlight.words) {
          content = content.restyled(in: columns, highlight.change)
        }
      }
    }
    if let block = row.block {
      let shown = body.blocks[block].shown
      content = content.window(from: scroll(block).offset, width: shown)
      if let labels = body.rowLabels[index] {
        if case .table = row.content {
          content = content.padded(to: shown)
        }
        content.append(labels.joined(), roles[.accent])
      }
    }
    line.append(content)
    return line
  }
}

extension RowLine {
  /// This row with `change` made to the style of the cells of `columns`.
  fileprivate func restyled(
    in columns: Range<Int>, _ change: (Style) -> Style
  ) -> RowLine {
    var column = 0
    return RowLine(
      cells: cells.map { cell in
        defer { column += cell.width }
        guard columns.contains(column) else {
          return cell
        }
        var cell = cell
        cell.style = change(cell.style)
        return cell
      })
  }
}

// MARK: - Blocks

/// A document's rows with the blocks that scroll on their own over them.
struct DocumentStack: Layout {
  /// The cells of each block, counted from the first cell of the document.
  var blocks: [Rect]

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews[0].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    for (index, subview) in subviews.enumerated() {
      var cells = bounds
      if index > 0 {
        let block = blocks[index - 1]
        cells = Rect(
          column: bounds.origin.column + block.origin.column,
          row: bounds.origin.row + block.origin.row, columns: block.size.columns,
          rows: block.size.rows)
      }
      subview.place(
        at: cells.origin,
        proposal: ProposedSize(width: cells.size.columns, height: cells.size.rows),
        clip: bounds)
    }
  }
}

/// A block of code or a table that is too wide, in a document only to be read. It takes the
/// focus, and with it Left and Right, as a table of a ``MarkdownView`` does.
struct DocumentBlockStop: SizeAwareView, StyledView {
  /// Its place among the blocks of the document.
  let index: Int
  let plan: DocumentPlan
  /// Counted from the first cell of the document in view.
  let cells: Rect
  var viewState = SidewaysScroll()
  /// Where the graph last laid the block out.
  var laidOut: LaidOutGeometry?
  /// The words of the environment the view sits in.
  var wording = Wording()

  private var block: DocumentWideBlock { plan.body.blocks[index] }

  var viewDescription: ViewDescription {
    ViewDescription(
      role: "docBlock",
      label: plan.body.rows[block.rows.lowerBound...].prefix(block.rows.count).lazy
        .map { $0.runs.map(\.text).joined() }.first { !$0.isEmpty })
  }

  var stateDescription: [String: DescriptionValue] {
    [
      "sideways": .integer(viewState.offset),
      "sidewaysMaximum": .integer(viewState.maximum),
    ]
  }

  var isFocusable: Bool { viewState.canMove }

  var isControl: Bool { viewState.canMove }

  var declaredKeys: [KeyDeclaration] { viewState.keys(in: wording, isListed: true) }

  var pointerInterest: PointerInterest { viewState.canMove ? [.wheel] : [] }

  var body: some View {
    EnvironmentReader { environment in
      DocumentBlockRows(
        index: index, plan: plan, scroll: viewState, isFocused: environment.isFocused)
    }
  }

  mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }

  func reconcile(_ state: inout SidewaysScroll, isFocused: Bool) {
    state.fit(content: block.total, viewport: block.shown)
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .scroll(let direction) = pointer.kind else {
      return nil
    }
    return viewState.event(for: direction)
  }

  func receive(_ event: DescribedEvent, state: inout SidewaysScroll) -> EventDisposition {
    state.take(event) ?? .ignored
  }
}

/// The rows of a block, over the ones the document draws with the block at its start.
private struct DocumentBlockRows: Equatable, LeafView {
  let index: Int
  let plan: DocumentPlan
  var scroll: SidewaysScroll
  var isFocused: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state _: inout Void, environment _: EnvironmentValues
  ) -> TerminalSize {
    let block = plan.body.blocks[index]
    return TerminalSize(columns: block.width, rows: block.rows.count)
  }

  func render(
    in region: inout RenderRegion, state _: inout Void, environment: EnvironmentValues
  ) {
    let block = plan.body.blocks[index]
    let drawing = DocumentBodyDrawing(
      body: plan.body, highlights: plan.parts.items.map { .comment(on: $0.words) },
      environment: environment)
    for (row, line) in block.rows.prefix(region.bounds.size.rows).enumerated() {
      region.write(
        drawing.line(line, scroll: { _ in scroll }, isFocused: isFocused)
          .padded(to: region.bounds.size.columns), row: row)
    }
  }
}
