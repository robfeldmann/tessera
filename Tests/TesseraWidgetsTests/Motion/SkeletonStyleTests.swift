import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Loading {
  var style = SkeletonStyle.automatic
}

private let styles: [SkeletonStyle] = [.automatic, .pulse, .shimmer, .wire]

private let size = TerminalSize(columns: 24, rows: 1)

/// A line being loaded, in ASCII, whose shades tell the light by their glyphs.
@MainActor
private func line(_ style: @escaping @MainActor () -> SkeletonStyle) -> ViewGraph {
  ViewGraph(
    root: {
      Skeleton().lines(1).skeletonStyle(style()).environment(\.charset, .ascii)
    }, size: size)
}

/// The line `graph` draws after its clock reaches `milliseconds`.
@MainActor
private func drawn(_ graph: ViewGraph, at milliseconds: Int) -> String {
  _ = graph.advance(to: .milliseconds(milliseconds))
  graph.layoutIfNeeded()
  return drawnText(of: graph, columns: size.columns, rows: size.rows)
}

@MainActor
@Suite
struct `Skeleton styles` {
  @Test
  func `a style reaches every skeleton under it and the nearest one wins`() {
    let view = VStack {
      VStack {
        Skeleton()
        Skeleton(.rows).skeletonStyle(.automatic)
      }
      .skeletonStyle(.wire)
      Skeleton(.card)
    }
    .skeletonStyle(.pulse)

    #expect(
      sentLooks(of: "skeleton", in: view) == [.name("wire"), nil, .name("pulse")])
  }

  @Test
  func `each style sends its name and draws it, and the automatic one is a shimmer`() {
    let looks = styles.map { style in drawn(line { style }, at: 1_040) }

    #expect(
      styles.map { sentLooks(of: "skeleton", in: Skeleton().skeletonStyle($0)) }
        == [[nil], [.name("pulse")], [.name("shimmer")], [.name("wire")]])
    #expect(looks[0] == looks[2])
    #expect(Set(looks).count == 3)
  }

  @Test
  func `a change of style draws the new look at the same instant and asks for its beats`()
  {
    let loading = Loading()
    let graph = line { loading.style }
    _ = drawn(graph, at: 1_040)

    for style in styles.reversed() {
      loading.style = style
      graph.update()

      #expect(drawn(graph, at: 1_040) == drawn(line { style }, at: 1_040))
      let fresh = line { style }
      _ = drawn(fresh, at: 1_040)
      #expect(graph.nextTick == fresh.nextTick)
    }
  }
}
