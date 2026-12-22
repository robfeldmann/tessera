import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The trail from a root to where a person is (`breadcrumb`). Clicking a crumb but the
/// last names it; the program navigates and sends the new trail.
///
/// The program's `open` opens the fold; a person can always close it, with Esc, a press
/// outside or a choice, and the close holds until the program gives `open` another value.
/// Put the trail in a `ZStack` over the content: an open fold is drawn over what is below
/// it, and in a `VStack` it would push the content down instead.
@_spi(Kinds) public struct Breadcrumb: InteractiveKind, SizeAwareView {
  package static var role: String { "breadcrumb" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("variant", \.variant),
      KindProp("max", \.max),
      KindProp("open", \.isOpen),
      KindProp("active", \.active),
    ]
  }

  /// The crumbs, root first, the last the current place.
  public var items: [BreadcrumbItem]
  /// The trail's look.
  public var variant: BreadcrumbVariant?
  /// The most crumbs shown: the first and the last ones, the rest folded into a menu.
  public var max: Int?
  /// Whether the menu of the folded crumbs is open.
  public var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The id of the highlighted row of the open menu.
  public var active: String?

  private var selected: ((BreadcrumbID) -> Void)?

  /// Where the trail was last laid out, which tells the crumbs the width folded into the
  /// menu the program's `open` shows.
  package var laidOut: LaidOutGeometry?

  public var body: some View {
    BreadcrumbCells(model: model, state: viewState)
  }

  /// Whether the fold's menu is open, which takes every key until it closes. A fold the
  /// program opens takes every key only on a trail `max` folds; where only the width folds,
  /// the menu declares its keys, which the graph reads once it knows the width, and leaves
  /// the rest to their kinds.
  package var capturesKeys: Bool {
    model.capturesKeys(viewState)
  }

  /// The keys of the open fold, and none while it is closed or before the trail was laid
  /// out: the program binds the keys it wants.
  package var keyBindings: [KeyDeclaration] {
    guard model.isFoldOpen(viewState, laidOut: laidOut) else {
      return []
    }
    var declarations = [
      KeyDeclaration(
        KeyPattern(.up), label: "move", event: BreadcrumbEvent.move(.previous).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.down), label: "move", event: BreadcrumbEvent.move(.next).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.escape), label: "close",
        event: BreadcrumbEvent.toggle(open: false).described, priority: 3),
    ]
    if let id = model.cursorID(state: viewState, laidOut: laidOut) {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.enter), label: "choose",
          event: BreadcrumbEvent.select(id).described,
          priority: 4))
    }
    return declarations
  }

  /// Presses, the crumb under the pointer and, while the fold is open, the pointer's moves
  /// and the presses outside.
  package var pointerEvents: PointerInterest {
    model.wantsMenuPointer(viewState)
      ? [.hover, .motion, .outsidePresses, .presses] : [.hover, .presses]
  }

  /// What the breadcrumb keeps for itself, whether a person opened its fold and the crumb
  /// its cursor is on; the graph holds it per node.
  package var viewState = BreadcrumbState()

  package var stateDescription: [String: DescriptionValue] {
    guard model.isFoldOpen(viewState, laidOut: laidOut) else {
      return [:]
    }
    var described: [String: DescriptionValue] = ["open": .bool(true)]
    if let cursor = model.cursorID(state: viewState, laidOut: laidOut) {
      described["cursor"] = cursor.descriptionValue
    }
    return described
  }

  private var model: BreadcrumbModel {
    BreadcrumbModel(
      items: items, variant: variant, max: max, isOpen: isOpen, active: active)
  }

  /// A trail of `items`, root first, the last the current place.
  public init(_ items: [BreadcrumbItem]) {
    self.items = items
  }

  /// This trail's look.
  public func variant(_ variant: BreadcrumbVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This trail showing at most `crumbs` crumbs, the first and the last `crumbs - 1`,
  /// with the ones between folded into a menu. Without it, or at `0`, it never folds.
  public func max(_ crumbs: Int?) -> Self {
    setting(\.max, crumbs)
  }

  /// This trail with the menu of its folded crumbs open when `open` is true.
  public func open(_ open: Bool = true) -> Self {
    setting(\.isOpen, open)
  }

  /// This trail with the row whose id is `active` highlighted in the open menu.
  public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }

  /// This trail calling `perform` with a crumb's id when a person selects it: a click on a
  /// parent crumb, or a row of the open fold.
  public func onSelect(_ perform: @escaping (BreadcrumbID) -> Void) -> Self {
    var copy = self
    copy.selected = perform
    return copy
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let plan = BreadcrumbPlan(
      model, state: viewState, width: size.columns, roles: StyleRoles(), charset: charset)
    var parts: [DescribedPart] = []
    for entry in plan.entries {
      let rect = Rect(
        column: entry.columns.lowerBound, row: 0, columns: entry.columns.count, rows: 1)
      switch entry.slot {
      case .crumb(let index):
        let item = items[index]
        parts.append(
          DescribedPart(
            role: "crumb", label: item.label ?? String(describing: item.id), rect: rect,
            props: ["id": .string(String(describing: item.id))]))
      case .fold where !model.isPath:
        parts.append(
          DescribedPart(
            role: "foldChip", label: "\(plan.folded.count) folded", rect: rect,
            props: ["open": .bool(plan.isOpen)]))
      case .fold, .separator:
        break
      }
    }
    if let popover = plan.popover {
      for line in popover.rows.indices {
        let item = items[plan.folded.lowerBound + line]
        parts.append(
          DescribedPart(
            role: "foldRow", label: item.label ?? String(describing: item.id),
            rect: Rect(
              column: plan.popoverColumn + 1, row: 2 + line, columns: popover.innerWidth,
              rows: 1),
            props: ["id": .string(String(describing: item.id))]))
      }
    }
    return parts
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let state = viewState
    let plan = BreadcrumbPlan(
      model, state: state, width: pointer.size.columns, roles: StyleRoles(),
      charset: pointer.charset)
    let hit =
      pointer.isInside
      ? plan.hit(column: pointer.position.column, row: pointer.position.row) : .none
    let isOpen = plan.isOpen
    let event: BreadcrumbEvent?
    let isModified = !pointer.modifiers.subtracting(.capsLock).isEmpty
    switch (pointer.kind, hit) {
    case (.press(.left), .crumb(let index)) where isModified && items[index].href != nil:
      event = nil
    case (.press(.left), .crumb(let index)):
      event = index < items.count - 1 ? .select(items[index].id) : .consume
    case (.press(.left), .fold):
      event = .toggle(
        open: !isOpen, folded: isOpen ? [] : plan.folded.map { items[$0].id })
    case (.press(.left), .row(let index)):
      event = .select(items[index].id)
    case (.move, .row(let index)):
      event = .point(items[index].id)
    case (.press(.left), .menu):
      event = .consume
    case (.press(.left), .none) where isOpen:
      event = .toggle(open: false)
    default:
      event = nil
    }
    return event?.described
  }

  /// The index of the crumb under the pointer. A row of the open fold is none: the menu's
  /// own cursor follows the pointer there.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let plan = BreadcrumbPlan(
      model, state: viewState, width: pointer.size.columns, roles: StyleRoles(),
      charset: pointer.charset)
    guard
      case .crumb(let index) = plan.hit(
        column: pointer.position.column, row: pointer.position.row)
    else {
      return nil
    }
    return index
  }

  /// Choosing a crumb acts for the app; opening or closing the fold's menu does not.
  package func activates(by event: DescribedEvent) -> Bool {
    if case .select? = BreadcrumbEvent(event) {
      return true
    }
    return false
  }

  package func reconcile(_ state: inout BreadcrumbState, isFocused: Bool) {
    state = model.reconciled(state, laidOut: laidOut)
  }

  package func receive(
    _ event: DescribedEvent, state: inout BreadcrumbState
  ) -> EventDisposition {
    guard let event = BreadcrumbEvent(event) else {
      return .ignored
    }
    let outcome = model.applying(event, to: state, laidOut: laidOut)
    guard outcome.isHandled else {
      return .ignored
    }
    state = outcome.state
    if let id = outcome.selected {
      selected?(id)
    }
    return .handled
  }
}

/// The cells of a breadcrumb: its trail, and its open fold's menu.
private struct BreadcrumbCells: Equatable, LeafView {
  typealias Body = Never

  let model: BreadcrumbModel
  let state: BreadcrumbState

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    plan(proposal.width, environment).size
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    plan(region.bounds.size.columns, environment)
      .canvas(
        hovered: environment.hoveredPart, roles: environment.styleRoles,
        charset: environment.charset
      )
      .render(in: &region, base: environment.defaultStyle)
  }

  private func plan(_ width: Int?, _ environment: EnvironmentValues) -> BreadcrumbPlan {
    BreadcrumbPlan(
      model, state: state, width: width, roles: environment.styleRoles,
      charset: environment.charset)
  }
}
