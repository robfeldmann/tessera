import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the slider kind.
  static let sliderPages: [LooksPage] = [
    LooksPage(
      id: "sliderTrack", \.sliderTrack, kind: "slider", title: "Track",
      sentence: "The track is a line with a thumb, or a bar of blocks, which shows its "
        + "thumb only while it has focus."
    ) {
      VStack(alignment: .leading) {
        Slider("Opacity", value: 72).unit("%")
        Slider("Latency", values: 200...1_200, in: 0...2_000, step: 50).format(.duration)
      }
    },
    LooksPage(
      id: "sliderArrows", \.sliderArrows, kind: "slider", title: "Arrows for a finger",
      sentence: "A tap or a drag sets the value, or a button at each end also steps it, "
        + "for eight columns on every slider."
    ) {
      VStack(alignment: .leading) {
        Slider("Opacity", value: 72).unit("%")
        Slider("Font size", value: 13, in: 9...24, step: 1).unit("px")
      }
    },
    LooksPage(
      id: "sliderTicks", \.sliderTicks, kind: "slider", title: "Where ticks stand",
      sentence: "Ticks stand on the track, or on a row under it, which leaves the track "
        + "clean and makes the slider a row taller."
    ) {
      VStack(alignment: .leading) {
        Slider("Row spacing", value: 1.45, in: 1...2, step: 0.05).ticks(.divisions(4))
        Slider("Temperature", value: 0.6, in: 0...1, step: 0.1).variant(.accent)
      }
    },
  ]
}
