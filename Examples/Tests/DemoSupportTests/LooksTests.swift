import Foundation
import Tessera
@_spi(Looks) import TesseraWidgets
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// A picks file path in a directory of its own, removed when the test ends.
private struct ScratchFile {
  let directory = FileManager.default.temporaryDirectory
    .appendingPathComponent("looks-tests-\(UUID().uuidString)")

  var url: URL {
    directory.appendingPathComponent("picks.json")
  }

  func write(_ text: String) throws {
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true)
    try text.write(to: url, atomically: true, encoding: .utf8)
  }

  func read(_ name: String = "picks.json") throws -> String {
    try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
  }

  /// The names of the files in the directory, sorted.
  func names() throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
  }

  /// The picks the file holds, each value as JSON decodes it.
  func picks() throws -> [String: Any] {
    let json = try JSONSerialization.jsonObject(with: Data(read().utf8)) as? [String: Any]
    return try #require(json?["picks"] as? [String: Any])
  }

  func setMode(_ mode: Int, of name: String? = nil) throws {
    let path = name.map { directory.appendingPathComponent($0).path } ?? directory.path
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: path)
  }

  /// Makes the directory writable again and removes it.
  func remove() {
    try? setMode(0o755)
    try? FileManager.default.removeItem(at: directory)
  }
}

/// Whether a file's permission bits stop this process reading or writing it. Windows keeps
/// no such bits, so a test that takes a permission away has nothing to take there.
#if os(Windows)
  private let filePermissionsAreEnforced = false
#else
  private let filePermissionsAreEnforced = true
#endif

@Suite
struct `Looks picks file` {
  @Test
  func `keeps a pick across a relaunch and writes the documented shape`() throws {
    let file = ScratchFile()
    defer { file.remove() }
    let stamp = Date(timeIntervalSince1970: 1_800_000_000)

    let first = LooksPicks(url: file.url) { stamp }
    first.set("b", for: "firstQuestion")
    first.set("a", for: "secondQuestion")
    first.set(nil, for: "secondQuestion")

    let second = LooksPicks(url: file.url)
    #expect(second.pick(for: "firstQuestion") == "b")
    #expect(second.pick(for: "secondQuestion") == nil)
    let json = try #require(
      JSONSerialization.jsonObject(with: Data(file.read().utf8)) as? [String: Any])
    #expect(json["picks"] as? [String: String] == ["firstQuestion": "b"])
    #expect(json["updated"] as? String == "2027-01-15T08:00:00Z")
  }

  @Test
  func `starts with no picks from a missing file and says nothing`() throws {
    let file = ScratchFile()
    defer { file.remove() }

    let picks = LooksPicks(url: file.url)
    #expect(picks.pick(for: "firstQuestion") == nil)
    #expect(picks.notice == nil)
    picks.set("a", for: "firstQuestion")

    #expect(LooksPicks(url: file.url).pick(for: "firstQuestion") == "a")
    #expect(picks.notice == nil)
    #expect(try file.names() == ["picks.json"])
  }

  @Test(
    arguments: [
      ("a number", #"{"picks": {"old": "a", "x": 1}}"#, "1"),
      ("null", #"{"picks": {"old": "a", "x": null}}"#, "<null>"),
      ("another letter", #"{"picks": {"old": "a", "x": "c"}}"#, "c"),
    ])
  func `keeps an entry that is not a pick as written, and does not count it`(
    _ name: String, _ contents: String, _ written: String
  ) throws {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write(contents)

    let picks = LooksPicks(url: file.url)
    #expect(picks.notice == nil)
    #expect(picks.pick(for: "old") == "a")
    #expect(picks.pick(for: "x") == nil)
    #expect(picks.count(in: ["old", "x"]) == 1)
    picks.set("b", for: "new")

    let saved = try file.picks()
    #expect(saved["old"] as? String == "a")
    #expect(saved["new"] as? String == "b")
    #expect(saved["x"].map { "\($0)" } == written)
    #expect(try file.names() == ["picks.json"])
  }

  @Test
  func `ignores an updated stamp that is not a string`() throws {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write(#"{"picks": {"old": "a"}, "updated": 5}"#)

    let picks = LooksPicks(url: file.url)
    #expect(picks.notice == nil)
    #expect(picks.pick(for: "old") == "a")
    picks.set("b", for: "new")

    #expect(try file.picks() as? [String: String] == ["old": "a", "new": "b"])
  }

  @Test(
    arguments: [
      ("an empty file", ""),
      ("a file that is not JSON", "picks: firstQuestion=b"),
      ("a truncated file", #"{"picks": {"old": "a""#),
      ("a file whose picks are not an object", #"{"picks": ["old"]}"#),
    ])
  func `sets a file it cannot decode aside before the first save and says so`(
    _ name: String, _ contents: String
  ) throws {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write(contents)

    let picks = LooksPicks(url: file.url)
    #expect(picks.pick(for: "old") == nil)
    #expect(picks.notice == "Unreadable: …/picks.json")
    picks.set("a", for: "firstQuestion")

    #expect(picks.notice == "Set aside: picks.json.unreadable")
    #expect(try file.read("picks.json.unreadable") == contents)
    #expect(try file.picks() as? [String: String] == ["firstQuestion": "a"])
    picks.set("b", for: "secondQuestion")
    #expect(picks.notice == nil)
  }

  @Test(.enabled(if: filePermissionsAreEnforced))
  func `sets a file it cannot read aside before the first save`() throws {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write(#"{"picks": {"old": "a"}}"#)
    try file.setMode(0o000, of: "picks.json")

    let picks = LooksPicks(url: file.url)
    #expect(picks.pick(for: "old") == nil)
    #expect(picks.notice == "Unreadable: …/picks.json")
    picks.set("a", for: "firstQuestion")

    #expect(picks.notice == "Set aside: picks.json.unreadable")
    #expect(try file.picks() as? [String: String] == ["firstQuestion": "a"])
    try file.setMode(0o644, of: "picks.json.unreadable")
    #expect(try file.read("picks.json.unreadable") == #"{"picks": {"old": "a"}}"#)
  }

  @Test
  func `numbers a file set aside rather than replace an earlier one`() throws {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write("first")
    LooksPicks(url: file.url).set("a", for: "firstQuestion")
    try file.write("second")
    LooksPicks(url: file.url).set("a", for: "firstQuestion")
    try file.write("third")

    let picks = LooksPicks(url: file.url)
    picks.set("a", for: "firstQuestion")

    #expect(picks.notice == "Set aside: picks.json.unreadable-3")
    #expect(try file.read("picks.json.unreadable") == "first")
    #expect(try file.read("picks.json.unreadable-2") == "second")
    #expect(try file.read("picks.json.unreadable-3") == "third")
  }

  @Test(.enabled(if: filePermissionsAreEnforced))
  func `saves nothing when a file it cannot decode cannot be set aside`() throws {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write(#"{"picks": {"old": "a""#)
    try file.setMode(0o555)

    let picks = LooksPicks(url: file.url)
    picks.set("a", for: "firstQuestion")

    #expect(picks.notice == "Not saved: cannot move …/picks.json")
    #expect(picks.pick(for: "firstQuestion") == "a")
    #expect(!picks.isSaved)
    #expect(try file.names() == ["picks.json"])
    #expect(try file.read() == #"{"picks": {"old": "a""#)
  }

  @Test
  func `keeps an id no page has as written`() throws {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write(#"{"picks": {"firstQuestion": "a", "aQuestionNoPageHas": "b"}}"#)

    let picks = LooksPicks(url: file.url)
    picks.set("b", for: "firstQuestion")

    let json = try #require(
      JSONSerialization.jsonObject(with: Data(file.read().utf8)) as? [String: Any])
    #expect(
      json["picks"] as? [String: String] == [
        "firstQuestion": "b", "aQuestionNoPageHas": "b",
      ])
  }

  @Test
  func `names the file from the environment, else the default`() {
    #expect(
      LooksPicks.url(environment: ["TESSERA_LOOKS_PICKS": "/tmp/x/picks.json"]).path
        == "/tmp/x/picks.json")
    #expect(
      LooksPicks.url(environment: ["TESSERA_LOOKS_PICKS": ""]) == LooksPicks.defaultURL)
    #expect(
      LooksPicks.defaultURL.path.hasSuffix("/.local/state/tessera/looks-picks.json"))
  }
}

@MainActor
@Suite
struct `Looks page list` {
  @Test
  func `gives every page a distinct id that is a property of KindLooks`() {
    let properties = Set(Mirror(reflecting: KindLooks()).children.compactMap(\.label))
    let ids = LooksPages.all.map(\.id)

    #expect(Set(ids).count == ids.count)
    #expect(properties.isSuperset(of: ids))
  }

  @Test
  func `gives every page a title that fits the list of picks at 40 columns`() {
    for page in LooksPages.all {
      #expect(3 + page.kind.count + 3 + page.title.count <= 40, "page \(page.id)")
    }
  }

  @Test
  func `names each fixture with the id in kebab-case`() {
    #expect(LooksTestPages.tall.fixtureName == "looks/tall-sample")
  }

  @Test
  func `has a key path that changes exactly the property its id names`() throws {
    let drawn = describe(KindLooks())
    for page in LooksPages.all {
      let alternative = try #require(page.alternativeLooks, "page \(page.id)")
      let changed = describe(alternative).filter { drawn[$0.key] != $0.value }
      #expect(Set(changed.keys) == [page.id], "page \(page.id)")
    }
  }

  /// Each open look's page, drawn by its fixture in the mode it starts in, shows a B that
  /// differs from its A in its characters or its styles at 80 and at 40 columns.
  @Test
  func `draws two different looks on every page`() async throws {
    let terminal = TerminalProfile(colors: .truecolor, theme: .probe)
    for page in LooksPages.all {
      for columns in [80, 40] {
        let viewport = Viewport.custom(TerminalSize(columns: columns, rows: 80))
        try await Demos.registry().withHeadlessHost(
          page.fixtureName, at: viewport, terminal: terminal
        ) { host in
          let (drawn, alternative) = try sides(of: host.screen.styledGridText())
          #expect(drawn != alternative, "page \(page.id) at \(columns) columns")
        }
      }
    }
  }

  /// The rows of A and of B in a styled grid of a page, each row its characters and its
  /// styles, with blank rows at the end dropped: A runs from under its label to the divider
  /// above B's label, and B from under its label to the footer's divider.
  private func sides(of grid: String) throws -> ([String], [String]) {
    let lines = grid.split(separator: "\n", omittingEmptySubsequences: false).map(
      String.init)
    let chars = try #require(lines.firstIndex(of: "── chars ──"))
    let style = try #require(lines.firstIndex(of: "── style ──"))
    let legend = try #require(lines.firstIndex(of: "── legend ──"))
    let rows = zip(lines[(chars + 1)..<style], lines[(style + 1)..<legend]).map {
      "\($0)|\($1)"
    }
    let screen = Array(lines[(chars + 1)..<style])
    let drawnLabel = try #require(screen.firstIndex { $0.hasPrefix("A · as drawn") })
    let alternativeLabel = try #require(
      screen.firstIndex { $0.hasPrefix("B · alternative") })
    let footer = try #require(
      screen.lastIndex { !$0.isEmpty && $0.allSatisfy { $0 == "─" } })
    func trimmed(_ range: Range<Int>) -> [String] {
      Array(rows[range].reversed().drop { $0 == "|" }.reversed())
    }
    return (
      trimmed((drawnLabel + 1)..<(alternativeLabel - 1)),
      trimmed((alternativeLabel + 1)..<footer)
    )
  }

  private func describe(_ looks: KindLooks) -> [String: String] {
    Dictionary(
      uniqueKeysWithValues: Mirror(reflecting: looks).children.map {
        ($0.label ?? "", String(describing: $0.value))
      })
  }
}

@MainActor
@Suite
struct `Looks demo` {
  private let right = InputEvent.key(Key(code: .right))

  private func press(_ text: String) -> InputEvent {
    .key(Key(code: .character(Character(text))))
  }

  @Test
  func `saves each pick and each clear as the keys come`() async throws {
    let file = ScratchFile()
    defer { file.remove() }
    let pages = LooksTestPages.pair
    let demo = LooksDemo(pages: pages, picks: LooksPicks(url: file.url))

    demo.apply(press("b"))
    demo.apply(press("A"))
    let saved = LooksPicks(url: file.url)
    #expect(saved.pick(for: pages[0].id) == "b")
    #expect(saved.pick(for: pages[1].id) == "a")

    demo.apply(press("p"))
    demo.apply(press("B"))
    demo.apply(press("p"))
    demo.apply(press("U"))
    let cleared = LooksPicks(url: file.url)
    #expect(cleared.pick(for: pages[0].id) == "b")
    #expect(cleared.pick(for: pages[1].id) == nil)
  }

  @Test
  func `moves to the next page on a pick, even one that is already there`() {
    let file = ScratchFile()
    defer { file.remove() }
    let pages = LooksTestPages.pair
    let demo = LooksDemo(pages: pages, picks: LooksPicks(url: file.url))

    demo.apply(press("a"))
    demo.apply(press("p"))
    demo.apply(press("a"))
    demo.apply(press("a"))
    demo.apply(press("a"))

    #expect(LooksPicks(url: file.url).pick(for: pages[1].id) == "a")
  }

  @Test
  func `k at the end of a page goes up a row after a taller resize`() async throws {
    let taller = TerminalSize(columns: 40, rows: 16)
    let down = Array(repeating: press("j"), count: 30)
    let resized = try await screen(
      at: TerminalSize(columns: 40, rows: 12),
      after: down + [.resize(taller), press("k")])
    let fresh = try await screen(at: taller, after: down + [press("k")])
    #expect(resized == fresh)
  }

  /// The screen a fresh `looks/test-fresh` at `size` shows after `events`.
  private func screen(at size: TerminalSize, after events: [InputEvent]) async throws
    -> [String]
  {
    let rows = LooksScreenRows()
    let registry = Demos.registry()
    try await registry.withHeadlessHost("looks/test-fresh", at: .custom(size)) { host in
      for event in events {
        try await host.send(event)
      }
      rows.value = host.screenRows
    }
    return rows.value
  }

  @Test
  func `with no open look says so, picks nothing, and quits on q`() async throws {
    let file = ScratchFile()
    defer { file.remove() }
    let demo = LooksDemo(pages: [], picks: LooksPicks(url: file.url))

    for key in ["a", "b", "u", "c", "n", "p", "j", "k"] {
      demo.apply(press(key))
    }
    #expect(!FileManager.default.fileExists(atPath: file.url.path))
    #expect(!demo.isFinished)
    demo.apply(press("q"))
    #expect(demo.isFinished)

    try await Demos.registry().withHeadlessHost(
      "looks/test-empty", at: .custom(TerminalSize(columns: 40, rows: 24))
    ) { host in
      #expect(host.screenRows.first == "looks · No look is open")
      #expect(host.screenRows.last == "q quit")
    }
  }
}

/// The rows a host's screen showed, kept past the host's closure.
@MainActor
private final class LooksScreenRows {
  var value: [String] = []
}

@Suite
struct `Looks picks file shared by two copies` {
  @Test
  func `keeps the picks a second copy made for other questions`() {
    let file = ScratchFile()
    defer { file.remove() }
    let first = LooksPicks(url: file.url)
    let second = LooksPicks(url: file.url)

    first.set("b", for: "firstQuestion")
    second.set("a", for: "secondQuestion")

    let saved = LooksPicks(url: file.url)
    #expect(saved.pick(for: "firstQuestion") == "b")
    #expect(saved.pick(for: "secondQuestion") == "a")
  }

  @Test
  func `keeps every pick when the file cannot be written`() {
    let picks = LooksPicks.unwritable()

    picks.set("a", for: "firstQuestion")
    picks.set("b", for: "secondQuestion")

    #expect(picks.notice == "Not saved: cannot write …/picks.json")
    #expect(picks.shortPath == "…/picks.json")
    #expect(picks.pick(for: "firstQuestion") == "a")
    #expect(picks.pick(for: "secondQuestion") == "b")
  }

  /// The directory refuses the temporary file an atomic write needs, so the file stays
  /// readable while every save fails.
  @Test(.enabled(if: filePermissionsAreEnforced))
  func `keeps the picks that failed to save over each read and saves them once it can`()
    throws
  {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write(#"{"picks": {"old": "a"}}"#)
    try file.setMode(0o555)

    let picks = LooksPicks(url: file.url)
    picks.set("a", for: "first")
    picks.set("b", for: "second")
    #expect(picks.notice?.hasPrefix("Not saved: ") == true)
    #expect(picks.pick(for: "old") == "a")
    #expect(picks.pick(for: "first") == "a")
    #expect(picks.pick(for: "second") == "b")

    try file.setMode(0o755)
    picks.set("a", for: "third")

    #expect(picks.notice == nil)
    #expect(
      try file.picks() as? [String: String] == [
        "old": "a", "first": "a", "second": "b", "third": "a",
      ])
  }

  @Test
  func `removes the directory of a scratch file when its last holder goes away`() {
    var scratch: LooksPicks? = LooksPicks.scratch()
    let directory = scratch?.url.deletingLastPathComponent()
    scratch?.set("a", for: "firstQuestion")
    var reopened = scratch?.reopened()
    scratch = nil
    let exists = { directory.map { FileManager.default.fileExists(atPath: $0.path) } }
    #expect(exists() == true)
    #expect(reopened?.pick(for: "firstQuestion") == "a")

    reopened = nil
    #expect(exists() == false)
  }
}
