@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let statsPages: [LooksPage] = [
    LooksPage(
      id: "statsTonedValue", \.statsTonedValue, kind: "stats",
      title: "A toned value under NO_COLOR",
      sentence:
        "Under NO_COLOR, a value that needs attention stays bold like the rest, or"
        + " carries a mark before it. With colour the two are the same.",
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
