import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Blank cells that cut a gap in the ring for the title to sit in.
private struct _BoxGap: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: min(proposal.height ?? 1, 1))
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(
      String(repeating: " ", count: max(region.bounds.size.columns, 0)),
      at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle
    )
  }
}

/// The cells of the ring's right edge between its corners, on which a scroll view inside
/// the box draws the thumb of its indicator through the box's rider.
private struct _BoxEdge: Equatable, LeafView {
  typealias Body = Never

  let rider: () -> (any _ScrollEdgeRider)?

  static func == (lhs: Self, rhs: Self) -> Bool {
    true
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(
      columns: min(max(proposal.width ?? 1, 0), 1), rows: max(proposal.height ?? 0, 0))
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    rider()?.drawEdge(in: &region, environment: environment)
  }
}

/// The cells the ring takes from the top edge for a title at one end: the corner, a rule
/// cell, and the space between the title and the rest of the ring.
private let _boxTitleChrome = 6

/// The cells the top edge keeps between a title at each end: a space, a rule cell, and a
/// space.
private let _boxTitleGap = 3

private let emptyRect = Rect(column: 0, row: 0, columns: 0, rows: 0)

/// The widths of the titles a box shows in its top edge.
private struct _BoxTitleRuns: Equatable {
  /// The cells of the leading title, zero when none shows.
  let leading: Int
  /// The cells of the trailing title, zero when none shows.
  let trailing: Int

  /// The width a box needs to show both titles.
  var width: Int {
    switch (leading > 0, trailing > 0) {
    case (true, true): leading + trailing + _boxTitleChrome + _boxTitleGap
    case (true, false): leading + _boxTitleChrome
    case (false, true): trailing + _boxTitleChrome
    case (false, false): 0
    }
  }

  /// The widths for a box `columns` wide (any width when nil) and `rows` tall.
  ///
  /// The leading title shows whole, or truncated to the run the ring leaves it; a run too
  /// short for a character and the mark drops it. The trailing title shows whole or not at
  /// all, and only when it fits beside the leading one, so it is the first to go: a box
  /// with a leading title reserves its gap whether or not the title shows.
  init(
    columns: Int?,
    rows: Int?,
    leading: Subviews.Element,
    trailing: Subviews.Element
  ) {
    guard rows.map({ $0 >= 2 }) ?? true else {
      self.leading = 0
      self.trailing = 0
      return
    }
    let oneRow = ProposedSize(width: nil, height: 1)
    let run = columns.map { max($0 - _boxTitleChrome, 0) }
    let leadingShown: Int
    if let run {
      let truncated = leading.sizeThatFits(oneRow).columns > run
      leadingShown =
        truncated && run < 2
        ? 0
        : min(leading.sizeThatFits(ProposedSize(width: run, height: 1)).columns, run)
    } else {
      leadingShown = leading.sizeThatFits(oneRow).columns
    }
    let trailingIdeal = trailing.sizeThatFits(oneRow).columns
    let hasLeading = leading.sizeThatFits(oneRow).columns > 0
    let needed =
      leadingShown + trailingIdeal
      + (hasLeading ? _boxTitleChrome + _boxTitleGap : _boxTitleChrome)
    self.leading = leadingShown
    self.trailing = columns.map { $0 >= needed } ?? true ? trailingIdeal : 0
  }
}

/// Lays out a box's seven children, in the order its body lists them: the ring, the gap in
/// the ring for the leading title, the content, the leading title, the gap for the trailing
/// title, the trailing title, and the right edge a scroll view's thumb rides.
private struct _BoxLayout: Equatable, Layout {
  /// The columns of padding inside each side of the ring.
  let padding: Int

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == 7 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let inset = 2 + 2 * padding
    let content = subviews[2].sizeThatFits(
      ProposedSize(
        width: proposal.width.map { max($0 - inset, 0) },
        height: proposal.height.map { max($0 - 2, 0) }
      )
    )
    let titles = _BoxTitleRuns(
      columns: proposal.width, rows: proposal.height,
      leading: subviews[3], trailing: subviews[5]
    )
    // The ring and its padding measure at least their own size, but never past an offer
    // that leaves them less: the box then draws what fits.
    let columns = _ringExtent(
      proposal: proposal.width, ideal: max(content.columns + inset, titles.width))
    let rows = _ringExtent(proposal: proposal.height, ideal: content.rows + 2)
    return TerminalSize(
      columns: proposal.width.map { min(columns, max($0, 0)) } ?? columns,
      rows: proposal.height.map { min(rows, max($0, 0)) } ?? rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 7 else {
      return
    }
    let columns = bounds.size.columns
    let rows = bounds.size.rows
    let origin = bounds.origin
    subviews[0].place(
      at: origin,
      proposal: ProposedSize(width: columns, height: rows)
    )
    let interior = Rect(
      column: origin.column + 1 + padding,
      row: origin.row + 1,
      columns: max(columns - 2 - 2 * padding, 0),
      rows: max(rows - 2, 0)
    )
    subviews[2].place(
      at: interior.origin,
      proposal: ProposedSize(width: interior.size.columns, height: interior.size.rows),
      clip: interior
    )
    let titles = _BoxTitleRuns(
      columns: columns, rows: rows, leading: subviews[3], trailing: subviews[5])
    placeTitle(
      gap: subviews[1], title: subviews[3], width: titles.leading,
      column: origin.column + 3, row: origin.row
    )
    placeTitle(
      gap: subviews[4], title: subviews[5], width: titles.trailing,
      column: origin.column + columns - 3 - titles.trailing, row: origin.row
    )
    let edgeRows = columns >= 2 ? max(rows - 2, 0) : 0
    subviews[6].place(
      at: TerminalPosition(column: origin.column + columns - 1, row: origin.row + 1),
      proposal: ProposedSize(width: edgeRows > 0 ? 1 : 0, height: edgeRows)
    )
  }

  /// Places a title and the blank gap behind it, or neither when it has no width.
  private func placeTitle(
    gap: Subviews.Element, title: Subviews.Element, width: Int, column: Int, row: Int
  ) {
    guard width > 0 else {
      for subview in [gap, title] {
        subview.place(
          at: TerminalPosition(column: column, row: row),
          proposal: ProposedSize(width: 0, height: 0), clip: emptyRect)
      }
      return
    }
    gap.place(
      at: TerminalPosition(column: column - 1, row: row),
      proposal: ProposedSize(width: width + 2, height: 1)
    )
    let clip = Rect(column: column, row: row, columns: width, rows: 1)
    title.place(
      at: clip.origin, proposal: ProposedSize(width: width, height: 1), clip: clip)
  }
}

/// A ring around its content, with a column of padding inside each side, an optional title
/// at the leading end of the top edge, and an optional one at the trailing end.
///
/// A title is a view, proposed one row and the top edge's free run: the box's width less six
/// cells. The leading title draws from the third column at its measured width, on one line
/// and tail-truncated, over a bold `primary` base style that the title's own styling
/// overrides. A title that measures zero cells wide leaves the top edge unbroken, and one
/// that has no room (a box shorter than two rows, or with a run too short for a character
/// and the truncation mark) is dropped. The trailing title docks to the corner end of the
/// edge at its whole width, in the surrounding style, and is dropped when the leading title
/// and it do not both fit with a rule cell between them. A box with several children stacks
/// them top to bottom.
///
/// A scroll view in the box set to `scrollIndicatorPlacement(.border)` draws the thumb of
/// its vertical indicator on the box's right edge, between its corners, after the box's
/// content.
public struct Box<Title: View, Content: View>: View, _ScrollEdgeHost {
  private let border: BorderStyle
  private let content: Content
  package var edgeRider: (() -> (any _ScrollEdgeRider)?)?
  private var isFocused = false
  private var padding = 1
  private var ringStyle = Style()
  private var trailingTitle = AnyView(EmptyView())
  private let title: Title

  public var body: some View {
    let layout = _BoxLayout(padding: padding)
    // Each slot is one subview whatever it holds: a title that is empty or a list would
    // otherwise give the layout none or several. One view keeps the slot's whole region.
    return layout {
      _BorderRing(style: border, lineStyle: ringStyle, isFocused: isFocused)
      _BoxGap()
      _Stacked {
        content
      }
      _Clamped {
        EnvironmentReader { environment in
          title
            .lineLimit(1)
            .truncationMode(.tail)
            .bold()
            .style(environment.styleRoles[.primary])
        }
      }
      _BoxGap()
      _Clamped {
        trailingTitle
          .lineLimit(1)
          .truncationMode(.tail)
      }
      _BoxEdge(rider: edgeRider ?? { nil })
    }
  }

  /// Creates a box around `content` with a view for a title.
  public init(
    border: BorderStyle = .rounded,
    @ViewBuilder content: () -> Content,
    @ViewBuilder title: () -> Title
  ) {
    self.init(border: border, content: content(), titleView: title())
  }

  fileprivate init(border: BorderStyle, content: Content, titleView: Title) {
    self.border = border
    self.content = content
    title = titleView
  }

  /// Draws the ring as a focused one: in the `focus` role, in the heavy set when the border is
  /// light or rounded.
  package func focused(_ isFocused: Bool = true) -> Self {
    var box = self
    box.isFocused = isFocused
    return box
  }

  /// Draws the ring in `style` where the `border` role would draw it. An empty `Style()` is
  /// the role itself, and a focused ring keeps the `focus` role whatever `style` is.
  package func ringStyle(_ style: Style) -> Self {
    var box = self
    box.ringStyle = style
    return box
  }

  /// Takes the padding column inside each side of the ring away, so the content starts
  /// beside the ring.
  package func unpadded() -> Self {
    var box = self
    box.padding = 0
    return box
  }

  /// Puts a view at the trailing end of the top edge.
  package func trailingTitle<Trailing: View>(
    @ViewBuilder _ trailing: () -> Trailing
  ) -> Self {
    var box = self
    box.trailingTitle = AnyView(trailing())
    return box
  }
}

extension Box where Title == Text {
  /// Creates a box around `content` with a text title.
  public init(
    title: String,
    border: BorderStyle = .rounded,
    @ViewBuilder content: () -> Content
  ) {
    self.init(border: border, content: content(), titleView: Text(title))
  }
}

extension Box where Title == EmptyView {
  /// Creates a box around `content` with no title.
  public init(
    border: BorderStyle = .rounded,
    @ViewBuilder content: () -> Content
  ) {
    self.init(border: border, content: content(), titleView: EmptyView())
  }
}
