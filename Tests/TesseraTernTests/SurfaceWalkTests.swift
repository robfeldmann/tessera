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
    Text(name)
  }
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
      VStack(spacing: 0) {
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
  func `a root that is not one column is wrapped in one`() {
    let view = surface {
      HStack(spacing: 1) {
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
      VStack(spacing: 0) {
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
        Text("plain")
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
          Text("plain")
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
