import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The cells of a kind with no drawing of its own: a dashed box with the kind's name and
/// its title in the top edge, and its slots' content stacked inside, each named slot's
/// under a dim line with its name (see ``LabeledSlot``).
///
/// ```
/// ┌╌ card · Deploys ╌╌╌╌╌╌╌┐
/// ╎prod is live            ╎
/// └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
/// ```
///
/// The box is as wide and as tall as its content or its heading, and no larger than its
/// proposal; a heading that does not fit ends in `…`. Its content stacks from the top, one
/// row per view, and is cut at the box's edges: content too tall for the box gives its last
/// row inside to a `…`, so the bottom edge always shows. A box offered or given a single
/// row draws a `…` in place of itself.
///
/// In the ASCII charset the ring is `+`, `-`, and `:`, the heading's separator is `.`, and
/// the mark of a cut is `~`.
///
/// The frame is not one view under the rest but separate runs of cells (the left and right
/// edges, the top edge's dashes, the bottom edge) beside the heading and the content, so
/// no two views of the box overlap.
///
/// The box is a placeholder for the kind's own drawing, so a `frame` on a kind it draws
/// lays out its least bounds alone, as capping the placeholder would hide the content it
/// shows. The box lays its content out outside any row or column, which sees no
/// ``KindStackContext``.
package struct FallbackBox<Content: View>: View {
  private let role: String
  private let title: String?
  private let content: Content

  package var body: some View {
    EnvironmentReader { environment in
      let glyphs = _FallbackGlyphs(environment.charset)
      let heading = title.map { "\(role) \(glyphs.separator) \($0)" } ?? role
      _FallbackLayout {
        _FrameRun(
          axis: .down, start: glyphs.topLeading, fill: glyphs.vertical,
          end: glyphs.bottomLeading)
        _FrameRun(
          axis: .down, start: glyphs.topTrailing, fill: glyphs.vertical,
          end: glyphs.bottomTrailing)
        TesseraCore.Text("\(glyphs.dash) \(heading) ").lineLimit(1).truncationMode(.tail)
        _FrameRun(axis: .across, start: glyphs.dash, fill: glyphs.dash, end: glyphs.dash)
        _FrameRun(axis: .across, start: glyphs.dash, fill: glyphs.dash, end: glyphs.dash)
        _InnerFrame {
          VStack(alignment: .leading, spacing: 0) {
            content
          }
          .environment(\.kindStackContext, nil)
        }
        TesseraCore.Text(glyphs.cut)
      }
    }
  }

  /// A box for the kind `role`, headed by `title` when it has one, around `content`.
  package init(
    _ role: String,
    title: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.role = role
    self.title = title.flatMap { $0.isEmpty ? nil : $0 }
    self.content = content()
  }
}

/// The glyphs of a fallback box in one charset: the light dashed ring and its ASCII form.
private struct _FallbackGlyphs {
  let dash: String
  let vertical: String
  let topLeading: String
  let topTrailing: String
  let bottomLeading: String
  let bottomTrailing: String
  let separator: String
  let cut: String

  init(_ charset: Charset) {
    switch charset {
    case .nerdFont, .unicode:
      dash = "╌"
      vertical = "╎"
      topLeading = "┌"
      topTrailing = "┐"
      bottomLeading = "└"
      bottomTrailing = "┘"
      separator = "·"
      cut = "…"
    case .ascii:
      dash = "-"
      vertical = ":"
      topLeading = "+"
      topTrailing = "+"
      bottomLeading = "+"
      bottomTrailing = "+"
      separator = "."
      cut = "~"
    }
  }
}

/// A named slot of a fallback box: its content under a dim line with the slot's name, so
/// the box tells it from the default slot's. A slot given no content shows no line.
///
/// ```
/// ┌╌ overlay · Deploys ╌╌╌╌┐
/// ╎end:                    ╎
/// ╎3 running               ╎
/// ╎prod is live            ╎
/// └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
/// ```
package struct LabeledSlot<Content: View>: View {
  private let name: String
  private let content: Content

  package var body: some View {
    if Content.self == EmptyView.self {
      Slot(name, content)
    } else {
      VStack(alignment: .leading, spacing: 0) {
        TesseraCore.Text("\(name):", style: Style(attributes: .dim))
        Slot(name, content)
      }
    }
  }

  /// Places `content` in the slot called `name`.
  package init(_ name: String, _ content: Content) {
    self.name = name
    self.content = content
  }
}

/// Places a fallback box's parts, none of which overlaps another: the left and right
/// edges, the top edge's heading two columns in with its dashes around it, the bottom edge,
/// the content inside, and, when the content is taller than the inside, the mark of the cut
/// on the inside's last row. Offered or given a single row, it shows the mark of the cut
/// alone in place of the box.
///
/// The content is measured and placed at the height it needs, never at a smaller one: a
/// view proposed less than it needs may measure more than it was proposed, so the cut is
/// made by clipping the content to the inside.
private struct _FallbackLayout: Equatable, Layout {
  private enum Part {
    static let leadingEdge = 0
    static let trailingEdge = 1
    static let heading = 2
    static let topDashes = 3
    static let bottomEdge = 4
    static let content = 5
    static let cut = 6
  }

  /// The fewest columns a box needs to show its heading: the corners, the dash before the
  /// heading and a column of it.
  private static let narrowestHeadingBox = 5

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let inner = ProposedSize(width: proposal.width.map { max($0 - 2, 0) }, height: nil)
    let content = subviews[Part.content].sizeThatFits(inner)
    let heading = subviews[Part.heading].sizeThatFits(ProposedSize(width: nil, height: 1))
    let columns = max(content.columns + 2, heading.columns + 3)
    let rows = content.rows + 2
    return TerminalSize(
      columns: proposal.width.map { min(columns, $0) } ?? columns,
      rows: proposal.height.map { min(rows, $0) } ?? rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let origin = bounds.origin
    let columns = bounds.size.columns
    let rows = bounds.size.rows
    guard columns > 0, rows > 0 else {
      return
    }
    let innerColumns = max(columns - 2, 0)
    guard rows > 1 else {
      placeContent(in: subviews, at: origin, columns: innerColumns, rows: 0)
      subviews[Part.cut].place(
        at: origin, proposal: ProposedSize(width: columns, height: 1))
      return
    }

    subviews[Part.leadingEdge].place(
      at: origin, proposal: ProposedSize(width: 1, height: rows))
    if columns > 1 {
      subviews[Part.trailingEdge].place(
        at: TerminalPosition(column: origin.column + columns - 1, row: origin.row),
        proposal: ProposedSize(width: 1, height: rows)
      )
    }

    guard innerColumns > 0 else {
      return
    }
    let dashes = innerColumns
    var headingColumns = 0
    if columns >= Self.narrowestHeadingBox {
      let offered = ProposedSize(width: columns - 3, height: 1)
      headingColumns = subviews[Part.heading].sizeThatFits(offered).columns
      subviews[Part.heading].place(
        at: TerminalPosition(column: origin.column + 1, row: origin.row),
        proposal: offered
      )
    }
    if dashes - headingColumns > 0 {
      subviews[Part.topDashes].place(
        at: TerminalPosition(
          column: origin.column + 1 + headingColumns, row: origin.row),
        proposal: ProposedSize(width: dashes - headingColumns, height: 1)
      )
    }
    subviews[Part.bottomEdge].place(
      at: TerminalPosition(column: origin.column + 1, row: origin.row + rows - 1),
      proposal: ProposedSize(width: innerColumns, height: 1)
    )

    // The content is placed even when the inside has no room for it, at no height, so that
    // it stays in the graph and the inside clips it.
    let inside = rows - 2
    let content = subviews[Part.content].sizeThatFits(
      ProposedSize(width: innerColumns, height: nil))
    let isCut = inside > 0 && content.rows > inside
    let shown = isCut ? inside - 1 : max(inside, 0)
    placeContent(
      in: subviews,
      at: TerminalPosition(column: origin.column + 1, row: origin.row + 1),
      columns: innerColumns,
      rows: shown
    )
    if isCut {
      subviews[Part.cut].place(
        at: TerminalPosition(column: origin.column + 1, row: origin.row + 1 + shown),
        proposal: ProposedSize(width: innerColumns, height: 1)
      )
    }
  }

  /// Places the content at `origin`, `columns` wide, when there are columns to place it in.
  private func placeContent(
    in subviews: Subviews, at origin: TerminalPosition, columns: Int, rows: Int
  ) {
    guard columns > 0 else {
      return
    }
    subviews[Part.content].place(
      at: origin, proposal: ProposedSize(width: columns, height: rows))
  }
}

/// The inside of a fallback box: its content, cut to the size the box gives it.
///
/// The content is measured at its own height whatever the inside's, and its frame may be
/// larger than the inside's, so the inside clips it. The inside's own size is never larger
/// than its proposal.
private struct _InnerFrame: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let content =
      subviews.first?.sizeThatFits(ProposedSize(width: proposal.width, height: nil))
      ?? TerminalSize(columns: 0, rows: 0)
    return TerminalSize(
      columns: proposal.width.map { min(content.columns, $0) } ?? content.columns,
      rows: proposal.height.map { min(content.rows, $0) } ?? content.rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(width: proposal.width, height: nil)
    )
  }
}

/// A run of cells of a fallback box's frame, filling the size it is proposed along its
/// axis: `start` in its first cell, `end` in its last, and `fill` in the cells between.
private struct _FrameRun: Equatable, LeafView {
  typealias Body = Never

  /// Which way the run goes.
  enum Axis {
    case across
    case down
  }

  let axis: Axis
  let start: String
  let fill: String
  let end: String

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    switch axis {
    case .across: TerminalSize(columns: proposal.width ?? 0, rows: 1)
    case .down: TerminalSize(columns: 1, rows: proposal.height ?? 0)
    }
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    switch axis {
    case .across:
      let columns = region.bounds.size.columns
      guard columns > 0 else {
        return
      }
      let line =
        columns == 1
        ? start : start + String(repeating: fill, count: columns - 2) + end
      region.write(line, at: TerminalPosition(column: 0, row: 0))
    case .down:
      let rows = region.bounds.size.rows
      for row in 0..<rows {
        let glyph = row == 0 ? start : (row == rows - 1 ? end : fill)
        region.write(glyph, at: TerminalPosition(column: 0, row: row))
      }
    }
  }
}
