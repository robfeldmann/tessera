import CustomDump
import KindCatalogueStates
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

@_spi(Kinds) import struct TesseraWidgets.Icon
@_spi(Kinds) import struct TesseraWidgets.MenuItem
@_spi(Kinds) import struct TesseraWidgets.Menubar
@_spi(Kinds) import struct TesseraWidgets.MenubarMenu
@_spi(Kinds) import struct TesseraWidgets.Otp
@_spi(Kinds) import struct TesseraWidgets.ToolAsk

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

/// The kinds a catalogue state may send: the reference's element vocabulary, and `doc` and
/// `shell`, which the SDK builds outside the reference's pages and lists apart from it.
private let vocabulary = Set(Kind.reference + [.doc, "shell"])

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
  /// A menubar with a row disabled without a reason, which no catalogue state has.
  static let disabledMenubar = KindState("menubar", "disabled row") {
    Menubar([
      MenubarMenu("File", id: "file", items: [MenuItem("open", label: "Open").disabled()])
    ])
  }

  /// States for the spellings no catalogue state writes, each named for what it sets.
  static let spellings = [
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
    KindState("otp", "mask none") { Otp("12", length: 4).mask(.none) },
    KindState("row", "top") { HStack(alignment: .top) { Text("a") } },
    KindState("row", "bottom") { HStack(alignment: .bottom) { Text("a") } },
    KindState("col", "trailing") { VStack(alignment: .trailing) { Text("a") } },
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

  @Test(arguments: [("menu", "items"), ("menubar", "menus")])
  func `a menu entry disabled without a reason is sent as true`(
    kind: String, prop: String
  ) {
    var disabled: [JSONValue] = []
    for state in Catalogue.states + [Self.disabledMenubar] where state.kind == kind {
      for node in nodes(of: state) where node.kind.rawValue == kind {
        disabled += values(named: "disabled", in: node.props[prop])
      }
    }

    #expect(disabled.contains(.bool(true)))
    #expect(!disabled.contains(.string("yes")))
  }

  @Test
  func `a fact's icon and a tree node's icon are sent by the names the surface knows`() {
    let kv = KindState("kv", "icon") {
      KV([KVItem("build", "failing", icon: .xCircle, tone: .error)])
    }
    let tree = KindState("tree", "icon") {
      Tree([TreeNode("failing", id: "f", icon: .enabled, tone: .error)])
    }
    let facts = nodes(of: kv).filter { $0.kind.rawValue == "kv" }
      .flatMap { values(named: "icon", in: $0.props["items"]) }
    let rows = nodes(of: tree).filter { $0.kind.rawValue == "tree" }
      .flatMap { values(named: "icon", in: $0.props["nodes"]) }
    let tones = nodes(of: kv).filter { $0.kind.rawValue == "kv" }
      .flatMap { values(named: "tone", in: $0.props["items"]) }

    #expect(facts == [.string("x-circle")])
    #expect(rows == [.string("\u{25CF}")])
    #expect(tones == [.string("error")])
  }

  @Test
  func
    `a picker's whole facts and a stepper's whole numbers are integers, a slider's are not`()
  {
    var facts: [JSONValue] = []
    var steppers: [JSONValue] = []
    var sliders: [JSONValue] = []
    for state in Catalogue.states {
      for node in nodes(of: state) {
        switch node.kind.rawValue {
        case "picker":
          facts += numbers(in: .array(values(named: "facts", in: node.props["items"])))
        case "prefs":
          let controls = values(named: "control", in: node.props["sections"])
          for name in ["value", "min", "max", "step"] {
            steppers += controls.flatMap { control in
              guard case .object(let fields) = control, fields["k"] == .string("number")
              else {
                return [JSONValue]()
              }
              return fields[name].map { [$0] } ?? []
            }
          }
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
    #expect(steppers.contains { if case .integer = $0 { true } else { false } })
    #expect(!steppers.contains(where: isWholeFraction))
    #expect(sliders.contains(where: isWholeFraction))
  }

  @Test
  func `an ask with its always button hidden never sends a label for it`() throws {
    var ask = ToolAsk("Open it?").withoutAlways()
    ask.always = "Forever"
    guard case .prop(_, let names, let fields)? = Lowering().kinds["tool"]?.props["ask"]
    else {
      Issue.record("the tool kind has no ask prop")
      return
    }

    for _ in 0..<20 {
      let json = Lowering.json(ask.descriptionValue, names: names, fields: fields)
      #expect(values(named: "always", in: json) == [.bool(false)])
    }
  }

  /// A rule counts as used when any prop uses an identical one, so that a prop that cannot
  /// take a spelling of a table it shares does not fail the test; a rule identical to
  /// another's that its own prop cannot reach goes unnoticed.
  @Test
  func `every rule of every lowering table is used by some state`() {
    let usage = ShapeUsage()
    let lowering = Lowering(usage: usage)
    for state in Catalogue.states + CatalogueTests.uncatalogued + Self.spellings
      + [Self.disabledMenubar]
    {
      _ = SurfaceWalk(lowering: lowering).view(of: describedTree(of: state))
    }

    struct Spelling: Hashable {
      var side: ShapeUsage.Side
      var key: String
      var value: String
    }
    let used = Set(
      usage.used.map { Spelling(side: $0.side, key: $0.key, value: $0.value) })
    var unused: [String: String] = [:]
    for rule in Self.rules(of: lowering)
    where !used.contains(Spelling(side: rule.side, key: rule.key, value: rule.value)) {
      unused["\(rule.owner) \(rule.side) \(rule.key)"] = rule.value
    }

    expectNoDifference(unused, [:])
  }
}
