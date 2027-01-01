import TesseraTerminalCore

/// A named invariant over a ``Projection``.
///
/// Every rule is a pure function of the projection: it reads no graph and no screen beyond
/// what the projection holds, so it runs on a crafted value as well as on a live run and
/// presses no key. The rule ids are stable kebab-case
/// names that a scenario's `check` statement writes. From 1.0, a rule added in a minor
/// release runs only when it is named and joins bare `check` at the next major, so a release
/// cannot fail an app's CI with a rule the app never asked for.
package enum CheckRule: String, CaseIterable, Sendable {
  /// More than one node is focused, or the node that is focused is not the graph's focused
  /// identity. The owner of a layer that holds the layer's keys and asks for no focus, as
  /// a menu's trigger may, is not a focused view.
  case exactlyOneFocus = "exactly-one-focus"

  /// The focused node shows no cell: its frame cut by its clip is empty. A focused view
  /// scrolled out of sight keeps focus, so this is a warning, and it holds back when the
  /// user did the scrolling: a node, or a scroll view that holds it, whose state shows
  /// `wheeled` as `true` was moved by the user last.
  case focusedVisible = "focused-visible"

  /// The graph's focused identity, or an entry of its focus order, is not a node.
  case focusResolves = "focus-resolves"

  /// A leaf's content is placed outside its clip.
  case frameInsideClip = "frame-inside-clip"

  /// A layer opens beside a name no view has, so it closes, or beside one more than one
  /// view in sight has, so it is beside the first. The view named can leave in the step
  /// that closes the layer, so this is a warning.
  case layerAnchorResolves = "layer-anchor-resolves"
  /// An exclusive layer is open and Escape is declared nowhere in it, by the layer itself
  /// or by a view in it, so no key leaves it.
  ///
  /// The layer that has the keys is judged. A layer declares Escape unless a view in it
  /// captures input, and then only that view's declaration counts.
  case layerHasWayOut = "layer-has-way-out"

  /// A key the key legend lists is not handled by the view it names: the graph takes it itself
  /// by moving focus, or routing offers it first to another view.
  ///
  /// The key is handled when, at this frame, the first view routing offers it to is the view
  /// the legend names, which is what the projection's `legend` records for each key. Whether
  /// that view then takes the event from its `receive`, or an earlier one declines it, is the
  /// app's own code and is known only by pressing the key.
  case legendKeysHandled = "legend-keys-handled"

  /// A view measured more than the size it was offered on a constrained axis.
  case measuredWithinProposal = "measured-within-proposal"

  /// A node is still dirty after a completed pass.
  case noDirtyAfterPass = "no-dirty-after-pass"

  /// A part, or a view with no parts, that a press acts on and no key reaches: the view
  /// that takes the press is not in the focus order, and no key that it or a view inside it
  /// declares, and that routing hands to the declaring view, sends an event of the press's
  /// name. A view around the declaring view that routing hands the key to and that declares
  /// the same key, as a button group does, counts when the declaring view is the first
  /// inside it to declare the key, as the group presses that one. The event of a press is
  /// the one its click sends, so a view that acts on the release is judged by that event.
  ///
  /// The rule matches events by name only, which does not say which part a key acts on:
  /// each of `[` and `]` counts for every tab, as each sends `select` as a press on a tab
  /// does, and a key that reaches a part by another event does not count, as a table's
  /// Page Down that turns the page a pagination's next arrow also turns. A key declared around
  /// the view and not inside it does not count. A key that sends the event from a view
  /// counts for every part of that view whose press sends that event, so one tab with a
  /// key counts for every tab. A view in the focus order counts as reached, since Tab
  /// brings its keys; whether those keys move to every part it draws is not known without
  /// pressing them. A part that only opens a menu is reached by a key that sends what
  /// the menu's rows send, as the keys that step through a tab bar reach the entries its
  /// `More` holds. A press that sends `consume` is taken and changes nothing, so there is
  /// nothing for a key to reach.
  /// While a view captures input, only the parts and views on or inside it are judged, as
  /// only its keys are offered until it lets go, and so a button inside it is flagged when
  /// the capturing view declares the button's key and sends it under its own event name, as
  /// a confirm does with its buttons' keys. Parts of one view of one role whose press
  /// sends one event are reported once, on the view.
  /// While an exclusive layer is open, a press on the page it covers needs no key, as it
  /// closes the layer, and neither does one on the layer's owner. An owner that holds the
  /// layer's keys itself, as an open picker with a search does, is reached as a focused view
  /// is. A press on what a layer holds is also reached by a key the layer's owner
  /// declares under the press's event name, as a menu's Enter reaches its rows.
  case pressesHaveKeys = "presses-have-keys"

  /// A terminal requirement does not roll up from the node that asks for it to the graph.
  case requirementsAggregate = "requirements-aggregate"

  /// A node that scrolls is scrolled outside its content: its state shows `scroll`,
  /// `content`, and `viewport`, in rows, and `scroll` is not in `0...max(content - viewport,
  /// 0)`, or its state shows `scrollColumns`, `contentColumns`, and `viewportColumns` and
  /// the same is not so of the columns. A node whose state does not show all three keys of
  /// an axis is not judged on that axis.
  case scrollOffsetWithinContent = "scroll-offset-within-content"

  /// The focused node draws its selected row outside its own viewport or outside its clip:
  /// its state shows `selectedRow`, `scroll`, `viewport`, and `wheeled`, and the row is not
  /// among the `viewport` rows from `scroll`, or the line it is drawn on is cut by the
  /// node's clip. The line is the node's frame row, plus `viewportLine` (the line of the
  /// frame on which row `scroll` is drawn, 0 for a node that does not show it), plus the
  /// row's distance from `scroll`. A node that shows no cell is `focused-visible`'s to
  /// report. The user may have scrolled the row away, so a node whose own state shows
  /// `wheeled` as `true` is not judged, and one held by a scroll view whose state shows
  /// `wheeled` as `true` is judged on its own viewport only, not on its clip. A node whose
  /// state does not show `wheeled` is not judged.
  case selectionVisible = "selection-visible"

  /// Two children of one container show a cell in common.
  case siblingsDisjoint = "siblings-disjoint"

  /// The focus order Tab cycles through is not a cycle of distinct focusable views that show
  /// a cell, or that a scroll view holds out of sight and brings in when Tab reaches them,
  /// or the focused view is not one of them. While an exclusive layer is open the order is
  /// the layer's, and an owner that holds its keys and asks for no focus is not a focused
  /// view, and one that asks for focus and has no view in its layer to give it to stays
  /// focused outside the order.
  case tabCycleTerminates = "tab-cycle-terminates"

  /// Two children of one collection carry the same id.
  ///
  /// A `ForEach` keys each child by its id, so a repeated id gives two nodes with one
  /// identity path, and nothing can tell them apart: an event, focus, or state kept for one
  /// reaches the other. The collection is the node whose `children` list a path twice.
  case uniqueCollectionIds = "unique-collection-ids"

  /// How a violation of a rule counts.
  package enum Severity: String, Sendable {
    case error
    case warning
  }

  /// Every rule, in the order bare `check` runs them. The cases are declared in alphabetical
  /// order, so this list is what `allCases` is.
  package static let allCases: [Self] = [
    .noDirtyAfterPass, .frameInsideClip, .measuredWithinProposal, .siblingsDisjoint,
    .requirementsAggregate, .scrollOffsetWithinContent, .exactlyOneFocus, .focusResolves,
    .focusedVisible, .selectionVisible, .tabCycleTerminates, .legendKeysHandled,
    .layerHasWayOut, .layerAnchorResolves, .uniqueCollectionIds, .pressesHaveKeys,
  ]

  /// The rule ids, in the order bare `check` runs them, for the error that names the
  /// vocabulary.
  package static var accepted: String {
    allCases.map(\.rawValue).joined(separator: ", ")
  }

  /// How a violation of the rule counts.
  ///
  /// An error fails the `check` statement. A warning is reported and does not fail a bare
  /// `check`, because what it flags can be meant: content clipped on purpose, a focused
  /// view scrolled out of sight, a control a kind offers only to the pointer. Naming the
  /// rule asks for it to hold, so a named rule fails on a warning too.
  package var severity: Severity {
    switch self {
    case .focusedVisible, .frameInsideClip, .layerAnchorResolves, .pressesHaveKeys,
      .selectionVisible:
      .warning
    case .exactlyOneFocus, .focusResolves, .layerHasWayOut, .legendKeysHandled,
      .measuredWithinProposal, .noDirtyAfterPass, .requirementsAggregate,
      .scrollOffsetWithinContent, .siblingsDisjoint, .tabCycleTerminates,
      .uniqueCollectionIds:
      .error
    }
  }
}

/// One invariant that does not hold, on one node.
package struct Violation: Encodable, Equatable, Sendable {
  /// The id of the rule, such as `siblings-disjoint`.
  package var rule: String

  /// `error` or `warning`.
  package var severity: String

  /// The identity path of the node the rule found at fault.
  package var node: String

  /// What is wrong, with the numbers that show it.
  package var detail: String

  /// The line a human reads: the severity, the rule, the node, and the detail.
  package var text: String {
    "\(severity) \(rule) \(node): \(detail)"
  }
}

/// The library's containers whose children overlap by contract, by module-qualified name.
///
/// Every other container is held to disjoint children, an app's own type of the same short
/// name and an app's own `Layout` included, so a new overlay, popover, or modal container
/// must join this list or `siblings-disjoint` fails loudly on it.
private let overlappingContainers: Set<String> = ["TesseraLayout.ZStack"]

/// The library's layouts whose children overlap by contract, by module-qualified name: a
/// border's ring is drawn over the whole of its bounds, a box's ring is drawn under its
/// content and behind its titles, and a background or overlay layer is drawn over the
/// view it decorates, a toast's ring and blanks are drawn under its content, a carousel's
/// chrome is drawn under its slides, a slide's ring and fading share its cells, a
/// message's block lies under its body and its fill or fading over it, a questionnaire's
/// written answer is typed over the line its figure keeps for it, a stack trace's button
/// is drawn over cells its rows leave blank, and an image's content and box label are
/// drawn over its picture. A layout is keyed by the module of the container that holds
/// it, `TesseraLayout`, not the one that declares it.
private let overlappingLayouts: Set<String> = [
  "TesseraLayout._BorderLayout", "TesseraLayout._BoxLayout",
  "TesseraLayout._LayeredLayout",
  "TesseraLayout.CarouselSlideFrame", "TesseraLayout.CarouselTrack",
  "TesseraLayout.ImageLayout", "TesseraLayout.MessageLayout",
  "TesseraLayout.QuestionsLayout",
  "TesseraLayout.StacktraceCopyLayout", "TesseraLayout.ToastLayout",
]

/// The library's views that lie under or over their siblings by contract, by
/// module-qualified name: an overlay's title row and body thumb stand on its edges, and
/// its head over the blank that sets it off, a scroll's fading edges, its pill with the
/// blank beside it, and its chip lie over the rows in sight, and a split's ring stands
/// around its panes and a pane's thumb on its edge, and a cut column's mark over its own
/// cells. Their other parts are held to disjoint cells.
private let overlappingParts: Set<String> = splitLineViews.union([
  "TesseraLayout._CutMark", "TesseraWidgets.ScrollFade", "TesseraWidgets.ScrollTagButton",
  "TesseraWidgets.ScrollTagGap",
  "TesseraWidgets._OverlayEdges", "TesseraWidgets._OverlayBlank",
])

/// The library's containers whose descendants are clipped on purpose, by module-qualified
/// name, so a clipped leaf under one is the container doing its job.
private let scrollingContainers: Set<String> = [
  "TesseraWidgets.Carousel", "TesseraWidgets.ScrollView", "TesseraWidgets.ScrollViewport",
]

extension Projection.Node {
  /// The integer the node's state shows under `key`, or `nil` when it shows none.
  fileprivate func stateInteger(_ key: String) -> Int? {
    state?[key].flatMap { Int($0) }
  }

  /// Whether this node is one of `containers`, by its module-qualified type.
  fileprivate func isOne(of containers: Set<String>) -> Bool {
    containers.contains("\(module).\(type)")
  }

  /// Whether this node is placed by one of `layouts`, by its module-qualified name.
  fileprivate func isPlaced(by layouts: Set<String>) -> Bool {
    layout.map { layouts.contains("\(module).\($0)") } ?? false
  }
}

/// One projection, indexed for the rules.
private struct CheckContext {
  let projection: Projection
  let byPath: [String: Projection.Node]

  /// The layer that has the keys: the one that names their holder, as a shared layer with
  /// focus does, else the topmost of those that take them from everything below.
  private var keyLayer: Projection.Layer? {
    projection.layers.last { $0.keyHolder != nil }
      ?? projection.layers.last(where: \.takesKeys)
  }

  /// The owner of the layer that has the keys, when it holds them itself and its view asks
  /// for no focus, as a menu's trigger may: then no view is focused.
  private var keyOwner: String? {
    guard let layer = keyLayer, projection.focus.focused == layer.owner,
      byPath[layer.owner]?.focusable == false
    else {
      return nil
    }
    return layer.owner
  }

  /// The owner of the topmost layer that takes the keys from everything below it, when it
  /// does not hold them itself. A press still reaches it, unlike the rest of the page the
  /// layer covers, and needs no key while the layer is open.
  private var coveredOwner: String? {
    projection.layers.last(where: \.takesKeys)
      .flatMap { $0.owner == projection.focus.focused ? nil : $0.owner }
  }

  /// The focused node: the one flagged focused, or else the graph's focused identity,
  /// neither of them the ``keyOwner``, which only holds the keys of its layer.
  private var focusedNode: Projection.Node? {
    projection.nodes.first { $0.focused && $0.path != keyOwner }
      ?? projection.focus.focused.flatMap { $0 == keyOwner ? nil : byPath[$0] }
  }

  init(_ projection: Projection) {
    self.projection = projection
    byPath = Dictionary(projection.nodes.map { ($0.path, $0) }) { first, _ in first }
  }

  func violation(_ rule: CheckRule, _ node: Projection.Node, _ detail: String)
    -> Violation
  {
    Violation(
      rule: rule.rawValue, severity: rule.severity.rawValue, node: node.path,
      detail: detail)
  }

  /// Whether `path` owns the layer that has the keys and holds them itself, there being
  /// nothing Tab could stop on: the focus order is empty and the layer shows no view that
  /// asks for focus, as under the trigger of an open select. Tab has nowhere to go until
  /// the layer closes.
  private func holdsItsLayer(_ path: String, order: [String]) -> Bool {
    guard let layer = keyLayer, layer.owner == path, order.isEmpty else {
      return false
    }
    return !projection.nodes.contains { node in
      node.focusable && isWithin(node.path, layer.root)
        && !(visible(node)?.isEmpty ?? true)
    }
  }

  /// The node whose layout places `node`'s children: `node` itself, or the nearest ancestor
  /// that is not a view list when `node` is one.
  func placingContainer(of node: Projection.Node) -> Projection.Node {
    var current = node
    while current.isList, let parent = current.parent.flatMap({ byPath[$0] }) {
      current = parent
    }
    return current
  }

  /// A node still marked for layout or rendering once the pass that drew the screen is over.
  func noDirtyAfterPass() -> [Violation] {
    projection.nodes.compactMap { node in
      let flags = [
        node.needsLayout ? "needsLayout" : nil, node.needsRender ? "needsRender" : nil,
      ].compactMap(\.self)
      guard !flags.isEmpty else {
        return nil
      }
      return violation(
        .noDirtyAfterPass, node,
        "still dirty after pass \(projection.pass): \(flags.joined(separator: ", "))")
    }
  }

  /// More than one node flagged focused, a flagged node that is not the graph's focused
  /// identity, or a focused identity whose node is not flagged. A focused identity that is no
  /// node is `focus-resolves`' to report.
  func exactlyOneFocus() -> [Violation] {
    let flagged = projection.nodes.filter(\.focused)
    var violations: [Violation] = []
    for node in flagged.dropFirst() {
      violations.append(
        violation(
          .exactlyOneFocus, node,
          "is focused as well as \(flagged[0].path); one view at most holds focus"))
    }
    if let first = flagged.first, projection.focus.focused != first.path {
      violations.append(
        violation(
          .exactlyOneFocus, first,
          "is focused, but the graph's focused view is "
            + "\(projection.focus.focused ?? "none")"))
    }
    if flagged.isEmpty, let path = projection.focus.focused, path != keyOwner,
      let node = byPath[path]
    {
      violations.append(
        violation(
          .exactlyOneFocus, node,
          "is the graph's focused view and is not drawn as focused"
        ))
    }
    return violations
  }

  /// A focused identity, or a focus order entry, that is not a node of the projection.
  func focusResolves() -> [Violation] {
    var violations: [Violation] = []
    if let path = projection.focus.focused, byPath[path] == nil {
      violations.append(
        Violation(
          rule: CheckRule.focusResolves.rawValue,
          severity: CheckRule.focusResolves.severity.rawValue, node: path,
          detail: "is the graph's focused view and is not a node"))
    }
    for path in projection.focus.order where byPath[path] == nil {
      violations.append(
        Violation(
          rule: CheckRule.focusResolves.rawValue,
          severity: CheckRule.focusResolves.severity.rawValue, node: path,
          detail: "is in the focus order and is not a node"))
    }
    return violations
  }

  /// Whether the user moved `node`, or a scroll view that holds it, last: the state of the
  /// node or of an ancestor shows `wheeled` as `true`. A node that does not show it counts
  /// as not moved.
  private func isWheeled(_ node: Projection.Node) -> Bool {
    var cursor: Projection.Node? = node
    while let current = cursor {
      if current.state?["wheeled"] == "true" {
        return true
      }
      cursor = current.parent.flatMap { byPath[$0] }
    }
    return false
  }

  /// Whether the user moved a scroll view that holds `node`, last: the state of an ancestor
  /// shows `wheeled` as `true`.
  private func isHeldWheeled(_ node: Projection.Node) -> Bool {
    node.parent.flatMap { byPath[$0] }.map(isWheeled) ?? false
  }

  /// A focused node whose frame, cut by its clip, shows no cell, unless the user scrolled
  /// it out of sight.
  func focusedVisible() -> [Violation] {
    guard
      let node = focusedNode,
      visible(node)?.isEmpty ?? true,
      !isWheeled(node)
    else {
      return []
    }
    return [
      violation(
        .focusedVisible, node,
        "is focused and shows no cell: frame \(node.frame.text), clip \(node.clip.text)")
    ]
  }

  /// A node whose offset is not in `0...max(content - viewport, 0)` on an axis whose three
  /// state keys it shows.
  func scrollOffsetWithinContent() -> [Violation] {
    let axes = [
      (offset: "scroll", content: "content", viewport: "viewport"),
      (offset: "scrollColumns", content: "contentColumns", viewport: "viewportColumns"),
    ]
    return projection.nodes.flatMap { node in
      axes.compactMap { axis -> Violation? in
        guard let offset = node.stateInteger(axis.offset),
          let content = node.stateInteger(axis.content),
          let viewport = node.stateInteger(axis.viewport)
        else {
          return nil
        }
        let last = max(content - viewport, 0)
        guard offset < 0 || offset > last else {
          return nil
        }
        return violation(
          .scrollOffsetWithinContent, node,
          "`\(axis.offset)` is \(offset), outside 0...\(last): `\(axis.content)` is "
            + "\(content) and `\(axis.viewport)` is \(viewport)")
      }
    }
  }

  /// A focused node that shows a cell and `wheeled`, and draws its selected row outside its
  /// viewport or outside its clip, unless the user scrolled the row away.
  func selectionVisible() -> [Violation] {
    guard
      let node = focusedNode,
      let row = node.stateInteger("selectedRow"),
      let scroll = node.stateInteger("scroll"),
      let viewport = node.stateInteger("viewport"),
      let wheeled = node.state?["wheeled"],
      wheeled != "true",
      !(visible(node)?.isEmpty ?? true)
    else {
      return []
    }
    let offset = row - scroll
    guard (0..<viewport).contains(offset) else {
      return [
        violation(
          .selectionVisible, node,
          "is focused and its selected row \(row) is outside its viewport: rows "
            + "\(scroll)..<\(scroll + viewport) show")
      ]
    }
    guard !isHeldWheeled(node) else {
      return []
    }
    let line = node.frame.row + (node.stateInteger("viewportLine") ?? 0) + offset
    let drawn = Rect(
      column: node.frame.column, row: line, columns: node.frame.columns, rows: 1)
    guard drawn.intersection(node.clip.rect) == nil else {
      return []
    }
    return [
      violation(
        .selectionVisible, node,
        "is focused and its selected row \(row) is drawn on line \(line), outside its clip "
          + "\(node.clip.text)")
    ]
  }

  /// A focus order Tab cannot cycle through: an entry listed twice, an entry that is not a
  /// focusable node, an entry that shows no cell and that no scrolling can bring into
  /// sight, or a focused view that shows a cell and is outside the order. Tab moves to the
  /// next entry of the order and wraps from the last to the first, so an order of distinct
  /// focusable views that holds the focused view is a cycle that returns to where it
  /// started after one press for each view. An entry a scroll view holds out of sight shows
  /// its cells once Tab brings it in, so it is a stop as any other.
  func tabCycleTerminates() -> [Violation] {
    let order = projection.focus.order
    var violations: [Violation] = []
    var seen: Set<String> = []
    for path in order {
      let copies = projection.nodes.filter { $0.path == path }
      guard let node = copies.first else {
        continue  // not a node: `focus-resolves` reports it
      }
      if !seen.insert(path).inserted {
        violations.append(
          violation(
            .tabCycleTerminates, node,
            "is in the focus order more than once, so Tab reaches it twice in one cycle"))
      } else if !copies.contains(where: \.focusable) {
        violations.append(
          violation(
            .tabCycleTerminates, node,
            "is in the focus order and its view does not ask for focus"))
      } else if !copies.contains(where: {
        $0.focusable && !(reach(of: $0).own?.isEmpty ?? true)
      }) {
        violations.append(
          violation(
            .tabCycleTerminates, node,
            "is in the focus order and shows no cell: Tab would stop on a view nobody sees"
          ))
      }
    }
    if let path = projection.focus.focused, path != keyOwner, let node = byPath[path],
      !order.contains(path), !holdsItsLayer(path, order: order),
      !(visible(node)?.isEmpty ?? true)
    {
      violations.append(
        violation(
          .tabCycleTerminates, node,
          "is the graph's focused view and is not in the focus order, so Tab cannot return to it"
        ))
    }
    return violations
  }

  /// A key the legend lists that the view it names never sees: the graph answers it itself
  /// by moving focus (Tab and Shift-Tab while any view takes focus), or routing offers it
  /// first to another view, as an earlier focusable view that declares the same key does, or
  /// a focused view that takes typed characters without declaring them. The Tab and the
  /// arrows of a focus group the graph lists itself, which
  /// ``Projection/LegendKey/leadsTo`` marks, are its to answer.
  func legendKeysHandled() -> [Violation] {
    projection.legend.compactMap { entry in
      let reason: String
      if entry.leadsTo != nil, entry.stage == "focusMove" || entry.stage == "program" {
        return nil
      } else if entry.stage == "focusMove" {
        reason = "the graph answers it by moving focus, so no view is offered it"
      } else if entry.handler != entry.node {
        let first =
          entry.handler.map { "\($0) (\(entry.stage ?? "unrouted"))" } ?? "no view"
        reason = "routing offers it first to \(first), so \(entry.node) is not reached"
      } else {
        return nil
      }
      return Violation(
        rule: CheckRule.legendKeysHandled.rawValue,
        severity: CheckRule.legendKeysHandled.severity.rawValue, node: entry.node,
        detail:
          "the legend lists \(entry.key) (\(entry.label)) and it is not handled: \(reason)"
      )
    }
  }

  /// The names a layer opened beside in the last step that do not say which view they mean.
  func layerAnchorResolves() -> [Violation] {
    (projection.layerAnchorProblems ?? []).map { problem in
      Violation(
        rule: CheckRule.layerAnchorResolves.rawValue,
        severity: CheckRule.layerAnchorResolves.severity.rawValue, node: problem.owner,
        detail: problem.text)
    }
  }

  /// The layer that has the keys, when it is an exclusive one and no declaration of Escape
  /// is in it or on its owner.
  func layerHasWayOut() -> [Violation] {
    guard let layer = keyLayer, layer.takesKeys,
      !projection.declarations.contains(where: {
        $0.key == "Escape" && ($0.node == layer.owner || isWithin($0.node, layer.root))
      })
    else {
      return []
    }
    return [
      Violation(
        rule: CheckRule.layerHasWayOut.rawValue,
        severity: CheckRule.layerHasWayOut.severity.rawValue, node: layer.owner,
        detail: "owns an open exclusive layer and Escape is declared nowhere in it, "
          + "so no key leaves it")
    ]
  }

  /// A part, or a view that draws no parts, that a press acts on and no key reaches; see
  /// ``CheckRule/pressesHaveKeys``. The keys the program declares on or around the view
  /// are named in the detail, as the rule cannot see what their code does.
  func pressesHaveKeys() -> [Violation] {
    // The view that holds a layer's keys gets them as a focused one does, and is in no order.
    let keyed = Set(projection.focus.order + projection.layers.compactMap(\.keyHolder))
    let capturer = projection.declarations.first { $0.stage == "inputCapture" }?.node
    let owners = Set(projection.parts.compactMap(\.owner))
    let covered = coveredOwner
    var groups:
      [(view: String, kind: String, event: String, targets: [Projection.Node])] =
        []
    for target in projection.inTreeOrder {
      guard target.owner != nil || !owners.contains(target.path) else {
        continue
      }
      let view = target.owner ?? target.path
      // A layer's keys route on to its owner, which answers for what the layer holds.
      let layerOwners = projection.layers.filter { isWithin(view, $0.root) }.map(\.owner)
      guard let event = target.pressEvent, event != "consume", !keyed.contains(view),
        view != covered, capturer.map({ isWithin(view, $0) }) ?? true,
        !projection.declarations.contains(where: { key in
          reaches(key, event, view)
            || target.leadsTo.map { reaches(key, $0, view) } == true
            || (key.event == event && layerOwners.contains(key.node))
        })
      else {
        continue
      }
      let kind = target.role ?? target.type
      if let index = groups.firstIndex(where: {
        $0.view == view && $0.kind == kind && $0.event == event
      }) {
        groups[index].targets.append(target)
      } else {
        groups.append((view, kind, event, [target]))
      }
    }
    return groups.map { group in
      let first = group.targets[0]
      let quoted = first.label.map { "\"\($0)\"" }
      let subject =
        group.targets.count == 1
        ? quoted.map { "\(group.kind) \($0): " } ?? ""
        : "\(group.targets.count) \(group.kind) parts"
          + (quoted.map { ", such as \($0)" } ?? "") + ": "
      return Violation(
        rule: CheckRule.pressesHaveKeys.rawValue,
        severity: CheckRule.pressesHaveKeys.severity.rawValue,
        node: group.targets.count == 1 ? first.path : group.view,
        detail: subject
          + "a click sends `\(group.event)`; the view takes no focus, and no "
          + "key routing hands to it or a view inside it sends `\(group.event)`"
          + programNote(around: group.view))
    }
  }

  /// Whether `declaration` reaches a press that sends `event` to `view`: it is declared on
  /// `view` or inside it and sends `event`, and routing hands the key to the declaring
  /// view, or to a view around it that declares the same key with an event of that name
  /// and whose first declaration of the key inside it, in document order, is this one, as
  /// a button group answers the key of the first of its buttons that declares it. A group
  /// that drops a button still lists the button's key, so for it the order can name a
  /// button the group does not press.
  private func reaches(
    _ declaration: Projection.Declaration, _ event: String, _ view: String
  ) -> Bool {
    guard declaration.event == event, isWithin(declaration.node, view),
      let handler = declaration.handler
    else {
      return false
    }
    return handler == declaration.node
      || isWithin(declaration.node, handler)
        && projection.declarations.contains {
          $0.node == handler && $0.key == declaration.key && $0.event == event
        }
        && projection.declarations.first {
          $0.key == declaration.key && $0.node != handler && isWithin($0.node, handler)
        }?.node == declaration.node
  }

  /// The keys the program declares on `view` or around it, named for a detail.
  private func programNote(around view: String) -> String {
    var keys: [(label: String, keys: [String])] = []
    for key in projection.declarations
    where key.stage == "program" && (isWithin(view, key.node) || isWithin(key.node, view))
    {
      if let index = keys.firstIndex(where: { $0.label == key.label }) {
        keys[index].keys.append(key.key)
      } else {
        keys.append((key.label, [key.key]))
      }
    }
    guard !keys.isEmpty else {
      return ""
    }
    return "; the program declares "
      + keys.map { "\($0.keys.joined(separator: "/")) (\($0.label))" }
      .joined(separator: ", ")
      + " on or around it, whose code the rule cannot see into"
  }

  /// Whether the view at identity path `inner` is the view at `outer` or inside it.
  private func isWithin(_ inner: String, _ outer: String) -> Bool {
    inner == outer || inner.hasPrefix(outer + "/")
  }

  /// A node whose children list one identity twice: two children of one collection carry the
  /// same id. The violation is on the collection and names the id, which is the step of
  /// the repeated path below the collection (`id(a)` for a `ForEach` item keyed `a`), whole
  /// when the id itself holds `/`.
  func uniqueCollectionIds() -> [Violation] {
    projection.nodes.flatMap { collection -> [Violation] in
      var seen: Set<String> = []
      var repeated: [String] = []
      for child in collection.children where !seen.insert(child).inserted {
        if !repeated.contains(child) {
          repeated.append(child)
        }
      }
      return repeated.map { path in
        let count = collection.children.filter { $0 == path }.count
        // The step after the collection's own path, which can itself hold `/` in an id.
        let prefix = collection.path + "/"
        let step = path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path
        let id =
          step.hasPrefix("id(") && step.hasSuffix(")")
          ? String(step.dropFirst(3).dropLast()) : step
        return violation(
          .uniqueCollectionIds, collection,
          "\(count) children of \(collection.type) carry the id \(id) (\(path)), so no "
            + "event, focus, or state can tell them apart")
      }
    }
  }

  /// A leaf with cells whose frame reaches past its clip: some of its content is not drawn.
  func frameInsideClip() -> [Violation] {
    projection.nodes.compactMap { node in
      guard node.isLeaf, !node.frame.isEmpty, !isScrolled(node) else {
        return nil
      }
      let visible = node.frame.rect.intersection(node.clip.rect)
      guard visible != node.frame.rect else {
        return nil
      }
      let shown = visible.map { Projection.Box($0).text } ?? "nothing"
      let content = node.text.map { " (visible text `\($0.firstLine)`)" } ?? ""
      return violation(
        .frameInsideClip, node,
        "frame \(node.frame.text) is clipped to \(shown)\(content)")
    }
  }

  /// A node that measured wider or taller than the axis it was offered. A node that was never
  /// placed keeps a stale probe measurement, so one whose frame is empty and differs from its
  /// measurement is skipped. An offer of no columns asks a view for the least width it takes,
  /// so any answer to it is within it.
  func measuredWithinProposal() -> [Violation] {
    projection.nodes.compactMap { node in
      guard let proposal = node.proposal, let measured = node.measured else {
        return nil
      }
      if node.frame.isEmpty,
        node.frame.columns != measured.columns || node.frame.rows != measured.rows
      {
        return nil
      }
      var overflows: [String] = []
      if let width = proposal.width, width > 0, measured.columns > width {
        overflows.append("\(measured.columns) columns where \(width) were offered")
      }
      if let height = proposal.height, measured.rows > height {
        overflows.append("\(measured.rows) rows where \(height) were offered")
      }
      guard !overflows.isEmpty else {
        return nil
      }
      return violation(
        .measuredWithinProposal, node, "measured \(overflows.joined(separator: " and "))")
    }
  }

  /// Two children of one container that show a cell in common, unless the container overlaps
  /// its children by contract.
  ///
  /// A child shows its frame clipped to its clip, so a child wider than its segment that is
  /// clipped to it (a stack's child whose content overflows) does not overlap its neighbour;
  /// two children placed on one frame (the `ForEach` defect) do. Layout looks through a view
  /// list (`ForEach`, `if`, a group of views) to its elements, so the container that decides
  /// whether they overlap is the nearest ancestor that is not a list: the elements of a
  /// `ForEach` under a `ZStack` are layers, and under a `VStack` they are not. The frame of
  /// a list is the box around its elements, which on the lines of a wrapping row can hold the
  /// list's sibling too, so a list overlaps what one of its elements overlaps.
  func siblingsDisjoint() -> [Violation] {
    var violations: [Violation] = []
    for parent in projection.nodes where parent.children.count > 1 {
      let name = parent.layout ?? parent.type
      let container = placingContainer(of: parent)
      guard
        !container.isOne(of: overlappingContainers)
          && !container.isPlaced(by: overlappingLayouts)
      else {
        continue
      }
      let children = parent.children.compactMap { byPath[$0] }
      for (index, later) in children.enumerated() {
        guard !later.isOne(of: overlappingParts), let shown = visible(later) else {
          continue
        }
        for earlier in children[..<index] where !earlier.isOne(of: overlappingParts) {
          guard let other = visible(earlier), other.intersection(shown) != nil,
            elementsOverlap(earlier, later)
          else {
            continue
          }
          violations.append(
            violation(
              .siblingsDisjoint, later,
              "shows \(Projection.Box(shown).text), which overlaps sibling "
                + "\(earlier.path) showing \(Projection.Box(other).text) under \(name)"))
        }
      }
    }
    return violations
  }

  /// Whether two nodes show a cell in common, each view list looked through to its elements.
  private func elementsOverlap(_ first: Projection.Node, _ second: Projection.Node)
    -> Bool
  {
    if first.isList {
      return first.children.contains { child in
        byPath[child].map { elementsOverlap($0, second) } ?? false
      }
    }
    if second.isList {
      return elementsOverlap(second, first)
    }
    guard let rect = visible(first), let other = visible(second) else {
      return false
    }
    return rect.intersection(other) != nil
  }

  /// A requirement some node asks for that the graph does not request, and one the graph
  /// requests that no node asks for.
  func requirementsAggregate() -> [Violation] {
    guard let root = projection.nodes.first else {
      return []
    }
    var violations: [Violation] = []
    let requested = Set(projection.requirements.requested)
    let names = Set(projection.nodes.flatMap(\.requirements)).union(requested).sorted()
    for name in names {
      let sources = projection.nodes.filter { $0.requirements.contains(name) }
      if let source = sources.first, !requested.contains(name) {
        violations.append(
          violation(
            .requirementsAggregate, source,
            "asks for `\(name)`, which the graph does not request"))
      } else if sources.isEmpty {
        violations.append(
          violation(
            .requirementsAggregate, root,
            "the graph requests `\(name)` and no node asks for it"))
      }
    }
    return violations
  }

  /// The cells a node shows: its frame clipped to its clip, or `nil` when it shows none.
  private func visible(_ node: Projection.Node) -> Rect? {
    node.frame.rect.intersection(node.clip.rect)
  }

  /// The cells of `node`, and of its children, with the clips of the scroll views above
  /// them undone: what a scroll view can bring into the part of its viewport that can be
  /// seen, and what shows where no scroll view holds the node. `isScrolled` says whether
  /// one holds its children.
  private func reach(
    of node: Projection.Node
  ) -> (own: Rect?, children: Rect?, isScrolled: Bool) {
    let above = node.parent.flatMap { byPath[$0] }.map { reach(of: $0) }
    let own =
      if let above, above.isScrolled {
        above.children.flatMap { node.frame.rect.intersection($0) }
      } else {
        visible(node)
      }
    guard node.isOne(of: scrollingContainers), let own,
      let rows = node.stateInteger("viewport"),
      let content = node.stateInteger("content")
    else {
      return (own, own, above?.isScrolled ?? false)
    }
    let columns = node.stateInteger("viewportColumns") ?? node.frame.rect.size.columns
    let frame = node.frame.rect.origin
    guard
      let seen = own.intersection(
        Rect(origin: frame, size: TerminalSize(columns: columns, rows: rows)))
    else {
      return (own, nil, true)
    }
    let drawnColumn = node.stateInteger("scrollColumns") ?? 0
    let columnRoom = max((node.stateInteger("contentColumns") ?? columns) - columns, 0)
    let children = Rect(
      column: seen.origin.column - drawnColumn,
      row: seen.origin.row - (node.stateInteger("scroll") ?? 0),
      columns: seen.size.columns + columnRoom,
      rows: seen.size.rows + max(content - rows, 0))
    return (own, children, true)
  }

  private func isScrolled(_ node: Projection.Node) -> Bool {
    var cursor = node.parent.flatMap { byPath[$0] }
    while let ancestor = cursor {
      if ancestor.isOne(of: scrollingContainers) {
        return true
      }
      cursor = ancestor.parent.flatMap { byPath[$0] }
    }
    return false
  }
}

/// Runs invariants over a projection.
package enum Checker {
  /// The violations of `rules` in `projection`, rule by rule in the order given and node by
  /// node in tree order, so the same projection always yields the same list.
  package static func run(_ rules: [CheckRule], on projection: Projection) -> [Violation]
  {
    let context = CheckContext(projection)
    return rules.flatMap { rule -> [Violation] in
      switch rule {
      case .exactlyOneFocus: context.exactlyOneFocus()
      case .focusResolves: context.focusResolves()
      case .focusedVisible: context.focusedVisible()
      case .tabCycleTerminates: context.tabCycleTerminates()
      case .noDirtyAfterPass: context.noDirtyAfterPass()
      case .frameInsideClip: context.frameInsideClip()
      case .layerAnchorResolves: context.layerAnchorResolves()
      case .layerHasWayOut: context.layerHasWayOut()
      case .legendKeysHandled: context.legendKeysHandled()
      case .measuredWithinProposal: context.measuredWithinProposal()
      case .siblingsDisjoint: context.siblingsDisjoint()
      case .requirementsAggregate: context.requirementsAggregate()
      case .scrollOffsetWithinContent: context.scrollOffsetWithinContent()
      case .selectionVisible: context.selectionVisible()
      case .uniqueCollectionIds: context.uniqueCollectionIds()
      case .pressesHaveKeys: context.pressesHaveKeys()
      }
    }
  }
}

extension String {
  /// The first line, for a detail that quotes text.
  fileprivate var firstLine: String {
    split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).first.map(
      Self.init)
      ?? self
  }
}
