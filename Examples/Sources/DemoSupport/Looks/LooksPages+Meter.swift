import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let meterPages: [LooksPage] = [
    LooksPage(
      id: "meterBarSizes", \.meterBarSizes, kind: "meter",
      title: "Small, medium and large",
      sentence:
        "A bar's size changes its look and its height, or every size is one row of the same bar."
    ) {
      VStack(alignment: .leading, spacing: 0) {
        Meter(0.6).size(.sm).label("sm")
        Meter(0.6).size(.md).label("md")
        Meter(0.6).size(.lg).label("lg")
      }
    },
    LooksPage(
      id: "meterLevelMark", \.meterLevelMark, kind: "meter",
      title: "Marking a high level",
      sentence:
        "A meter near its limit gets a mark before its label, or only changes colour, which says nothing without colour. Press c.",
      showsModes: true
    ) {
      VStack(alignment: .leading, spacing: 0) {
        Meter(0.62).thresholds(Thresholds(warn: 0.8, bad: 0.95)).label("62%").total("ok")
        Meter(0.84).thresholds(Thresholds(warn: 0.8, bad: 0.95)).label("84%").total(
          "warn")
        Meter(0.97).thresholds(Thresholds(warn: 0.8, bad: 0.95)).label("97%").total("bad")
      }
    },
  ]
}
