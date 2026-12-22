import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the switch kind.
  static let switchPages: [LooksPage] = [
    LooksPage(
      id: "switchMark", \.switchMark, kind: "switch", title: "The switch's mark",
      sentence: "A switch shows its state as a box, ticked or empty, or as a short "
        + "track whose knob stands at one end.",
      showsModes: true
    ) {
      VStack(alignment: .leading) {
        Switch("Wrap text", isOn: true)
        Switch("Clock on lines", isOn: false)
      }
    },
    LooksPage(
      id: "switchReason", \.switchReason, kind: "switch",
      title: "Why a switch is off limits",
      sentence: "A switch that cannot be changed keeps its reason in a tooltip, or "
        + "draws it under its label."
    ) {
      Switch("Sync preferences", isOn: true).disabled(reason: "Managed by your team")
    },
    LooksPage(
      id: "switchSide", \.switchSide, kind: "switch", title: "Where the mark stands",
      sentence: "A switch's mark stands at the right end of its row, or before its "
        + "label."
    ) {
      Switch("Wrap text", isOn: true).hint("Fold lines to fit the pane")
    },
    LooksPage(
      id: "switchWord", \.switchWord, kind: "switch", title: "A mark or a word",
      sentence: "A switch shows its state as a box, or as the word on or off.",
      showsModes: true
    ) {
      VStack(alignment: .leading) {
        Switch("Wrap text", isOn: true)
        Switch("Clock on lines", isOn: false)
      }
    },
  ]
}
