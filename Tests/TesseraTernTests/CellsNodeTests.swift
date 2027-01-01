import CustomDump
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

/// The wire's JSON, which the view layer has a value of the same name for.
private typealias JSONValue = TernWire.JSONValue

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CellsNodeTests {
  @Test
  func
    `a view with no wire form is sent as the lines its frame holds at the surface's width`()
  {
    let graph = ViewGraph(
      root: { TextRows("alpha beta gamma") }, size: TerminalSize(columns: 1, rows: 1))

    let wide = SurfaceRenderer(columns: 40).frame(of: graph)
    let narrow = SurfaceRenderer(columns: 10).frame(of: graph)

    expectNoDifference(
      cells(of: wide),
      ["kind": "rows", "cols": 40, "lines": ["alpha beta gamma"]])
    expectNoDifference(
      cells(of: narrow),
      ["kind": "rows", "cols": 10, "lines": ["alpha beta", "gamma"]])
  }

  @Test
  func `a styled run is sent with its SGR and a reset at the end of the line`() {
    let graph = ViewGraph(
      root: { TextRows("hi", style: Style(attributes: .bold)) },
      size: TerminalSize(columns: 1, rows: 1))

    let view = SurfaceRenderer(columns: 10).frame(of: graph)

    expectNoDifference(
      cells(of: view),
      ["kind": "rows", "cols": 10, "lines": ["\u{1B}[1mhi\u{1B}[0m"]])
  }

  /// The one cells node of `view`, its kind and the props the surface draws it from.
  private func cells(of view: SurfaceView) -> [String: JSONValue] {
    var main = view.regions.main
    while main?.kind == .col, let only = main?.children.first, main?.children.count == 1 {
      main = only
    }
    guard let main else {
      return [:]
    }
    var props = main.props.filter { ["cols", "lines"].contains($0.key) }
    props["kind"] = .string(main.kind.rawValue)
    return props
  }
}
