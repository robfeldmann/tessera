import Tessera

/// One batch of the morning's bake, and the piece of the window that waits for it.
struct Batch: Identifiable {
  /// The piece of the shop window, named for the shape of skeleton that stands for it.
  enum Piece: String, CaseIterable {
    case rows, avatar, block, card, text

    var shape: SkeletonShape {
      switch self {
      case .rows: .rows
      case .avatar: .avatar
      case .block: .block
      case .card: .card
      case .text: .text
      }
    }

    var title: String {
      switch self {
      case .rows: "Prices"
      case .avatar: "Croissants"
      case .block: "Cake"
      case .card: "Trays"
      case .text: "Note"
      }
    }
  }

  static let all = [
    Self(name: "Baguettes", count: 12, seconds: 60, piece: .rows),
    Self(name: "Croissants", count: 16, seconds: 96, piece: .avatar),
    Self(name: "Honey cake", count: 1, seconds: 140, piece: .block),
    Self(name: "Buns", count: 24, seconds: 120, piece: .card),
    Self(name: "Sourdough", count: 6, seconds: 180, piece: .text),
  ]

  var name: String
  /// How many loaves, cakes or buns come out.
  var count: Int
  /// How long it bakes at the usual pace.
  var seconds: Int
  var piece: Piece

  var id: String { name }
  var time: Duration { .seconds(seconds) }
}

/// What stands in one piece of the window once its batch is out of the oven.
struct Pastry: View {
  private static let cake = [
    "     i i i",
    "   .-|-|-|-.",
    "   |~~~~~~~|",
    " .-'-------'-.",
    " |  ~  ~  ~  |",
    " |  ~  ~  ~  |",
    " '-----------'",
  ]
  private static let smallCake = [
    "    i i i",
    "  .-|-|-|-.",
    "  |~~~~~~~|",
    "  '-------'",
  ]
  private static let prices = [
    ("Baguette", "2.40"), ("Seeded rye", "4.20"), ("Olive loaf", "3.10"),
    ("Brioche", "3.60"),
  ]

  var piece: Batch.Piece
  /// Whether there are rows enough for the tall cake.
  var hasRoom: Bool

  var body: some View {
    switch piece {
    case .rows:
      VStack(spacing: 0) {
        ForEach(Self.prices, id: \.0) { name, price in
          HStack(spacing: 1) {
            Text(name)
            Spacer()
            Text([TextSpan(price, tokens: [.strong])])
          }
        }
      }
    case .avatar:
      HStack(alignment: .top, spacing: 2) {
        VStack(alignment: .leading, spacing: 0) {
          Text([TextSpan(" _--_", tokens: [.warning])])
          Text([TextSpan("<((((>", tokens: [.warning])])
        }
        VStack(alignment: .leading, spacing: 0) {
          Text([TextSpan("Croissant", tokens: [.strong])])
          Text([TextSpan("all butter", tokens: [.muted])])
        }
      }
    case .block:
      VStack(alignment: .leading, spacing: 0) {
        let lines = hasRoom ? Self.cake : Self.smallCake
        ForEach(Array(lines.enumerated()), id: \.offset) { row, line in
          Text([TextSpan(line, tokens: row == 0 ? [.warning] : [.accent])])
        }
      }
    case .card:
      Stats([
        StatsItem("Buns", value: "24", sub: "cinnamon"),
        StatsItem("Tarts", value: "12", sub: "lemon curd"),
      ])
    case .text:
      VStack(alignment: .leading, spacing: 0) {
        Text("Starter, 1987.")
        Text("Fed at four,")
        Text("gone by noon.")
      }
    }
  }
}

/// One piece of the window: its name, the shape it waits in, and the pastry once it is out.
struct Showpiece: View {
  var piece: Batch.Piece
  var isOut: Bool
  var hasRoom = false

  private var rows: Int {
    switch piece {
    case .rows: 4
    case .avatar: 2
    case .block: hasRoom ? 7 : 4
    case .card, .text: 3
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text([
        TextSpan(piece.title, tokens: [.strong]),
        TextSpan(" \(piece.rawValue)", tokens: [.muted]),
      ])
      content.frame(height: rows, alignment: .topLeading)
    }
  }

  @ViewBuilder private var content: some View {
    if isOut {
      Pastry(piece: piece, hasRoom: hasRoom)
    } else {
      // A block fills the least height of its frame; the other shapes count their lines.
      Skeleton(piece.shape).lines(3).rows(4).tiles(2)
        .frame(minHeight: piece == .block ? rows : nil)
    }
  }
}
