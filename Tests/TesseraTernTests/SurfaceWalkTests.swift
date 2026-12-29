import CustomDump
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

/// A kind with a named slot `aside` beside its children.
private struct Aside<Content: View, Side: View>: DescribedView {
  let content: Content
  let side: Side

  var viewDescription: ViewDescription {
    ViewDescription(role: "aside")
  }

  var body: some View {
    VStack(spacing: 0) {
      Slot(content)
      Slot("aside", side)
    }
  }
}

/// A kind that describes itself with a label and nothing else.
private struct Mark: DescribedView {
  let name: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "mark", label: name)
  }

  var body: some View {
    TextRows(name)
  }
}

/// A leaf that names itself on the wire.
private struct Named: DescribedView {
  let name: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "named", props: ["name": .string(name)])
  }

  var body: some View {
    TextRows(name)
  }
}

/// Each `Named` node of `view` as its name and wire id, in tree order, as `reconciler`
/// derives the ids when it takes the view.
private func named(
  _ view: SurfaceView, taking reconciler: inout Reconciler
) throws -> [String] {
  _ = try reconciler.reconcile(view.regions)
  func lines(_ node: Node) -> [String] {
    var lines = node.children.flatMap(lines)
    if case .string(let name)? = node.props["name"] {
      lines.insert("\(name) \(node.id)", at: 0)
    }
    return lines
  }
  let derived = reconciler.document.regions.main.map(lines) ?? []
  // The walk's ids are the ones an event is looked up by.
  expectNoDifference(view.regions.main.map(lines) ?? [], derived)
  return derived
}

/// Each `Named` node of `view` as its name and wire id, once a new surface takes it.
private func named(_ view: SurfaceView) throws -> [String] {
  var reconciler = Reconciler(surface: "s1")
  return try named(view, taking: &reconciler)
}

/// The surface the walk sends for `content`, laid out at 20 columns.
@MainActor
func surface(@ViewBuilder of content: @escaping () -> some View) -> SurfaceView {
  let graph = ViewGraph(root: content, size: TerminalSize(columns: 20, rows: 10))
  graph.layoutIfNeeded()
  return SurfaceWalk().view(of: graph.describedNodes())
}

/// Each node of `node` as `id kind`, a line per node, indented by depth.
func outline(_ node: Node?, depth: Int = 0) -> [String] {
  guard let node else {
    return []
  }
  let props = node.props.keys.sorted().map { key in
    if case .string(let value)? = node.props[key] {
      return "\(key)=\(value)"
    }
    return key
  }
  let line = String(repeating: "  ", count: depth) + "\(node.id) \(node.kind.rawValue)"
  return [([line] + props).joined(separator: " ")]
    + node.children.flatMap { outline($0, depth: depth + 1) }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SurfaceWalkTests {
  @Test
  func `a cell that only ends a fill styles no line`() throws {
    var buffer = Buffer(size: TerminalSize(columns: 1, rows: 1))
    var style = Style()
    style.fillEnd = .blank
    try buffer.set(Cell(content: .grapheme("▌"), style: style), row: 0, column: 0)

    let lines = SurfaceRenderer.lines(
      of: buffer, in: Rect(origin: TerminalPosition(column: 0, row: 0), size: buffer.size)
    )

    expectNoDifference(lines, ["▌"])
  }

  @Test
  func `a root that is one column is the main region`() {
    let view = surface {
      VStack(alignment: .leading, spacing: 0) {
        Mark(name: "a")
        Mark(name: "b")
      }
    }

    expectNoDifference(
      outline(view.regions.main),
      [
        "main col align=start gap=none",
        "  main.0 mark",
        "  main.1 mark",
      ]
    )
  }

  @Test
  func `an element's integer id does not meet a sibling's place`() throws {
    let view = surface {
      VStack {
        Named(name: "title")
        ForEach([0, 1], id: \.self) { Named(name: "row \($0)") }
      }
    }

    expectNoDifference(
      try named(view), ["title main.0#1", "row 0 main.0", "row 1 main.1"])
  }

  @Test
  func `ids that read like a place and like a made key meet no sibling`() throws {
    let view = surface {
      VStack {
        Named(name: "title")
        ForEach(["0", "0#1"], id: \.self) { Named(name: $0) }
      }
    }

    expectNoDifference(try named(view), ["title main.0#2", "0 main.0", "0#1 main.0#1"])
  }

  @Test
  func `two lists of equal ids beside siblings take different keys`() throws {
    let view = surface {
      VStack {
        Named(name: "title")
        ForEach([0, 1], id: \.self) { Named(name: "a\($0)") }
        ForEach([0, 1], id: \.self) { Named(name: "b\($0)") }
        Named(name: "foot")
      }
    }

    expectNoDifference(
      try named(view),
      [
        "title main.0#2", "a0 main.0", "a1 main.1", "b0 main.0#1", "b1 main.1#1",
        "foot main.5",
      ])
  }

  @Test
  func `a nested list's ids meet no place under the same node`() throws {
    let view = surface {
      VStack {
        Named(name: "top")
        ForEach([0], id: \.self) { _ in
          VStack {
            Named(name: "head")
            Named(name: "sub")
            ForEach([0, 1], id: \.self) { Named(name: "row \($0)") }
          }
        }
      }
    }

    expectNoDifference(
      try named(view),
      [
        "top main.0#1", "head main.0.0#1", "sub main.0.1#1", "row 0 main.0.0",
        "row 1 main.0.1",
      ])
  }

  @Test
  func `an explicit id does not meet a sibling's place`() throws {
    let view = surface {
      VStack {
        Named(name: "first")
        Named(name: "second").id(0)
      }
    }

    expectNoDifference(try named(view), ["first main.0#1", "second main.0"])
  }

  @Test
  func `an id that reads like a slot's name keeps it, and the slot moves aside`() throws {
    let view = surface {
      Aside(
        content: ForEach(["aside", "b"], id: \.self) { Named(name: $0) },
        side: Named(name: "side"))
    }

    expectNoDifference(
      try named(view), ["aside main.0.aside", "b main.0.b", "side main.0.aside#1"])
    let slotProp = view.regions.main?.children.first?.props["aside"]
    #expect(slotProp == .string("main.0.aside#1"))
  }

  @Test
  func `an element keeps its id when siblings are added and it moves`() throws {
    var reconciler = Reconciler(surface: "s1")
    let before = surface {
      VStack {
        ForEach([0, 1], id: \.self) { Named(name: "row \($0)") }
      }
    }
    let after = surface {
      VStack {
        Named(name: "title")
        ForEach([1, 0], id: \.self) { Named(name: "row \($0)") }
        Named(name: "foot")
      }
    }

    expectNoDifference(
      try named(before, taking: &reconciler), ["row 0 main.0", "row 1 main.1"])
    expectNoDifference(
      try named(after, taking: &reconciler),
      ["title main.0#1", "row 1 main.1", "row 0 main.0", "foot main.3"])
  }

  @Test
  func `a root that is not one column is wrapped in one`() {
    let view = surface {
      HStack(alignment: .top, spacing: 1) {
        Mark(name: "a")
      }
    }

    expectNoDifference(
      outline(view.regions.main),
      [
        "main col",
        "  main.0 row align=start gap=xs",
        "    main.0.0 mark",
      ]
    )
    #expect(view.identities["main"] == nil)
  }

  @Test
  func `a named slot is the wire id of the child it holds`() {
    let view = surface {
      Aside(content: Mark(name: "body"), side: Mark(name: "side"))
    }

    expectNoDifference(
      outline(view.regions.main),
      [
        "main col",
        "  main.0 aside aside=main.0.aside",
        "    main.0.0 mark",
        "    main.0.aside mark key=aside",
      ]
    )
  }

  @Test
  func `an empty named slot is left out with its prop`() {
    let view = surface {
      Aside(content: Mark(name: "body"), side: EmptyView())
    }

    expectNoDifference(
      outline(view.regions.main),
      [
        "main col",
        "  main.0 aside",
        "    main.0.0 mark",
      ]
    )
  }

  @Test
  func `a keyed child takes its key as its id and its key prop`() {
    let view = surface {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(["x", "y"], id: \.self) { name in
          Mark(name: name)
        }
      }
    }

    expectNoDifference(
      outline(view.regions.main),
      [
        "main col align=start gap=none",
        "  main.x mark key=x",
        "  main.y mark key=y",
      ]
    )
  }

  @Test
  func `a view with no description is a cells node of its graph node`() throws {
    let view = surface {
      VStack(spacing: 0) {
        TextRows("plain")
      }
    }

    let cells = try #require(view.cells.first)
    #expect(view.cells.count == 1)
    #expect(cells.id == "main.0")
    #expect(view.regions.main?.children.first?.kind == Lowering.cellsKind)
    #expect(view.identities["main.0"] == cells.identity)
  }

  @Test
  func `every id the walk gives is the one the reconciler derives`() throws {
    let view = surface {
      Aside(
        content: VStack(spacing: 0) {
          ForEach(["x", "y"], id: \.self) { Mark(name: $0) }
          TextRows("plain")
        },
        side: HStack {
          Mark(name: "s1")
          Mark(name: "s2")
        }
      )
    }

    let document = try ReconciledDocument(view.regions)

    expectNoDifference(outline(document.regions.main), outline(view.regions.main))
  }
}
