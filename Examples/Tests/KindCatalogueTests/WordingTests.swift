import CustomDump
import Foundation
import KindCatalogue
import Testing

@testable import DemoSupport
@_spi(Kinds) @testable import TesseraCore
@testable import TesseraHarness

/// The catalogue with every word of the library replaced by ``Wording/marked``: a word of
/// English that a state's own source does not hold was drawn past the wording.
@MainActor
struct WordingTests {
  /// Each page's states, without the kinds that do not take their words from the wording.
  nonisolated static let states: [String: [KindState]] = Dictionary(
    uniqueKeysWithValues: Catalogue.pages.map { page in
      (
        page.title,
        page.states.filter {
          !["attachment", "diff", "doc", "image", "stacktrace"].contains($0.kind)
        }
      )
    })

  /// What states show that is neither in their source nor a word of the library: a glyph,
  /// a month, which Foundation names, the placeholder of an image, whose kind keeps its
  /// English, and words that escape codes or two texts side by side join.
  private static let exceptions: Set<String> = [
    "axy", "image", "img", "nonesecondrow", "november", "overiage",
  ]

  /// The words in the string literals of the catalogue's source files that say `page`.
  private static func ownWords(of page: String) throws -> Set<String> {
    let sources = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Sources/KindCatalogue")
    let files = try FileManager.default.contentsOfDirectory(
      at: sources, includingPropertiesForKeys: nil)
    var words: Set<String> = []
    for file in files {
      let source = try String(contentsOf: file, encoding: .utf8)
      guard source.contains("\(page)Page") else {
        continue
      }
      let literal = #/"""(?s:.*?)"""|"(?:[^"\\\n]|\\.)*"/#
      for match in source.matches(of: literal) {
        words.formUnion(Self.words(of: match.output))
      }
    }
    return words
  }

  /// Each run of the letters A to Z in `text`, in lower case.
  private static func words(of text: some StringProtocol) -> Set<String> {
    Set(text.split { !($0.isASCII && $0.isLetter) }.map { $0.lowercased() })
  }

  /// `state` drawn in ``Wording/marked``, 80 columns wide: each line of the screen and each
  /// name a reader of its tree is given, and what the key legend says of its keys.
  private static func texts(
    of state: KindState
  ) async throws -> (drawn: [String], names: [String], keys: [String]) {
    let marked = KindState(
      state.kind, state.name, at: state.instant, rows: state.rows,
      coversScreen: state.coversScreen
    ) {
      state.view().wording(.marked)
    }
    var registry = ApplicationRegistry()
    KindStateApp.register(marked, into: &registry)
    let size = try GoldenTests.size(of: marked, width: 80)
    var texts: (drawn: [String], names: [String], keys: [String]) = ([], [], [])
    try await registry.withHeadlessHost(state.appName, at: .custom(size)) { host in
      let projection = host.projection
      texts = (
        drawn: host.screenRows,
        names: (projection.nodes + projection.parts).compactMap(\.label),
        keys: host.keyDeclarations.map(\.declaration).filter(\.isListed).map(\.label)
      )
    }
    return texts
  }

  @Test
  func `every word of the library is replaced in the marked wording`() throws {
    var english: [String] = []
    let storage = try #require(Mirror(reflecting: Wording.marked).children.first?.value)
    let original = try #require(Mirror(reflecting: Wording()).children.first?.value)
    let groups = try #require(Mirror(reflecting: storage).children.first?.value)
    let originals = try #require(Mirror(reflecting: original).children.first?.value)
    for (group, originalGroup) in zip(
      Mirror(reflecting: groups).children, Mirror(reflecting: originals).children)
    {
      let words = Mirror(reflecting: group.value).children
      #expect(!words.isEmpty)
      for (word, originalWord) in zip(
        words, Mirror(reflecting: originalGroup.value).children)
      where isEqual(word.value, originalWord.value) {
        english.append("\(group.label ?? "").\(word.label ?? "")")
      }
    }
    expectNoDifference(english, [])
  }

  @Test(arguments: Catalogue.pages.map(\.title))
  func `no English word is left once every word is replaced`(page: String) async throws {
    let own = try Self.ownWords(of: page).union(Self.exceptions)
    /// Whether a state wrote `word`, whole or cut at either end.
    func isOwn(_ word: String) -> Bool {
      own.contains(word) || own.contains { $0.hasPrefix(word) || $0.hasSuffix(word) }
    }

    var left: [String] = []
    for state in try #require(Self.states[page]) {
      let (drawn, names, keys) = try await Self.texts(of: state)
      for text in drawn + names {
        for word in Self.words(of: text).sorted() where !isOwn(word) {
          left.append("\(state.appName): \(word) in `\(text)`")
        }
      }
      // A key says what the button it presses says, so its words are on the screen too.
      let shown = Self.words(of: drawn.joined(separator: "\n"))
      for key in keys where !Self.words(of: key).isSubset(of: shown) {
        left.append("\(state.appName): the key `\(key)`")
      }
    }
    expectNoDifference(left, [])
  }
}

private func isEqual(_ one: Any, _ other: Any) -> Bool {
  func equals<Value: Equatable>(_ value: Value) -> Bool { value == other as? Value }
  return (one as? any Equatable).map { equals($0) } ?? false
}
