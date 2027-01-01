import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A row of short facts that runs along an edge of the window, most often in the dock
/// (`status`).
///
/// It is two rows tall: a `border` line, and under it the segments, in the order written. A
/// `Spacer` divides them into a group at each end, with whatever room is left between the two:
///
/// ```swift
/// Status {
///   StatusItem("main", icon: .branch)
///   Spacer()
///   StatusItem("3 running").tone(.info).layoutPriority(1)
/// }
/// ```
///
/// Without a `Spacer` every segment starts from the first column, and more than one shares
/// the spare room between them. Unless it is transparent, the segment row is painted with
/// the page's background. A strip with nothing to show keeps its two rows, so that the page
/// above does not move when its segments come and go.
///
/// When the row is too narrow, segments make room as follows. First each is measured: as
/// wide as it wants to be, or, if smaller, its `minWidth` of text plus the padding, icon
/// and children around the text. If those measures add up to more than the row, segments
/// are removed one at a time, the lowest `layoutPriority` first. Between equals, the two
/// groups are counted alternately from the outer edges toward the middle (outermost on the
/// left, outermost on the right, the next on the left, and so on), and the one counted last
/// goes first. The groups are the segments before the first `Spacer` and those after it. If
/// what remains still does not fit at full width, the segments that set a `minWidth` are
/// shortened, in that same order and never below that much text, and a sole survivor is cut
/// to the row. A child other than a ``StatusItem`` keeps its natural width and is never
/// removed; the exception is a view that adapts to its space, such as a ``KeyLegend``,
/// which is offered the width of the row and therefore stays with in it.
///
/// With `stacking()`, a strip whose segments are wider together than the row removes and
/// shortens nothing. Instead each segment takes a line, in the order written, starting at
/// the left edge and truncated at the row's width. The dividing line goes away to make room,
/// so a strip of two segments is two rows high either way. While everything fits on one row,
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

/// The row of a strip: its children in the order written, whose widths are ``PriorityFit``'s
/// with each `Spacer` a growing gap.
///
/// The children before the first `Spacer` are the leading group and those after it the
/// trailing one. A segment's `layoutPriority` ranks among its siblings' (the lowest drops
/// first), and its place in its group sets the rank that breaks a tie. Any other child
/// keeps its natural width.
private struct StatusRowLayout: Layout, Equatable {
  /// What the row lays out: the width of each child, or nil for one it leaves out, and the
  /// width of them all. A stacked fit has each child on a row of its own.
  private struct Fit {
    var widths: [Int?]
    var total: Int
    var isStacked = false
  }

  /// Whether the children take a row each when their natural widths exceed the row.
  var stacks = false

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let fit = resolve(proposal, subviews: subviews)
    let rows =
      if fit.isStacked {
        stackedRows(proposal, fit: fit, subviews: subviews).reduce(0, +)
      } else {
        max(
          zip(subviews, fit.widths).compactMap { subview, width -> Int? in
            guard let width else {
              return nil
            }
            return subview.sizeThatFits(
              ProposedSize(width: width, height: proposal.height)
            ).rows
          }.max() ?? 1, 1)
      }
    return TerminalSize(columns: proposal.width ?? fit.total, rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let offer = ProposedSize(width: bounds.size.columns, height: proposal.height)
    let fit = resolve(offer, subviews: subviews)
    let rows = fit.isStacked ? stackedRows(offer, fit: fit, subviews: subviews) : []
    var column = bounds.origin.column
    var row = bounds.origin.row
    for (index, width) in zip(subviews.indices, fit.widths) {
      guard let width else {
        continue
      }
      subviews[index].place(
        at: TerminalPosition(column: column, row: row),
        proposal: ProposedSize(
          width: width, height: fit.isStacked ? rows[index] : proposal.height))
      if fit.isStacked {
        row += rows[index]
      } else {
        column += width
      }
    }
  }

  /// The rows of each child of a stacked fit. Where the offered height cannot hold them all,
  /// the later children take their rows first, each leaving a row for every child before
  /// it, and an earlier one is offered what is left.
  private func stackedRows(
    _ proposal: ProposedSize, fit: Fit, subviews: Subviews
  ) -> [Int] {
    var rows = [Int](repeating: 0, count: fit.widths.count)
    var left = proposal.height ?? .max
    for index in fit.widths.indices.reversed() {
      guard let width = fit.widths[index] else {
        continue
      }
      let room = proposal.height.map { _ in max(left - index, 1) }
      let size = subviews[index].sizeThatFits(ProposedSize(width: width, height: room))
      rows[index] = room.map { min(size.rows, $0) } ?? size.rows
      left -= rows[index]
    }
    return rows
  }

  private func resolve(_ proposal: ProposedSize, subviews: Subviews) -> Fit {
    let ideal = ProposedSize(width: nil, height: proposal.height)
    let fits = subviews.map { $0[StatusItemFitKey.self] }
    let trailingStart = subviews.firstIndex { $0._isSpacer } ?? subviews.endIndex
    var leadingDistance = 0
    var trailingDistance = fits[trailingStart...].count { $0 != nil }
    var items: [PriorityFitItem] = []
    items.reserveCapacity(subviews.count)
    for index in subviews.indices {
      let subview = subviews[index]
      guard let fit = fits[index] else {
        let measure = subview[FitsRoomKey.self] ? proposal : ideal
        items.append(
          PriorityFitItem(
            width: subview.sizeThatFits(measure).columns, rank: 0,
            growth: subview._isSpacer ? 1 : 0, role: .spacer))
        continue
      }
      let width = subview.sizeThatFits(ideal).columns
      let rank: Int
      if index < trailingStart {
        rank = 2 * leadingDistance
        leadingDistance += 1
      } else {
        trailingDistance -= 1
        rank = 2 * trailingDistance + 1
      }
      items.append(
        PriorityFitItem(
          width: width,
          least: fit.least?.cells(of: proposal.width).map { $0 + width - fit.textWidth },
          priority: subview.priority, rank: rank))
    }
    if stacks, let available = proposal.width,
      items.reduce(0, { $0 + $1.width }) > available
    {
      return Fit(
        widths: zip(subviews.indices, items).map { index, item in
          subviews[index]._isSpacer ? nil : min(item.width, available)
        }, total: available, isStacked: true)
    }
    let result = PriorityFit.resolve(items, spacing: 0, available: proposal.width)
    return Fit(widths: result.widths, total: result.total)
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
