import Foundation

/// A place in the house, and the smaller ones that can be opened from it.
enum Place: String, Hashable {
  case attic, bottle, cabin, dollhouse, hat, house, kitchen, library, parlor, tin, trunk

  /// A thing in a place that opens another one, and where its label stands in the picture.
  struct Door {
    var place: Place
    var label: String
    /// How far across the picture the thing stands, from 0 to 1.
    var across = 0.5
    /// How far the middle of the label is from there, in the units of the picture.
    var aside = 0.0
    /// How far above the floor, in the same units.
    var up: Double
  }

  /// What the boxes and the trail call it.
  var name: String {
    switch self {
    case .house: "The house"
    case .hat: "Top hat"
    case .bottle: "Bottle"
    case .parlor: "Mouse hole"
    case .tin: "Biscuit tin"
    default: rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }
  }

  /// How many times smaller it is than the place it stands in.
  var shrinks: Int {
    switch self {
    case .dollhouse: 12
    case .bottle: 300
    default: 1
    }
  }

  var doors: [Door] {
    switch self {
    case .house, .dollhouse:
      [
        Door(place: .attic, label: "Attic", up: 16.5),
        Door(place: .library, label: "Library", aside: -11, up: 2),
        Door(place: .kitchen, label: "Kitchen", aside: 11, up: 2),
      ]
    case .attic:
      [
        Door(place: .dollhouse, label: "Dollhouse", across: 0.32, up: -1.5),
        Door(place: .trunk, label: "Trunk", across: 0.77, up: -1.5),
      ]
    case .library:
      [
        Door(place: .bottle, label: "Bottle", across: 0.53, up: 6),
        Door(place: .parlor, label: "Hole", across: 0.86, up: -1.5),
      ]
    case .kitchen:
      [
        Door(place: .tin, label: "Tin", across: 0.56, up: 10),
        Door(place: .parlor, label: "Hole", across: 0.86, up: -1.5),
      ]
    case .trunk: [Door(place: .hat, label: "Top hat", up: -1.5)]
    case .bottle: [Door(place: .cabin, label: "Cabin", aside: -8, up: 3)]
    case .cabin: [Door(place: .bottle, label: "Bottle", across: 0.62, up: 6)]
    case .hat, .parlor, .tin: []
    }
  }

  /// One thing to know about it, short enough for a phone.
  var fact: String {
    switch self {
    case .house: "Three rooms, one cat, nobody home."
    case .dollhouse: "Every room is here again, smaller."
    case .attic: "Dust, a trunk, and a house for dolls."
    case .library: "All of them read, none put back."
    case .kitchen: "The kettle is always just about to boil."
    case .trunk: "Good coats, bad moths and a top hat."
    case .hat: "This is where the rabbits come from."
    case .bottle: "The ship went in with its masts down."
    case .cabin: "The captain builds ships in bottles."
    case .parlor: "The portrait on the wall is a stamp."
    case .tin: "Never biscuits. Always sewing things."
    }
  }
}

/// A place someone went into, and how far in it is. The same place can stand in the path many
/// times: there is a dollhouse in the attic of the dollhouse.
struct Step: CustomStringConvertible, Hashable {
  var place: Place
  /// How many places it is inside of, the house included.
  var depth: Int

  var description: String { place.rawValue }

  /// The steps into `places`, one after the other.
  static func into(_ places: [Place]) -> [Self] {
    places.enumerated().map { Self(place: $1, depth: $0 + 1) }
  }
}

/// How much smaller than the house a place is.
struct Scale: Equatable {
  /// The first scale at which a person would be smaller than an atom.
  private static let least = 17_000_000_000

  let times: Int

  var isTooSmall: Bool { times >= Self.least }

  /// The scale as model makers write it.
  var ratio: String {
    "1:\(times.formatted(.number.locale(Locale(identifier: "en_US"))))"
  }

  /// How tall a person of 1.7 m would be to fit in.
  var height: String {
    let meters = 1.7 / Double(times)
    // The least of each unit worth writing in it: 12 mm says more than 1 cm.
    let units = [
      ("m", 1.0, 1.0), ("cm", 1e-2, 2), ("mm", 1e-3, 0.95), ("µm", 1e-6, 0.95),
    ]
    let (unit, size, _) =
      units.first { meters / $0.1 >= $0.2 } ?? ("nm", 1e-9, 0)
    let length = meters / size
    let digits = unit == "m" || length < 0.95 ? 1 : 0
    return "\(String(format: "%.\(digits)f", length)) \(unit)"
  }

  init(of places: [Place]) {
    times = places.reduce(1) { $0 * $1.shrinks }
  }
}
