import CustomDump
import KindCatalogueStates
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

@_spi(Kinds) import struct TesseraWidgets.Icon
@_spi(Kinds) import struct TesseraWidgets.JSON
@_spi(Kinds) import struct TesseraWidgets.MenuBar
@_spi(Kinds) import struct TesseraWidgets.MenuBarMenu
@_spi(Kinds) import struct TesseraWidgets.MenuItem
@_spi(Kinds) import struct TesseraWidgets.OneTimeCodeField

/// The wire's JSON, which the view layer has a value of the same name for.
private typealias JSONValue = TernWire.JSONValue

/// The described tree of `state`, laid out at 80 columns.
@MainActor
private func describedTree(of state: KindState) -> [DescribedNode] {
  let graph = ViewGraph(
    root: state.view, size: TerminalSize(columns: 80, rows: state.rows ?? 24))
  graph.layoutIfNeeded()
  return graph.describedNodes()
}

/// The kind of `node` and of every node below it.
private func kinds(of node: Node) -> [Kind] {
  [node.kind] + node.children.flatMap(kinds(of:))
}

/// Each role, prop, and named slot below `nodes` that `lowering` neither lowers nor lists
/// as dropped, as `role`, `role.prop`, `role[slot]`, or `.prop` for a prop every node
/// takes.
private func unlowered(_ nodes: [DescribedNode], by lowering: Lowering) -> Set<String> {
  var missing: Set<String> = []
  for node in nodes {
    for name in node.nodeProps.keys where lowering.nodeProps[name] == nil {
      missing.insert(".\(name)")
    }
    if let description = node.viewDescription {
      let role = description.role
      if let kind = lowering.kinds[role] {
        for name in description.props.keys
        where kind.props[name] == nil && kind.dropped[name] == nil {
          missing.insert("\(role).\(name)")
        }
        for name in node.slots.keys where kind.slots[name] == nil {
          missing.insert("\(role)[\(name)]")
        }
      } else {
        missing.insert(role)
      }
    }
    missing.formUnion(unlowered(node.children, by: lowering))
    missing.formUnion(unlowered(node.slots.values.flatMap(\.self), by: lowering))
  }
  return missing
}

/// The kinds a catalogue state may send: the reference's element vocabulary, and `doc`,
/// which the SDK builds outside the reference's pages and lists apart from it.
private let vocabulary = Set(Kind.reference + [.doc])

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct CatalogueTests {
  /// Described views no catalogue state uses, with every prop they describe.
  static let uncatalogued = [
    KindState("flex", "wrapping row") {
      Flex(.horizontal, spacing: 1, wrap: .wrap(lineSpacing: 1)) {
        Text("alpha")
        Text("beta")
      }
    },
    KindState("flex", "wrapping column") {
      Flex(.vertical, spacing: 1, wrap: .wrap(lineSpacing: 1)) {
        Text("alpha")
        Text("beta")
      }
    },
  ]

  @Test
  func `every role, prop, and slot of the catalogue is lowered or dropped`() {
    let lowering = Lowering()
    var missing: [String: Set<String>] = [:]
    for state in Catalogue.states + Self.uncatalogued {
      for name in unlowered(describedTree(of: state), by: lowering) {
        missing[name, default: []].insert(state.appName)
      }
    }

    expectNoDifference(missing.mapValues { $0.min() ?? "" }, [:])
  }

  @Test
  func `a role or prop left out of the table is caught`() throws {
    let state = try #require(Catalogue.states.first { $0.kind == "badge" })
    var lowering = Lowering()
    lowering.kinds["badge"]?.props["text"] = nil

    #expect(unlowered(describedTree(of: state), by: lowering).contains("badge.text"))
    lowering.kinds["badge"] = nil
    #expect(unlowered(describedTree(of: state), by: lowering).contains("badge"))
  }

  @Test
  func `a json still arriving sends only what the reference's json takes`() {
    let state = KindState("json", "arriving") { JSON(text: "[").partial() }
    let view = SurfaceWalk().view(of: describedTree(of: state))
    let sent = String(describing: view.regions.main)

    #expect(sent.contains("value"))
    #expect(!sent.contains("partial"))
  }

  @Test
  func `every catalogue state's surface is accepted by the reconciler with its ids`()
    throws
  {
    var failures: [String: String] = [:]
    for state in Catalogue.states {
      let view = SurfaceWalk().view(of: describedTree(of: state))
      let unknown = [view.regions.main, view.regions.dock, view.regions.layer]
        .compactMap(\.self).flatMap(kinds(of:))
        .filter { !vocabulary.contains($0) }
      if !unknown.isEmpty {
        failures[state.appName] =
          "kinds outside the vocabulary: \(unknown.map(\.rawValue).sorted())"
        continue
      }
      do {
        let document = try ReconciledDocument(view.regions)
        if outline(document.regions.main) != outline(view.regions.main) {
          failures[state.appName] = "ids differ"
        }
        _ = try Node(json: view.regions.main?.json ?? .null)
      } catch {
        failures[state.appName] = String(describing: error)
      }
    }

    expectNoDifference(failures, [:])
  }
}

/// Every node of the catalogue state `state` as the walk sends it.
@MainActor
private func nodes(of state: KindState, lowering: Lowering = Lowering()) -> [Node] {
  let view = SurfaceWalk(lowering: lowering).view(of: describedTree(of: state))
  return [view.regions.main, view.regions.dock, view.regions.layer].compactMap(\.self)
    .flatMap(descendants(of:))
}

private func descendants(of node: Node) -> [Node] {
  [node] + node.children.flatMap(descendants(of:))
}

/// The values below `value` of the object field `name`, at any depth.
private func values(named name: String, in value: JSONValue?) -> [JSONValue] {
  switch value {
  case .array(let items)?:
    items.flatMap { values(named: name, in: $0) }
  case .object(let fields)?:
    fields.flatMap { key, field in
      (key == name ? [field] : []) + values(named: name, in: field)
    }
  default:
    []
  }
}

/// The words of the strings below `value`.
private func strings(in value: JSONValue) -> [String] {
  switch value {
  case .array(let items): items.flatMap(strings(in:))
  case .object(let fields): fields.values.flatMap(strings(in:))
  case .string(let text): text.split(separator: " ").map(String.init)
  default: []
  }
}

/// The numbers below `value`.
private func numbers(in value: JSONValue?) -> [JSONValue] {
  switch value {
  case .array(let items)?:
    items.flatMap { numbers(in: $0) }
  case .object(let fields)?:
    fields.values.flatMap { numbers(in: $0) }
  case .integer?, .number?:
    [value].compactMap(\.self)
  default:
    []
  }
}

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct LoweringRuleTests {
  /// A menu bar with a row disabled without a reason, which no catalogue state has.
  static let disabledMenuBar = KindState("menubar", "disabled row") {
    MenuBar([
      MenuBarMenu("File", id: "file", items: [MenuItem("open", label: "Open").disabled()])
    ])
  }

  /// The style tokens whose wire name is not their Swift name.
  nonisolated static let renamedTokens: [SpanToken] = [
    .deleted, .emphasis, .inserted, .monospaced, .number,
  ]

  /// A state for each view that takes a style token, holding every renamed one.
  static let tokenStates = [
    KindState("meter", "tokens") {
      Meter(parts: renamedTokens.map { MeterPart(0.1, token: $0) })
    },
    KindState("table", "tokens") {
      Table(
        columns: [TableColumn("use")],
        rows: [
          TableRow(
            "a",
            cells: [
              "use": .meter(parts: renamedTokens.map { MeterPart(0.1, token: $0) })
            ])
        ])
    },
    KindState("shimmer", "tokens") {
      VStack {
        ForEach(renamedTokens, id: \.self) {
          Shimmer("a").palette(ShimmerPalette(low: $0, mid: $0, high: $0))
        }
      }
    },
    KindState("chart", "tokens") {
      VStack {
        ForEach(renamedTokens, id: \.self) {
          Chart(lines: [ChartSeries("a", token: $0, values: [1, 2])]).token($0)
        }
      }
    },
    KindState("input", "tokens") {
      Input("abcdef").decor(
        renamedTokens.enumerated().map { EditorDecor(from: $0, to: $0 + 1, $1) })
    },
    KindState("editor", "tokens") {
      Editor("abcdef").decor(
        renamedTokens.enumerated().map { EditorDecor(from: $0, to: $0 + 1, $1) })
    },
    KindState("picker", "tokens") {
      let items = [
        SearchPanelItem("a", id: "a")
          .chips(renamedTokens.map { SearchPanelChip("chip").dot($0) })
      ]
      SearchPanel(items: items).itemsAdd(items)
    },
  ]

  /// States for the spellings no catalogue state writes, each named for what it sets.
  static let spellings =
    tokenStates + [
      KindState("icon", "material") { Icon(.material("folder-src")) },
      KindState("icon", "unlisted") {
        HStack {
          Icon(.enabled)
          Icon(.fileDiff)
          Icon(.home)
          Icon(.idle)
          Icon(.mail)
          Icon(.parked)
          Icon(.secret)
          Icon(.stopped)
        }
      },
      KindState("otp", "mask none") { OneTimeCodeField("12", length: 4).mask(.none) },
      KindState("row", "top") { HStack(alignment: .top) { Text("a") } },
      KindState("row", "bottom") { HStack(alignment: .bottom) { Text("a") } },
      KindState("col", "trailing") { VStack(alignment: .trailing) { Text("a") } },
      KindState("text", "clip") { Text("a").lineLimit(1).truncationMode(.clip) },
      KindState("table", "clip") {
        Table(
          columns: [TableColumn("name", truncation: .clip)],
          rows: [TableRow("a", cells: ["name": "a"])])
      },
    ]

  /// The rules of every lowering table, each as the kind and prop that holds it.
  private static func rules(of lowering: Lowering) -> Set<ShapeUsage.Rule> {
    var rules: Set<ShapeUsage.Rule> = []
    func add(_ owner: String, _ lowering: PropLowering) {
      guard case .prop(_, let names, let fields) = lowering else {
        return
      }
      for (key, value) in names {
        rules.insert(ShapeUsage.Rule(owner: owner, side: .names, key: key, value: value))
      }
      for (key, value) in fields {
        rules.insert(ShapeUsage.Rule(owner: owner, side: .fields, key: key, value: value))
      }
    }
    for (role, kind) in lowering.kinds {
      for (name, prop) in kind.props { add("\(role) \(name)", prop) }
    }
    for (name, prop) in lowering.nodeProps { add("node \(name)", prop) }
    return rules
  }

  @Test
  func `a style token is sent by its wire name in every view that takes one`() {
    let wireNames: Set = ["del", "em", "ins", "mono", "num"]
    let names = wireNames.union(Self.renamedTokens.map(\.name))
    for state in Self.tokenStates {
      let sent = Set(nodes(of: state).flatMap { $0.props.values.flatMap(strings(in:)) })
      #expect(sent.intersection(names) == wireNames, "\(state.appName)")
    }
  }

  @Test
  func `a record's warning tone and warning icon are each sent by their own wire name`() {
    let state = KindState("table", "warning") {
      Table(
        columns: [TableColumn("name")],
        rows: [TableRow("a", cells: ["name": .text("a", icon: .warning, tone: .warning)])]
      )
    }
    let rows = nodes(of: state).compactMap { $0.props["rows"] }

    #expect(rows.flatMap { values(named: "icon", in: $0) } == [.string("warn")])
    #expect(rows.flatMap { values(named: "tone", in: $0) } == [.string("warning")])
  }

  @Test(arguments: [("menu", "items"), ("menubar", "menus")])
  func `a menu entry disabled without a reason is sent as true`(
    kind: String, prop: String
  ) {
    var disabled: [JSONValue] = []
    for state in Catalogue.states + [Self.disabledMenuBar] where state.kind == kind {
      for node in nodes(of: state) where node.kind.rawValue == kind {
        disabled += values(named: "disabled", in: node.props[prop])
      }
    }

    #expect(disabled.contains(.bool(true)))
    #expect(!disabled.contains(.string("yes")))
  }

  @Test
  func `an icon sends its tone, and none when it has none`() {
    let toned = KindState("icon", "toned") { Icon(.check).tone(.error) }
    let plain = KindState("icon", "plain") { Icon(.check) }
    let tones = [toned, plain].map { state in
      nodes(of: state).filter { $0.kind.rawValue == "icon" }.map { $0.props["tone"] }
    }

    #expect(tones == [[.string("error")], [nil]])
  }

  @Test
  func `a fact's icon and a tree node's icon are sent by the names the surface knows`() {
    let keyValue = KindState("kv", "icon") {
      KeyValueView([KeyValueItem("build", "failing", icon: .xmarkCircle, tone: .error)])
    }
    let tree = KindState("tree", "icon") {
      Tree([TreeNode("failing", id: "f", icon: .enabled, tone: .error)])
    }
    let facts = nodes(of: keyValue).filter { $0.kind.rawValue == "kv" }
      .flatMap { values(named: "icon", in: $0.props["items"]) }
    let rows = nodes(of: tree).filter { $0.kind.rawValue == "tree" }
      .flatMap { values(named: "icon", in: $0.props["nodes"]) }
    let tones = nodes(of: keyValue).filter { $0.kind.rawValue == "kv" }
      .flatMap { values(named: "tone", in: $0.props["items"]) }

    #expect(facts == [.string("x-circle")])
    #expect(rows == [.string("\u{25CF}")])
    #expect(tones == [.string("error")])
  }

  @Test
  func `a picker's whole facts are integers, a slider's whole numbers are not`() {
    var facts: [JSONValue] = []
    var sliders: [JSONValue] = []
    for state in Catalogue.states {
      for node in nodes(of: state) {
        switch node.kind.rawValue {
        case "picker":
          facts += numbers(in: .array(values(named: "facts", in: node.props["items"])))
        case "slider":
          sliders += node.props["value"].map { [$0] } ?? []
        default:
          break
        }
      }
    }

    func isWholeFraction(_ value: JSONValue) -> Bool {
      if case .number(let number) = value { number.rounded() == number } else { false }
    }
    #expect(facts.contains { if case .integer = $0 { true } else { false } })
    #expect(!facts.contains(where: isWholeFraction))
    #expect(sliders.contains(where: isWholeFraction))
  }

  /// A rule counts as used when any prop uses an identical one, so that a prop that cannot
  /// take a spelling of a table it shares does not fail the test; a rule identical to
  /// another's that its own prop cannot reach goes unnoticed. A name's rule for one field,
  /// `icon.warning`, is identical to the name's own, `warning`.
  @Test
  func `every rule of every lowering table is used by some state`() {
    let usage = ShapeUsage()
    let lowering = Lowering(usage: usage)
    for state in Catalogue.states + CatalogueTests.uncatalogued + Self.spellings
      + [Self.disabledMenuBar]
    {
      _ = SurfaceWalk(lowering: lowering).view(of: describedTree(of: state))
    }

    struct Spelling: Hashable {
      var side: ShapeUsage.Side
      var key: String
      var value: String

      init(_ rule: ShapeUsage.Rule) {
        side = rule.side
        key =
          switch rule.side {
          case .names: rule.key.split(separator: ".").last.map(String.init) ?? rule.key
          case .fields: rule.key
          }
        value = rule.value
      }
    }
    let used = Set(usage.used.map(Spelling.init))
    var unused: [String: String] = [:]
    for rule in Self.rules(of: lowering)
    where !used.contains(Spelling(rule)) {
      unused["\(rule.owner) \(rule.side) \(rule.key)"] = rule.value
    }

    expectNoDifference(unused, [:])
  }
}
