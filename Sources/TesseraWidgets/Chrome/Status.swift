import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A row of short facts that runs along an edge of the window, most often in the dock
/// (`status`).
///
/// It is two rows tall: a `border` line, and under it the segments. They form a group at
/// each end, with whatever room is left between the two. A ``StatusItem`` on `SegSide.right`
/// belongs to the group that ends at the last column, and every other child to the one that
/// starts at the first, each group in the order written. Unless it is transparent, the
/// segment row is painted with the page's background.
///
/// When the row is too narrow, segments make room as follows. First each is measured: as
/// wide as it wants to be, or, if smaller, its `minWidth` of text plus the padding, icon
/// and children around the text. If those measures add up to more than the row, segments
/// are removed one at a time, the lowest priority first. Between equals, the two groups are
/// counted alternately from the outer edges toward the middle (outermost on the left,
/// outermost on the right, the next on the left, and so on), and the one counted last goes
/// first. If what remains still does not fit at full width, the segments that set a
/// `minWidth` are shortened, in that same order and never below that much text, and a sole
/// survivor is cut to the row. Any spare cells form the gap. A child other than a ``StatusItem``
/// keeps its natural width and is never removed; the exception is a view that adapts to its
/// space, such as a ``KeyLegend``, which is offered the width of the row and therefore
/// stays within it.
///
/// With `stacking()`, a strip whose segments are wider together than the row removes and
/// shortens nothing. Instead each segment takes a line, left group first, starting at the
/// left edge and truncated at the row's width. The dividing line goes away to make room, so
/// a strip of two segments is two rows high either way. While everything fits on one row,
/// stacking changes nothing.
///
/// Dropping a segment does not disable it: the strip binds the keys of all enabled buttons
/// in its segments. When such a button's segment is gone, the key still works and sends
/// that button's `click`, and the key legend names it.
@_spi(Kinds) public struct Status<Content: View>: _DockView, InteractiveKind {
  package static var role: String { "status" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [KindProp("transparent", \.isTransparent)]
  }

  /// Whether the strip has no fill, so it shows what is behind it.
  public var isTransparent = false

  /// The fill of the segment row in place of the page's background, which its segments
  /// draw on, as a ``Confirm`` fills its row in its tone.
  private var fill: RoleFill?

  /// Whether the segments take a row each, in place of the rule, when they do not fit one.
  private var stacks = false

  private let content: Content

  public var body: some View {
    EnvironmentReader { environment in
      StatusLayout(stacks: stacks) {
        StatusRule().style(environment.styleRoles[.border])
        if isTransparent {
          StatusRow(stacks: stacks) { Slot(content) }
        } else if let fill {
          let style = fill.style(in: environment.styleRoles)
          StatusRow(stacks: stacks) { Slot(content) }
            .style(style)
            .background { StatusFill(style: style) }
        } else {
          StatusRow(stacks: stacks) { Slot(content) }
            .background { StatusFill() }
        }
      }
      .environment(\._stackAxis, .vertical)
    }
  }

  /// A strip of `content`.
  public init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  /// This strip with no fill, so it shows what is behind it.
  public func transparent(_ transparent: Bool = true) -> Self {
    setting(\.isTransparent, transparent)
  }

  /// This strip with its segment row in `fill`, under segments that draw on it.
  package func filled(_ fill: RoleFill) -> Self {
    setting(\.fill, fill)
  }

  /// This strip giving each segment a row of its own, in place of the rule, when the
  /// segments do not fit one row.
  package func stacking(_ stacks: Bool = true) -> Self {
    setting(\.stacks, stacks)
  }
}

// MARK: - Interaction

extension Status {
  /// The key of each enabled button the segments hold, whether or not the strip still
  /// draws it; the key legend leaves out the ones a button draws itself.
  package var keyBindings: [KeyDeclaration] {
    ButtonEntry.keyBindings(of: ButtonEntry.entries(in: content))
  }

  package var ownedKeys: [KeyPattern] {
    ButtonEntry.ownedKeys(of: ButtonEntry.entries(in: content))
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    ButtonEntry.press(event, in: ButtonEntry.entries(in: content))
  }
}

/// The row of a strip: its left group, a gap, then its right group.
///
/// A `StatusItem` goes in the group its side names, a child that is not a `StatusItem` in the left group
/// where it stands, and the widths are ``PriorityFit``'s with the gap as its one growing
/// spacer. A segment's priority ranks among its siblings' (the lowest drops first), and its
/// place in its group sets the rank that breaks a tie.
private struct StatusRowLayout: Layout, Equatable {
  /// What the row lays out: the children in drawing order, each with its subview's index or
  /// nil for the gap, and the fit of their widths. A stacked fit has no gap, and each child
  /// on a row of its own.
  private struct Fit {
    var order: [Int?]
    var widths: [Int?]
    var total: Int
    var isStacked = false
  }

  /// Whether the children take a row each when their natural widths exceed the row.
  var stacks = false

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let fit = resolve(proposal, subviews: subviews)
    let heights = zip(fit.order, fit.widths).compactMap { index, width -> Int? in
      guard let index, let width else {
        return nil
      }
      return subviews[index].sizeThatFits(
        ProposedSize(width: width, height: fit.isStacked ? nil : proposal.height)
      ).rows
    }
    let rows = fit.isStacked ? heights.reduce(0, +) : max(heights.max() ?? 1, 1)
    return TerminalSize(columns: proposal.width ?? fit.total, rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let fit = resolve(
      ProposedSize(width: bounds.size.columns, height: proposal.height),
      subviews: subviews)
    var column = bounds.origin.column
    var row = bounds.origin.row
    for (index, width) in zip(fit.order, fit.widths) {
      guard let width else {
        continue
      }
      if let index {
        let proposal = ProposedSize(
          width: width, height: fit.isStacked ? nil : proposal.height)
        subviews[index].place(
          at: TerminalPosition(column: column, row: row), proposal: proposal)
        if fit.isStacked {
          row += subviews[index].sizeThatFits(proposal).rows
        }
      }
      if !fit.isStacked {
        column += width
      }
    }
  }

  private func resolve(_ proposal: ProposedSize, subviews: Subviews) -> Fit {
    let fits = subviews.map { $0[StatusItemFitKey.self] }
    let left = subviews.indices.filter { fits[$0]?.side != .right }
    let right = subviews.indices.filter { fits[$0]?.side == .right }
    let order: [Int?] = left + [nil] + right
    let priorities = Set(fits.compactMap { $0.map { $0.priority ?? 0 } }).sorted()
    let ideal = ProposedSize(width: nil, height: proposal.height)
    var leftDistance = 0
    var rightDistance = right.count { fits[$0] != nil }
    var items: [PriorityFitItem] = []
    for position in order {
      guard let position else {
        items.append(PriorityFitItem(width: 0, rank: 0, growth: 1, role: .spacer))
        continue
      }
      guard let fit = fits[position] else {
        let measure = subviews[position][FitsRoomKey.self] ? proposal : ideal
        items.append(
          PriorityFitItem(
            width: subviews[position].sizeThatFits(measure).columns, rank: 0,
            role: .spacer)
        )
        continue
      }
      let width = subviews[position].sizeThatFits(ideal).columns
      let rank: Int
      if fit.side == .right {
        rightDistance -= 1
        rank = 2 * rightDistance + 1
      } else {
        rank = 2 * leftDistance
        leftDistance += 1
      }
      items.append(
        PriorityFitItem(
          width: width,
          least: fit.least?.cells(of: proposal.width).map { $0 + width - fit.textWidth },
          priority: priorities.firstIndex(of: fit.priority ?? 0) ?? 0,
          rank: rank
        ))
    }
    if stacks, let available = proposal.width,
      items.reduce(0, { $0 + $1.width }) > available
    {
      let stacked = zip(order, items).filter { $0.0 != nil }
      return Fit(
        order: stacked.map(\.0), widths: stacked.map { min($0.1.width, available) },
        total: available, isStacked: true)
    }
    let result = PriorityFit.resolve(items, spacing: 0, available: proposal.width)
    return Fit(order: order, widths: result.widths, total: result.total)
  }
}

/// A strip's rule: a ``Divider`` that takes no row when it is offered none.
private struct StatusRule: Equatable, LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1, rows: min(proposal.height ?? 1, 1))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    guard region.bounds.size.rows > 0 else {
      return
    }
    let line = environment.charset == .ascii ? "-" : "─"
    region.write(
      String(repeating: line, count: max(region.bounds.size.columns, 0)),
      at: TerminalPosition(column: 0, row: 0), style: environment.defaultStyle)
  }
}

extension StatusRule: DescribedView {
  package var viewDescription: ViewDescription {
    ViewDescription(role: "rule")
  }
}

/// A strip's rule above its row of segments, or, when a stacking strip's segments take
/// several rows, the rows alone: the rule gives up its row to them.
private struct StatusLayout: Layout, Equatable {
  var stacks: Bool

  /// The segment row's height offer and its size at `width`: nil, its natural height, unless
  /// that is more rows than the offered height leaves it, which are those after the rule, or
  /// all of them for a row that stacks in the rule's place.
  private func fitRow(
    width: Int?, height: Int?, subviews: Subviews
  ) -> (offer: ProposedSize, size: TerminalSize, stacked: Bool) {
    var offer = ProposedSize(width: width, height: nil)
    var size = subviews[1].sizeThatFits(offer)
    let stacked = stacks && size.rows > 1
    if let height, size.rows > (stacked ? height : height - 1) {
      offer = ProposedSize(width: width, height: max(stacked ? height : height - 1, 1))
      size = subviews[1].sizeThatFits(offer)
    }
    return (offer, size, stacked)
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let row = fitRow(width: proposal.width, height: proposal.height, subviews: subviews)
    return TerminalSize(
      columns: row.size.columns, rows: row.stacked ? row.size.rows : row.size.rows + 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let width = bounds.size.columns
    let row = fitRow(width: width, height: proposal.height, subviews: subviews)
    if row.stacked {
      subviews[0].place(
        at: bounds.origin, proposal: ProposedSize(width: width, height: 0))
      subviews[1].place(at: bounds.origin, proposal: row.offer)
    } else {
      subviews[0].place(
        at: bounds.origin, proposal: ProposedSize(width: width, height: 1))
      subviews[1].place(
        at: TerminalPosition(column: bounds.origin.column, row: bounds.origin.row + 1),
        proposal: row.offer)
    }
  }
}

/// Whether a view fits itself to the room it is given, so a strip measures it at the width of
/// its row rather than at its natural width, which would count more cells than the row has
/// and drop every segment beside it.
enum FitsRoomKey: LayoutValueKey {
  static let defaultValue = false
}

/// The row of a strip with `content` in it.
private struct StatusRow<Content: View>: View {
  let content: Content
  let stacks: Bool

  var body: some View {
    StatusRowLayout(stacks: stacks) {
      content
    }
  }

  init(stacks: Bool, @ViewBuilder content: () -> Content) {
    self.stacks = stacks
    self.content = content()
  }
}

/// A strip's fill: blank cells in `style`, the page's background unless the strip has a
/// fill, over what is behind the strip.
private struct StatusFill: Equatable, LeafView {
  var style = Style()

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let blank = String(repeating: " ", count: max(region.bounds.size.columns, 0))
    for row in 0..<region.bounds.size.rows {
      region.write(blank, at: TerminalPosition(column: 0, row: row), style: style)
    }
  }
}
