import TernWire
import Tessera
import TesseraCore
import TesseraTern
@_spi(Kinds) import TesseraWidgets
import Testing

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct StatusLoweringTests {
  /// The wire names a segment's group and drop order on the segment, and has no spacer in a
  /// strip.
  @Test
  func `a spacer is sent as the side of the segments after it`() throws {
    // A toned segment is still a segment, so what only a segment has can follow the tone.
    let errors: StatusItem<EmptyView> = StatusItem("errors").tone(.error)
    let main = try #require(
      surface {
        Status {
          StatusItem("main").layoutPriority(2)
          Spacer()
          errors
          StatusItem("time")
        }
      }.regions.main)

    let strip = try #require(main.children.first)

    #expect(strip.kind == "status")
    #expect(
      strip.children.map(\.props) == [
        ["text": .string("main"), "priority": .number(2)],
        ["text": .string("errors"), "tone": .string("error"), "side": .string("right")],
        ["text": .string("time"), "side": .string("right")],
      ])
  }
}
