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

/// The layout value of content that stands in the whole room of a box that yields its edge,
/// as content with cards of its own does.
package enum _StandsUnboxedKey: LayoutValueKey {
  package static var defaultValue: Bool { false }
}

/// Lays out a box's six children, in the order its body lists them: the ring, the gap in
/// the ring for the leading title, the content, the leading title, the gap for the trailing
/// title, and the trailing title.
private struct _BoxLayout: Equatable, Layout {
  /// The columns the content of a box with no ring stands in from the box's left side.
  private static let indent = 2

  /// The columns of padding inside each side of the ring.
  let padding: Int
  let hasRing: Bool
  /// Without a ring, whether the content takes the whole room: no title row and no indent.
  let isFrameless: Bool
  /// Whether content that asks to stand without the box has the room as in a frameless one.
  let yieldsEdge: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == 6 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let isFrameless = isFrameless(around: subviews[2])
    guard hasRing, !isFrameless else {
      return ringlessSize(
        proposal, isFrameless: isFrameless, title: subviews[3], content: subviews[2])
    }
    let inset = 2 + 2 * padding
    let content = subviews[2].sizeThatFits(proposal.inset(columns: inset, rows: 2))
    let titles = _BoxTitleRuns(
      columns: proposal.width, rows: proposal.height,
      leading: subviews[3], trailing: subviews[5]
    )
    // The ring and its padding measure at least their own size, but never past an offer
    // that leaves them less: the box then draws what fits. Offered 0 columns, it answers with
    // its least width.
    let columns = _ringColumns(
      proposal: proposal.width, ideal: max(content.columns + inset, titles.width))
    let rows = _ringExtent(proposal: proposal.height, ideal: content.rows + 2)
    return TerminalSize(
      columns: proposal.width.map { $0 > 0 ? min(columns, $0) : columns } ?? columns,
      rows: proposal.height.map { min(rows, max($0, 0)) } ?? rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 6 else {
      return
    }
    let isFrameless = isFrameless(around: subviews[2])
    guard hasRing, !isFrameless else {
      placeRingless(
        in: bounds, proposal: proposal, isFrameless: isFrameless, subviews)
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
      proposal: proposal.placed(in: bounds.size)
        .inset(columns: 2 + 2 * padding, rows: 2),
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
  }

  private func isFrameless(around content: Subviews.Element) -> Bool {
    isFrameless || yieldsEdge && content[_StandsUnboxedKey.self]
  }

  /// The title's row over the content, which has the columns past its indent.
  private func ringlessSize(
    _ proposal: ProposedSize, isFrameless: Bool, title: Subviews.Element,
    content: Subviews.Element
  ) -> TerminalSize {
    // A view offered no columns is not measured: many measure a least width whatever they
    // are offered, and this one draws nothing.
    guard proposal.width != 0 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let indent = isFrameless ? 0 : Self.indent
    let titleRows = isFrameless ? 0 : 1
    let body = content.sizeThatFits(proposal.inset(columns: indent, rows: titleRows))
    let columns =
      proposal.width
      ?? max(
        isFrameless ? 0 : title.sizeThatFits(ProposedSize(width: nil, height: 1)).columns,
        body.columns + indent)
    let rows = titleRows + body.rows
    return TerminalSize(
      columns: columns, rows: proposal.height.map { min(rows, max($0, 0)) } ?? rows)
  }

  private func placeRingless(
    in bounds: Rect, proposal: ProposedSize, isFrameless: Bool, _ subviews: Subviews
  ) {
    let origin = bounds.origin
    for index in isFrameless ? [0, 1, 3, 4, 5] : [0, 1, 4, 5] {
      subviews[index].place(
        at: origin, proposal: ProposedSize(width: 0, height: 0), clip: emptyRect)
    }
    let columns = bounds.size.columns
    let indent = isFrameless ? 0 : Self.indent
    let titleRows = isFrameless ? 0 : 1
    if !isFrameless {
      subviews[3].place(at: origin, proposal: ProposedSize(width: columns, height: 1))
    }
    let interior = Rect(
      column: origin.column + indent, row: origin.row + titleRows,
      columns: max(columns - indent, 0), rows: max(bounds.size.rows - titleRows, 0))
    subviews[2].place(
      at: interior.origin,
      proposal: proposal.placed(in: bounds.size)
        .inset(columns: indent, rows: titleRows),
      clip: interior)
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
/// While a view in the box has focus, and no box between the two, the ring draws in the
/// `accent` role and the title in the `focus` role, at the border's own weight: focus
/// within. A ring drawn in a role other than `border`, as a selected card's is, keeps that
/// role.
///
/// A `ScrollView` in the box, or a list or table set to
/// `scrollIndicatorPlacement(.border)`, draws the thumb of its vertical indicator on the
/// box's right edge, on the rows beside its viewport between
/// the corners, while its content overflows.
public struct Box<Title: View, Content: View>: View, _ScrollEdgeHost, _FocusRingHost {
  private let border: BorderStyle
  private let content: Content
  package var edgeRide: (() -> _ScrollEdgeRide?)?
  package private(set) var hasEdge = true
  private var isFocused = false
  private var isFrameless = false
  private var yieldsEdge = false
  private var padding = 1
  private var ringStyle: Style?
  private var trailingTitle = AnyView(EmptyView())
  private let title: Title

  /// Only a ring the `border` role draws is tinted by focus within.
  package var takesFocusWithinTint: Bool { ringStyle == nil }

  public var body: some View {
    let layout = _BoxLayout(
      padding: padding, hasRing: hasEdge, isFrameless: isFrameless, yieldsEdge: yieldsEdge
    )
    // Each slot is one subview whatever it holds: a title that is empty or a list would
    // otherwise give the layout none or several. One view keeps the slot's whole region.
    return layout {
      _BorderRing(
        style: border, lineStyle: ringStyle, isFocused: isFocused, followsHost: true,
        edge: edgeRide)
      _BoxGap()
      _Stacked {
        content
      }
      _Heading {
        _Clamped {
          EnvironmentReader { environment in
            _StyleModifier(
              content: _StyleModifier(
                content: title.lineLimit(1).truncationMode(.tail),
                edit: hasEdge ? .attribute(.bold, true) : .merge(Style())),
              edit: hasEdge
                ? .ringTitle(environment.styleRoles[.primary]) : .merge(Style()))
          }
        }
      }
      _BoxGap()
      _Heading {
        _Clamped {
          trailingTitle
            .lineLimit(1)
            .truncationMode(.tail)
        }
      }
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

  package init(border: BorderStyle, content: Content, titleView: Title) {
    self.border = border
    self.content = content
    title = titleView
  }

  package func edgeInset(columns: Int, surfaceColumns: Int) -> Int {
    1 + padding
  }

  /// Draws the ring as a focused one: in the `accent` role, bold, in the heavy set when the border is
  /// light or rounded.
  package func focused(_ isFocused: Bool = true) -> Self {
    var box = self
    box.isFocused = isFocused
    return box
  }

  /// Draws the ring in `style` where the `border` role would draw it, an empty `Style()`
  /// as the terminal's own style; `nil` leaves it to the role. A focused ring keeps the
  /// `accent` role whatever `style` is.
  package func ringStyle(_ style: Style?) -> Self {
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

  /// Takes the ring away: the leading title is the first row, over the box's whole width
  /// and in the style around the box, the content stands under it, two cells in, and there
  /// is no trailing title.
  ///
  /// What the box holds is the same with the ring and without it, so it keeps its state
  /// and its focus as the ring comes and goes. Without it, what the box holds belongs to
  /// the ring around the box.
  package func ringless(_ isRingless: Bool = true) -> Self {
    var box = self
    box.hasEdge = !isRingless
    return box
  }

  /// Takes the box away altogether: no ring, no title, and the content has the whole room.
  ///
  /// As with ``ringless(_:)``, what the box holds is the same either way, so it keeps its
  /// state and its focus as the frame comes and goes.
  package func frameless(_ isFrameless: Bool = true) -> Self {
    var box = self
    box.isFrameless = isFrameless
    box.hasEdge = !isFrameless
    return box
  }

  /// Has the box go, as with ``frameless(_:)``, while its content gives
  /// ``_StandsUnboxedKey``.
  package func yieldingEdge() -> Self {
    var box = self
    box.yieldsEdge = true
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

extension Box where Title == EmptyView {
  /// Creates a box around `content` with no title.
  public init(
    border: BorderStyle = .rounded,
    @ViewBuilder content: () -> Content
  ) {
    self.init(border: border, content: content(), titleView: EmptyView())
  }
}

/// A title of a box's top edge, read before the box's content.
private struct _Heading<Content: View>: View, _LeadingWordsView {
  let content: Content

  var body: some View { content }

  init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }
}
