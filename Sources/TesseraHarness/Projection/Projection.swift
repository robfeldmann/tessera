import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// What a locator, a check, `dump`, and `tree` read: the graph's diagnostics after one
/// completed pass, joined to the screen that pass drew.
///
/// A projection is a value. It holds no view value, closure, or reflected type name, so it
/// serializes as sorted-key JSON and two runs of one scenario project to the same bytes. The
/// runtime returns the facts (`GraphDiagnostics`) and the harness judges them here: locators
/// pick nodes from it, and every invariant is a pure function of it.
///
/// The JSON carries a `version` and is not part of the 1.0 promise: a field may be added,
/// renamed, or removed in any release, and the version says when.
package struct Projection: Encodable, Equatable, Sendable {
  /// A cell rectangle, half-open like `Rect`.
  struct Box: Encodable, Equatable, Sendable {
    var column: Int
    var row: Int
    var columns: Int
    var rows: Int

    var rect: Rect {
      Rect(column: column, row: row, columns: columns, rows: rows)
    }

    var isEmpty: Bool {
      rect.isEmpty
    }

    /// `X,Y,WxH`, the notation `expect node … frame` and `tree` use.
    var text: String {
      "\(column),\(row),\(columns)x\(rows)"
    }

    init(_ rect: Rect) {
      column = rect.origin.column
      row = rect.origin.row
      columns = rect.size.columns
      rows = rect.size.rows
    }

    init(column: Int, row: Int, columns: Int, rows: Int) {
      self.column = column
      self.row = row
      self.columns = columns
      self.rows = rows
    }
  }

  /// One cell of the screen.
  struct Cell: Encodable, Equatable, Sendable {
    var column: Int
    var row: Int
  }

  /// A size in cells.
  struct Extent: Encodable, Equatable, Sendable {
    var columns: Int
    var rows: Int
  }

  /// The size a node was offered; a missing axis was unconstrained.
  struct Proposal: Encodable, Equatable, Sendable {
    var width: Int?
    var height: Int?
  }

  /// One node of the view graph.
  struct Node: Encodable, Equatable, Sendable {
    /// The identity path, such as `root/index(2)/id(catalog)`; unique per node.
    var path: String
    var parent: String?
    var children: [String]
    var depth: Int

    /// The zero-based position among the parent's children, which is the order they paint in
    /// (the root is 0).
    var paintOrder: Int

    /// The module-free, generic-free type name: `Text`, `VStack`, `_LayoutContainer`.
    var type: String

    /// The module that declares the type, such as `TesseraLayout` or an app's own module, so
    /// a rule that exempts one of the library's containers does not exempt an app's own type
    /// of the same name.
    var module: String

    /// For a `_LayoutContainer` (`frame`, `padding`, an app's own `Layout`), the short name of
    /// its algorithm; absent for every other node.
    var layout: String?

    /// Whether this is one of the library's view lists (`ForEach`, `if`, a group of views),
    /// which layout looks through to place the elements as the list's parent's own children.
    /// It is decided from the module-qualified type, so an app's own view named `ForEach` is
    /// not one.
    var isList: Bool
    var proposal: Proposal?
    var measured: Extent?
    var frame: Box
    var clip: Box

    /// The number of the open layer whose tree holds the node, as ``Projection/layers``
    /// lists them from 1; absent for a node of the page.
    var layer: Int?
    var needsLayout: Bool
    var needsRender: Bool
    var environmentOverrides: [String]
    var handlerKinds: [String]

    /// Whether the node's view asks to be in the focus order. A view that asks and shows no
    /// cell is in ``Projection/Focus/order`` only when a scroll view holds it out of sight,
    /// and one in a layer that takes no focus is not in it.
    var focusable = false

    /// `true` for a focusable node whose frame, cut by its clip, shows no cell, as one a
    /// scroll view has scrolled away; absent otherwise.
    var outOfSight: Bool?  // swiftlint:disable:this discouraged_optional_boolean

    /// Whether the node's view holds focus.
    var focused = false

    /// Whether the node's view is inert or inside an inert view, so it takes no part in
    /// input; absent otherwise. An inert node is never `focusable`.
    var inert: Bool?  // swiftlint:disable:this discouraged_optional_boolean
    var requirements: [String]

    /// The screen text attributed to this node, which only a leaf has: the characters of the
    /// cells it owns, where a cell belongs to the last leaf in paint order that covers it, so
    /// text that another node paints over is not its text. Absent when it owns no text.
    var text: String?

    /// What the node is: a described view's role (`row`, `rule`), or for a leaf or an app's
    /// own view one derived from its `type` (`text` for `Text`, `urlBar` for `URLBar`), and
    /// for an app's own `Layout` from its `layout` (`myGrid`). Absent for the library's
    /// structural nodes: view lists, slots, modifiers, identity wrappers, `frame`, and
    /// `padding`.
    var role: String?

    /// The name a person reads for the node: a described view's label, or for a `Text` the
    /// text it shows. Absent otherwise, so glyphs a view draws, such as a divider's line, are
    /// never a label.
    var label: String?

    // swiftlint:disable discouraged_optional_collection
    /// A described view's props, each value written as text: `cells(1)`, `name(top)`,
    /// `"a string"`. Absent for a view that is not described.
    var props: [String: String]?

    /// The state the node's view holds for itself, each value written as `props` writes it:
    /// a list's `cursor` as `2`, its `open` rows as `[a, b]`. A scroll view's holds its
    /// `scroll` offset, its `content` and `viewport` sizes in rows, the same three suffixed
    /// `Columns` when it scrolls columns, and `wheeled`. Absent when the view holds no state
    /// or names none of it.
    var state: [String: String]?
    // swiftlint:enable discouraged_optional_collection

    /// For a part of a view, the identity path of the node whose view draws it; absent for a
    /// node of the graph. A part is listed in ``Projection/parts``, not in
    /// ``Projection/nodes``.
    var owner: String?

    /// For a part of a view, the screen cell a press on it lands on, which a click on the
    /// part presses. Absent for a node of the graph, and for a part whose cells all hold
    /// another target, which no press lands on.
    var press: Cell?

    /// The name of the described event a primary click, a press and its release, sends to
    /// the view that answers it: the release's where the view acts on the release, as a
    /// button does, and otherwise the press's. For a part it is a click on its ``press``
    /// cell, sent to its owner; for a node whose view asks for presses, a click on the
    /// middle of its clip, or on its first cell no open layer covers when one covers the
    /// middle. Absent when no press there reaches the view or the view has no event for it,
    /// and in a projection taken without press events, as ``ScenarioHost/projection`` is: a host reads them only for the
    /// `presses-have-keys` check, a `dump`, and a one-off command's picture.
    var pressEvent: String?

    /// For a part that opens a menu when it is pressed, the name of the event the menu's
    /// rows send. Absent for every other part, and for a node of the graph.
    var leadsTo: String?

    var isLeaf: Bool {
      children.isEmpty
    }
  }

  /// One open layer, drawn above the page and above the layers listed before it.
  struct Layer: Encodable, Equatable, Sendable {
    /// The identity path of the root of the layer's views, a tree apart from the page's.
    var root: String

    /// The identity path of the view that owns the layer.
    var owner: String

    /// `companion`, `exclusive`, `passive`, or `shared`.
    var policy: String

    /// `true` for a layer in an inert view, which is drawn and takes no part in input;
    /// absent for every other layer.
    var inert: Bool?  // swiftlint:disable:this discouraged_optional_boolean

    /// `true` for a layer whose owner is on a screen under another, which takes no part in
    /// input until the screen is shown; absent for every other layer.
    var covered: Bool?  // swiftlint:disable:this discouraged_optional_boolean

    /// Where the layer is drawn; absent when it is not drawn.
    var frame: Box?

    /// The identity path of the view that holds the layer's keys, a view in the layer or
    /// its owner; absent for a layer that does not have the keys.
    var keyHolder: String?

    /// The identity path of the view focus goes back to when the layer closes; absent for
    /// a layer that takes no focus, or when no view had focus as it opened.
    var returnTo: String?

    /// Whether the layer takes focus and keys from everything below it, as a shared one
    /// that has the keys does not.
    var takesKeys: Bool {
      policy == "exclusive" && inert != true && covered != true
    }

    init(
      root: String, owner: String, policy: String, isInert: Bool = false,
      isCovered: Bool = false, frame: Box? = nil,
      keyHolder: String? = nil, returnTo: String? = nil
    ) {
      self.root = root
      self.owner = owner
      self.policy = policy
      inert = isInert ? true : nil
      covered = isCovered ? true : nil
      self.frame = frame
      self.keyHolder = keyHolder
      self.returnTo = returnTo
    }

    /// The graph's open layers, in the order it draws them.
    static func open(in graph: ViewGraph) -> [Self] {
      graph.openLayers.map { layer in
        let policy =
          switch layer.policy {
          case .companion: "companion"
          case .exclusive: "exclusive"
          case .passive: "passive"
          case .shared: "shared"
          }
        return Self(
          root: layer.root.description, owner: layer.owner.description, policy: policy,
          isInert: layer.isInert, isCovered: layer.isCovered,
          frame: layer.frame.map(Box.init),
          keyHolder: layer.holdsKeys ? graph.focusedIdentity?.description : nil,
          returnTo: layer.returnTo?.description)
      }
    }
  }

  /// A name a layer opens beside that does not say which view it means.
  struct AnchorProblem: Encodable, Equatable, Sendable {
    /// `missing` when no view has the name, so the layer is not drawn, or `shared` when
    /// more than one view in sight has it, so the layer is beside the first.
    var kind: String
    var name: String

    /// The identity path of the view that owns the layer.
    var owner: String

    /// The problem as a person reads it.
    var text: String {
      switch kind {
      case "missing":
        "opens a layer beside `\(name)`, a name no view has, so the layer closes"
      default:
        "opens a layer beside `\(name)`, a name more than one view in sight has, so it is "
          + "beside the first"
      }
    }

    /// The problems of the graph's latest step; `nil` when it had none.
    static func noted(by graph: ViewGraph)
      -> [Self]?  // swiftlint:disable:this discouraged_optional_collection
    {
      let problems = graph.layerAnchorProblems
      guard !problems.isEmpty else {
        return nil
      }
      return problems.map { problem in
        let kind =
          switch problem.kind {
          case .missing: "missing"
          case .shared: "shared"
          }
        return Self(kind: kind, name: problem.name, owner: problem.owner.description)
      }
    }
  }

  /// Where focus is and where Tab moves it.
  struct Focus: Encodable, Equatable, Sendable {
    /// The identity path of the node that holds focus; absent when none does. It is the
    /// graph's own answer, kept apart from the nodes' `focused` flags so a rule can hold the
    /// two to each other.
    var focused: String?

    /// The identity paths of the focusable views Tab visits, in document order.
    var order: [String] = []

    init(focused: String? = nil, order: [String] = []) {
      self.focused = focused
      self.order = order
    }

    init(_ graph: ViewGraph) {
      focused = graph.focusedIdentity?.description
      order = graph.focusOrder.map(\.description)
    }
  }

  /// One key the key legend would list at this frame, and where routing sends it.
  ///
  /// A key is handled when the first view routing offers it to, ``handler``, is the view
  /// that declares it, ``node``; ``stage`` is where in routing that is. That is what routing
  /// decides without pressing the key; whether the view then takes the event from its
  /// `receive` is the app's code and is not known until the key is pressed.
  struct LegendKey: Encodable, Equatable, Sendable {
    /// The key as a scenario's `key` statement spells it: `ArrowDown`, `Ctrl+s`.
    var key: String

    /// What the legend says the key does.
    var label: String

    /// The identity path of the view that declares the key.
    var node: String

    /// Whether the declaring view draws the key on screen itself.
    var drawn: Bool

    /// The identity path of the first view routing offers the key to; absent when the graph
    /// answers the key itself or routing offers it to none.
    var handler: String?

    /// Where routing offers the key to ``handler``: `inputCapture`, `focused`, `ancestor`,
    /// `declared`, or `program` for a key the program declares that no kind's key gave way
    /// to; or `focusMove` when the graph answers the key itself by moving focus, as it does
    /// for Tab and Shift-Tab while any view takes focus. Absent when routing offers the key
    /// to nothing.
    var stage: String?

    /// The identity path of the view the key moves focus to, on the Tab the graph lists
    /// itself under that stop's name and on the arrows of a focus group; absent on every
    /// key a view or the program declares.
    var leadsTo: String?

    /// The keys the legend lists for the graph's declared keys, each with where routing
    /// offers it.
    static func listed(by graph: ViewGraph) -> [Self] {
      DeclaredKey.legendKeys(from: graph.keyDeclarations()).map { declared in
        let pattern = declared.declaration.key
        let key = Key(code: pattern.code, modifiers: pattern.modifiers)
        let offer = graph.keyOffers(for: key).first
        return Self(
          key: KeyName.name(of: key) ?? KeyName.describe(key),
          label: declared.declaration.label, node: declared.node.description,
          drawn: declared.declaration.isDrawn, handler: offer?.node?.description,
          stage: offer?.stage.name,
          leadsTo: declared.stage == .focusMove ? declared.node.description : nil)
      }
    }
  }

  /// One key a view declares, with the described event it sends and the view routing
  /// hands the key to.
  ///
  /// Unlike ``LegendKey``, every declaration is listed: a key the declaring view draws
  /// itself, one the legend leaves out because another entry stands for it, and one a
  /// focusable view declares while it does not hold focus. While a view captures input,
  /// only that view's keys are listed, as only it is offered keys.
  struct Declaration: Encodable, Equatable, Sendable {
    /// The key as a scenario's `key` statement spells it: `ArrowDown`, `Ctrl+s`.
    var key: String

    /// What the key does, as the key legend shows it.
    var label: String

    /// The identity path of the view that declares the key.
    var node: String

    /// The name of the described event the key sends to ``node``.
    var event: String

    /// Where the declaring view stands in routing: `inputCapture`, `focused`, `ancestor`,
    /// `declared`, or `program` for a key the program declares, whose event goes to the
    /// program's own code rather than to a kind.
    var stage: String

    /// The identity path of the first view routing offers the key to, which is ``node``
    /// unless another view's declaration of the same key comes first; absent when the graph
    /// answers the key itself or routing offers it to none.
    var handler: String?

    /// The keys the graph's visible views declare, in document order, or the capturing
    /// view's alone while a view captures input.
    static func declared(by graph: ViewGraph) -> [Self] {
      graph.keyDeclarations().filter { $0.stage != .focusMove }.map { declared in
        let pattern = declared.declaration.key
        let key = Key(code: pattern.code, modifiers: pattern.modifiers)
        return Self(
          key: KeyName.name(of: key) ?? KeyName.describe(key),
          label: declared.declaration.label, node: declared.node.description,
          event: declared.declaration.event.name, stage: declared.stage.name,
          handler: graph.keyOffers(for: key).first?.node?.description)
      }
    }
  }

  /// The terminal features the graph asks for.
  struct Requirements: Encodable, Equatable, Sendable {
    var effective: [String]?  // swiftlint:disable:this discouraged_optional_collection
    var requested: [String]
  }

  /// The screen the pass drew.
  struct Screen: Encodable, Equatable, Sendable {
    /// Where the cursor is, and whether the terminal shows it: a view that asks for the
    /// cursor shows it, unless an open layer keeps it from that view.
    struct Cursor: Encodable, Equatable, Sendable {
      var column: Int
      var row: Int
      var visible: Bool
    }

    /// A run of non-default style.
    struct StyleRun: Encodable, Equatable, Sendable {
      var row: Int
      var column: Int
      var columns: Int
      var style: String
    }

    var columns: Int
    var cursor: Cursor

    /// The text of each row with trailing spaces removed; a wide grapheme is one character,
    /// so a character index is not always a column.
    var rows: [String]
    var styles: [StyleRun]
  }

  /// The pass counters. Durations are left out: they are not deterministic.
  struct Statistics: Encodable, Equatable, Sendable {
    var bodyEvaluations: Int
    var equatableSkips: Int
    var focusChanges: Int
    var invalidationReasons: [String]
    var leafUpdates: Int
    var measurements: Int
    var nodesCreated: Int
    var nodesDestroyed: Int
    var nodesUpdated: Int
    var placements: Int
    var renderedNodes: Int
    var terminalRequirementChanges: Int
    /// Left out of the JSON while no scroll geometry waits to be given to its reader.
    var unreportedScrollGeometries: Int?
  }

  /// The schema version the JSON carries.
  package static let currentVersion = 6

  var version = Self.currentVersion

  /// The step whose completed pass this projects: 0 is the first frame, and each event the
  /// scenario delivers adds one. A projection is only taken between steps, after the pass has
  /// laid out and drawn, which is why a node that is still dirty is a finding.
  var pass: Int

  /// The nodes of the graph in the order they are drawn: the page's, then each layer's.
  var nodes: [Node]

  /// The open layers, in the order they are drawn; empty while none is open.
  var layers: [Layer] = []

  // swiftlint:disable discouraged_optional_collection
  /// The names layers opened beside in the pass's step that do not say which view they
  /// mean, those of a layer that closed for it included; left out of the JSON when there
  /// are none.
  var layerAnchorProblems: [AnchorProblem]?
  // swiftlint:enable discouraged_optional_collection

  /// The parts of the nodes' views that a tool can address, such as a tab or a table row,
  /// each a node of type `part` whose `owner` is the node that draws it. They are listed
  /// apart from `nodes`: they are not views of the graph, so no check judges them, and a
  /// locator reads both lists.
  var parts: [Node] = []
  var focus: Focus

  /// The nodes and parts in the order `tree` lists them: each node followed by the parts its
  /// view draws.
  var inTreeOrder: [Node] {
    guard !parts.isEmpty else {
      return nodes
    }
    let partsOf = Dictionary(grouping: parts) { $0.owner ?? "" }
    return nodes.flatMap { [$0] + (partsOf[$0.path] ?? []) }
  }

  /// The keys the key legend would list at this frame, in the order it lists them, each
  /// with where routing offers it. Empty when no view declares a key.
  var legend: [LegendKey]

  /// Every key the visible views declare, in document order, each with the event it sends,
  /// or the capturing view's keys alone while a view captures input. A host reads them
  /// only for a projection with press events; otherwise empty.
  var declarations: [Declaration] = []
  var requirements: Requirements
  var screen: Screen
  var statistics: Statistics

  /// Memberwise creation, for tests that craft a projection a check should judge.
  init(
    pass: Int, nodes: [Node], requirements: Requirements, screen: Screen,
    statistics: Statistics, focus: Focus = Focus(), legend: [LegendKey] = [],
    declarations: [Declaration] = [], parts: [Node] = [], layers: [Layer] = [],
    // swiftlint:disable:next discouraged_optional_collection
    layerAnchorProblems: [AnchorProblem]? = nil
  ) {
    self.pass = pass
    self.nodes = nodes
    self.layers = layers
    self.layerAnchorProblems = layerAnchorProblems
    self.parts = parts
    self.focus = focus
    self.legend = legend
    self.declarations = declarations
    self.requirements = requirements
    self.screen = screen
    self.statistics = statistics
  }

  /// Projects `diagnostics` and the screen drawn by the same pass, with `focus`, `legend`,
  /// `declarations`, `layers` and `layerAnchorProblems` as the graph answers them, and, when
  /// `pressEvent` is given, each press's event as it answers it for a cell and the view it
  /// is sent to. `typeNames` names each node's reflected type.
  init(
    diagnostics: GraphDiagnostics, screen grid: ScreenGrid, pass: Int,
    focus: Focus = Focus(), legend: [LegendKey] = [], declarations: [Declaration] = [],
    layers: [Layer] = [],
    // swiftlint:disable:next discouraged_optional_collection
    layerAnchorProblems: [AnchorProblem]? = nil,
    describedParts: [NodeIdentity: [DescribedPart]] = [:],
    pressEvent: ((TerminalPosition, NodeIdentity) -> DescribedEvent?)? = nil,
    typeNames: (String) -> TypeName.Names = TypeName.Names.init
  ) {
    let depths = Self.depths(of: diagnostics.nodes)
    let orders = Self.paintOrders(of: diagnostics.nodes)
    var nodes = diagnostics.nodes.enumerated().map { index, node in
      Node(
        node, names: typeNames(node.viewType), depth: depths[index],
        paintOrder: orders[index])
    }
    Self.numberLayers(of: &nodes)
    if let pressEvent {
      for (index, node) in diagnostics.nodes.enumerated()
      where node.pointerInterest.contains(.presses) {
        nodes[index].pressEvent = Self.clickCell(of: nodes[index], under: layers)
          .flatMap { pressEvent($0, node.identity)?.name }
      }
    }
    ScreenText(grid: grid).attribute(to: &nodes)
    for (index, node) in diagnostics.nodes.enumerated()
    where node.viewDescription.map({ $0.role == "text" && $0.label == nil })
      ?? TypeName.isText(node.viewType)
    {
      nodes[index].label = nodes[index].text
    }
    var parts: [Node] = []
    for (index, node) in diagnostics.nodes.enumerated() {
      if let described = describedParts[node.identity] {
        var owned = Node.parts(of: described, owner: nodes[index])
        for part in owned.indices {
          if let pressEvent, let press = owned[part].press {
            owned[part].pressEvent =
              pressEvent(
                TerminalPosition(column: press.column, row: press.row), node.identity
              )?.name
          }
        }
        parts += owned
      }
    }
    self.init(
      pass: pass,
      nodes: nodes,
      requirements: Requirements(
        effective: diagnostics.effectiveTerminalRequirements.map(Self.names),
        requested: Self.names(diagnostics.requestedTerminalRequirements)),
      screen: Screen(
        columns: grid.columns,
        cursor: Screen.Cursor(
          column: grid.cursor.column, row: grid.cursor.row,
          visible: grid.isCursorVisible),
        rows: grid.textRows,
        styles: grid.styleRuns.map {
          Screen.StyleRun(
            row: $0.row, column: $0.column, columns: $0.columns, style: $0.style)
        }),
      statistics: Statistics(diagnostics.statistics), focus: focus, legend: legend,
      declarations: declarations, parts: parts, layers: layers,
      layerAnchorProblems: layerAnchorProblems)
  }

  /// The middle of what `node` shows, or its first cell none of `layers` covers when one
  /// covers the middle; `nil` when none is left.
  private static func clickCell(of node: Node, under layers: [Layer]) -> TerminalPosition?
  {
    guard !node.clip.isEmpty else {
      return nil
    }
    let covers = layers.dropFirst(node.layer ?? 0).compactMap(\.frame?.rect)
    func isFree(_ cell: TerminalPosition) -> Bool {
      !covers.contains { $0.contains(cell) }
    }
    let middle = TerminalPosition(
      column: node.clip.column + node.clip.columns / 2,
      row: node.clip.row + node.clip.rows / 2)
    if isFree(middle) {
      return middle
    }
    for row in 0..<node.clip.rows {
      for column in 0..<node.clip.columns {
        let cell = TerminalPosition(
          column: node.clip.column + column, row: node.clip.row + row)
        if isFree(cell) {
          return cell
        }
      }
    }
    return nil
  }

  /// Numbers the nodes of each layer's tree. The page's tree is first and each layer's
  /// follows it, each starting at a node with no parent.
  private static func numberLayers(of nodes: inout [Node]) {
    var layer = 0
    for index in nodes.indices.dropFirst() {
      if nodes[index].parent == nil {
        layer += 1
      }
      if layer > 0 {
        nodes[index].layer = layer
      }
    }
  }

  private static func depths(of nodes: [NodeDiagnostics]) -> [Int] {
    var depths: [String: Int] = [:]
    return nodes.map { node in
      let depth = node.parentIdentity.map { (depths[$0.description] ?? -1) + 1 } ?? 0
      depths[node.identity.description] = depth
      return depth
    }
  }

  /// Each node's position among its parent's children, in node order.
  private static func paintOrders(of nodes: [NodeDiagnostics]) -> [Int] {
    var positions: [String: Int] = [:]
    for node in nodes {
      for (position, child) in node.childIdentities.enumerated() {
        positions[child.description] = position
      }
    }
    return nodes.map { positions[$0.identity.description] ?? 0 }
  }

  /// The names a terminal requirement set spells.
  static func names(_ requirements: TerminalRequirements) -> [String] {
    var names: [String] = []
    if requirements.wantsBracketedPaste {
      names.append("bracketedPaste")
    }
    if requirements.wantsFocusReporting {
      names.append("focus")
    }
    if requirements.wantsKeyboardEnhancement {
      names.append("keyboard")
    }
    if requirements.wantsMouse {
      names.append("mouse")
    }
    return names
  }

  /// The node whose identity path is `path`.
  func node(at path: String) -> Node? {
    nodes.first { $0.path == path }
  }
}

extension Projection.Node {
  init(_ node: NodeDiagnostics, names: TypeName.Names, depth: Int, paintOrder: Int) {
    path = node.identity.description
    parent = node.parentIdentity?.description
    children = node.childIdentities.map(\.description)
    self.depth = depth
    self.paintOrder = paintOrder
    type = names.short
    module = names.module
    layout = names.layout
    isList = names.isViewList
    proposal = node.proposal.map {
      Projection.Proposal(width: $0.width, height: $0.height)
    }
    measured = node.measuredSize.map {
      Projection.Extent(columns: $0.columns, rows: $0.rows)
    }
    frame = Projection.Box(node.frame)
    clip = Projection.Box(node.clip)
    needsLayout = node.needsLayout
    needsRender = node.needsRender
    environmentOverrides = node.environmentOverrides
    handlerKinds = node.handlerKinds
    focusable = node.isFocusable
    focused = node.isFocused
    inert = node.isInert ? true : nil
    outOfSight =
      node.isFocusable && (node.frame.intersection(node.clip)?.isEmpty ?? true)
      ? true : nil
    requirements = Projection.names(node.requestedTerminalRequirements)
    text = nil
    role =
      node.viewDescription?.role
      ?? (node.isStructural ? nil : Self.role(of: node.viewType, named: layout ?? type))
    label = node.viewDescription?.label
    props = node.viewDescription.map { DescriptionText.props($0.props) }
    state = node.viewState.isEmpty ? nil : DescriptionText.props(node.viewState)
  }

  private init(
    part: DescribedPart, path: String, owner: Self, paintOrder: Int,
    frame: Projection.Box, clip: Projection.Box
  ) {
    self.path = path
    parent = owner.path
    children = []
    depth = owner.depth + 1
    self.paintOrder = paintOrder
    type = "part"
    module = ""
    isList = false
    self.frame = frame
    self.clip = clip
    needsLayout = false
    needsRender = false
    environmentOverrides = []
    handlerKinds = []
    requirements = []
    role = part.role
    label = part.label
    props = DescriptionText.props(part.props)
    leadsTo = part.leadsTo
    self.owner = owner.path
    press = part.pressCell.map {
      Projection.Cell(
        column: owner.frame.column + $0.column, row: owner.frame.row + $0.row)
    }
  }

  /// The nodes for `parts` of the view `owner` draws, in the order the view lists them.
  ///
  /// A part's path is the owner's, then `#`, its role, and its position among the owner's
  /// parts of that role: `root/index(0)#tab(2)`. Its frame is its cells on the screen and its
  /// clip is the part of them the owner's clip shows.
  static func parts(of parts: [DescribedPart], owner: Self) -> [Self] {
    var counts: [String: Int] = [:]
    return parts.enumerated().map { order, part in
      let index = counts[part.role, default: 0]
      counts[part.role] = index + 1
      let frame = Projection.Box(
        column: owner.frame.column + part.rect.origin.column,
        row: owner.frame.row + part.rect.origin.row,
        columns: part.rect.size.columns, rows: part.rect.size.rows)
      let shown = frame.rect.intersection(owner.clip.rect).map(Projection.Box.init)
      var node = Self(
        part: part, path: "\(owner.path)#\(part.role)(\(index))", owner: owner,
        paintOrder: order, frame: frame,
        clip: shown
          ?? Projection.Box(column: frame.column, row: frame.row, columns: 0, rows: 0))
      node.label = part.label
      node.layer = owner.layer
      return node
    }
  }

  /// The role of a view that is not described: `text` for the library's text rows, and
  /// otherwise the one its name gives.
  private static func role(of reflected: String, named name: String) -> String {
    TypeName.isText(reflected) ? "text" : derivedRole(type: name)
  }

  /// The role a type's name gives: its short type name, or for an app's own
  /// `Layout` the layout's, with leading underscores dropped and its first word lowercased.
  /// A leading acronym is one word, and its last capital starts the next word only before a
  /// lowercase letter that is not a plural `s`: `Text` is `text`, `URLBar` is `urlBar`,
  /// `HTTP2Client` is `http2Client`, and `IDs` is `ids`.
  static func derivedRole(type: String) -> String {
    let name = type.drop { $0 == "_" }
    let capitals = name.prefix(while: \.isUppercase)
    let rest = name[capitals.endIndex...]
    let isPlural =
      rest.first == "s" && rest.dropFirst().first.map { !$0.isLowercase } ?? true
    let startsWord = rest.first?.isLowercase == true && !isPlural
    let lowered =
      capitals.count > 1 && startsWord
      ? name[..<name.index(before: capitals.endIndex)] : capitals
    return lowered.lowercased() + name[lowered.endIndex...]
  }
}

extension Projection.Statistics {
  init(_ statistics: GraphStatistics) {
    bodyEvaluations = statistics.bodyEvaluations
    equatableSkips = statistics.equatableSkips
    focusChanges = statistics.focusChanges
    invalidationReasons = statistics.invalidationReasons.values.map(\.rawValue)
    leafUpdates = statistics.leafUpdates
    measurements = statistics.measurements
    nodesCreated = statistics.nodesCreated
    nodesDestroyed = statistics.nodesDestroyed
    nodesUpdated = statistics.nodesUpdated
    placements = statistics.placements
    renderedNodes = statistics.renderedNodes
    terminalRequirementChanges = statistics.terminalRequirementChanges
    let unreported = statistics.unreportedScrollGeometries
    unreportedScrollGeometries = unreported > 0 ? unreported : nil
  }
}

/// The views that draw a split's ring and a pane's thumb over its edge, by
/// module-qualified name.
let splitLineViews: Set<String> = [
  "TesseraWidgets.SplitEdges", "TesseraWidgets.SplitPaneMark",
]

/// Attributes the screen's text to the leaf nodes that painted it.
///
/// `GraphDiagnostics` holds no view values, so a node's text can only come from the screen.
/// Leaves paint in node order (a pre-order walk, the order `ViewGraph.render` visits them), so
/// the last leaf whose clip covers a cell is the one whose content shows there. A leaf's text
/// is the characters of the cells it owns, with the cells a later leaf owns blanked, so text
/// that is drawn over does not match a locator. The model is geometric: a leaf is assumed to
/// paint every cell of its clip, and a leaf that covers cells without painting them (a
/// `Spacer` that has an extent) still takes them from earlier leaves. A split's ring and a
/// pane's edge mark span panes and paint only their edges, so they own only the cells no other
/// leaf covers.
private struct ScreenText {
  let grid: ScreenGrid

  func attribute(to nodes: inout [Projection.Node]) {
    let screen = Rect(column: 0, row: 0, columns: grid.columns, rows: grid.rows.count)
    var owner = Array(
      repeating: Array(repeating: -1, count: grid.columns), count: grid.rows.count)
    var regions: [Int: Rect] = [:]
    let leaves = nodes.enumerated().filter(\.element.isLeaf)
    let isEdge = { (node: Projection.Node) in
      splitLineViews.contains("\(node.module).\(node.type)")
    }
    // The edge leaves claim their cells first, so every other leaf takes them over.
    for (index, node) in leaves.filter({ isEdge($0.element) })
      + leaves.filter({ !isEdge($0.element) })
    {
      guard let region = node.clip.rect.intersection(screen) else {
        continue
      }
      regions[index] = region
      for row in region.rowRange {
        for column in region.columnRange {
          owner[row][column] = index
        }
      }
    }

    for (index, region) in regions {
      var lines: [String] = []
      for row in region.rowRange {
        var line = ""
        for column in region.columnRange where grid.rows[row].indices.contains(column) {
          let gridCell = grid.rows[row][column]
          guard !gridCell.isContinuation else {
            continue
          }
          line.append(owner[row][column] == index ? gridCell.cell.character : " ")
        }
        while line.last == " " {
          line.removeLast()
        }
        lines.append(line)
      }
      while lines.last?.isEmpty == true {
        lines.removeLast()
      }
      while lines.first?.isEmpty == true {
        lines.removeFirst()
      }
      nodes[index].text = lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
  }
}
