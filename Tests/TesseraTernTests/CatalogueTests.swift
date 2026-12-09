import CustomDump
import KindCatalogueStates
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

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
