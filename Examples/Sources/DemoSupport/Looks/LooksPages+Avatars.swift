@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let avatarsPages: [LooksPage] = [
    LooksPage(
      id: "avatarsGap", \.avatarsGap, kind: "avatars", title: "Gap between avatars",
      sentence:
        "In a group of avatars the tiles either touch, or have a blank cell between them."
    ) {
      Avatars(
        [
          AvatarsItem("Ada"), AvatarsItem("Grace"), AvatarsItem("Kay"),
          AvatarsItem("Mina"), AvatarsItem("Odo"), AvatarsItem("Quin"),
        ],
        max: 4, size: .sm)
    }
  ]
}
