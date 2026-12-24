/// Keeps the program's focus values and the place of focus in step: gives focus to the
/// views the program names, and writes to each value the name of the view that has focus.
///
/// It knows the nodes of the ``_FocusNaming`` views and what each last read. The graph has
/// it settle once layout has placed the views; without such a view it has nothing to do.
final class FocusValueSettler {
  /// What one round of settling did.
  struct Outcome {
    /// Whether focus moved.
    var didMove = false
    /// Whether the program was written to, so the root must be evaluated again.
    var didWrite = false
    /// Whether the program asked for the focused view, which is to be brought into sight.
    var reveals = false
  }

  /// A write the program answered with another value, which is not repeated until focus
  /// moves or the program's value changes.
  private struct Refusal {
    let written: AnyHashable?
    let answer: AnyHashable?
    let focus: NodeIdentity?
  }

  /// A request for a view under a layer that takes the keys, which waits for the layer to
  /// close.
  private struct Wait {
    /// The view that had focus when the wait began.
    let focus: NodeIdentity?
  }

  /// A node of a ``_FocusNaming`` view and what the program's value was there.
  private struct NamedView {
    let node: RuntimeNode
    /// Whether the node left the graph with its name in the value: it takes part in one more
    /// round, to clear it.
    var hasLeft = false
    /// Whether the value was read, so that ``now`` says what it was.
    var isRead = false
    /// The value the last round left, which tells a change of the program from its own
    /// write; `nil` before the first, so that a value the program starts with asks.
    var seen: AnyHashable?
    /// The value as the round began.
    var start: AnyHashable?
    /// The value when it was last read, as the round began or after a write in it.
    var now: AnyHashable?
    /// The nodes whose value once differed from this one when both were read, so is another
    /// value of the program.
    var apart: Set<ObjectIdentifier> = []
    var refusal: Refusal?
    /// For a view the program named under a layer that takes the keys, what had focus then.
    var wait: Wait?

    var name: AnyHashable? {
      naming.focusName
    }

    var naming: any _FocusNaming {
      guard let naming = node.view as? any _FocusNaming else {
        preconditionFailure("A node that names its focus holds a view with a name.")
      }
      return naming
    }

    /// Whether the program changed the value to the view's name, or did while a layer took
    /// the focus, as of the start of the round.
    var isAsked: Bool {
      !hasLeft && start != nil && (wait != nil || start != seen) && start == name
    }

    /// Whether both views read one value of the program, as far as reading can tell: their
    /// values are of one type and have been alike each time both were read.
    func shares(with other: Self) -> Bool {
      naming.focusValueType == other.naming.focusValueType
        && !apart.contains(ObjectIdentifier(other.node))
    }

    func holds(_ view: NodeIdentity?) -> Bool {
      view.map(node.identity.isPrefix) ?? false
    }
  }

  /// How many rounds that move focus or write to the program one settling takes at most.
  private static let maximumRounds = 2

  /// The rounds since ``begin()`` that moved focus or wrote to the program.
  private var rounds = 0
  /// The view that had focus when the last round ended.
  private var settledFocus: NodeIdentity?
  private var views: [NamedView] = []

  /// Whether no view has a name, so settling has nothing to do.
  var isEmpty: Bool {
    views.isEmpty
  }

  func add(_ node: RuntimeNode) {
    views.append(NamedView(node: node))
  }

  /// Forgets `node`, which leaves the graph, after one more round if its value has its name.
  ///
  /// Any other value has nothing to clear, so it is not read again: what its binding reads
  /// may have gone with the node.
  func remove(_ node: RuntimeNode) {
    guard let index = views.firstIndex(where: { $0.node === node }) else {
      return
    }
    if views[index].now == views[index].name {
      views[index].hasLeft = true
    } else {
      views.remove(at: index)
      forget([ObjectIdentifier(node)])
    }
  }

  /// Removes `nodes`, which are about to be released, from what the others are apart from,
  /// since a later node may have the identifier of a released one.
  private func forget(_ nodes: [ObjectIdentifier]) {
    for index in views.indices where !views[index].apart.isEmpty {
      views[index].apart.subtract(nodes)
    }
  }

  /// Starts a settling, which has its rounds before it.
  func begin() {
    rounds = 0
  }

  /// Whether focus has moved to `focus` since the last round.
  func isOwed(for focus: NodeIdentity?) -> Bool {
    !views.isEmpty && focus != settledFocus
  }
}

// MARK: - Settling

extension FocusValueSettler {
  /// Takes one round: reads the program's values, gives focus to the view the program
  /// named, writes the names of the views that hold focus, and clears the values that name
  /// a view that does not.
  ///
  /// `isCovered` says whether a layer that takes the keys is open over a node. Once the
  /// settling has had its rounds, what the values are then stands.
  func settle(
    _ router: FocusRouter, isCovered: (RuntimeNode) -> Bool
  ) -> Outcome {
    readNow()
    for index in views.indices {
      views[index].start = views[index].now
    }
    var outcome = Outcome()
    let isSpent = rounds == Self.maximumRounds
    meetRequests(router, isSpent: isSpent, isCovered: isCovered, into: &outcome)
    for index in views.indices {
      views[index].seen = views[index].start
      if let refusal = views[index].refusal,
        refusal.focus != router.identity || refusal.answer != views[index].start
      {
        views[index].refusal = nil
      }
    }

    let holders = holders(of: router.focusAndWaysBack)
    for (place, index) in holders.enumerated()
    where !holders[..<place].contains(where: { views[$0].shares(with: views[index]) }) {
      write(index, isFocused: true, router, isSpent: isSpent, into: &outcome)
    }
    for index in views.indices
    where !holders.contains(where: { $0 == index || views[$0].shares(with: views[index]) }
    ) {
      write(index, isFocused: false, router, isSpent: isSpent, into: &outcome)
    }

    let left = views.filter(\.hasLeft).map { ObjectIdentifier($0.node) }
    if !left.isEmpty {
      views.removeAll(where: \.hasLeft)
      forget(left)
    }
    settledFocus = router.identity
    if outcome.didMove || outcome.didWrite {
      rounds += 1
    }
    return outcome
  }

  /// Gives focus to the first of the views the program named that can take it, unless it
  /// is in a view of that name already, and has those under a layer wait.
  private func meetRequests(
    _ router: FocusRouter, isSpent: Bool, isCovered: (RuntimeNode) -> Bool,
    into outcome: inout Outcome
  ) {
    let asked = views.indices.filter { views[$0].isAsked }
    let waiting = views.indices.filter { views[$0].wait != nil }
    guard !asked.isEmpty || !waiting.isEmpty else {
      return
    }
    let focus = router.identity
    let covered = asked.filter { isCovered(views[$0].node) && !views[$0].holds(focus) }
    var met: Int?
    if !isSpent {
      let open = asked.filter { !covered.contains($0) }
      if let target = target(of: open, among: router.tabOrder) {
        met = target.index
        let isThere = views.contains {
          !$0.hasLeft && $0.holds(focus) && $0.name == views[target.index].name
            && $0.shares(with: views[target.index])
        }
        if !isThere {
          router.place(target.stop)
          outcome.didMove = true
        }
      } else {
        met = open.first { views[$0].holds(focus) }
      }
      outcome.reveals = met != nil
    }
    for index in Set(asked).union(waiting) {
      let waits =
        covered.contains(index)
        && met.map { !views[$0].shares(with: views[index]) } ?? true
      views[index].wait = waits ? views[index].wait ?? Wait(focus: focus) : nil
    }
  }

  /// The views that hold the first of `places`, innermost first, then those that hold the
  /// next.
  private func holders(of places: [NodeIdentity]) -> [Int] {
    var holders: [Int] = []
    for place in places {
      holders += views.indices
        .filter { !views[$0].hasLeft && views[$0].holds(place) && !holders.contains($0) }
        .sorted { views[$0].node.depth > views[$1].node.depth }
    }
    return holders
  }

  /// Sets the program's value to the name of the view at `index`, or to `nil`, unless it is
  /// that already, the program changed it during this round, a waiting request holds it, or
  /// the program refused it; and notes for every view that reads the value what it is now.
  private func write(
    _ index: Int, isFocused: Bool, _ router: FocusRouter, isSpent: Bool,
    into outcome: inout Outcome
  ) {
    let view = views[index]
    let value = isFocused ? view.name : nil
    guard view.now != value, view.now == view.start,
      !isHeldBack(
        view, focus: isFocused && view.holds(router.identity) ? router.identity : nil)
    else {
      return
    }
    if let refusal = view.refusal, refusal.written == value {
      return
    }
    if !isSpent {
      view.naming.writeFocus(isFocused: isFocused)
      outcome.didWrite = true
      readNow()
    }
    let answer = views[index].now
    for other in views.indices where views[other].shares(with: views[index]) {
      if !isSpent {
        views[other].seen = value
      }
      if answer != value {
        views[other].refusal = Refusal(
          written: value, answer: answer, focus: router.identity)
      }
    }
  }

  /// Reads every value again, and notes which views read values that differ.
  private func readNow() {
    var changed: [Int] = []
    for index in views.indices {
      let value = views[index].naming.readFocus()
      if !views[index].isRead || value != views[index].now {
        views[index].isRead = true
        views[index].now = value
        changed.append(index)
      }
    }
    // Most pages have one value, which every view reads alike.
    guard !changed.isEmpty, views.contains(where: { $0.now != views[0].now }) else {
      return
    }
    // Two that did not change were compared when one of them last did.
    for index in changed {
      let node = ObjectIdentifier(views[index].node)
      for other in views.indices where views[other].now != views[index].now {
        views[index].apart.insert(ObjectIdentifier(views[other].node))
        views[other].apart.insert(node)
      }
    }
  }

  /// Whether a request that waits under a layer keeps the value of `view` as it is. `focus`
  /// is the focused view when `view` holds it: a move since the request began to wait takes
  /// the value over.
  private func isHeldBack(_ view: NamedView, focus: NodeIdentity?) -> Bool {
    views.contains {
      guard let wait = $0.wait, $0.shares(with: view) else {
        return false
      }
      return focus == nil || focus == wait.focus
    }
  }
}

// MARK: - Finding the view a name gives focus to

extension FocusValueSettler {
  /// The first of `stops` that prefers default focus, else the first.
  private static func preferred(_ stops: [RuntimeNode]) -> RuntimeNode? {
    stops.first { stop in
      var ancestor: RuntimeNode? = stop
      while let node = ancestor {
        if let preferring = node.view as? any _DefaultFocusPreferring {
          return preferring.prefersDefaultFocus
        }
        ancestor = node.parent
      }
      return false
    } ?? stops.first
  }

  /// The view of `stops` the program asks focus for with a name it has just set, or one that
  /// waited for a layer to close; `nil` when it asks for none of them.
  func requested(among stops: [RuntimeNode]) -> RuntimeNode? {
    read()
    return target(of: views.indices.filter { views[$0].isAsked }, among: stops)?.stop
  }

  /// The view of `stops` that has focus by the name the program's value has now, within
  /// `isIncluded`, the views with a name in the part of the tree focus is to be placed in;
  /// `nil` when no value names one.
  ///
  /// A name inside a named group is the more exact, so the innermost counts, and a group
  /// gives focus to a view that shows before one that is scrolled away.
  func named(
    among stops: [RuntimeNode], where isIncluded: (RuntimeNode) -> Bool
  ) -> RuntimeNode? {
    read()
    let named = views.indices.filter { index in
      !views[index].hasLeft && views[index].start != nil
        && views[index].start == views[index].name && isIncluded(views[index].node)
        && stops.contains { views[index].holds($0.identity) }
    }
    let innermost = named.filter { index in
      !named.contains { $0 != index && views[index].holds(views[$0].node.identity) }
    }
    guard let index = target(of: innermost, among: stops)?.index else {
      return nil
    }
    let inside = stops.filter { views[index].holds($0.identity) }
    return Self.preferred(inside.filter(\.isVisible)) ?? Self.preferred(inside)
  }

  private func read() {
    for index in views.indices where !views[index].hasLeft {
      views[index].start = views[index].naming.readFocus()
    }
  }

  /// The first in document order of the views at `indices` that is one of `stops` or holds
  /// one, with the stop it gives focus to: its default field.
  private func target(
    of indices: [Int], among stops: [RuntimeNode]
  ) -> (index: Int, stop: RuntimeNode)? {
    var first: (index: Int, position: Int)?
    for index in indices {
      guard let position = stops.firstIndex(where: { views[index].holds($0.identity) })
      else {
        continue
      }
      // Of nested views whose first stop is the same, the outer one comes first.
      if let found = first,
        (found.position, views[found.index].node.depth)
          <= (position, views[index].node.depth)
      {
        continue
      }
      first = (index, position)
    }
    guard let first else {
      return nil
    }
    let inside = stops[first.position...].filter {
      views[first.index].holds($0.identity)
    }
    return Self.preferred(inside).map { (first.index, $0) }
  }
}
