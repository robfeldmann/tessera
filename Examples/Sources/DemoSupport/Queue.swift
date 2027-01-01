import Tessera

/// What a song is good for: the parts the list is in, and the sign and color of each.
enum Mood: String, CaseIterable {
  // swiftlint:disable sorted_enum_cases
  case morning = "Slow morning"
  case going = "Getting going"
  case dancing = "Dancing"
  case late = "Late"
  case walk = "For the walk home"
  // swiftlint:enable sorted_enum_cases

  /// The icon with its tone, and the same color for text.
  var sign: (icon: IconName, tone: Tone, token: SpanToken) {
    switch self {
    case .morning: (.sun, .warning, .warning)
    case .going: (.bolt, .info, .info)
    case .dancing: (.flame, .error, .error)
    case .late: (.moon, .pending, .pending)
    case .walk: (.wave, .success, .success)
    }
  }
}

/// A song in the queue. The songs and who plays them are made up.
struct Song: Identifiable {
  static let all: [Self] = [
    Self(.morning, "Toast for Nobody", "Tall Marjorie", 192),
    Self(.morning, "The Kettle Knows", "Third Spoon Choir", 168),
    Self(.morning, "Slippers, Both Left", "Nils Overcoat", 245),
    Self(.morning, "Porridge Weather Again", "The Damp Maps", 211),
    Self(.going, "Two Stops Too Far", "Postcode Nine", 179),
    Self(.going, "Lift Going Sideways", "Aunt Velocity", 200),
    Self(.going, "Sensible Shoe Anthem", "Gravy Theory", nil),
    Self(.going, "Green Light, No Car", "Postcode Nine", 224),
    Self(.dancing, "Kitchen Floor Champion", "Aunt Velocity", 258),
    Self(.dancing, "One More, Then the Bins", "Gravy Theory", 302),
    Self(.dancing, "My Shirt Is Louder", "Postcode Nine", 189),
    Self(.dancing, "Hands Up If You're Tired", "Aunt Velocity", 237),
    Self(.late, "Last Bus But One", "Tall Marjorie", 266),
    Self(.late, "Streetlight Does a Waltz", "Third Spoon Choir", 230),
    Self(.late, "Somebody's Hall Light", "The Damp Maps", 280),
    Self(.late, "Fridge Hum in B Flat", "Nils Overcoat", 142),
    Self(.late, "Tomorrow Has My Coat", "Tall Marjorie", 215),
    Self(.late, "Night Desk Sandwich", "Postcode Nine", 241),
    Self(.late, "Rain, Second Attempt", "Nils Overcoat", 196),
    Self(.walk, "Canal Path, No Torch", "The Damp Maps", 292),
    Self(.walk, "Echo Under Bridge Six", "Third Spoon Choir", 370),
    Self(.walk, "Which Key Is It Now", "Gravy Theory", 157),
    Self(.walk, "Moon Over the Bottle Bank", "The Damp Maps", 284),
  ]

  /// The same songs in the order they were added.
  static let added = all.indices.map { all[$0 * 7 % all.count] }

  let mood: Mood
  let name: String
  let artist: String
  /// How long it is, or `nil` for a song that is not out yet.
  let seconds: Int?

  var id: String { name }
  var length: Duration { .seconds(seconds ?? 0) }

  init(_ mood: Mood, _ name: String, _ artist: String, _ seconds: Int?) {
    (self.mood, self.name, self.artist, self.seconds) = (mood, name, artist, seconds)
  }
}

/// Bars that rise and fall with a song, `rows` high and two cells wide each.
///
/// They stand still between two beats, so the same moment of a song always looks the same.
struct Bars: View {
  static let beat = Duration.milliseconds(250)

  private static let eighths = Array(" ▁▂▃▄▅▆▇█")

  let song: Song
  let heard: Duration
  let count: Int
  let rows: Int

  var body: some View {
    let levels = (0..<count).map(level)
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array((0..<rows).reversed()), id: \.self) { row in
        let filled = levels.map { min(max($0 - row * 8, 0), 8) }
        Text([
          TextSpan(
            filled.map { String(repeating: Self.eighths[$0], count: 2) }.joined(
              separator: " "),
            ascii: filled.map { $0 > 3 ? "##" : "  " }.joined(separator: " "),
            tokens: [song.mood.sign.token])
        ])
      }
    }
  }

  /// How high the bar at `index` is, in eighths of a row and never nothing. Every other bar
  /// waits for a beat, so half of them move at a time.
  private func level(_ index: Int) -> Int {
    let step = (Int(heard / Self.beat) + index % 2) / 2
    let seed = step * 7_919 + index * 104_729 + (song.seconds ?? 0) * 1_299_709
    let noise = seed % 1_009 * 613 % 101
    let swell = 1 - abs(Double(index * 2 + 1) / Double(count) - 1) * 0.6
    return max(1, Int(Double(rows * 8 * noise) / 100 * swell))
  }
}
