import Foundation

/// A demo as the demo browser lists it.
struct DemoListing: Equatable {
  /// The `Examples/Sources` folder this file was compiled from.
  static var sourceRoot: URL {
    URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent()
  }

  let name: String
  let summary: String
  let views: [String]
  /// What the demo's source files read when the browser started.
  let hash: String

  /// `demos` as they are now, their source files read from `root`.
  @MainActor
  static func of(_ demos: [any Demo.Type], in root: URL) -> [Self] {
    demos.map {
      Self(
        name: $0.name, summary: $0.summary, views: $0.views,
        hash: hash($0.sources, in: root))
    }
  }

  /// A 64-bit FNV-1a of the names and bytes of the files in `paths`, a folder giving every
  /// file in it. It tells an edit from no edit, and nothing more.
  static func hash(_ paths: [String], in root: URL) -> String {
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    func add(_ bytes: some Sequence<UInt8>) {
      for byte in bytes {
        hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3
      }
    }
    for path in paths.flatMap({ files($0, in: root) }).sorted() {
      add(path.utf8)
      add((try? Data(contentsOf: root.appendingPathComponent(path))) ?? Data())
    }
    let digits = String(hash, radix: 16)
    return String(repeating: "0", count: 16 - digits.count) + digits
  }

  private static func files(_ path: String, in root: URL) -> [String] {
    var isFolder: ObjCBool = false
    let full = root.appendingPathComponent(path).path
    guard FileManager.default.fileExists(atPath: full, isDirectory: &isFolder),
      isFolder.boolValue
    else { return [path] }
    let names = (try? FileManager.default.contentsOfDirectory(atPath: full)) ?? []
    return names.filter { !$0.hasPrefix(".") }.flatMap {
      files(path + "/" + $0, in: root)
    }
  }
}

/// Where a demo stands.
enum DemoStatus: String {
  case approved, changed, new, seen

  /// Whether it waits to be looked at.
  var isToLook: Bool { self == .new || self == .changed }
}

/// The marks on the demos, saved to a JSON file on every change.
///
/// The file is `{"version": 1, "demos": {"<name>": {"status": "seen" | "approved", "date":
/// "<ISO date>", "hash": "<source hash>"}}}`. A missing file starts with no marks. A demo the
/// browser does not list and a field it does not know stay in the file as written. A file
/// that cannot be read as this is never written over: the browser says so, and before the
/// first save moves it to `<name>.unreadable` (`<name>.unreadable-2` and on when that is
/// taken). When it cannot be moved, nothing is saved.
final class DemoReview {
  struct Mark: Equatable {
    var isApproved: Bool
    /// When it was made, as an ISO date and time.
    var date: String
    /// The source hash of the demo at that time.
    var hash: String
  }

  private enum Contents {
    /// The whole object, to be written back with what this build does not know.
    case file([String: Any])
    case unreadable
  }

  /// The default file: `~/.local/state/tessera/demo-review.json`.
  static var defaultURL: URL {
    URL(fileURLWithPath: NSHomeDirectory())
      .appendingPathComponent(".local/state/tessera/demo-review.json")
  }

  let url: URL
  /// What is wrong with the file, or became of it; `nil` when there is nothing to say.
  private(set) var notice: String?
  /// The marks the file held when it was last read or written.
  private(set) var marks: [String: Mark] = [:]
  private let now: () -> Date
  private var ownsDirectory = false

  private var shortPath: String { ".../" + url.lastPathComponent }

  init(url: URL, now: @escaping () -> Date = Date.init) {
    self.url = url
    self.now = now
    switch Self.read(url) {
    case .file(let root): marks = Self.marks(in: root)
    case .unreadable: notice = "Unreadable: \(shortPath)"
    }
  }

  /// The file named by `TESSERA_DEMO_REVIEW` in `environment`, else ``defaultURL``.
  static func url(environment: [String: String]) -> URL {
    guard let path = environment["TESSERA_DEMO_REVIEW"], !path.isEmpty else {
      return defaultURL
    }
    let expanded = path.hasPrefix("~/") ? NSHomeDirectory() + path.dropFirst() : path
    return URL(fileURLWithPath: expanded)
  }

  /// A review file in a directory of its own, removed when the value goes away.
  static func scratch(holding json: String? = nil, now: @escaping () -> Date = Date.init)
    -> DemoReview
  {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("tessera-demos-\(UUID().uuidString)")
    let url = directory.appendingPathComponent("demo-review.json")
    if let json {
      try? FileManager.default.createDirectory(
        at: directory, withIntermediateDirectories: true)
      try? Data(json.utf8).write(to: url)
    }
    let review = DemoReview(url: url, now: now)
    review.ownsDirectory = true
    return review
  }

  private static func read(_ url: URL) -> Contents {
    guard FileManager.default.fileExists(atPath: url.path) else {
      return .file([:])
    }
    guard let data = try? Data(contentsOf: url),
      let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
      root["version"] as? Int == 1,
      let demos = root["demos"] as? [String: Any],
      demos.values.allSatisfy({ mark($0) != nil })
    else { return .unreadable }
    return .file(root)
  }

  private static func mark(_ value: Any) -> Mark? {
    guard let entry = value as? [String: Any], let status = entry["status"] as? String,
      status == "seen" || status == "approved", let date = entry["date"] as? String,
      let hash = entry["hash"] as? String
    else { return nil }
    return Mark(isApproved: status == "approved", date: date, hash: hash)
  }

  private static func marks(in root: [String: Any]) -> [String: Mark] {
    (root["demos"] as? [String: Any] ?? [:]).compactMapValues(mark)
  }

  func status(of demo: DemoListing) -> DemoStatus {
    guard let mark = marks[demo.name] else {
      return .new
    }
    if mark.hash != demo.hash {
      return .changed
    }
    return mark.isApproved ? .approved : .seen
  }

  /// Approves `demo` as it is now, or with `false` takes the approval back. It takes what the
  /// browser asked for rather than turning over what the file holds, which another copy may
  /// have changed since this one drew its button.
  func setApproved(_ demo: DemoListing, _ isApproved: Bool) {
    mark(demo) { _ in isApproved }
  }

  /// Records that `demo` was opened: an approval of the same source stays.
  func markSeen(_ demo: DemoListing) {
    mark(demo) { $0 == .approved }
  }

  /// Reads the file again, so that another copy of the browser keeps its marks, changes the
  /// one demo, and writes the whole file in one step.
  private func mark(_ demo: DemoListing, approved: (DemoStatus) -> Bool) {
    var root: [String: Any] = [:]
    var setAside: String?
    switch Self.read(url) {
    case .file(let found):
      root = found
      marks = Self.marks(in: found)
    case .unreadable:
      guard let moved = moveAside() else {
        notice = "Not saved: cannot move \(shortPath)"
        return
      }
      setAside = "Set aside: \(moved)"
      marks = [:]
    }
    let isApproved = approved(status(of: demo))
    let date = ISO8601DateFormatter().string(from: now())
    var demos = root["demos"] as? [String: Any] ?? [:]
    var entry = demos[demo.name] as? [String: Any] ?? [:]
    entry["status"] = isApproved ? "approved" : "seen"
    entry["date"] = date
    entry["hash"] = demo.hash
    demos[demo.name] = entry
    root["version"] = 1
    root["demos"] = demos
    do {
      let data = try JSONSerialization.data(
        withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
      marks[demo.name] = Mark(isApproved: isApproved, date: date, hash: demo.hash)
      notice = setAside
    } catch {
      notice = "Not saved: cannot write \(shortPath)"
    }
  }

  /// Moves the file to the first free `<name>.unreadable`, and returns the name it took.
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

  deinit {
    if ownsDirectory {
      try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
  }
}
