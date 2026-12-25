import TernWire
import Tessera
import TesseraCore
import TesseraTern
@_spi(Kinds) import TesseraWidgets
import Testing

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ToggleLoweringTests {
  /// Tern has no mixed switch and no checkbox, so a host is sent the nearest it can draw.
  @Test
  func `a mixed checkbox is sent as a compact switch that is off`() throws {
    let main = try #require(
      surface {
        Toggle("Files", isOn: true).mixed().toggleStyle(.checkbox)
      }.regions.main)

    let toggle = try #require(main.children.first)

    #expect(toggle.kind == "switch")
    #expect(toggle.props == ["label": .string("Files"), "variant": .string("compact")])
  }
}
