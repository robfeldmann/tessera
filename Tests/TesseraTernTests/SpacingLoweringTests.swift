import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

@_spi(Kinds) import enum TesseraWidgets.Spacing

/// The gap a surface's node named `id` was sent with, read back through the kinds' own
/// table along `axis`.
@MainActor
private func cellsBack(
  _ id: String, prop: String, along axis: Axis,
  @ViewBuilder of content: @escaping () -> some View
) throws -> Int {
  let main = try #require(surface(of: content).regions.main)
  let node = try #require(find(id, in: main))
  guard case .string(let name)? = node.props[prop] else {
    Issue.record("\(id) has no named \(prop): \(node.props)")
    return -1
  }
  let space = try #require(Spacing.allCases.first { String(describing: $0) == name })
  return space.cells(along: axis)
}

private func find(_ id: String, in node: Node) -> Node? {
  node.id == id ? node : node.children.lazy.compactMap { find(id, in: $0) }.first
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SpacingLoweringTests {
  /// Along a row every gap of 0 to 4 cells has a name; along a column 0 to 2 rows do, and a
  /// wider gap is sent as the widest.
  private static func expected(_ cells: Int, along axis: Axis) -> Int {
    axis == .horizontal ? cells : min(cells, 2)
  }

  @Test(arguments: 0...4)
  func `a stack's gap comes back as the cells it was sent with`(cells: Int) throws {
    #expect(
      try cellsBack("main", prop: "gap", along: .vertical) {
        VStack(spacing: cells) {
          Text("a")
          Text("b")
        }
      } == Self.expected(cells, along: .vertical))
    #expect(
      try cellsBack("main.0", prop: "gap", along: .horizontal) {
        HStack(spacing: cells) {
          Text("a")
          Text("b")
        }
      } == Self.expected(cells, along: .horizontal))
  }

  @Test(arguments: 0...4)
  func `a flex's gap comes back along its own axis`(cells: Int) throws {
    #expect(
      try cellsBack("main", prop: "gap", along: .vertical) {
        Flex(.vertical, spacing: cells) {
          Text("a")
          Text("b")
        }
      } == Self.expected(cells, along: .vertical))
    #expect(
      try cellsBack("main.0", prop: "gap", along: .horizontal) {
        Flex(.horizontal, spacing: cells) {
          Text("a")
          Text("b")
        }
      } == Self.expected(cells, along: .horizontal))
  }

  @Test(arguments: 0...4)
  func `a spacer's size comes back along the stack that holds it`(cells: Int) throws {
    #expect(
      try cellsBack("main.1", prop: "size", along: .vertical) {
        VStack(spacing: 0) {
          Text("a")
          Spacer(minLength: cells)
          Text("b")
        }
      } == Self.expected(cells, along: .vertical))
    #expect(
      try cellsBack("main.0.1", prop: "size", along: .horizontal) {
        HStack(spacing: 0) {
          Text("a")
          Spacer(minLength: cells)
          Text("b")
        }
      } == Self.expected(cells, along: .horizontal))
  }

  @Test
  func `a fixed spacer is sent the name of its size, in a row and in a column`() throws {
    for space in Spacing.allCases {
      for (id, row) in [("main.1", false), ("main.0.1", true)] {
        let main = try #require(
          surface {
            if row {
              HStack(spacing: 0) {
                Text("a")
                Spacer(space)
                Text("b")
              }
            } else {
              VStack(spacing: 0) {
                Text("a")
                Spacer(space)
                Text("b")
              }
            }
          }.regions.main)
        #expect(find(id, in: main)?.props["size"] == .string(String(describing: space)))
      }
    }
  }
}
