import Tessera

/// When a dinosaur lived.
enum Period: String {
  case cretaceous = "Cretaceous"
  case jurassic = "Jurassic"
  case triassic = "Triassic"

  var tone: Tone {
    switch self {
    case .triassic: .warning
    case .jurassic: .success
    case .cretaceous: .info
    }
  }
}

/// A dinosaur, its figures rounded to what is commonly given for a grown one.
struct Dinosaur: Equatable, Identifiable {
  static let all = [
    Self(
      "Argentinosaurus", means: "lizard of Argentina", .cretaceous, age: 95,
      length: 35, weight: 70_000, found: ["Argentina"],
      fact: "Its thigh bone was taller than any person."),
    Self(
      "Diplodocus", means: "double beam", .jurassic, age: 152,
      length: 26, weight: 15_000, found: ["United States"],
      fact: "Its tail had about 80 bones."),
    Self(
      "Brachiosaurus", means: "arm lizard", .jurassic, age: 153,
      length: 22, weight: 35_000, found: ["United States"],
      fact: "Its front legs were longer than its back legs."),
    Self(
      "Spinosaurus", means: "spine lizard", .cretaceous, age: 97,
      length: 14, weight: 7_400, eatsMeat: true, found: ["Egypt", "Morocco"],
      fact: "The sail on its back was as tall as a person."),
    Self(
      "Tyrannosaurus", means: "tyrant lizard", .cretaceous, age: 67,
      length: 12, weight: 8_000, eatsMeat: true, found: ["United States", "Canada"],
      fact: "Each of its arms was only about a meter long."),
    Self(
      "Iguanodon", means: "iguana tooth", .cretaceous, age: 125,
      length: 10, weight: 4_500, found: ["Belgium", "England"],
      fact: "Its thumb spike was first drawn as a horn on its nose."),
    Self(
      "Stegosaurus", means: "roof lizard", .jurassic, age: 151,
      length: 9, weight: 5_000, found: ["United States", "Portugal"],
      fact: "The spikes on its tail are named after a joke in a cartoon."),
    Self(
      "Parasaurolophus", means: "near crested lizard", .cretaceous, age: 76,
      length: 9, weight: 5_000, found: ["Canada", "United States"],
      fact: "Its hollow crest may have sounded like a trombone."),
    Self(
      "Triceratops", means: "three-horned face", .cretaceous, age: 67,
      length: 8, weight: 6_000, found: ["United States", "Canada"],
      fact: "Its skull alone could be longer than two meters."),
    Self(
      "Ankylosaurus", means: "fused lizard", .cretaceous, age: 67,
      length: 7, weight: 6_000, found: ["United States", "Canada"],
      fact: "Its tail ended in a club of solid bone."),
    Self(
      "Coelophysis", means: "hollow form", .triassic, age: 210,
      length: 3, weight: 20, eatsMeat: true, found: ["United States"],
      fact: "One of its skulls flew to a space station in 1998."),
    Self(
      "Protoceratops", means: "first horned face", .cretaceous, age: 73,
      length: 2, weight: 80, found: ["Mongolia", "China"],
      fact: "One was found locked in a fight with a Velociraptor."),
    Self(
      "Velociraptor", means: "swift thief", .cretaceous, age: 73,
      length: 2, weight: 15, eatsMeat: true, found: ["Mongolia", "China"],
      fact: "It had feathers, and weighed as much as a big turkey."),
    Self(
      "Compsognathus", means: "dainty jaw", .jurassic, age: 150,
      length: 1, weight: 3, eatsMeat: true, found: ["Germany", "France"],
      fact: "One was found with a lizard in its belly."),
  ]

  let name: String
  let meaning: String
  let period: Period
  /// How many million years ago it lived.
  let age: Int
  /// From the snout to the end of the tail, in meters.
  let length: Int
  /// In kilograms.
  let weight: Int
  let eatsMeat: Bool
  let found: [String]
  let fact: String

  var id: String { name }
  var food: String { eatsMeat ? "meat" : "plants" }

  /// The weight with its unit, `15,000 kg`.
  var weightText: String {
    let thousands = weight / 1_000
    let rest = String(weight % 1_000)
    guard thousands > 0 else {
      return "\(rest) kg"
    }
    return "\(thousands),\(String(repeating: "0", count: 3 - rest.count))\(rest) kg"
  }

  /// Its museum card, a field to a line.
  var json: String {
    let places = found.map { "\"\($0)\"" }.joined(separator: ", ")
    return """
      {
        "name": "\(name)",
        "means": "\(meaning)",
        "ate": "\(food)",
        "lived": {"period": "\(period.rawValue)", "million_years_ago": \(age)},
        "size": {"meters": \(length), "kilograms": \(weight)},
        "found": [\(places)],
        "fact": "\(fact)"
      }
      """
  }

  private init(
    _ name: String, means meaning: String, _ period: Period, age: Int, length: Int,
    weight: Int, eatsMeat: Bool = false, found: [String], fact: String
  ) {
    self.name = name
    self.meaning = meaning
    self.period = period
    self.age = age
    self.length = length
    self.weight = weight
    self.eatsMeat = eatsMeat
    self.found = found
    self.fact = fact
  }
}

/// A place in the family tree: a group with what belongs to it, or one dinosaur.
struct Relative: Identifiable {
  static let family = [
    Self(
      "Lizard-hipped", "Birds are their descendants, in spite of the name.",
      [
        Self(
          "Sauropods", "The long necks. No animal on land was ever bigger.",
          ["Argentinosaurus", "Brachiosaurus", "Diplodocus"]),
        Self(
          "Theropods", "They walked on two legs, and most ate meat.",
          [
            "Coelophysis", "Compsognathus", "Spinosaurus", "Tyrannosaurus",
            "Velociraptor",
          ]),
      ]),
    Self(
      "Bird-hipped", "Their hips look like a bird's, but no bird came of them.",
      [
        Self("Armored", "Plates, spikes and clubs.", ["Ankylosaurus", "Stegosaurus"]),
        Self(
          "Horned", "A beak, a frill, and often horns.", ["Protoceratops", "Triceratops"]),
        Self("Bird-footed", "Three toes to a foot.", ["Iguanodon", "Parasaurolophus"]),
      ]),
  ]

  let name: String
  /// What is known of the group; empty for one dinosaur.
  let note: String
  /// What belongs to the group, `nil` for one dinosaur.
  var members: [Self]?  // swiftlint:disable:this discouraged_optional_collection

  var id: String { name }

  /// The names of the dinosaurs in it, or its own.
  var dinosaurs: [String] { members?.flatMap(\.dinosaurs) ?? [name] }

  /// Its own name and those of all that is in it.
  var names: [String] { [name] + (members?.flatMap(\.names) ?? []) }

  /// The groups in it at any depth, itself the first.
  var groups: [Self] { members.map { [self] + $0.flatMap(\.groups) } ?? [] }

  private init(_ name: String, _ note: String, _ members: [Self]) {
    self.name = name
    self.note = note
    self.members = members
  }

  private init(_ name: String, _ note: String, _ dinosaurs: [String]) {
    self.init(name, note, dinosaurs.map(Self.init(dinosaur:)))
  }

  private init(dinosaur name: String) {
    self.name = name
    note = ""
  }

  /// This place without the dinosaurs of `names`. A group that loses all of them stays.
  func without(_ names: Set<String>) -> Self {
    var copy = self
    copy.members = members?.filter { !names.contains($0.name) }.map { $0.without(names) }
    return copy
  }
}
