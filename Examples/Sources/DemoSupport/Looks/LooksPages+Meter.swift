import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let meterPages: [LooksPage] = [
    LooksPage(
      id: "meterLevelMark", \.meterLevelMark, kind: "meter",
      title: "Marking a high level",
      sentence:
        "A meter near its limit gets a mark before its label, or only changes colour; press c to see both without it.",
      showsModes: true
    ) {
      VStack(alignment: .leading, spacing: 0) {
        Meter(0.62).thresholds(Thresholds(warn: 0.8, bad: 0.95)).label("disk").total(
          "62%")
        Meter(0.84).thresholds(Thresholds(warn: 0.8, bad: 0.95)).label("memory").total(
          "84%")
        Meter(0.97).thresholds(Thresholds(warn: 0.8, bad: 0.95)).label("swap").total(
          "97%")
      }
    }
  ]
}
