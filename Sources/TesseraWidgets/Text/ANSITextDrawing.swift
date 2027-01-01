@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A part of the view a press acts on.
enum ANSITextPart: Int, Sendable {
  case more
  case pill
}

/// The output as it draws: the rows in view, the row that opens or folds a preview, the
/// scroll mark, and the pill that leads back to the end.
///
/// Only the rows in view are read, however long the output is.
struct ANSITextDrawing: Equatable, Sendable {
  /// Told of the rows of output built, for a test that counts them.
  @TaskLocal static var onRows: (@Sendable (Int) -> Void)?

  let state: ANSITextState
  let isFocused: Bool
  let hovered: ANSITextPart?

  /// The cells the view takes of `proposal`: as wide as its longest line, or all the width
  /// offered where rows are out of sight, and as tall as its rows.
  func size(
    for proposal: ProposedSize, rows cache: inout ANSITextRowsCache,
    in environment: EnvironmentValues
  ) -> TerminalSize {
    let longest = state.cols.map { min(state.lines.longest, $0) } ?? state.lines.longest
    let natural =
      state.previewHidden > 0
      ? max(longest, moreRow(in: environment).width) : longest
    var width = proposal.width.map { min($0, natural) } ?? natural
    let marks = environment.scrollIndicatorVisibility == .automatic
    var plan = ANSITextPlan(
      state, width: width, height: proposal.height, marks: marks, rows: &cache)
    if plan.marked {
      let wanted = state.cols.map { $0 + 1 }
      let offered = proposal.width ?? wanted ?? natural + 1
      width = min(offered, wanted ?? offered)
      plan = ANSITextPlan(
        state, width: width, height: proposal.height, marks: marks, rows: &cache)
    }
    return TerminalSize(columns: width, rows: plan.viewport)
  }

  /// The part at `position` in a view of `size`.
  func part(
    at position: TerminalPosition, plan: ANSITextPlan, size: TerminalSize,
    in environment: EnvironmentValues
  ) -> ANSITextPart? {
    let width = contentWidth(of: size, plan: plan)
    guard position.row >= 0, position.row < plan.viewport, position.column >= 0,
      position.column < width
    else {
      return nil
    }
    if position.row == plan.viewport - 1,
      let tag = pill(plan: plan, width: width, wording: environment.wording),
      position.column >= width - tag.columns
    {
      return .pill
    }
    let row = plan.offset + position.row
    return row < plan.lead || row >= plan.lead + plan.outputRows ? .more : nil
  }

  func render(
    in region: inout RenderRegion, rows cache: inout ANSITextRowsCache,
    environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    guard size.columns > 0, size.rows > 0 else {
      return
    }
    let plan = ANSITextPlan(
      state, width: size.columns, height: size.rows,
      marks: environment.scrollIndicatorVisibility == .automatic, rows: &cache)
    let width = contentWidth(of: size, plan: plan)
    // The row that opens or folds the preview is the one part, so the cursor is on it
    // whenever it is in view.
    let cursor = isFocused ? plan.previewRow : nil
    // Output in a scroll view is as tall as its lines, and only what is in sight is drawn.
    guard let seen = region.visibleBounds else {
      return
    }
    let first = min(max(seen.origin.row, 0), plan.viewport)
    let inSight = first..<min(max(seen.origin.row + seen.size.rows, first), plan.viewport)
    for (row, line) in zip(inSight, lines(inSight, of: plan, in: environment)) {
      var line = line
      if row == cursor {
        let fill = environment.styleRoles[.selectionFill]
        for index in line.runs.indices {
          line.runs[index].style = line.runs[index].style.merging(fill)
        }
        line.append(
          String(repeating: " ", count: max(width - line.width, 0)),
          environment.defaultStyle.merging(fill))
      }
      write(line, at: TerminalPosition(column: 0, row: row), in: &region)
    }
    if let tag = pill(plan: plan, width: width, wording: environment.wording) {
      write(
        tag.line(isHovered: hovered == .pill, in: environment),
        at: TerminalPosition(column: width - tag.columns, row: plan.viewport - 1),
        in: &region)
    }
    if plan.marked {
      renderMark(in: &region, plan: plan, environment: environment)
    }
  }

  private func contentWidth(of size: TerminalSize, plan: ANSITextPlan) -> Int {
    size.columns - (plan.marked ? 1 : 0)
  }

  /// Rows `rows` of the view, top first, counted from the first row in view.
  private func lines(
    _ rows: Range<Int>, of plan: ANSITextPlan, in environment: EnvironmentValues
  ) -> [RowLine] {
    let top = plan.offset + rows.lowerBound
    let bottom = plan.offset + rows.upperBound
    var lines: [RowLine] = []
    lines.reserveCapacity(rows.count)
    if top < plan.lead, top < bottom {
      lines.append(moreRow(in: environment))
    }
    let base = plan.start(of: plan.shown.lowerBound)
    let first = base + max(top - plan.lead, 0)
    let end = base + min(bottom - plan.lead, plan.outputRows)
    if first < end {
      let plain = environment.defaultStyle.merging(environment.styleRoles[.primary])
      var index = plan.line(at: first)
      while index < plan.shown.upperBound, plan.start(of: index) < end {
        let start = plan.start(of: index)
        let low = max(first - start, 0)
        let high = min(end, plan.start(of: index + 1)) - start
        var wrapped = [RowLine](repeating: RowLine(), count: high - low)
        Self.onRows?(wrapped.count)
        state.lines.walk(index, columns: plan.columns) { character, row, style in
          guard row < high else {
            return false
          }
          if row >= low {
            wrapped[row - low].append(String(character), plain.merging(style))
          }
          return true
        }
        lines += wrapped
        index += 1
      }
    }
    let under = plan.lead + plan.outputRows
    if plan.tail > 0, top <= under, bottom > under {
      lines.append(moreRow(in: environment))
    }
    return lines
  }

  /// The row that counts the lines a preview keeps back, or folds them again.
  private func moreRow(in environment: EnvironmentValues) -> RowLine {
    let mark = state.isOpen ? GlyphMark.disclosureExpanded : .disclosureCollapsed
    let style = environment.defaultStyle.merging(environment.styleRoles[.secondary])
    var line = RowLine()
    line.append(mark.glyph(in: environment.charset).beforeLabel, style)
    line.append(
      state.previewWords(in: environment.wording),
      hovered == .more ? style.merging(Style(underlineStyle: .single)) : style)
    return line
  }

  /// The pill over the last row while the reader is away from an end the output follows.
  func pill(plan: ANSITextPlan, width: Int, wording: Wording) -> ScrollTag? {
    guard state.follows, !state.isFollowing, plan.overflows else {
      return nil
    }
    return ScrollTag(
      isPill: true, count: state.newLines, noun: wording.lines.noun(state.newLines),
      size: TerminalSize(columns: width, rows: plan.viewport), blankAfter: 0,
      wording: wording.scroll)
  }

  private func renderMark(
    in region: inout RenderRegion, plan: ANSITextPlan, environment: EnvironmentValues
  ) {
    let indicator = ScrollIndicator(
      axis: .vertical, contentExtent: plan.content, viewportExtent: plan.viewport,
      effectiveOffset: plan.offset)
    let thumb = indicator.thumb(track: plan.viewport)
    let column = region.bounds.size.columns - 1
    for row in 0..<plan.viewport {
      let cell = indicator.cell(
        row, of: thumb, isFocused: isFocused, on: environment.defaultStyle.background,
        in: environment)
      region.write(
        cell.text, at: TerminalPosition(column: column, row: row), style: cell.style)
    }
  }

  private func write(
    _ line: RowLine, at position: TerminalPosition, in region: inout RenderRegion
  ) {
    var column = position.column
    for run in line.runs {
      region.write(
        run.text, at: TerminalPosition(column: column, row: position.row),
        style: run.style)
      column += cellWidth(of: run.text)
    }
  }
}

/// The cells of an ``ANSIText``, which keeps the rows it wrapped to be measured with.
struct ANSITextLeaf: Equatable, LeafView {
  typealias Body = Never

  let drawing: ANSITextDrawing

  func makeState() -> ANSITextRowsCache {
    ANSITextRowsCache()
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout ANSITextRowsCache,
    environment: EnvironmentValues
  ) -> TerminalSize {
    state.adopt(drawing.state.rows)
    return drawing.size(for: proposal, rows: &state, in: environment)
  }

  func render(
    in region: inout RenderRegion, state: inout ANSITextRowsCache,
    environment: EnvironmentValues
  ) {
    state.adopt(drawing.state.rows)
    drawing.render(in: &region, rows: &state, environment: environment)
  }
}
