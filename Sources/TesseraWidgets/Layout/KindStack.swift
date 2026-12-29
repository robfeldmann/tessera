import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The layout `Row` and `Col` share: `content` along `axis` as the reference's flex row or
/// column lays it out, on one line or, when a row wraps, on as many as it takes.
///
/// - Each child takes the size it would take alone along the axis, or its `basis` when
///   that is a fraction of the stack's length, no less than its least length; a child
///   whose `frame` bound is a fraction takes it of the stack's length. A child's least
///   length is what it takes when offered none, and at least its least `frame` bound, as
///   the reference clamps a basis to the least size. A least bound that is a fraction
///   gives way to what the siblings need. When there is room to spare, a child with `grow`
///   takes its share of it, by its `grow` against its siblings'; when none has `grow`,
///   spacers and children that fill what they are offered share it. When the children do
///   not fit, those whose `shrink` is not 0 and whose `basis` is not `content` are offered
///   the room there is as an `HStack` offers it: the higher `layoutPriority` first, and
///   within one the child with the least to give up first, so what it leaves goes to the
///   others. A row's child is offered no less than its longest word while the longest
///   words of all of them fit. A column's child gives rows back as far as what it takes
///   when offered none, so a text of several lines shows fewer and marks the cut. The
///   stack takes at most the length it is offered,
///   and what still does not fit is cut at each child's edge.
/// - A child that shows nothing when offered nothing, or the stack's length when its
///   `frame` bound is a fraction, and does not grow, such as an empty `Row {}`,
///   justified or not, takes no room and no gap.
/// - The gap between children is `spacing`'s cells along the axis, none when `nil`. A
///   wrapped line's gap is `spacing`'s cells across it.
/// - `alignment` places a child across the axis. A row's `nil` is the center, a column's
///   the leading edge. `stretch` offers each child the stack's whole cross extent, at the
///   start. A row of cells has no baseline below the first line of text, so `baseline`
///   takes the start.
/// - `justification` `.end` packs the children against the stack's end, and `.between`
///   puts the free space between them, the first at the start and the last at the end.
///   `nil` packs them at the start. A row fills the width it is offered when it is
///   justified or a child grows, so there is free space to share. A column takes its
///   content's height unless it is given one, by a frame's height, by its own least height,
///   by its `grow` inside a column given a height, or by a row that stretches it; then it
///   takes that height, its growing children share what its children leave, and the rest is spread
///   by its justification. A column given no height has no room to spare, so its
///   children do not grow.
/// - `wraps` flows a row's children onto more lines, as the reference's wrapping row does.
///   Each child starts from the width it would take alone, or from its `basis` when that
///   is a fraction of the row, and no narrower than its least width; a child that does
///   not fit what is left of a line starts the next one. A child wider than the row is
///   cut to it, alone on its line; one whose least width is wider keeps that width, and
///   the row cuts it at its edge. Within each line the growing children share the room it
///   leaves, and `justification` and `alignment` place the children as they place a row's
///   that does not wrap, `stretch` offering each child its line's height. The children's
///   `shrink` does not lay out, as a line holds what fits. Offered fewer rows than its
///   lines take, the row takes the rows it is offered and the lines that do not fit are
///   cut at its edge. Offered none, it answers with its lines when each is as short as its
///   children can be, so a column short of space squeezes it no sooner than it would a
///   stack of those lines. A column ignores `wraps`: the reference styles it on rows only.
/// - A column in a row given fewer rows than its children take marks the cut with `…`
///   (`~` in ASCII) after the text of its last row that has text, as `_CutMark` draws it.
///
/// - A column that is the pane of a split takes the pane's height as one given a height
///   does, and is taller where its children need more, which the pane scrolls.
///
/// A kind's `Slot` goes in `content`, so the children the node tree describes are the
/// kind's own.
package struct KindStack<Content: View>: View {
  private let axis: Axis
  private let alignment: Alignment?
  private let justification: Justification?
  private let spacing: Spacing?
  private let wraps: Bool
  private let content: Content

  package var body: some View {
    EnvironmentReader { environment in
      let line = environment.stacksRows && axis == .horizontal ? stacked : self
      line.marked(line.stack(given: environment), given: environment)
        .environment(\.kindStackContext, line.context)
        .environment(\._stackAxis, line.axis)
    }
  }

  /// This row as a column, its children against the right edge.
  private var stacked: Self {
    Self(
      .vertical, spacing: nil, alignment: .end, justification: nil, wraps: false,
      content: content)
  }

  /// What the stack tells the children it holds of how it lays them out.
  private var context: KindStackContext {
    switch axis {
    case .horizontal: .row(stretches: alignment == .stretch)
    case .vertical: .column
    }
  }

  /// Where a child sits across the axis.
  private var crossAlignment: FlexAlignment {
    switch alignment {
    case .center: .center
    case .end: .end
    case .baseline, .start, .stretch: .start
    case nil: axis == .horizontal ? .center : .start
    }
  }

  private var crossAxis: Axis {
    axis == .horizontal ? .vertical : .horizontal
  }

  /// A stack along `axis` of `content`, `alignment` across it.
  package init(
    _ axis: Axis,
    spacing: Spacing?,
    alignment: Alignment?,
    justification: Justification?,
    wraps: Bool,
    content: Content
  ) {
    self.axis = axis
    self.spacing = spacing
    self.alignment = alignment
    self.justification = justification
    self.wraps = wraps
    self.content = content
  }

  private func stack(given environment: EnvironmentValues) -> some View {
    StackLayout(
      axis: axis,
      gap: gap(along: axis),
      lineGap: wraps && axis == .horizontal ? gap(along: crossAxis) : nil,
      alignment: crossAlignment,
      stretches: alignment == .stretch,
      justification: justification?.shared,
      fill: fill(given: environment)
    ) {
      content
    }
  }

  /// `stack`, with the mark of a cut at the end of its last row when it is a column in a
  /// row.
  @ViewBuilder
  private func marked(_ stack: some View, given environment: EnvironmentValues)
    -> some View
  {
    if axis == .vertical, case .row = environment.kindStackContext {
      _CutMarkLayout {
        stack
        _CutMark()
      }
    } else {
      stack
    }
  }

  /// The extent the stack takes along its axis: a column takes at least its own least
  /// height, and the height it is offered when it grows in a column or a row stretches it.
  private func fill(given environment: EnvironmentValues) -> StackLayout.Fill {
    guard axis == .vertical else {
      return .content
    }
    let props = environment.commonProps
    switch environment.kindStackContext {
    case .column where (props.grow ?? 0) > 0, .row(stretches: true):
      return .given
    case .pane:
      return .pane
    case .column, .row, nil:
      switch props.minHeight {
      case .fraction(let fraction): return .leastFraction(fraction)
      case .characters(let count), .lines(let count): return .least(max(count, 0))
      case nil: return .content
      }
    }
  }

  private func gap(along axis: Axis) -> Int {
    (spacing ?? Spacing.none).cells(along: axis)
  }
}

/// How the row or the column nearest above a view lays it out.
///
/// A stack sets it for the views it holds, and a fallback box sets it back to none for its
/// content, so it reaches a kind's own children. A plain Tessera view directly in a stack,
/// such as a `ZStack` or Tessera's `frame`, passes it on to the views it holds.
enum KindStackContext: Hashable {
  /// The view is in a column.
  case column
  /// The view is a pane of a split, which offers it the pane's height, and scrolls what
  /// is taller.
  case pane
  /// The view is in a row, which offers it the row's height when it `stretches`.
  case row(stretches: Bool)
}

private enum KindStackContextKey: EnvironmentKey {
  static let defaultValue: KindStackContext? = nil
}

extension EnvironmentValues {
  /// How the row or the column nearest above the view lays it out, `nil` outside one.
  var kindStackContext: KindStackContext? {
    get { self[KindStackContextKey.self] }
    set { self[KindStackContextKey.self] = newValue }
  }
}

/// A column and the mark of a cut: its second child, laid over the whole column when its
/// first child takes more rows than the column is given, and given no room otherwise.
///
/// The mark is a layer over the column's own bounds, so its frame overlaps the column's by
/// contract; the harness's `siblings-disjoint` check lists this layout as an overlay. An
/// uncut column gives the mark no cells and a zero-size clip, so it shows nothing and
/// raises no clip warning.
private struct _CutMarkLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews[0].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews[0].place(at: bounds.origin, proposal: proposal)
    let natural = subviews[0].sizeThatFits(
      ProposedSize(width: bounds.size.columns, height: nil))
    if natural.rows > bounds.size.rows && !bounds.isEmpty {
      subviews[1].place(
        at: bounds.origin,
        proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows),
        clip: bounds
      )
    } else {
      subviews[1].place(
        at: bounds.origin,
        proposal: ProposedSize(width: 0, height: 0),
        clip: Rect(origin: bounds.origin, size: TerminalSize(columns: 0, rows: 0))
      )
    }
  }
}

/// The mark of a cut column, drawn over what the column drew: the ellipsis (`~` in the
/// ASCII charset) right after the text of the last row that has text, as `Text` marks a
/// cut. When that text fills the row, the mark replaces its last grapheme, and a wide
/// grapheme at the cut gives up both its cells to it. It takes the style of the cell it
/// follows and is never drawn alone in a gap row. It reads the cells of the column's bounds
/// as they stand, so glyphs drawn behind the column count as its text, and a cut column
/// inside another cut column draws a mark of its own beside the outer one's.
private struct _CutMark: Equatable, LeafView {
  private static func isText(_ cell: Cell) -> Bool {
    switch cell.content {
    case .grapheme(let grapheme):
      return grapheme.contains { !$0.isWhitespace }
    case .blank, .continuation, .raw:
      return false
    }
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    for row in stride(from: size.rows - 1, through: 0, by: -1) {
      guard
        let column = (0..<size.columns).last(where: {
          region.cell(at: TerminalPosition(column: $0, row: row)).map(Self.isText)
            ?? false
        })
      else {
        continue
      }
      let last = region.cell(at: TerminalPosition(column: column, row: row))
      let after = column + (last?.width ?? 1)
      var style = last?.style ?? Style()
      // The mark is text: it ends no fill.
      style.fillEnd = nil
      region.write(
        environment.charset == .ascii ? "~" : "…",
        at: TerminalPosition(column: after < size.columns ? after : column, row: row),
        style: style
      )
      return
    }
  }
}

private enum StacksRowsKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether the rows of this subtree lay their children out as columns, as a footer too
  /// narrow for its buttons in a row asks.
  var stacksRows: Bool {
    get { self[StacksRowsKey.self] }
    set { self[StacksRowsKey.self] = newValue }
  }
}
