import Foundation

/// The picks of the `looks` program: for each question's id, `"a"` or `"b"`, saved to a JSON
/// file on every change.
///
/// The file is `{"picks": {"<id>": "a" | "b"}, "updated": "<ISO date>"}`. A missing file
/// starts with no picks. An entry whose value is not `"a"` or `"b"`, and an id that no page
/// has, stay in the file as written, so a run of an older build never drops a pick a newer
/// one made; an `updated` that is not a string is ignored. A file that exists but cannot be
/// read, or holds no `picks` object, is never written over: the program starts with no
/// picks and says so, and before the first save moves the file aside to
/// `<name>.unreadable` (`<name>.unreadable-2` and on when that is taken). When it cannot be
/// moved, nothing is saved.
final class LooksPicks {
  /// What the program reads from the file and writes to it.
  private struct File: Codable {
    var picks: [String: Entry]
    var updated: String?

    init(picks: [String: Entry], updated: String?) {
      self.picks = picks
      self.updated = updated
    }

    init(from decoder: any Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      picks = try container.decode([String: Entry].self, forKey: .picks)
      updated = try? container.decodeIfPresent(String.self, forKey: .updated)
    }
  }

  /// What reading the file found.
  private enum Contents {
    case file(File)
    case missing
    case unreadable
  }

  /// The default file: `~/.local/state/tessera/looks-picks.json`.
  static var defaultURL: URL {
    URL(fileURLWithPath: NSHomeDirectory())
      .appendingPathComponent(".local/state/tessera/looks-picks.json")
  }

  let url: URL

  /// What the program says in place of its progress line: why the picks are not saved, or
  /// what became of a file that could not be read; `nil` when there is nothing to say.
  private(set) var notice: String?

  /// Whether every pick and clear made so far is in the file.
  var isSaved: Bool {
    changes.isEmpty
  }

  /// The end of the file's path, cut from the front: `…/looks-picks.json`.
  var shortPath: String {
    "…/" + url.lastPathComponent
  }

  /// The entries of the file as last read or saved.
  private var entries: [String: Entry]
  /// The picks and clears not yet saved, applied on top of the file each time it is read.
  private var changes: [String: String?] = [:]
  private let now: () -> Date
  private var ownsDirectory = false

  /// The picks the file at `url` holds, read now; `now` stamps each save.
  init(url: URL, now: @escaping () -> Date = Date.init) {
    self.url = url
    self.now = now
    switch Self.read(url) {
    case .file(let file):
      entries = file.picks
    case .missing:
      entries = [:]
    case .unreadable:
      entries = [:]
      notice = "Unreadable: \(shortPath)"
    }
  }

  /// A picks file in a directory of its own, which no pick has written yet, and which the
  /// value removes when it goes away.
  static func scratch() -> LooksPicks {
    let picks = LooksPicks(
      url: FileManager.default.temporaryDirectory
        .appendingPathComponent("tessera-looks-\(UUID().uuidString)")
        .appendingPathComponent("looks-picks.json"))
    picks.ownsDirectory = true
    return picks
  }

  /// A picks file no save can write on any platform: its directory would lie inside the
  /// running program's own file, and a file holds no directory.
  static func unwritable() -> LooksPicks {
    let file = Bundle.main.executableURL ?? URL(fileURLWithPath: "/dev/null")
    return LooksPicks(url: file.appendingPathComponent("looks/picks.json"))
  }

  /// The file named by `TESSERA_LOOKS_PICKS` in `environment`, else ``defaultURL``.
  static func url(environment: [String: String]) -> URL {
    guard let path = environment["TESSERA_LOOKS_PICKS"], !path.isEmpty else {
      return defaultURL
    }
    let expanded =
      path.hasPrefix("~/") ? NSHomeDirectory() + path.dropFirst() : path
    return URL(fileURLWithPath: expanded)
  }

  private static func read(_ url: URL) -> Contents {
    guard FileManager.default.fileExists(atPath: url.path) else {
      return .missing
    }
    guard let data = try? Data(contentsOf: url),
      let file = try? JSONDecoder().decode(File.self, from: data)
    else {
      return .unreadable
    }
    return .file(file)
  }

  /// The picks of the same file read again, as a second run of the program would; a scratch
  /// directory passes to the new value.
  func reopened() -> LooksPicks {
    let reopened = LooksPicks(url: url, now: now)
    reopened.ownsDirectory = ownsDirectory
    ownsDirectory = false
    return reopened
  }

  /// The pick for `id`: `"a"` or `"b"`, or `nil` when there is none.
  func pick(for id: String) -> String? {
    if let change = changes[id] {
      return change
    }
    return entries[id]?.side
  }

  /// How many of `ids` have a pick.
  func count(in ids: [String]) -> Int {
    ids.filter { pick(for: $0) != nil }.count
  }

  /// Sets the pick for `id` to `side`, or clears it when `side` is `nil`, and saves.
  ///
  /// The file is read again first and the changes not yet saved, this one included, are
  /// applied on top of it, so a second copy of the program running on the same file keeps
  /// the picks the first one made, and a pick that could not be saved is saved with the
  /// next one that can be. A file that cannot be read keeps the entries held as they are.
  func set(_ side: String?, for id: String) {
    changes.updateValue(side, forKey: id)
    var setAside: String?
    switch Self.read(url) {
    case .file(let file):
      entries = file.picks
    case .missing:
      entries = [:]
    case .unreadable:
      guard let moved = moveAside() else {
        notice = "Not saved: cannot move \(shortPath)"
        return
      }
      setAside = "Set aside: \(moved)"
    }
    save()
    if notice == nil {
      notice = setAside
    }
  }

  /// Moves the file to the first free `<name>.unreadable`, `<name>.unreadable-2`, and on,
  /// and returns the name it took, or `nil` when it cannot be moved.
  private func moveAside() -> String? {
    let directory = url.deletingLastPathComponent()
    var name = url.lastPathComponent + ".unreadable"
    var number = 1
    while FileManager.default.fileExists(
      atPath: directory.appendingPathComponent(name).path)
    {
      number += 1
      name = url.lastPathComponent + ".unreadable-\(number)"
    }
    do {
      try FileManager.default.moveItem(
        at: url, to: directory.appendingPathComponent(name))
      return name
    } catch {
      return nil
    }
  }

  private func save() {
    var saved = entries
    for (id, side) in changes {
      saved[id] = side.map(Entry.string)
    }
    let stamp = ISO8601DateFormatter().string(from: now())
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    do {
      let data = try encoder.encode(File(picks: saved, updated: stamp))
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
      entries = saved
      changes = [:]
      notice = nil
    } catch {
      notice = "Not saved: cannot write \(shortPath)"
    }
  }

  deinit {
    if ownsDirectory {
      try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
  }
}

// MARK: - Entries

/// The value of one id in the file: a pick, or any other JSON value, kept as written so a
/// save does not drop it.
private indirect enum Entry: Codable {
  case array([Self])
  case bool(Bool)
  case integer(Int)
  case null
  case number(Double)
  case object([String: Self])
  case string(String)

  /// `"a"` or `"b"` when the entry is a pick, else `nil`.
  var side: String? {
    guard case .string(let value) = self, value == "a" || value == "b" else {
      return nil
    }
    return value
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    if container.decodeNil() {
      self = .null
    } else if let value = try? container.decode(Bool.self) {
      self = .bool(value)
    } else if let value = try? container.decode(Int.self) {
      self = .integer(value)
    } else if let value = try? container.decode(Double.self) {
      self = .number(value)
    } else if let value = try? container.decode(String.self) {
      self = .string(value)
    } else if let value = try? container.decode([Self].self) {
      self = .array(value)
    } else {
      self = .object(try container.decode([String: Self].self))
    }
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    switch self {
    case .array(let value): try container.encode(value)
    case .bool(let value): try container.encode(value)
    case .integer(let value): try container.encode(value)
    case .null: try container.encodeNil()
    case .number(let value): try container.encode(value)
    case .object(let value): try container.encode(value)
    case .string(let value): try container.encode(value)
    }
  }
}
