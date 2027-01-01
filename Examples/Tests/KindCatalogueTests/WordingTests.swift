import CustomDump
import Foundation
import Testing

@testable import DemoSupport
@testable import TesseraCore
@testable import TesseraHarness
@testable import TesseraWidgets
@testable import _KindCatalogue

/// The catalogue with every word of the library replaced by ``Wording/marked``: a word of
/// English that a state's own source does not explain was drawn past the wording.
@MainActor
struct WordingTests {
  /// Each page's states, but for the kinds the library draws only a labelled box for, whose
  /// states say none of its words.
  nonisolated static let states: [String: [KindState]] = {
    var undrawn: Set<String> = []
    for page in KindPage.allCases {
      for kind in page.index?.kinds ?? [] where kind.cells == .fallback {
        undrawn.insert(kind.role)
      }
    }
    return Dictionary(
      uniqueKeysWithValues: Catalogue.pages.map { page in
        (page.title, page.states.filter { !undrawn.contains($0.kind) })
      })
  }()

  /// What states show that is neither in their source nor a word of the library: a glyph,
  /// words that escape codes or two texts side by side join, and one a narrow tile puts on a
  /// line of its own. Initials and a cut word can read as a weekday's heading, `we` and `th`.
  private static let exceptions: Set<String> = [
    "axy", "img", "nonesecondrow", "overiage", "spelling",
    "th", "we",
  ]

  /// The English of the library's own words, from the string literals that write them. A
  /// single letter is none: it stands for too much.
  private static let vocabulary: Set<String> = {
    let file = packageRoot.deletingLastPathComponent()
      .appendingPathComponent("Sources/TesseraCore/Environment/Wording+Groups.swift")
    let source = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
    return Set(
      literals(in: source).flatMap(Phrase.phrases).flatMap(\.words).filter {
        $0.count > 1
      })
  }()

  private static let packageRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

  /// What the string literals of the catalogue's source files that say `page` hold.
  private static func ownText(of page: String) throws -> OwnText {
    let files = try FileManager.default.contentsOfDirectory(
      at: packageRoot.appendingPathComponent("Sources/KindCatalogue"),
      includingPropertiesForKeys: nil)
    var own = OwnText(others: exceptions)
    // The registrations name every page, and no text of a state.
    for file in files where file.lastPathComponent != "DrivenApps.swift" {
      let source = try String(contentsOf: file, encoding: .utf8)
      if source.contains("\(page)Page") {
        own.add(literals(in: source).flatMap(Phrase.phrases))
      }
    }
    return own
  }

  private static func literals(in source: String) -> [String] {
    source.matches(of: #/"""(?s:.*?)"""|"(?:[^"\\\n]|\\.)*"/#).map {
      String($0.output.replacing(#/\\[nt]/#, with: "   "))
    }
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
      // A word of its own, such as the decimal mark, stands in no group.
      if words.isEmpty, isEqual(group.value, originalGroup.value) {
        english.append(group.label ?? "")
      }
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
    let own = try Self.ownText(of: page)
    var left: [String] = []
    for state in try #require(Self.states[page]) {
      let (drawn, names, keys) = try await Self.texts(of: state)
      for text in drawn + names {
        for word in own.unexplained(in: text, vocabulary: Self.vocabulary) {
          left.append("\(state.appName): \(word) in `\(text)`")
        }
      }
      // A key says what the button it presses says, so its words are on the screen too.
      let shown = Set(drawn.flatMap(Phrase.phrases).flatMap(\.words))
      for key in keys
      where !Phrase.phrases(of: key).flatMap(\.words).allSatisfy(shown.contains) {
        left.append("\(state.appName): the key `\(key)`")
      }
    }
    expectNoDifference(left, [])
  }

  @Test
  func `a short word of the library is found where the program says it elsewhere`() {
    var own = OwnText(others: [])
    own.add(Phrase.phrases(of: "end of file"))
    own.add(Phrase.phrases(of: "Next"))
    let vocabulary: Set = ["more", "next", "of"]

    #expect(own.unexplained(in: "██ 2 of 3", vocabulary: vocabulary) == ["of"])
    #expect(own.unexplained(in: "│ the end of │", vocabulary: vocabulary) == ["the"])
    #expect(own.unexplained(in: "end of fi…  next", vocabulary: vocabulary).isEmpty)
  }
}

/// Words that stand one after the other, in lower case, with no more than a blank and a mark
/// between two of them; a number counts as a word, and what follows its digits as another.
private struct Phrase {
  var words: [String]

  static func phrases(of text: some StringProtocol) -> [Self] {
    let text = text.lowercased()
    var phrases: [Self] = []
    var end = text.startIndex
    for match in text.matches(of: #/[a-z]+|[0-9]+/#) {
      let gap = text[end..<match.range.lowerBound]
      let isNear = gap.count <= 2 && gap.allSatisfy { $0 == " " || $0.isPunctuation }
      if isNear, !phrases.isEmpty {
        phrases[phrases.endIndex - 1].words.append(String(match.output))
      } else {
        phrases.append(Self(words: [String(match.output)]))
      }
      end = match.range.upperBound
    }
    return phrases
  }
}

/// What a page's states say themselves, which stays as it is in any wording.
private struct OwnText {
  /// Words that stand in no literal of the page and are none of the library.
  var others: Set<String>
  private var words: Set<String> = []
  /// The words that make a whole text.
  private var alone: Set<String> = []
  /// What stands before and after a word, by the word.
  private var before: [String: Set<String>] = [:]
  private var after: [String: Set<String>] = [:]

  init(others: Set<String>) {
    self.others = others
  }

  /// Whether `words` holds `word`, whole or cut at either end.
  private static func holds(_ words: Set<String>, _ word: String) -> Bool {
    words.contains(word)
      || words.contains { $0.hasPrefix(word) || $0.hasSuffix(word) }
  }

  mutating func add(_ phrases: [Phrase]) {
    for words in phrases.map(\.words) {
      self.words.formUnion(words)
      if words.count == 1 {
        alone.insert(words[0])
      }
      for (word, next) in zip(words, words.dropFirst()) {
        after[word, default: []].insert(next)
        before[next, default: []].insert(word)
      }
    }
  }

  /// The words of `text` that no state wrote. A word of `vocabulary` counts as a state's only
  /// where a literal holds it alone or beside the same word: `2 of 3` is not explained by
  /// `end of file`.
  func unexplained(in text: String, vocabulary: Set<String>) -> [String] {
    var found: [String] = []
    for words in Phrase.phrases(of: text).map(\.words) {
      for (place, word) in words.enumerated()
      where !others.contains(word) && word.contains(where: \.isLetter) {
        let isOwn =
          vocabulary.contains(word)
          ? alone.contains(word)
            || place > 0 && Self.holds(before[word, default: []], words[place - 1])
            || place + 1 < words.count
              && Self.holds(after[word, default: []], words[place + 1])
          : Self.holds(self.words, word)
        if !isOwn {
          found.append(word)
        }
      }
    }
    return found
  }
}

private func isEqual(_ one: Any, _ other: Any) -> Bool {
  func equals<Value: Equatable>(_ value: Value) -> Bool { value == other as? Value }
  return (one as? any Equatable).map { equals($0) } ?? false
}
