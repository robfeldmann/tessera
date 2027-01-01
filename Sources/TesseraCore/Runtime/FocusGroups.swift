import TesseraTerminalCore
import TesseraTerminalInput

/// The views of a ``_FocusGroupView`` that focus can be given to, as one walk met them.
final class FocusGroup {
  /// One of the views the arrows move between.
  enum Member {
    /// A group in the group, which counts as one view.
    case group(FocusGroup)
    case view(RuntimeNode)
  }

  let node: RuntimeNode
  /// The members in document order, no group among them empty.
  var members: [Member] = []

  /// Every view of the group, those of the groups in it included, in document order.
  var stops: [RuntimeNode] {
    var stops: [RuntimeNode] = []
    collectStops(into: &stops)
    return stops
  }

  init(node: RuntimeNode) {
    self.node = node
  }

  private func collectStops(into stops: inout [RuntimeNode]) {
    for member in members {
      switch member {
      case .group(let group): group.collectStops(into: &stops)
      case .view(let node): stops.append(node)
      }
    }
  }

  /// Whether the arrows of one axis move in the group: Up and Down when two views in a
  /// row are one above the other, Left and Right when two are side by side.
  func moves(vertically: Bool) -> Bool {
    zip(members, members.dropFirst()).contains { member, next in
      let sharesRows = member.range(vertically: true)
        .overlaps(next.range(vertically: true))
      return vertically
        ? !sharesRows
          || member.range(vertically: false).overlaps(next.range(vertically: false))
        : sharesRows
    }
  }

  /// Adds to `places` the place of the view `identity` names in the group and in each
  /// group of it that holds the view, the outermost first, and answers whether it holds
  /// it.
  func find(_ identity: NodeIdentity, into places: inout [FocusGroupPlace]) -> Bool {
    for (index, member) in members.enumerated() {
      switch member {
      case .group(let group):
        places.append(FocusGroupPlace(group: self, index: index))
        if group.find(identity, into: &places) {
          return true
        }
        places.removeLast()
      case .view(let node) where node.identity == identity:
        places.append(FocusGroupPlace(group: self, index: index))
        return true
      case .view:
        break
      }
    }
    return false
  }

  /// Removes the views `isShadowed` says another view stands for.
  func removeViews(where isShadowed: (RuntimeNode) -> Bool) {
    members.removeAll { member in
      switch member {
      case .group(let group):
        group.removeViews(where: isShadowed)
        return group.members.isEmpty
      case .view(let node):
        return isShadowed(node)
      }
    }
  }
}

extension FocusGroup.Member {
  /// The rows of the screen the member takes, or its columns.
  fileprivate func range(vertically: Bool) -> Range<Int> {
    switch self {
    case .group(let group):
      var ranges = group.members.lazy.map { $0.range(vertically: vertically) }
        .makeIterator()
      var whole = ranges.next() ?? 0..<0
      while let next = ranges.next() {
        whole =
          min(whole.lowerBound, next.lowerBound)..<max(whole.upperBound, next.upperBound)
      }
      return whole
    case .view(let node):
      return node.frame.range(vertically: vertically)
    }
  }
}

/// Where in a group the focused view, or the group in it that holds the view, stands.
struct FocusGroupPlace {
  let group: FocusGroup
  let index: Int
}

/// What a group remembers while focus is elsewhere.
struct FocusGroupMemory {
  /// The view that last had focus in the group.
  var view: NodeIdentity
  /// The views of the group when the last walk met `view` among them, which tell its
  /// neighbors once it is gone.
  var stops: [NodeIdentity]
}

/// A key that moves focus in a group.
struct FocusGroupKey {
  /// The arrows, in the order the key legend lists them.
  static let arrows: [KeyCode] = [.up, .down, .left, .right]

  private static let keys: [(KeyCode, Character, FocusDirection, isVertical: Bool)] = [
    (.down, "j", .forward, true),
    (.left, "h", .backward, false),
    (.right, "l", .forward, false),
    (.up, "k", .backward, true),
  ]

  /// The arrow the key is, or stands for.
  let arrow: KeyCode
  let direction: FocusDirection
  let isLetter: Bool
  let isVertical: Bool

  init?(_ key: Key) {
    for (arrow, letter, direction, isVertical) in Self.keys {
      let isLetter = KeyPattern(.character(letter)).matches(key)
      if isLetter || KeyPattern(arrow).matches(key) {
        self.arrow = arrow
        self.direction = direction
        self.isLetter = isLetter
        self.isVertical = isVertical
        return
      }
    }
    return nil
  }
}

/// What a key does in a group.
struct FocusGroupStep {
  /// A scroll view that is to show more before focus moves, and the event that has it do
  /// so.
  typealias Scroll = (node: RuntimeNode, view: any _ProgramKeyView, event: DescribedEvent)

  let key: FocusGroupKey
  let scroll: Scroll?
  /// The view focus moves to when nothing is to be scrolled first.
  let target: RuntimeNode
  /// Whether `target` is larger than its scroll view, which already shows some of it past
  /// its near end, so that it stays as it stands.
  let staysInPlace: Bool
}

// MARK: - Collecting the groups

extension FocusRouter {
  /// Where in `stops` the view stands that was nearest to the one of `memory`, the one
  /// after it before the one as far ahead of it; `nil` when none of its neighbors is
  /// left.
  private static func neighbor(
    of memory: FocusGroupMemory, in stops: [NodeIdentity]
  ) -> Int? {
    guard let place = memory.stops.firstIndex(of: memory.view) else {
      return nil
    }
    let left = Dictionary(zip(stops, stops.indices)) { first, _ in first }
    for distance in 1..<max(memory.stops.count, 1) {
      for index in [place + distance, place - distance]
      where memory.stops.indices.contains(index) {
        if let found = left[memory.stops[index]] {
          return found
        }
      }
    }
    return nil
  }

  /// Declares the group at `node`: the views collected until ``endGroup(in:)`` are its
  /// own.
  func beginGroup(_ node: RuntimeNode, in targets: inout Targets) {
    targets.openGroups.append(FocusGroup(node: node))
  }

  /// Ends the group declared last. One that holds no view that takes focus is no stop.
  func endGroup(in targets: inout Targets) {
    let group = targets.openGroups.removeLast()
    guard !group.members.isEmpty else {
      return
    }
    if let outer = targets.openGroups.last {
      outer.members.append(.group(group))
    } else {
      targets.groups.append(group)
    }
  }

  /// Takes `found`, the groups a walk met, and brings what each remembers up to date.
  /// Answers, for each view a group remembered that no longer takes focus, the neighbor
  /// that stands in for it, from the innermost group that has one.
  func adoptGroups(_ found: [FocusGroup]) -> [NodeIdentity: RuntimeNode] {
    groups = found
    var standIns: [NodeIdentity: RuntimeNode] = [:]
    for group in found {
      updateMemory(of: group, into: &standIns)
    }
    return standIns
  }

  private func updateMemory(
    of group: FocusGroup, into standIns: inout [NodeIdentity: RuntimeNode]
  ) {
    let id = ObjectIdentifier(group.node)
    let memory = groupMemory[id]
    let stops = group.stops
    let holdsFocus = stops.contains { $0.identity == identity }
    if memory != nil || holdsFocus {
      let identities = stops.map(\.identity)
      if holdsFocus, let identity {
        groupMemory[id] = FocusGroupMemory(view: identity, stops: identities)
      } else if let memory {
        if identities.contains(memory.view) {
          groupMemory[id]?.stops = identities
        } else if let index = Self.neighbor(of: memory, in: identities) {
          standIns[memory.view] = stops[index]
          groupMemory[id] = FocusGroupMemory(view: identities[index], stops: identities)
        }
      }
    }
    for case .group(let inner) in group.members {
      updateMemory(of: inner, into: &standIns)
    }
  }

  /// Has each group that holds the focused view remember it.
  func rememberInGroups() {
    guard !groups.isEmpty, let identity else {
      return
    }
    for place in groupPlaces(of: identity) {
      let id = ObjectIdentifier(place.group.node)
      let stops = groupMemory[id]?.stops ?? place.group.stops.map(\.identity)
      groupMemory[id] = FocusGroupMemory(view: identity, stops: stops)
    }
  }
}

// MARK: - Moving in and between the groups

extension FocusRouter {
  /// Whether a move forward from `focused` to `target` would pass rows beyond `viewport`:
  /// the rest of `focused`, or some between the two that showing `target` scrolls past.
  private static func passesUnseen(
    from focused: Range<Int>, to target: Range<Int>, in viewport: Range<Int>
  ) -> Bool {
    let gap = target.lowerBound - viewport.upperBound
    return focused.upperBound > viewport.upperBound
      || gap + min(target.count, viewport.count) > viewport.count
  }

  /// The place of the view `identity` names in each group that holds it, outermost first.
  private func groupPlaces(of identity: NodeIdentity) -> [FocusGroupPlace] {
    var places: [FocusGroupPlace] = []
    _ = groups.contains { $0.find(identity, into: &places) }
    return places
  }

  /// The view of `group` that last had focus, in sight or not. Else the first in sight,
  /// or backward the last; with none in sight the nearest to what is, or in a group
  /// wholly out of sight the one at the end that `direction` comes from.
  private func entry(
    of group: FocusGroup, _ direction: FocusDirection
  ) -> RuntimeNode? {
    let stops = group.stops
    if let last = groupMemory[ObjectIdentifier(group.node)]?.view,
      let stop = stops.first(where: { $0.identity == last })
    {
      return stop
    }
    let isInSight = group.node.isVisible
    switch direction {
    case .backward:
      return stops.last(where: \.isVisible)
        ?? (isInSight ? stops.last { !$0.isPastSight } ?? stops.first : stops.last)
    case .forward:
      return stops.first(where: \.isVisible)
        ?? (isInSight ? stops.first(where: \.isPastSight) ?? stops.last : stops.first)
    }
  }

  /// Whether Tab, about to give focus to `node`, is to leave it as it stands: it enters a
  /// group that remembers no view at one that shows, but not from its first row.
  func entersInPlace(_ node: RuntimeNode) -> Bool {
    guard !groups.isEmpty, let group = groupPlaces(of: node.identity).first?.group,
      groupMemory[ObjectIdentifier(group.node)] == nil
    else {
      return false
    }
    return node.showsPastNearEnd(vertically: true, .forward)
  }

  /// The view one place along `stops`, wrapping, where an outermost group is one place.
  ///
  /// `focused` is where the focused view stands in `stops`; with `nil`, `slot` is how
  /// many of them stand before the place focus moves on from.
  func stop(
    _ direction: FocusDirection, among stops: [RuntimeNode], focused: Int?, slot: Int
  ) -> RuntimeNode? {
    var groupOfStop: [NodeIdentity: FocusGroup] = [:]
    for group in groups {
      for stop in group.stops {
        groupOfStop[stop.identity] = group
      }
    }
    var places: [(first: RuntimeNode, group: FocusGroup?)] = []
    var placeOfStop: [Int] = []
    var placeOfGroup: [ObjectIdentifier: Int] = [:]
    for stop in stops {
      let group = groupOfStop[stop.identity]
      // A layer's views can stand between those of a group, which is one place still.
      if let group, let place = placeOfGroup[ObjectIdentifier(group)] {
        placeOfStop.append(place)
        continue
      }
      if let group {
        placeOfGroup[ObjectIdentifier(group)] = places.count
      }
      placeOfStop.append(places.count)
      places.append((stop, group))
    }
    let next: Int
    switch direction {
    case .backward:
      let before = focused.map { placeOfStop[$0] - 1 }
      next = before ?? (slot > 0 ? placeOfStop[slot - 1] : -1)
    case .forward:
      let after = focused.map { placeOfStop[$0] + 1 }
      next = after ?? (slot < stops.count ? placeOfStop[slot] : places.count)
    }
    let place = places[(next + places.count) % places.count]
    return place.group.flatMap { entry(of: $0, direction) } ?? place.first
  }

  /// The groups `key` may move focus in, outermost first, and how; `nil` for any other
  /// key and while the focused view is in no group.
  func groupMoves(for key: Key?) -> (key: FocusGroupKey, places: [FocusGroupPlace])? {
    guard !groups.isEmpty, let identity, let key = key.flatMap(FocusGroupKey.init) else {
      return nil
    }
    let places = groupPlaces(of: identity)
    return places.isEmpty ? nil : (key, places)
  }

  /// What `key` does in the group of `place`; `nil` when the group does not lie along the
  /// key's axis or ends there, so the key goes on.
  ///
  /// From a focused view wholly out of sight the views a scroll view has left behind are
  /// passed over, so that focus goes to where the user has scrolled and never back.
  func step(_ key: FocusGroupKey, from place: FocusGroupPlace) -> FocusGroupStep? {
    guard let node, place.group.moves(vertically: key.isVertical) else {
      return nil
    }
    let members = place.group.members
    let isAway = !node.isVisible
    let target =
      switch key.direction {
      case .backward:
        target(in: members[..<place.index].reversed(), for: key, isAway: isAway)
      case .forward:
        target(in: members[(place.index + 1)...], for: key, isAway: isAway)
      }
    return target.map { target in
      FocusGroupStep(
        key: key, scroll: scroll(before: target, key), target: target,
        staysInPlace: isAway
          && target.showsPastNearEnd(vertically: key.isVertical, key.direction))
    }
  }

  /// The view an arrow that passes `members`, the nearest first, gives focus to: in a
  /// group that lies along the arrow the nearest one, in one across it the one that last
  /// had focus. When focus `isAway`, out of sight, only a view in sight or one the arrow
  /// is yet to scroll to counts.
  private func target(
    in members: some Sequence<FocusGroup.Member>, for key: FocusGroupKey, isAway: Bool
  ) -> RuntimeNode? {
    func counts(_ node: RuntimeNode) -> Bool {
      !isAway || node.isVisible || isAhead(node, key)
    }
    for member in members {
      let found: RuntimeNode?
      switch member {
      case .group(let group):
        if !group.moves(vertically: key.isVertical),
          let entry = entry(of: group, .forward), counts(entry)
        {
          return entry
        }
        found =
          switch key.direction {
          case .backward:
            target(in: group.members.reversed(), for: key, isAway: isAway)
          case .forward: target(in: group.members, for: key, isAway: isAway)
          }
      case .view(let node):
        found = counts(node) ? node : nil
      }
      if let found {
        return found
      }
    }
    return nil
  }

  /// Whether `target` lies beyond what a scroll view around it and the focused view
  /// shows, the way `key` goes.
  private func isAhead(_ target: RuntimeNode, _ key: FocusGroupKey) -> Bool {
    var ancestor = node?.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard let viewport = portNode.viewport, target.isWithin(portNode) else {
        continue
      }
      let range = target.outline(in: portNode).range(
        vertically: key.isVertical, key.direction)
      if range.lowerBound
        >= viewport.range(vertically: key.isVertical, key.direction).upperBound
      {
        return true
      }
    }
    return false
  }

  /// The arrows that move focus in the groups around the focused view, as the key legend
  /// lists them, each at the view it leads to: those no view of `reach` is offered first.
  /// One that scrolls before it moves focus is among them, and so is one that only scrolls
  /// to the rest of the focused view, with no view after it.
  func groupKeys(in reach: KeyReach) -> [DeclaredKey] {
    guard !groups.isEmpty, let node else {
      return []
    }
    return FocusGroupKey.arrows.compactMap { arrow in
      let key = Key(code: arrow)
      let leadsTo = firstStep(for: key, in: reach)?.target ?? shownFurther(by: key)
      guard let target = leadsTo else {
        return nil
      }
      // Below the priority of a key the program gives none, so that a narrow legend keeps
      // the way out before the way around.
      let declaration = KeyDeclaration(
        KeyPattern(arrow), label: node.environment.wording.legend.move,
        event: DescribedEvent(name: "focus"), priority: 490)
      return DeclaredKey(
        node: target.identity, declaration: declaration, stage: .focusMove,
        requiresFocus: false)
    }
  }

  /// The focused view, when no view of its groups lies the way `key` goes and a scroll view
  /// around it takes `key` to show more of it; `nil` otherwise.
  private func shownFurther(by key: Key) -> RuntimeNode? {
    guard let node, let moves = groupMoves(for: key),
      moves.places.contains(where: {
        $0.group.moves(vertically: moves.key.isVertical)
      }),
      moves.places.allSatisfy({ step(moves.key, from: $0) == nil }),
      scroll(before: node, moves.key) != nil
    else {
      return nil
    }
    return node
  }

  /// What a group does with `key`; `nil` when none has a use for it or a view is offered
  /// it first.
  private func firstStep(for key: Key, in reach: KeyReach) -> FocusGroupStep? {
    guard let moves = groupMoves(for: key),
      moves.places.contains(where: { step(moves.key, from: $0) != nil })
    else {
      return nil
    }
    return firstGroupStep(of: key, in: reach)
  }

  /// The innermost scroll view around the focused view that has more to show that way
  /// before focus moves to `target`: rows of the focused view, rows between the two, or,
  /// when `target` is outside it, any.
  private func scroll(
    before target: RuntimeNode, _ key: FocusGroupKey
  ) -> FocusGroupStep.Scroll? {
    guard let node else {
      return nil
    }
    let isForward = key.direction == .forward
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard portNode.holdsScrollPort, let view = portNode.view as? any _ProgramKeyView,
        let port = (view as? any _ScrollPortView)?.port
      else {
        continue
      }
      let viewport = Rect(origin: portNode.frame.origin, size: port.viewportSize)
      let offset = key.isVertical ? port.offset.row : port.offset.column
      let maximum = key.isVertical ? port.maximumOffset.row : port.maximumOffset.column
      guard isForward ? offset < maximum : offset > 0 else {
        continue
      }
      if target.isWithin(portNode) {
        let range = { (rect: Rect) in
          rect.range(vertically: key.isVertical, key.direction)
        }
        let passes = Self.passesUnseen(
          from: range(node.outline(in: portNode)),
          to: range(target.outline(in: portNode)),
          in: range(viewport))
        guard passes else {
          continue
        }
      }
      let arrow = Key(code: key.arrow)
      if let event = view.programKeys.first(where: { $0.key.matches(arrow) })?.event {
        return (portNode, view, event)
      }
    }
    return nil
  }

  /// Takes `step`, for `event`, and answers the record of it; `path` holds the views
  /// offered the event before.
  func take(
    _ step: FocusGroupStep, for event: InputEvent, path: [NodeIdentity]
  ) -> DispatchRecord {
    if let scroll = step.scroll, scroll.view.receive(scroll.event) == .handled {
      noteUserScroll(of: scroll.node)
      specialTaker = .scrollView(scroll.node.identity)
      let handler = Self.standIn(for: scroll.node).identity
      return DispatchRecord(
        event: event, disposition: .handled, handler: handler, stage: .program,
        describedEvent: scroll.event, path: path + [handler])
    }
    move(to: step.target, cause: .arrow)
    if step.staysInPlace {
      arrivalPart = .shown
    } else if step.key.direction == .backward {
      arrivalPart = step.key.isVertical ? .lastRow : .lastColumn
    }
    return DispatchRecord(
      event: event, disposition: .handled, stage: .focusMove, path: path)
  }
}

extension RuntimeNode {
  /// What the scroll view at the node has room to show; `nil` for any other view.
  fileprivate var viewport: Rect? {
    guard holdsScrollPort, let port = (view as? any _ScrollPortView)?.port else {
      return nil
    }
    return Rect(origin: frame.origin, size: port.viewportSize)
  }

  /// Whether the node shows, is larger than the innermost scroll view around it, and
  /// begins before what that shows, going `direction`.
  fileprivate func showsPastNearEnd(
    vertically: Bool, _ direction: FocusDirection
  ) -> Bool {
    guard isVisible else {
      return false
    }
    var ancestor = parent
    while let current = ancestor {
      if let viewport = current.viewport {
        let seen = viewport.range(vertically: vertically, direction)
        let range = frame.range(vertically: vertically, direction)
        return range.count > seen.count && range.lowerBound < seen.lowerBound
      }
      ancestor = current.parent
    }
    return false
  }

  /// The frame of the node, or of the outermost scroll view between it and `portNode`,
  /// which is all of it that `portNode` can show.
  fileprivate func outline(in portNode: RuntimeNode) -> Rect {
    var outline = frame
    var ancestor = parent
    while let current = ancestor, current !== portNode {
      outline = current.viewport ?? outline
      ancestor = current.parent
    }
    return outline
  }
}

extension Rect {
  fileprivate func range(vertically: Bool) -> Range<Int> {
    vertically ? rowRange : columnRange
  }

  /// The rows, or the columns, counted so that they grow the way `direction` goes.
  fileprivate func range(
    vertically: Bool, _ direction: FocusDirection
  ) -> Range<Int> {
    let range = range(vertically: vertically)
    switch direction {
    case .backward: return -range.upperBound..<(-range.lowerBound)
    case .forward: return range
    }
  }
}
