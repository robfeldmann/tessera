@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let statsPages: [LooksPage] = [
    LooksPage(
      id: "statsTonedValue", \.statsTonedValue, kind: "stats",
      title: "A warning, without colour",
      sentence:
        "Without colour, a warning value stays bold like the rest, or gets a mark before it.",
      drawing: .noColor
    ) {
      Stats([
        StatsItem("Services", value: "24", sub: "2 lagging"),
        StatsItem(
          "Failure rate", value: "0.42%", sub: "last quarter hour", tone: .warning),
        StatsItem("Response time", value: "182 ms"),
        StatsItem("Deploys this week", value: "7", sub: "1 reverted"),
      ])
    }
  ]
}
