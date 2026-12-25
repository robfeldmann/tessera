import TernCore
import TernWire
import TesseraCore
import TesseraTern
import Testing

@_spi(Kinds) import struct TesseraWidgets.Rate

/// The wire's JSON, which the view layer has a value of the same name for.
private typealias JSONValue = TernWire.JSONValue

@MainActor
struct RateLoweringTests {
  @Test
  func `a rate with a value is sent as a rate of that value`() {
    let node = surface { Rate(88.5, unit: "row/s") }.regions.main?.children.first

    #expect(node?.kind == "rate")
    #expect(node?.props == ["unit": .string("row/s"), "value": .number(88.5)])
  }

  @Test(
    arguments: [
      (nil, "row/s", "– row/s"), (Double.nan, "row/s", "– row/s"), (nil, nil, "–"),
      (nil, "", "–"),
    ] as [(Double?, String?, String)])
  func `a rate with no value is sent as the dash, which the surface would draw as zero`(
    value: Double?, unit: String?, text: String
  ) {
    let node = surface { Rate(value, unit: unit) }.regions.main?.children.first

    #expect(node?.kind == "text")
    #expect(node?.props == ["text": .string(text)])
  }
}
