import CustomDump
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

@_spi(Kinds) import struct TesseraWidgets.Toast

private struct Mark: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "mark")
  }

  var body: some View {
    EmptyView()
  }
}

/// A page with a toast between two marks, and a row above them once `hasRow`.
private final class ToastPage {
  var hasRow = false

  @ViewBuilder var body: some View {
    VStack(spacing: 0) {
      if hasRow {
        Mark()
      }
      Mark()
      Toast("Saved").ttl(500)
      Mark()
    }
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ToastSurfaceTests {
  @Test
  func `a toast whose time is up is left out of the page sent next`() {
    let page = ToastPage()
    let graph = ViewGraph(root: { page.body }, size: TerminalSize(columns: 20, rows: 10))
    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    graph.setEnvironment(environment)
    graph.update()
    let renderer = SurfaceRenderer(columns: 20)
    let first = renderer.frame(of: graph)
    #expect(graph.nextTick == nil)

    graph.advance(to: .milliseconds(499))
    graph.update()
    expectNoDifference(
      outline(renderer.frame(of: graph).regions.main), outline(first.regions.main))
    graph.advance(to: .milliseconds(500))
    let due = renderer.frame(of: graph)
    page.hasRow = true
    graph.update()
    let inserted = renderer.frame(of: graph)

    expectNoDifference(
      outline(first.regions.main),
      [
        "main col align=start gap=none",
        "  main.0 mark",
        "  main.1 toast text=Saved ttl",
        "  main.2 mark",
      ]
    )
    expectNoDifference(
      outline(due.regions.main),
      [
        "main col align=start gap=none",
        "  main.0 mark",
        "  main.1 mark",
      ]
    )
    expectNoDifference(
      outline(inserted.regions.main),
      [
        "main col align=start gap=none",
        "  main.0 mark",
        "  main.1 mark",
        "  main.2 mark",
      ]
    )
    #expect(graph.nextTick == nil)
  }
}
