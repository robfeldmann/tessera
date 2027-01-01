/// The texts a picker's options are sent and answered by, no two the same.
///
/// Two options may show the same words, so a later one has a number after its text. An option
/// keeps the text it has while the list around it changes, and the text of one that has left
/// is kept from the others, so what holds a text still means the option it meant: the menu's
/// cursor, a press that is not released yet, and the answer of a terminal that draws its own
/// controls.
///
/// An option is known by its value. Where all the values of one text leave the list and as
/// many arrive in it at once, they are the same options with new contents, as of a value
/// that carries what it counts, and the new ones take the texts of the old in their order.
///
/// The names of options that left are remembered up to the number of those listed, or
/// ``PickerNames/departedFloor`` in a shorter list, the oldest being forgotten first.
struct PickerTexts {
  private var taken: Set<String>
  /// The number to try next after each text that had to be numbered.
  private var numbers: [String: Int] = [:]
  /// How many texts have been looked up, which grows with the options and not with their
  /// square.
  private(set) var tries = 0

  init(reserving texts: some Sequence<String> = []) {
    taken = Set(texts)
  }

  /// A text for each of `bases`: the base itself for the first that asks for it, and the base
  /// with a number after it for the rest.
  mutating func claim(_ bases: [String]) -> [String] {
    var texts = bases
    var repeats: [Int] = []
    for (index, base) in bases.enumerated() where !take(base) {
      repeats.append(index)
    }
    for index in repeats {
      let base = bases[index]
      var number = numbers[base] ?? 2
      while !take("\(base) \(number)") {
        number += 1
      }
      numbers[base] = number + 1
      texts[index] = "\(base) \(number)"
    }
    return texts
  }

  private mutating func take(_ text: String) -> Bool {
    tries += 1
    return taken.insert(text).inserted
  }
}

/// An option's value, as a picker remembers it.
///
/// The value is only hashed and compared, and only by the graph's passes, which run one at a
/// time.
struct PickerValueKey: Hashable, @unchecked Sendable {
  let value: AnyHashable
}

/// What tells an option apart from the others, whatever it is called.
struct PickerIdentity {
  let value: PickerValueKey
  /// The option's text before any number.
  let base: String
  /// The text the program's picker knows the option by in this list.
  let text: String
}

/// The text an option was last sent as.
struct PickerName: Equatable, Sendable {
  let base: String
  let text: String
  /// Its place in the list, or `nil` while the list is without it.
  var place: Int?
  /// Which of the lists that lost options lost this one, counted from 1.
  var departure = 0
}

/// The names of the options a picker has listed.
struct PickerNames {
  /// The fewest names of departed options a short list remembers, so that a search that
  /// leaves little of a list does not forget the rest.
  static let departedFloor = 32

  /// The text of each option of the list, in its order.
  var texts: [String]
  /// `memory` with the names of this list added.
  var memory: [PickerValueKey: PickerName]
  /// The new text of each option that now has another, by its old one.
  var renames: [String: String] = [:]

  init(_ identities: [PickerIdentity], keeping memory: [PickerValueKey: PickerName]) {
    var memory = memory
    Self.hand(&memory, over: identities)
    var texts = identities.map(\.base)
    var seen = Set<PickerValueKey>(minimumCapacity: identities.count)
    var unnamed: [(index: Int, isFirst: Bool)] = []
    for (index, identity) in identities.enumerated() {
      let isFirst = seen.insert(identity.value).inserted
      if isFirst, let name = memory[identity.value], name.base == identity.base {
        texts[index] = name.text
        memory[identity.value]?.place = index
      } else {
        unnamed.append((index, isFirst))
      }
    }
    var names = PickerTexts(reserving: memory.values.lazy.map(\.text))
    let claimed = names.claim(unnamed.map { identities[$0.index].base })
    for ((index, isFirst), text) in zip(unnamed, claimed) {
      texts[index] = text
      guard isFirst else {
        continue
      }
      let identity = identities[index]
      if let old = memory.updateValue(
        PickerName(base: identity.base, text: text, place: index), forKey: identity.value)
      {
        renames[old.text] = text
      }
    }
    Self.depart(&memory, listed: seen)
    self.texts = texts
    self.memory = memory
  }

  /// Moves the name of each value that has new contents to the value that has them now.
  private static func hand(
    _ memory: inout [PickerValueKey: PickerName], over identities: [PickerIdentity]
  ) {
    var listed = Set<PickerValueKey>(minimumCapacity: identities.count)
    var arrived: [String: [PickerValueKey]] = [:]
    /// The texts that a value of the list before this one still has.
    var stayed: Set<String> = []
    for identity in identities where listed.insert(identity.value).inserted {
      guard let name = memory[identity.value] else {
        arrived[identity.base, default: []].append(identity.value)
        continue
      }
      if name.place != nil {
        stayed.insert(name.base)
      }
    }
    guard !arrived.isEmpty else {
      return
    }
    var left: [String: [(value: PickerValueKey, name: PickerName)]] = [:]
    for (value, name) in memory where name.place != nil && !listed.contains(value) {
      left[name.base, default: []].append((value, name))
    }
    for (base, values) in arrived {
      guard !stayed.contains(base), let old = left[base], old.count == values.count else {
        continue
      }
      let ordered = old.sorted { ($0.name.place ?? 0) < ($1.name.place ?? 0) }
      for (old, value) in zip(ordered, values) {
        memory[old.value] = nil
        memory[value] = old.name
      }
    }
  }

  /// Marks the names of the values that are not `listed` as departed, and forgets the oldest
  /// of those where there are too many.
  private static func depart(
    _ memory: inout [PickerValueKey: PickerName], listed: Set<PickerValueKey>
  ) {
    let latest = memory.values.reduce(0) { max($0, $1.departure) }
    for (value, name) in memory where name.place != nil && !listed.contains(value) {
      memory[value]?.place = nil
      memory[value]?.departure = latest + 1
    }
    let excess = memory.count - listed.count - max(listed.count, departedFloor)
    guard excess > 0 else {
      return
    }
    let departed = memory.filter { $0.value.place == nil }
    for (value, _) in departed.sorted(by: { $0.value.departure < $1.value.departure })
      .prefix(excess)
    {
      memory[value] = nil
    }
  }
}
