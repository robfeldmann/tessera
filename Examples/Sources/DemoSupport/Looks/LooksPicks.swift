import Foundation

/// The picks of the `looks` program: for each question's id, `"a"` or `"b"`, saved to a JSON
/// file on every change.
///
/// The file is `{"picks": {"<id>": "a" | "b"}, "updated": "<ISO date>"}`. A file that is
/// missing, empty, not JSON, or not of that shape starts with no picks, and the first pick
/// replaces it. An id that no page has stays in the file as written, so a run of an older
/// build never drops a pick a newer one made.
final class LooksPicks {
  private struct File: Codable {
    var picks: [String: String]
    var updated: String?
  }

  /// The default file: `~/.local/state/tessera/looks-picks.json`.
  static var defaultURL: URL {
    URL(fileURLWithPath: NSHomeDirectory())
      .appendingPathComponent(".local/state/tessera/looks-picks.json")
  }

  let url: URL

  /// Why the last save failed, or `nil` when it did not.
  private(set) var saveError: String?

  private var picks: [String: String]
  private let now: () -> Date

  /// The picks the file at `url` holds, read now; `now` stamps each save.
  init(url: URL, now: @escaping () -> Date = Date.init) {
    self.url = url
    self.now = now
    picks = Self.read(url)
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

  private static func read(_ url: URL) -> [String: String] {
    guard let data = try? Data(contentsOf: url),
      let file = try? JSONDecoder().decode(File.self, from: data)
    else {
      return [:]
    }
    return file.picks
  }

  /// The pick for `id`: `"a"` or `"b"`, or `nil` when there is none.
  func pick(for id: String) -> String? {
    guard let value = picks[id], value == "a" || value == "b" else {
      return nil
    }
    return value
  }

  /// How many of `ids` have a pick.
  func count(in ids: [String]) -> Int {
    ids.filter { pick(for: $0) != nil }.count
  }

  /// Sets the pick for `id` to `side`, or clears it when `side` is `nil`, and saves.
  func set(_ side: String?, for id: String) {
    picks[id] = side
    save()
  }

  private func save() {
    let stamp = ISO8601DateFormatter().string(from: now())
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    do {
      let data = try encoder.encode(File(picks: picks, updated: stamp))
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
      saveError = nil
    } catch {
      saveError = error.localizedDescription
    }
  }
}
