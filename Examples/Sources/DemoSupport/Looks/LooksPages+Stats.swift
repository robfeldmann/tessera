@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let statsPages: [LooksPage] = [
    LooksPage(
      id: "statsWrapColumns", \.statsWrapColumns, kind: "stats",
      title: "Tiles on two rows",
      sentence: "Rows space their own tiles or line up."
    ) {
      Stats([
        StatsItem("Requests", value: "1.2k/s", sub: "+4% on last hour"),
        StatsItem("Error rate", value: "0.42%", sub: "SLO 0.50%", tone: .warning),
        StatsItem("p95 latency", value: "182 ms", sub: "target 250 ms"),
        StatsItem("Deploys today", value: "3", sub: "1 reverted"),
      ])
      .frame(maxWidth: 40)
    }
  ]
}
