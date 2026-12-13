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

  func read() throws -> String {
    try String(contentsOf: url, encoding: .utf8)
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

@Suite
struct `Looks picks file` {
  @Test
  func `keeps a pick across a relaunch and writes the documented shape`() throws {
    let file = ScratchFile()
    defer { file.remove() }
    let stamp = Date(timeIntervalSince1970: 1_800_000_000)

    let first = LooksPicks(url: file.url) { stamp }
    first.set("b", for: "kvColumn")
    first.set("a", for: "statsTonedValue")
    first.set(nil, for: "statsTonedValue")

    let second = LooksPicks(url: file.url)
    #expect(second.pick(for: "kvColumn") == "b")
    #expect(second.pick(for: "statsTonedValue") == nil)
    let json = try #require(
      JSONSerialization.jsonObject(with: Data(file.read().utf8)) as? [String: Any])
    #expect(json["picks"] as? [String: String] == ["kvColumn": "b"])
    #expect(json["updated"] as? String == "2027-01-15T08:00:00Z")
  }

  @Test(
    arguments: [
      ("a missing file", nil),
      ("an empty file", ""),
      ("a file that is not JSON", "picks: kvColumn=b"),
    ] as [(String, String?)])
  func `starts with no picks from a bad file and replaces it on the first pick`(
    _ name: String, _ contents: String?
  ) throws {
    let file = ScratchFile()
    defer { file.remove() }
    if let contents {
      try file.write(contents)
    }

    let picks = LooksPicks(url: file.url)
    #expect(picks.pick(for: "kvColumn") == nil)
    picks.set("a", for: "kvColumn")

    #expect(LooksPicks(url: file.url).pick(for: "kvColumn") == "a")
    #expect(picks.saveError == nil)
  }

  @Test
  func `keeps an id no page has as written`() throws {
    let file = ScratchFile()
    defer { file.remove() }
    try file.write(#"{"picks": {"kvColumn": "a", "aQuestionNoPageHas": "b"}}"#)

    let picks = LooksPicks(url: file.url)
    picks.set("b", for: "kvColumn")

    let json = try #require(
      JSONSerialization.jsonObject(with: Data(file.read().utf8)) as? [String: Any])
    #expect(
      json["picks"] as? [String: String] == ["kvColumn": "b", "aQuestionNoPageHas": "b"])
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
    #expect(LooksPages.kvPages.first?.fixtureName == "looks/kv-column")
    #expect(LooksPages.statsPages.first?.fixtureName == "looks/stats-toned-value")
  }

  @Test
  func `has a key path that changes exactly the property its id names`() {
    let drawn = describe(KindLooks())
    for page in LooksPages.all {
      let changed = describe(page.looks(.alternative)).filter {
        drawn[$0.key] != $0.value
      }
      #expect(Set(changed.keys) == [page.id], "page \(page.id)")
      #expect(page.looks(.drawn) == KindLooks(), "page \(page.id)")
    }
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
    let pages = LooksPages.kvPages + LooksPages.statsPages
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
    let pages = LooksPages.kvPages + LooksPages.statsPages
    let demo = LooksDemo(pages: pages, picks: LooksPicks(url: file.url))

    demo.apply(press("a"))
    demo.apply(press("p"))
    demo.apply(press("a"))
    demo.apply(press("a"))
    demo.apply(press("a"))

    #expect(LooksPicks(url: file.url).pick(for: pages[1].id) == "a")
  }
}

@Suite
struct `Looks picks file shared by two copies` {
  @Test
  func `keeps the picks a second copy made for other questions`() {
    let file = ScratchFile()
    defer { file.remove() }
    let first = LooksPicks(url: file.url)
    let second = LooksPicks(url: file.url)

    first.set("b", for: "kvColumn")
    second.set("a", for: "statsTonedValue")

    let saved = LooksPicks(url: file.url)
    #expect(saved.pick(for: "kvColumn") == "b")
    #expect(saved.pick(for: "statsTonedValue") == "a")
  }

  @Test
  func `keeps every pick when the file cannot be written`() {
    let picks = LooksPicks(url: URL(fileURLWithPath: "/dev/null/looks/picks.json"))

    picks.set("a", for: "kvColumn")
    picks.set("b", for: "statsTonedValue")

    #expect(picks.saveError != nil)
    #expect(picks.shortPath == "…/picks.json")
    #expect(picks.pick(for: "kvColumn") == "a")
    #expect(picks.pick(for: "statsTonedValue") == "b")
  }

  @Test
  func `removes the directory of a scratch file when its last holder goes away`() {
    var scratch: LooksPicks? = LooksPicks.scratch()
    let directory = scratch?.url.deletingLastPathComponent()
    scratch?.set("a", for: "kvColumn")
    var reopened = scratch?.reopened()
    scratch = nil
    let exists = { directory.map { FileManager.default.fileExists(atPath: $0.path) } }
    #expect(exists() == true)
    #expect(reopened?.pick(for: "kvColumn") == "a")

    reopened = nil
    #expect(exists() == false)
  }
}
