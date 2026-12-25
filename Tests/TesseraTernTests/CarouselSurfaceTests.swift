import CustomDump
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

@_spi(Kinds) import struct TesseraWidgets.Carousel

/// The page `root` sends a surface that draws it itself.
@MainActor
private func page<Root: View>(@ViewBuilder _ root: @escaping () -> Root) -> SurfaceView {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: 40, rows: 10))
  var environment = EnvironmentValues()
  environment.surfaceKind = .described
  graph.setEnvironment(environment)
  graph.update()
  return SurfaceRenderer(columns: 40).frame(of: graph)
}

/// Every node at and below `node`.
private func descendants(of node: Node) -> [Node] {
  [node] + node.children.flatMap(descendants(of:))
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CarouselSurfaceTests {
  @Test(arguments: [0, 1])
  func `two looping slides are two children, and the index names the one shown`(
    index: Int
  ) throws {
    let view = page {
      Carousel(index: index) {
        Text("one")
        Text("two")
      }
      .loop().onChange { _ in }
    }
    let carousel = try #require(
      [view.regions.main].compactMap(\.self).flatMap(descendants(of:))
        .first { $0.kind.rawValue == "carousel" })
    expectNoDifference(carousel.children.count, 2)
    expectNoDifference(carousel.props["index"], .integer(index))
  }
}
