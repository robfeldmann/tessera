@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// What a ``Breadcrumb`` is once its values have the ids they are sent as: the trail's
/// cells, keys and fold.
///
/// A trail with a parent and an `onSelect` is one stop of the Tab order. In it, Left and Right (or `h` and
/// `l`) move over the parents and the fold, and Enter or Space does what a click does there.
/// The first stop is the active crumb, else the nearest parent. A key with nowhere to go is
/// left to the views around.
///
/// The program's `open` opens the fold; a person can always close it, with Esc, a press
/// outside or a choice, and the close holds until the program gives `open` another value.
///
/// An open fold's menu is a layer beside the fold, drawn over the page: it takes no room
/// in the layout, so the trail can lie in a `VStack` with the content under it.
package struct BreadcrumbControl: InteractiveKind, SizeAwareView, StyledView {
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
  package var items: [BreadcrumbCrumb]
  /// The most crumbs shown: the first and the last ones, the rest folded into a menu.
  package var max: Int?
  /// Whether the menu of the folded crumbs is open.
  package var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The id of the highlighted row of the open menu.
  package var active: String?

  private var style = BreadcrumbStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look the breadcrumb is sent as.
  package var variant: BreadcrumbVariant? {
    style.variant
  }

  private var selected: ((BreadcrumbID) -> Void)?

  /// Where the trail was last laid out, which tells the crumbs the width folded into the
  /// menu the program's `open` shows.
  package var laidOut: LaidOutGeometry?

  package var body: some View {
    let model = model
    let plan = model.openPlan(viewState, laidOut: laidOut)
    let folded = plan?.folded ?? 1..<1
    let close = BreadcrumbEvent.toggle(open: false).described
    BreadcrumbCells(model: model, state: viewState)
      .layer(
        isOpen: !folded.isEmpty, policy: .exclusive,
        placement: .besideOwner(
          part: folded.isEmpty ? nil : anchorPart(foldLabel(folded.count)), .below),
        closeEvent: { _ in close }, content: { popover(of: folded) })
  }

  /// The layer's rows depend on which crumbs the width folded while the fold is open.
  package var bodyReadsLaidOutSize: Bool {
    model.wantsFold(viewState)
  }

  /// Whether the program hears which crumb a person chooses. Without that nothing can
  /// come of the trail, so it takes no focus, key or press and opens no fold.
  private var isListened: Bool { selected != nil }

  /// A listened trail with a parent to go to takes focus, and a focused one walked up to
  /// its first crumb keeps it until focus moves on.
  package var takesFocus: Bool { isListened && (items.count > 1 || viewState.isFocused) }

  /// The keys of the open fold, else those that walk and press the trail.
  package var keyBindings: [KeyDeclaration] {
    guard isListened else {
      return []
    }
    return model.isFoldOpen(viewState, laidOut: laidOut) ? menuKeys : trailKeys
  }

  /// Left and Right over the parents and the fold, and Enter or Space to press the one
  /// they are on.
  private var trailKeys: [KeyDeclaration] {
    let plan = model.trail(viewState, laidOut: laidOut)
    guard let stop = plan.cursorStop(viewState) else {
      return []
    }
    let legend = wording.legend
    func key(
      _ code: KeyCode, _ event: BreadcrumbEvent, _ label: String,
      priority: KeyLegendPriority,
      isListed: Bool = true
    ) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(code), label: label, event: event.described, priority: priority,
        isListed: isListed, actsOnce: true)
    }
    let press: BreadcrumbEvent
    let label: String
    switch stop {
    case .crumb(let id):
      press = .select(id)
      label = legend.choose
    case .fold:
      press = .toggle(open: true, folded: plan.folded.map { items[$0].id })
      label = legend.open
    }
    // An arrow with nowhere to go is left out, so the legend lists only a move it can make.
    var moves: [KeyDeclaration] = []
    if stop != plan.stops.first {
      moves += RowKeys.declarations(
        .left, label: legend.move, event: BreadcrumbEvent.walk(.previous).described,
        priority: 550)
    }
    if stop != plan.stops.last {
      moves += RowKeys.declarations(
        .right, label: legend.move, event: BreadcrumbEvent.walk(.next).described,
        priority: 550)
    }
    return moves + [
      key(.enter, press, label, priority: 520),
      key(.character(" "), press, label, priority: 520, isListed: false),
    ]
  }

  private var menuKeys: [KeyDeclaration] {
    var declarations = [
      KeyDeclaration(
        KeyPattern(.up), label: wording.legend.move,
        event: BreadcrumbEvent.move(.previous).described,
        priority: 520),
      KeyDeclaration(
        KeyPattern(.down), label: wording.legend.move,
        event: BreadcrumbEvent.move(.next).described,
        priority: 520),
      KeyDeclaration(
        KeyPattern(.escape), label: wording.legend.close,
        event: BreadcrumbEvent.toggle(open: false).described, priority: 530),
    ]
    if let id = model.cursorID(state: viewState, laidOut: laidOut) {
      let select = BreadcrumbEvent.select(id).described
      declarations.append(
        KeyDeclaration(
          KeyPattern(.enter), label: wording.legend.choose, event: select, priority: 540,
          actsOnce: true))
      declarations.append(
        KeyDeclaration(
          KeyPattern(.character(" ")), label: wording.legend.choose, event: select,
          priority: 540, isListed: false, actsOnce: true))
    }
    return declarations
  }

  /// Presses and the crumb under the pointer.
  package var pointerEvents: PointerInterest {
    isListened ? [.hover, .presses] : []
  }

  /// What the breadcrumb keeps for itself, whether a person opened its fold and the crumb
  /// its cursor is on; the graph holds it per node.
  package var viewState = BreadcrumbState()

  package var stateDescription: [String: DescriptionValue] {
    guard model.isFoldOpen(viewState, laidOut: laidOut) else {
      switch viewState.stop {
      case .crumb(let id): return ["cursor": id.descriptionValue]
      case .fold: return ["cursor": .name("fold")]
      case nil: return [:]
      }
    }
    var described: [String: DescriptionValue] = ["open": .bool(true)]
    if let cursor = model.cursorID(state: viewState, laidOut: laidOut) {
      described["cursor"] = cursor.descriptionValue
    }
    return described
  }

  private var model: BreadcrumbModel {
    BreadcrumbModel(
      items: items, variant: variant, max: max, isOpen: isListened ? isOpen : false,
      active: active)
  }

  /// A trail of `items`, root first, the last the current place.
  package init(_ items: [BreadcrumbCrumb]) {
    self.items = items
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.breadcrumbStyle
    wording = environment.wording
  }

  /// This trail showing at most `crumbs` crumbs, the first and the last `crumbs - 1`,
  /// with the ones between folded into a menu. Without it, or at `0`, it never folds.
  package func max(_ crumbs: Int?) -> Self {
    setting(\.max, crumbs)
  }

  /// This trail with the menu of its folded crumbs open when `open` is true.
  package func open(_ open: Bool = true) -> Self {
    setting(\.isOpen, open)
  }

  /// This trail with the row whose id is `active` highlighted in the open menu.
  package func active(_ active: String?) -> Self {
    setting(\.active, active)
  }

  /// This trail calling `perform` with a crumb's id when a person selects it: a click on a
  /// parent crumb, or a row of the open fold.
  package func onSelect(_ perform: @escaping (BreadcrumbID) -> Void) -> Self {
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
            role: "foldChip", label: foldLabel(plan.folded.count), rect: rect,
            props: ["open": .bool(plan.isOpen)]))
      case .fold, .separator:
        break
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
    default:
      event = nil
    }
    return event?.described
  }

  /// The index of the crumb under the pointer.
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
    state = isListened ? model.reconciled(state, laidOut: laidOut) : BreadcrumbState()
    state.isFocused = isFocused
  }

  package func receive(
    _ event: DescribedEvent, state: inout BreadcrumbState
  ) -> EventDisposition {
    guard isListened, let event = BreadcrumbEvent(event) else {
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

  /// The name of the fold that holds `count` crumbs, which its menu opens from.
  private func foldLabel(_ count: Int) -> String {
    wording.breadcrumb.folded(count)
  }

  /// The layer's rows for the crumbs at `folded`, which the pointer moves to and chooses.
  private func popover(of folded: Range<Int>) -> MenuPopover {
    let lines = folded.map { index in
      let id = items[index].id
      let name = String(describing: id)
      return MenuLine(
        label: items[index].label ?? name, props: ["id": .string(name)],
        point: BreadcrumbEvent.point(id).described,
        select: BreadcrumbEvent.select(id).described)
    }
    return MenuPopover(
      role: "foldRow", label: foldLabel(folded.count),
      rows: .breadcrumb(model, folded: folded, state: viewState), lines: lines)
  }
}

/// The cells of a breadcrumb: its trail.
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
    let plan = plan(region.bounds.size.columns, environment)
    // The open menu has the cursor while it shows.
    // A focused trail with nothing to press shows focus on where it is.
    let cursor =
      environment.isFocused && !plan.isOpen
      ? plan.cursorStop(self.state)
        ?? model.items.last.map { BreadcrumbStop.crumb($0.id) }
      : nil
    plan
      .canvas(
        hovered: environment.hoveredPart, cursor: cursor,
        roles: environment.styleRoles, charset: environment.charset
      )
      .render(in: &region, base: environment.defaultStyle)
  }

  private func plan(_ width: Int?, _ environment: EnvironmentValues) -> BreadcrumbPlan {
    BreadcrumbPlan(
      model, state: state, width: width, roles: environment.styleRoles,
      charset: environment.charset)
  }
}
