import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput

/// Where the list of a ``PickerSheet`` is scrolled to.
struct PickerPosition: Equatable, Sendable {
  /// What the scroll last brought into view, and after which key.
  private struct Sight: Equatable {
    var row: String
    var keyMoves: Int
  }

  var scroll = ListScroll()
  private var revealed: Sight?
  private var hasRevealed = false
  /// The line the row in ``revealed`` was on.
  private var line = 0
  private var visible = 0

  /// Brings the selected row into view when another is, after a key and in a smaller
  /// window. It stays where it is on the screen when lines come or go over it.
  mutating func reconcile(_ face: PickerFace, visible: Int) {
    let listing = face.listing
    let count = listing.lines.count
    let hasShrunk = visible < self.visible
    self.visible = visible
    guard let row = face.selected, let place = listing.place(of: row), visible > 0 else {
      revealed = nil
      scroll = scroll.clamped(count: count, visible: visible)
      return
    }
    let first = listing.line(of: place)
    let sight = Sight(row: row, keyMoves: face.keyMoves)
    if revealed == sight, !hasShrunk {
      scroll = ListScroll(offset: scroll.offset + first - line)
        .clamped(count: count, visible: visible)
    } else {
      if !hasRevealed {
        scroll = ListScroll(offset: first - (visible - 1) / 2)
      }
      // The last line first, so that a list too short for the row keeps its first.
      scroll = scroll.revealing(
        first + listing.linesPerRow - 1, count: count, visible: visible
      ).revealing(first, count: count, visible: visible)
    }
    line = first
    revealed = sight
    hasRevealed = true
  }
}

/// The ring of a ``Picker`` over the page: it draws a ``PickerFace``, scrolls it, and makes
/// keys and presses the events it hands to the picker, which decides what they do.
///
/// It keeps what depends on the room there is, and nothing the picker reports.
struct PickerSheet<Preview: View>: DescribedView, StatefulView, SizeAwareView {
  typealias Position = PickerPosition

  var face: PickerFace

  var viewState = Position()
  var laidOut: LaidOutGeometry?

  private let preview: Preview

  var bodyReadsLaidOutSize: Bool { true }

  private var shownPlan: PickerPlan? {
    laidOut.map { plan(in: $0.size, $0.environment) }
  }

  var body: some View {
    var face = face
    face.scroll = viewState.scroll
    return PickerSheetLayout {
      PickerCells(face: face)
      Slot(preview).hidden(true)
    }
  }

  init(_ face: PickerFace, preview: Preview) {
    self.face = face
    self.preview = preview
  }

  /// What stands where in a sheet of `size`, scrolled to where it is.
  private func plan(in size: TerminalSize, _ environment: EnvironmentValues) -> PickerPlan
  {
    var face = face
    face.scroll = viewState.scroll
    return PickerPlan(face, size: size, environment: environment)
  }

  func reconcile(_ state: inout Position, isFocused: Bool) {
    guard let plan = shownPlan else {
      return
    }
    state.reconcile(face, visible: plan.showsRows ? plan.lineRows.count : 0)
  }

  func receive(_ event: DescribedEvent, state: inout Position) -> EventDisposition {
    switch PickerEvent(event) {
    case .hold?:
      return .handled
    case .scroll(let lines)?:
      if let plan = shownPlan {
        state.scroll = state.scroll.scrolled(
          by: lines, count: face.listing.lines.count, visible: plan.lineRows.count)
      }
      return .handled
    default:
      return .ignored
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

// MARK: - Keys

extension PickerSheet {
  var viewDescription: ViewDescription {
    ViewDescription(role: "pickerSheet", label: face.title?.plainText)
  }

  var declaredKeys: [KeyDeclaration] {
    guard let plan = shownPlan else {
      return []
    }
    if let confirm = face.confirm {
      let keep = Self.key(KeyPattern(.escape), "keep", .confirm(isOK: false))
      guard plan.confirmRow != nil else {
        return [keep]
      }
      return [
        Self.key(KeyPattern(.enter), confirm.label ?? "remove", .confirm(isOK: true)),
        keep,
      ]
    }
    var keys = actionKeys(plan)
    if plan.showsRows {
      keys += rowKeys(plan)
    }
    keys.append(Self.key(KeyPattern(.escape), "close", .close, isListed: false))
    return keys
  }

  private static func key(
    _ key: KeyPattern, _ label: String, _ event: PickerEvent, priority: Double = 0,
    isListed: Bool = true, isDrawn: Bool = false
  ) -> KeyDeclaration {
    KeyDeclaration(
      key, label: label, event: event.described, priority: priority, isDrawn: isDrawn,
      isListed: isListed)
  }

  /// The keys of the actions, the first to be asked.
  private func actionKeys(_ plan: PickerPlan) -> [KeyDeclaration] {
    let isTyping = face.query != nil && face.focus == .list
    return face.actions.compactMap { action in
      guard action.disabled == nil, let pattern = action.pattern(whileTyping: isTyping)
      else {
        return nil
      }
      let isDrawn = plan.buttons.contains {
        $0.target == .action(action.id) && !$0.hidesKeys
      }
      return Self.key(
        pattern, (action.label ?? action.id).lowercased(),
        action.closes ? .close : .action(action.id), priority: 3, isDrawn: isDrawn)
    }
  }

  private func rowKeys(_ plan: PickerPlan) -> [KeyDeclaration] {
    let page = max(plan.lineRows.count / face.listing.linesPerRow, 1)
    var keys = [
      Self.key(KeyPattern(.up), "move", .move(-1), priority: 2),
      Self.key(KeyPattern(.down), "move", .move(1), priority: 2),
      Self.key(KeyPattern(.enter), "choose", .activate(nil), priority: 4),
      Self.key(KeyPattern(.pageUp), "page", .move(-page), isListed: false),
      Self.key(KeyPattern(.pageDown), "page", .move(page), isListed: false),
    ]
    let ends: [(KeyCode, String, Int)] = [
      (.home, "first", -Int.max), (.end, "last", Int.max),
    ]
    for (code, label, rows) in ends {
      keys.append(
        Self.key(
          KeyPattern(code, modifiers: .control), label, .move(rows), isListed: false))
      if face.query == nil {
        keys.append(Self.key(KeyPattern(code), label, .move(rows), isListed: false))
      }
    }
    return keys
  }
}

// MARK: - Pointer

extension PickerSheet {
  var pointerInterest: PointerInterest {
    [.hover, .presses, .wheel]
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    let plan = plan(in: pointer.size, pointer.environment)
    guard let target = plan.target(at: pointer.position) else {
      return nil
    }
    if case .row(let place) = target, face.listing.row(at: place).disabled != nil {
      return nil
    }
    return target.hoverPart(in: face)
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let plan = plan(in: pointer.size, pointer.environment)
    let target = pointer.isInside ? plan.target(at: pointer.position) : nil
    switch pointer.kind {
    case .press(.left):
      return press(target, pointer, plan)
    case .release(.left), .release(nil):
      return target.flatMap { release($0, pointer) }?.described
    case .scroll(let direction) where direction == .up || direction == .down:
      guard plan.showsRows, plan.list.rows.contains(pointer.position.row) else {
        return nil
      }
      let lines = ListScroll.wheelRows
      return PickerEvent.scroll(direction == .down ? lines : -lines).described
    default:
      return nil
    }
  }

  private func press(
    _ target: PickerTarget?, _ pointer: PointerEvent, _ plan: PickerPlan
  ) -> DescribedEvent {
    switch target {
    case .row(let place)?:
      let id = face.listing.row(at: place).id
      let isSecond =
        pointer.environment.rowActivation == .secondPress && pointer.clickCount == 2
      return (isSecond ? PickerEvent.activate(id) : .select(id)).described
    case .query?:
      if let query = face.query {
        let room = plan.queryColumns
        let drawing = query.drawing(columns: query.split(room.count).columns)
        let cell = TerminalPosition(
          column: pointer.position.column - room.lowerBound, row: 0)
        return query.entry.place(drawing.character(at: cell).place)
      }
    case let button?:
      return PickerEvent.hold(button.name).described
    case nil:
      break
    }
    return PickerEvent.hold("").described
  }

  /// What letting go on `target` does, when it was pressed too.
  private func release(_ target: PickerTarget, _ pointer: PointerEvent) -> PickerEvent? {
    if case .row(let place) = target {
      let id = face.listing.row(at: place).id
      return pointer.environment.rowActivation == .firstPress
        && pointer.pressEvent == PickerEvent.select(id).described ? .activate(id) : nil
    }
    guard pointer.pressEvent == PickerEvent.hold(target.name).described else {
      return nil
    }
    switch target {
    case .action(let id): return .action(id)
    case .clear: return .clear
    case .confirm(let isOK): return .confirm(isOK: isOK)
    case .escape: return .close
    case .query, .row: return nil
    }
  }
}

extension PickerTarget {
  /// The name by which a release is told to be on what was pressed.
  fileprivate var name: String {
    switch self {
    case .action(let id): "action \(id)"
    case .clear: "clear"
    case .confirm(let isOK): isOK ? "ok" : "cancel"
    case .escape: "esc"
    case .query: "query"
    case .row(let place): "row \(place)"
    }
  }
}

// MARK: - Description

extension PickerSheet {
  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    guard size.columns > 2, size.rows > 1, let environment = laidOut?.environment else {
      return []
    }
    let plan = plan(in: size, environment)
    var parts: [DescribedPart] = []
    if plan.showsRows {
      for index in plan.linesInSight {
        guard case .row(let place, part: 0) = face.listing.lines[index].content else {
          continue
        }
        let item = face.listing.row(at: place)
        let row = plan.lineRows.lowerBound + index - plan.linesInSight.lowerBound
        parts.append(
          DescribedPart(
            role: "pickerRow", label: item.label.plainText,
            rect: Rect(
              origin: TerminalPosition(column: plan.list.columns.lowerBound, row: row),
              size: TerminalSize(columns: plan.list.columns.count, rows: 1)),
            props: [
              "id": .string(item.id), "selected": .bool(item.id == face.selected),
              "disabled": .bool(item.disabled != nil),
            ], press: face.confirm == nil ? .middle : .nowhere))
      }
    }
    for button in plan.buttons {
      parts.append(
        DescribedPart(
          role: "pickerButton", label: button.button.title ?? "",
          rect: Rect(
            origin: TerminalPosition(column: button.columns.lowerBound, row: button.row),
            size: TerminalSize(columns: button.columns.count, rows: 1)),
          props: ["disabled": .bool(!button.isEnabled)],
          press: button.isEnabled ? .middle : .nowhere))
    }
    return parts
  }
}

/// Gives the cells of a ``PickerSheet`` all of it, and its preview no room.
private struct PickerSheetLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.first?.sizeThatFits(proposal) ?? TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    for (index, subview) in subviews.enumerated() {
      let size = index == 0 ? bounds.size : TerminalSize(columns: 0, rows: 0)
      subview.place(
        at: bounds.origin, proposal: ProposedSize(width: size.columns, height: size.rows))
    }
  }
}
