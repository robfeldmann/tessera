import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A strip of segments along an edge, usually in the dock (`status`).
///
/// Two rows: a rule in `border`, then the segments. Children keep their order within a
/// group: each goes in the left group, except a `Seg` whose side is `SegSide.right`, which
/// goes in the right group at the last column; the cells between the groups are the gap. The
/// strip fills the row's cells with the page's background unless it is transparent.
///
/// The row fits its segments to its width in four steps. Each segment counts its natural
/// width, or, when that is less, its `minWidth` of text and what surrounds the text:
/// padding, icon and children. While the counted widths exceed the row, the segment with
/// the lowest priority drops, and on a tie the later of the two groups' segments
/// interleaved from their edges inward (left 1st, right 1st, left 2nd, ...). If the
/// survivors' natural widths still exceed the row, those with a `minWidth` give up the
/// overflow in the order they would drop, each down to its `minWidth` of text at most, and
/// the last segment standing truncates to the row. The gap takes what is left. A child that
/// is not a `Seg` never drops or shrinks, and is measured at its natural width, except a view
/// that fits itself to the room it is given, as a ``KeyLegend`` does by dropping entries,
/// which is measured at the row's width and so takes no more than the row.
///
/// The strip stays visible whatever it drops, so it declares the key of every enabled
/// button its segments hold: the key of a button in a segment that dropped is not drawn,
/// the key legend lists it, and pressing it sends the button's own `click`.
@_spi(Kinds) public struct Status<Content: View>: InteractiveKind {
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

  private let content: Content

  public var body: some View {
    EnvironmentReader { environment in
      VStack(spacing: 0) {
        Divider().style(environment.styleRoles[.border])
        if isTransparent {
          StatusRow { Slot(content) }
        } else if let fill {
          let style = fill.style(in: environment.styleRoles)
          StatusRow { Slot(content) }
            .style(style)
            .background { StatusFill(style: style) }
        } else {
          StatusRow { Slot(content) }
            .background { StatusFill() }
        }
      }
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
}

// MARK: - Interaction

extension Status {
  /// The key of each enabled button the segments hold, whether or not the strip still
  /// draws it; the key legend leaves out the ones a button draws itself.
  package var keyBindings: [KeyDeclaration] {
    ButtonEntry.keyBindings(of: ButtonEntry.entries(in: content))
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    ButtonEntry.press(event, in: ButtonEntry.entries(in: content))
  }
}

/// The row of a strip: its left group, a gap, then its right group.
///
/// A `Seg` goes in the group its side names, a child that is not a `Seg` in the left group
/// where it stands, and the widths are ``PriorityFit``'s with the gap as its one growing
/// spacer. A segment's priority ranks among its siblings' (the lowest drops first), and its
/// place in its group sets the rank that breaks a tie.
private struct StatusRowLayout: Layout, Equatable {
  /// What the row lays out: the children in drawing order, each with its subview's index or
  /// nil for the gap, and the fit of their widths.
  private struct Fit {
    var order: [Int?]
    var widths: [Int?]
    var total: Int
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let fit = resolve(proposal, subviews: subviews)
    var rows = 1
    for (index, width) in zip(fit.order, fit.widths) {
      if let index, let width {
        rows = max(
          rows,
          subviews[index].sizeThatFits(
            ProposedSize(width: width, height: proposal.height)
          )
          .rows)
      }
    }
    return TerminalSize(columns: proposal.width ?? fit.total, rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let fit = resolve(
      ProposedSize(width: bounds.size.columns, height: proposal.height),
      subviews: subviews)
    var column = bounds.origin.column
    for (index, width) in zip(fit.order, fit.widths) {
      guard let width else {
        continue
      }
      if let index {
        subviews[index].place(
          at: TerminalPosition(column: column, row: bounds.origin.row),
          proposal: ProposedSize(width: width, height: proposal.height)
        )
      }
      column += width
    }
  }

  private func resolve(_ proposal: ProposedSize, subviews: Subviews) -> Fit {
    let fits = subviews.map { $0[SegFitKey.self] }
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
    let result = PriorityFit.resolve(items, spacing: 0, available: proposal.width)
    return Fit(order: order, widths: result.widths, total: result.total)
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

  var body: some View {
    StatusRowLayout {
      content
    }
  }

  init(@ViewBuilder content: () -> Content) {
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
    TerminalSize(columns: proposal.width ?? 0, rows: 1)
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
