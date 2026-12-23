import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A card above the page, centered or beside what it is anchored to, or a sheet or drawer
/// docked to an edge, with a head and a foot of buttons.
///
/// The overlay is drawn in a layer: it takes no room where it is written, and it is open
/// while it is in the tree, until a person closes it with Escape or a press outside, which
/// calls ``onClose(_:)`` once. Its children go in the card's body, which scrolls when the
/// card is too short for them. The `end` slot is drawn at the right end of the head, and
/// `foot` under a rule below the body.
///
/// An overlay with a head shows a way out. Where `end` draws nothing and no button in
/// sight shows `esc`, `esc` stands at the head's right end, and a press on it closes the
/// overlay, even where a button out of sight or a key binding takes the Escape key.
@_spi(Kinds)
public struct Overlay<Content: View, End: View, Foot: View>: KindView,
  StatefulView
{
  package static var role: String { "overlay" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("anchor", \.anchor),
      KindProp("side", \.side),
      KindProp("variant", \.variant),
      KindProp("size", \.size),
      KindProp("modal", \.isModal),
      KindProp("head", \.head),
      KindProp("icon", \.icon),
      KindProp("meta", \.meta),
    ]
  }

  /// Where the card goes in the layer.
  public var anchor: OverlayAnchor?

  /// The edge of the layer the overlay docks to.
  public var side: OverlaySide?

  /// How a docked overlay sits against its edge.
  public var variant: OverlayVariant?

  /// How large the overlay is.
  public var size: OverlaySize?

  /// Whether the overlay blocks the view under it, which it dims.
  public var isModal = false

  /// The title.
  public var head: Spans?

  /// The icon before the title.
  public var icon: IconName?

  /// Muted text after the title.
  public var meta: Spans?

  /// Whether the card is drawn where the view stands and not in a layer.
  private var isDrawnInPlace = false

  private var closed: (() -> Void)?

  package var viewState = OverlayState()

  private let content: Content

  private let end: End

  private let foot: Foot

  public var body: some View {
    if isDrawnInPlace {
      frame
    } else {
      EmptyView().layer(
        isOpen: !viewState.isClosed,
        policy: policy,
        placement: placement,
        dimsPage: isModal && !isAtCaret,
        margin: margin,
        marginMinimumColumns: marginMinimumColumns,
        clearsDock: clearsDock,
        closeEvent: { _ in _overlayClose },
        content: { frame.environment(\.rowsDrawAsFocused, isAtCaret) })
    }
  }

  /// An overlay titled `head` after `icon`, then `meta` in muted text, at `anchor` or
  /// docked to `side`, `size` wide (a docked one's width or height), holding `content` with
  /// `end` at the title row's right end and `foot` in a footer bar.
  public init(
    _ head: (any SpansConvertible)? = nil, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, anchor: OverlayAnchor? = nil,
    side: OverlaySide? = nil, variant: OverlayVariant? = nil, size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder end: () -> End,
    @ViewBuilder foot: () -> Foot
  ) {
    self.head = head?.spans
    self.icon = icon
    self.meta = meta?.spans
    self.anchor = anchor
    self.side = side
    self.variant = variant
    self.size = size
    self.content = content()
    self.end = end()
    self.foot = foot()
  }

  /// This overlay blocking the view under it, which it dims and which takes no key and no
  /// press, when `modal` is true.
  public func modal(_ modal: Bool = true) -> Self {
    setting(\.isModal, modal)
  }

  /// Calls `perform` when a person closes the overlay with Escape or a press outside, once.
  ///
  /// The overlay stops drawing at once and stays closed for as long as it is in the tree,
  /// so take it out of the tree here.
  public func onClose(_ perform: @escaping () -> Void) -> Self {
    var copy = self
    copy.closed = perform
    return copy
  }

  /// This overlay drawn where it stands in the page rather than in a layer, as a preview of
  /// the card: it takes its own room, and Escape, presses outside it and its `esc` do not
  /// close it.
  public func inPlace(_ inPlace: Bool = true) -> Self {
    var copy = self
    copy.isDrawnInPlace = inPlace
    return copy
  }
}

// MARK: - Interaction

extension Overlay {
  package var stateDescription: [String: DescriptionValue] {
    ["closed": .bool(viewState.isClosed)]
  }

  package func receive(
    _ event: DescribedEvent, state: inout OverlayState
  ) -> EventDisposition {
    guard event == _overlayClose else {
      return .ignored
    }
    if !state.isClosed {
      state.isClosed = true
      closed?()
    }
    return .handled
  }
}

/// What an ``Overlay`` keeps between frames.
package struct OverlayState: Equatable, Sendable {
  /// Whether a person closed the overlay.
  package var isClosed = false
}

/// Whether a view of an overlay takes Escape for its own action and says so, whatever has
/// focus: a button that shows `esc` in sight. A busy button, whose key no legend lists,
/// counts too; a key binding and a button scrolled out of sight do not.
private func _takesEscape(_ keys: [DeclaredKey]) -> Bool {
  keys.contains {
    !$0.requiresFocus && $0.declaration.key == KeyPattern(.escape)
      && ($0.declaration.isDrawn || !$0.declaration.isListed)
  }
}

/// The one event an overlay reports: a person closed it.
private var _overlayClose: DescribedEvent {
  DescribedEvent(name: "action", value: .string("close"))
}

/// The widest window a side sheet covers, and an inset one lies flush in.
private var _overlayNarrowColumns: Int { 60 }

/// The columns of the page a side sheet leaves in sight in a wider window.
private var _overlayPageColumns: Int { 4 }

// MARK: - Layer

extension Overlay {
  private var isAtCaret: Bool {
    guard side == nil, case .caret = anchor else {
      return false
    }
    return true
  }

  private var policy: LayerPolicy {
    if isAtCaret {
      return .companion
    }
    return isModal ? .exclusive : .shared
  }

  private var placement: LayerPlacement {
    switch side {
    case .bottom: return .screen(.bottom)
    case .left: return .screen(.leading)
    case .right: return .screen(.trailing)
    case nil: break
    }
    switch anchor {
    case .bottom: return .screen(.bottom)
    case .caret(let name): return .atCaret(anchor: name, .below)
    case .center, nil: return .screen(.center)
    case .node(let name, let side):
      return .beside(anchor: name, side == .above ? .above : .below)
    case .top: return .screen(.top)
    }
  }

  /// Whether the overlay is an inset sheet or drawer, which stands one cell clear of the
  /// window's edges while the window has the room.
  private var standsClear: Bool {
    side != nil && variant == .inset
  }

  /// An inset overlay's one cell of clearance, and the columns of the page a side sheet
  /// leaves in sight. Both are margin, so the room a layer is given already counts them.
  private var margin: EdgeInsets {
    let clear = standsClear ? 1 : 0
    var top = clear
    var bottom = clear
    if side == nil {
      switch anchor {
      case .bottom: bottom = 1
      case .top: top = 1
      default: break
      }
    }
    return EdgeInsets(
      top: top, leading: clear + (side == .right ? _overlayPageColumns : 0),
      bottom: bottom, trailing: clear + (side == .left ? _overlayPageColumns : 0))
  }

  /// The columns the window has at least for ``margin`` to apply: a narrower one has no
  /// room to stand clear in, so a side sheet covers it.
  private var marginMinimumColumns: Int {
    standsClear || side == .left || side == .right ? _overlayNarrowColumns + 1 : 0
  }

  private var clearsDock: Bool {
    side == nil ? anchor == .bottom : side == .bottom && variant == .inset
  }

  private var sizing: _OverlaySizing {
    var sizing = _OverlaySizing(columns: nil, fraction: nil, rows: .content)
    switch side {
    case nil:
      switch size {
      case .sm: sizing.columns = 40
      case .lg: sizing.columns = 90
      case .full: sizing.rows = .all
      case .md, .fraction: sizing.columns = 60
      case nil:
        switch anchor {
        case .caret, .node: sizing.columns = 40
        default: sizing.columns = 60
        }
      }
    case .left, .right:
      sizing.rows = .all
      switch size {
      case .sm: sizing.columns = 40
      case .lg: sizing.columns = 70
      case .fraction(let fraction): sizing.fraction = fraction
      case .md, .full, nil: sizing.columns = 50
      }
    case .bottom:
      switch size {
      case .md, .full: sizing.rows = .fraction(0.5)
      case .lg: sizing.rows = .fraction(0.75)
      case .fraction(let fraction): sizing.rows = .fraction(fraction)
      case .sm, nil: break
      }
    }
    sizing.coversNarrow = (side == .left || side == .right) && !isDrawnInPlace
    if isDrawnInPlace, sizing.rows == .content {
      sizing.rows = .natural
    }
    return sizing
  }

  private var shape: _OverlayShape {
    if variant == .inset, side != nil {
      return .card(inset: 2)
    }
    switch side {
    case .bottom: return .drawer
    case .left: return .leftSheet
    case .right: return .rightSheet
    case nil: return .card(inset: isAtCaret ? 1 : 2)
    }
  }

  private var frame: some View {
    let hasHead = head != nil || icon != nil || meta != nil
    return DeclaredKeysReader(ofContent: true, reading: _takesEscape) { isTaken in
      _OverlayFrame(
        shape: shape, sizing: sizing,
        head: _OverlayHead(
          icon: icon, title: head, meta: meta,
          end: _OverlayEnd(
            end: end, offersClose: hasHead && !isTaken, closes: !isDrawnInPlace),
          isRinged: !shape.isSheet),
        content: content, foot: foot)
    }
  }
}

extension Overlay where End == EmptyView {
  /// An overlay titled `head` after `icon`, then `meta` in muted text, at `anchor` or
  /// docked to `side`, `size` wide, holding `content` with `foot` in a footer bar.
  public init(
    _ head: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    anchor: OverlayAnchor? = nil,
    side: OverlaySide? = nil,
    variant: OverlayVariant? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder foot: () -> Foot
  ) {
    self.init(
      head, icon: icon, meta: meta, anchor: anchor, side: side, variant: variant,
      size: size, content: content, end: {}, foot: foot)
  }
}

extension Overlay where Foot == EmptyView {
  /// An overlay titled `head` after `icon`, then `meta` in muted text, at `anchor` or
  /// docked to `side`, `size` wide, holding `content` with `end` at the title row's right
  /// end.
  public init(
    _ head: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    anchor: OverlayAnchor? = nil,
    side: OverlaySide? = nil,
    variant: OverlayVariant? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder end: () -> End
  ) {
    self.init(
      head, icon: icon, meta: meta, anchor: anchor, side: side, variant: variant,
      size: size, content: content, end: end
    ) {}
  }
}

extension Overlay where End == EmptyView, Foot == EmptyView {
  /// An overlay titled `head` after `icon`, then `meta` in muted text, at `anchor` or
  /// docked to `side`, `size` wide, holding `content`.
  public init(
    _ head: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    anchor: OverlayAnchor? = nil,
    side: OverlaySide? = nil,
    variant: OverlayVariant? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      head, icon: icon, meta: meta, anchor: anchor, side: side, variant: variant,
      size: size, content: content, end: {}, foot: {})
  }
}

// MARK: - Drawing

/// The edges an overlay draws.
private enum _OverlayShape: Equatable {
  /// A ring on all four sides, its body and foot `inset` columns in.
  case card(inset: Int)
  /// A rule along the top, as a drawer on the bottom edge draws.
  case drawer
  /// A rule down the right side, as a sheet on the left edge draws.
  case leftSheet
  /// A rule down the left side, as a sheet on the right edge draws.
  case rightSheet

  /// Whether the head is a row of its own over a rule rather than set into the top edge.
  var isSheet: Bool {
    self == .leftSheet || self == .rightSheet
  }

  /// The columns before the body and after it.
  var bodyInsets: (leading: Int, trailing: Int) {
    switch self {
    case .card(let inset): (inset, inset)
    case .drawer: (1, 1)
    case .leftSheet: (1, 2)
    case .rightSheet: (2, 1)
    }
  }

  /// The columns before the head and after it.
  var headInsets: (leading: Int, trailing: Int) {
    switch self {
    case .card, .drawer: (3, 3)
    case .leftSheet: (1, 2)
    case .rightSheet: (2, 1)
    }
  }
}

/// How large an overlay is.
private struct _OverlaySizing: Equatable {
  enum Rows: Equatable {
    case all
    case content
    case fraction(Double)
    /// The content's rows however few are offered, as a card drawn in the page takes.
    case natural
  }

  /// The columns asked for; with neither these nor a fraction, every one offered.
  var columns: Int?
  /// The part of the columns offered that is asked for.
  var fraction: Double?
  var rows: Rows
  /// Whether the whole width is taken in a window too narrow to leave the page a part.
  var coversNarrow = false

  private static func part(_ fraction: Double, of whole: Int) -> Int {
    min(max(Int((Double(whole) * fraction).rounded()), 0), whole)
  }

  func width(offered: Int) -> Int {
    if coversNarrow, offered <= _overlayNarrowColumns {
      return offered
    }
    if let fraction {
      return Self.part(fraction, of: offered)
    }
    return min(columns ?? offered, offered)
  }

  func height(offered: Int, content: Int) -> Int {
    switch rows {
    case .all: offered
    case .content: min(content, offered)
    case .fraction(let fraction): Self.part(fraction, of: offered)
    case .natural: content
    }
  }
}

/// The title row of an overlay, as ``Card`` sets its own into its top edge.
private struct _OverlayHead<End: View>: View {
  let icon: IconName?
  let title: Spans?
  let meta: Spans?
  let end: End
  /// Whether the head is set into a top edge, whose line it draws between its runs.
  let isRinged: Bool

  var body: some View {
    EnvironmentReader { environment in
      _CardHead(
        prefix: prefix(in: environment.charset),
        title: title(in: environment.styleRoles),
        meta: (meta?.runs ?? []).drawnAsText(in: environment.charset).map { span in
          var span = span
          span.look = span.look ?? .role(.secondary)
          return span
        },
        end: end,
        chip: _CardChip(nil, in: environment.charset),
        filler: isRinged ? .rounded : nil,
        ring: Style(),
        minGap: isRinged ? 3 : 2,
        keepsEnd: true
      )
    }
  }

  private func prefix(in charset: Charset) -> [TextSpan] {
    guard let icon else {
      return []
    }
    let glyph = icon.glyph(in: charset)
    return glyph.isNone
      ? [] : [TextSpan(glyph.beforeLabel, look: .role(icon.defaultRole))]
  }

  private func title(in roles: StyleRoles) -> some View {
    DrawnText(title?.runs ?? []).lineLimit(1).truncationMode(.tail).bold()
      .style(roles[.primary])
  }
}

/// The head's right end: the `end` slot, or where that draws nothing the close, if one is
/// offered.
private struct _OverlayEnd<End: View>: View {
  let end: End
  let offersClose: Bool
  let closes: Bool

  var body: some View {
    _OverlayEndLayout {
      end
      if offersClose {
        _OverlayClose(closes: closes).layoutValue(key: _IsOverlayClose.self, value: true)
      }
    }
  }
}

private enum _IsOverlayClose: LayoutValueKey {
  static let defaultValue = false
}

/// Stacks the views of the `end` slot, and where they take no columns places the close
/// instead. The described tree passes through it, so the slot holds what is placed.
private struct _OverlayEndLayout: Equatable, Layout, _DescriptionWalkLayout {
  var walkTreatment: _DescriptionWalkTreatment { .passThrough }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    var columns = 0
    var rows = 0
    var close: Subviews.Element?
    for subview in subviews {
      guard !subview[_IsOverlayClose.self] else {
        close = subview
        continue
      }
      let next = subview.sizeThatFits(proposal)
      columns = max(columns, next.columns)
      rows += next.rows
    }
    guard columns == 0, let close else {
      return TerminalSize(columns: columns, rows: rows)
    }
    return close.sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    var row = bounds.origin.row
    var columns = 0
    for subview in subviews where !subview[_IsOverlayClose.self] {
      let wanted = ProposedSize(width: bounds.size.columns, height: nil)
      let size = subview.sizeThatFits(wanted)
      subview.place(
        at: TerminalPosition(column: bounds.origin.column, row: row), proposal: wanted)
      columns = max(columns, size.columns)
      row += size.rows
    }
    // Left unplaced, the close takes no cell and is no part of the tree.
    guard columns == 0 else {
      return
    }
    for subview in subviews where subview[_IsOverlayClose.self] {
      subview.place(
        at: bounds.origin,
        proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows))
    }
  }
}

/// The way out at the right end of a layer's head, as an overlay and a picker draw it.
enum HeadClose {
  static let label = "Close"
  static let text = "esc"

  /// Under the pointer it lights as a quiet button does.
  static func style(_ roles: StyleRoles, isHovered: Bool) -> Style {
    let look = roles[.secondary]
    return isHovered ? look.merging(Style(underlineStyle: .single)) : look
  }
}

/// `esc` at the head's right end, a button named Close. A press on it sends the event the
/// layer declares for Escape, and its `click` closes the layer the same way; it takes no
/// focus.
private struct _OverlayClose: DescribedView, Equatable {
  private static let click = DescribedEvent(name: "click")
  private static let press = DescribedEvent(name: "press")
  private static let consume = DescribedEvent(name: "consume")

  /// Whether a click closes anything: a card drawn in the page takes it and stays.
  let closes: Bool

  var viewDescription: ViewDescription {
    ViewDescription(role: "button", label: HeadClose.label)
  }

  var pointerInterest: PointerInterest {
    [.hover, .presses]
  }

  var body: some View {
    EnvironmentReader { environment in
      TesseraCore.Text(HeadClose.text).style(
        HeadClose.style(
          environment.styleRoles, isHovered: environment.hoveredPart != nil))
    }
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }

  func takesNearPresses(in environment: EnvironmentValues) -> Bool {
    environment.buttonPressArea == .adjacentRows
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      return Self.press
    case .release(.left), .release(nil):
      let acts = pointer.pressEvent == Self.press && pointer.isOnPressedView
      // The event the layer declares for Escape, so the press has a key.
      return acts ? (closes ? _overlayClose : Self.consume) : nil
    default:
      return nil
    }
  }

  func receive(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> EventDisposition {
    guard [Self.click, Self.press, Self.consume, _overlayClose].contains(event) else {
      return .ignored
    }
    if event == Self.click || event == _overlayClose, closes {
      host.closeLayer()
    }
    return .handled
  }
}

/// An overlay's edges, head, scrolling body and foot.
private struct _OverlayFrame<End: View, Content: View, Foot: View>: View, _ScrollEdgeHost
{
  let shape: _OverlayShape
  let sizing: _OverlaySizing
  let head: _OverlayHead<End>
  let content: Content
  let foot: Foot

  var edgeRide: (() -> _ScrollEdgeRide?)?

  var edgeInset: Int { shape.bodyInsets.trailing }

  var body: some View {
    let layout = _OverlayLayout(shape: shape, sizing: sizing)
    layout {
      _OverlayEdges(shape: shape, edge: edgeRide)
      _OverlayBlank()
      _Clamped { head }
      _OverlayRule(shape: shape)
      ScrollView {
        KindStack(
          .vertical, spacing: nil, alignment: nil, justification: nil, wraps: false,
          content: Slot(content)
        )
        .scrollIndicatorPlacement(.reserved)
      }
      .scrollIndicatorPlacement(.border)
      _OverlayRule(shape: shape)
      _Clamped {
        // A foot too wide for the card drops its keys, then stacks its buttons.
        ViewThatFits(in: .horizontal) {
          footRow
          footRow.environment(\.hidesButtonKeys, true)
          footRow.environment(\.hidesButtonKeys, true).environment(\.stacksRows, true)
        }
      }
    }
    .environment(\.kindStackContext, nil)
  }

  private var footRow: some View {
    KindStack(
      .horizontal, spacing: .sm, alignment: nil, justification: nil, wraps: false,
      content: Slot("foot", foot))
  }
}

private struct _OverlayLayout: Equatable, Layout {
  /// Which rows of an overlay each part takes.
  private struct Plan {
    var headed: Bool
    var headRule: Int
    var bodyTop: Int
    var bodyRows: Int
    var footRule: Int
    var footTop: Int
    var footRows: Int
    /// The rows of the foot above `footTop`, which are not drawn.
    var footCut: Int
  }

  let shape: _OverlayShape
  let sizing: _OverlaySizing

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == 7 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let columns = sizing.width(offered: proposal.width ?? sizing.columns ?? 0)
    let footRows = footSize(columns: columns, subviews).rows
    let body = subviews[4].sizeThatFits(
      ProposedSize(width: bodyColumns(columns), height: nil))
    let headRows = isHeaded(subviews) ? 1 : 0
    let edges: Int
    switch shape {
    case .card: edges = 2
    case .drawer: edges = 1
    case .leftSheet, .rightSheet: edges = 2 * headRows
    }
    let natural = edges + body.rows + (footRows > 0 ? footRows + 1 : 0)
    return TerminalSize(
      columns: columns,
      rows: proposal.height.map { sizing.height(offered: $0, content: natural) }
        ?? natural)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 7 else {
      return
    }
    let columns = bounds.size.columns
    let rows = bounds.size.rows
    let origin = bounds.origin
    func put(_ index: Int, column: Int, row: Int, columns width: Int, rows height: Int) {
      let at = TerminalPosition(column: origin.column + column, row: origin.row + row)
      let size = Rect(
        column: at.column, row: at.row, columns: max(width, 0), rows: max(height, 0))
      subviews[index].place(
        at: at, proposal: ProposedSize(width: size.size.columns, height: size.size.rows),
        clip: size)
    }
    let plan = plan(columns: columns, rows: rows, subviews)
    put(0, column: 0, row: 0, columns: columns, rows: rows)
    let inHead = shape.headInsets
    // A head with an `end` takes its whole run; one without takes only what it says, so
    // the edge's line goes on past it.
    let headColumns = min(
      subviews[2].sizeThatFits(
        ProposedSize(width: columns - inHead.leading - inHead.trailing, height: 1)
      ).columns, columns - inHead.leading - inHead.trailing)
    // In a top edge the head is set off from the edge's line by one blank cell each side.
    let blank = plan.headed && !shape.isSheet ? headColumns + 2 : 0
    put(1, column: inHead.leading - 1, row: 0, columns: blank, rows: blank > 0 ? 1 : 0)
    put(
      2, column: inHead.leading, row: 0, columns: plan.headed ? headColumns : 0,
      rows: plan.headed ? 1 : 0)
    put(3, column: 0, row: 1, columns: columns * plan.headRule, rows: plan.headRule)
    let inBody = shape.bodyInsets
    put(
      4, column: inBody.leading, row: plan.bodyTop, columns: bodyColumns(columns),
      rows: plan.bodyRows)
    put(
      5, column: 0, row: plan.footTop - 1, columns: columns * plan.footRule,
      rows: plan.footRule)
    let footRun = bodyColumns(columns)
    let footWidth = min(footSize(columns: columns, subviews).columns, footRun)
    let footColumn = origin.column + shape.bodyInsets.leading + footRun - footWidth
    let footRow = origin.row + plan.footTop
    subviews[6].place(
      at: TerminalPosition(column: footColumn, row: footRow - plan.footCut),
      proposal: ProposedSize(width: footWidth, height: plan.footRows + plan.footCut),
      clip: Rect(
        column: footColumn, row: footRow, columns: footWidth, rows: plan.footRows))
  }

  private func plan(columns: Int, rows: Int, _ subviews: Subviews) -> Plan {
    var footRows = footSize(columns: columns, subviews).rows
    let ideal = subviews[4].sizeThatFits(
      ProposedSize(width: bodyColumns(columns), height: nil)
    ).rows
    var headed = isHeaded(subviews)
    var headRule = shape.isSheet && headed ? 1 : 0
    var footRule = footRows > 0 ? 1 : 0
    let bottom: Int
    if case .card = shape { bottom = 1 } else { bottom = 0 }
    var top: Int { shape.isSheet ? (headed ? 1 : 0) : 1 }
    var room: Int { rows - top - headRule - footRule - footRows - bottom }
    // Short of rows, the rules go first and then a sheet's head row, so that the foot and
    // one row of the body always show.
    let needed = min(ideal, 1)
    if room < needed { footRule = 0 }
    if room < needed { headRule = 0 }
    if room < needed, shape.isSheet { headed = false }
    // A foot taller than what is left loses its first rows, so that its last button and
    // one row of the body still show.
    let cut = max(footRows - max(rows - top - needed - bottom, 1), 0)
    footRows -= cut
    // A foot on the head's row takes it.
    if footRows > 0, rows - bottom - footRows <= 0 { headed = false }
    let bodyTop = top + headRule
    let footTop = max(rows - bottom - footRows, 0)
    return Plan(
      headed: headed, headRule: headRule, bodyTop: bodyTop,
      bodyRows: max(footTop - footRule - bodyTop, 0), footRule: footRule,
      footTop: footTop, footRows: footRows, footCut: cut)
  }

  private func isHeaded(_ subviews: Subviews) -> Bool {
    subviews[2].sizeThatFits(ProposedSize(width: nil, height: 1)).columns > 0
  }

  private func bodyColumns(_ columns: Int) -> Int {
    max(columns - shape.bodyInsets.leading - shape.bodyInsets.trailing, 0)
  }

  private func footSize(columns: Int, _ subviews: Subviews) -> TerminalSize {
    let size = subviews[6].sizeThatFits(
      ProposedSize(width: bodyColumns(columns), height: nil))
    return size.columns > 0 ? size : TerminalSize(columns: 0, rows: 0)
  }
}

/// Clears every cell of an overlay, so that it hides the page, and draws its edges.
private struct _OverlayEdges: Equatable, LeafView {
  typealias Body = Never

  let shape: _OverlayShape
  /// Reads the scroll view riding the right edge, as the last layout placed it.
  let edge: (() -> _ScrollEdgeRide?)?

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.shape == rhs.shape
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let rows = region.bounds.size.rows
    guard columns > 0, rows > 0 else {
      return
    }
    let empty = String(repeating: " ", count: columns)
    for row in 0..<rows {
      region.write(
        empty, at: TerminalPosition(column: 0, row: row), style: environment.defaultStyle)
    }
    let glyphs = BorderStyle.rounded.glyphs(in: environment.charset)
    let paint = environment.defaultStyle.merging(environment.styleRoles[.border])
    func write(_ text: String, column: Int, row: Int) {
      region.write(text, at: TerminalPosition(column: column, row: row), style: paint)
    }
    func down(_ column: Int, _ lines: Range<Int>) {
      for row in lines {
        write(String(glyphs.vertical), column: column, row: row)
      }
    }
    let across = String(repeating: glyphs.horizontal, count: max(columns - 2, 0))
    switch shape {
    case .card:
      write("\(glyphs.topLeading)\(across)\(glyphs.topTrailing)", column: 0, row: 0)
      write(
        "\(glyphs.bottomLeading)\(across)\(glyphs.bottomTrailing)", column: 0,
        row: rows - 1)
      down(0, 1..<max(rows - 1, 1))
      down(columns - 1, 1..<max(rows - 1, 1))
    case .drawer:
      write(String(repeating: glyphs.horizontal, count: columns), column: 0, row: 0)
    case .leftSheet:
      down(columns - 1, 0..<rows)
    case .rightSheet:
      down(0, 0..<rows)
    }
    guard let ride = edge?() else {
      return
    }
    let ringed = if case .card = shape { true } else { false }
    let track = ride.rows.clamped(to: ringed ? 1..<max(rows - 1, 1) : 0..<rows)
    guard !track.isEmpty else {
      return
    }
    // A sheet with no rule on its right side draws the thumb's track there.
    if shape == .rightSheet || shape == .drawer {
      down(columns - 1, track)
    }
    ride.rider.drawEdge(
      in: &region, column: columns - 1, track: track, environment: environment)
  }
}

/// The blank cells that set a head off from the line of the edge it is set into.
private struct _OverlayBlank: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write(
      String(repeating: " ", count: max(region.bounds.size.columns, 0)),
      at: TerminalPosition(column: 0, row: 0), style: environment.defaultStyle)
  }
}

/// A rule across an overlay, under a sheet's head or over a foot.
private struct _OverlayRule: Equatable, LeafView {
  typealias Body = Never

  let shape: _OverlayShape

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    guard columns > 0, region.bounds.size.rows > 0 else {
      return
    }
    let horizontal = BorderStyle.rounded.glyphs(in: environment.charset).horizontal
    var cells = Array(repeating: horizontal, count: columns)
    let isASCII = environment.charset == .ascii
    switch shape {
    case .card:
      cells[0] = isASCII ? "+" : "├"
      cells[columns - 1] = isASCII ? "+" : "┤"
    case .drawer:
      break
    case .leftSheet:
      cells[columns - 1] = isASCII ? "+" : "┤"
    case .rightSheet:
      cells[0] = isASCII ? "+" : "├"
    }
    region.write(
      String(cells), at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(environment.styleRoles[.border]))
  }
}
