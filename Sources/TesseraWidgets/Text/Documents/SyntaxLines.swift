import TesseraCore

/// Tells the parts of source code from each other, for the kinds that draw it.
///
/// Tessera has no grammar of its own: a program brings a highlighter for the languages it
/// shows, and installs it with `syntaxHighlighter(_:)`. Two equal highlighters give the same
/// tokens, so a view highlights its source once and not again for each frame.
///
/// The call is synchronous, on the main actor, with the whole source. Each view asks for
/// itself, and again when it comes back after being removed, so a slow highlighter should
/// keep a cache of its own.
public protocol SyntaxHighlighter: Equatable, Sendable {
  /// The tokens of `source`. What no token covers is plain, and a language that the
  /// highlighter does not know has none.
  func tokens(for source: String, language: String) -> [SyntaxToken]
}

/// What a token of source code is.
public struct SyntaxRole: Equatable, Hashable, Sendable {
  // swiftformat:sort:begin
  /// A comment.
  public static let comment = Self(styleRole: .syntaxComment)
  /// A number, an escape, or another constant.
  public static let constant = Self(styleRole: .syntaxConstant)
  /// The name of a function, where it is declared or called.
  public static let function = Self(styleRole: .syntaxFunction)
  /// A word of the language.
  public static let keyword = Self(styleRole: .syntaxKeyword)
  /// Source that is none of the others, such as the name of a variable.
  public static let plain = Self(styleRole: .syntaxPlain)
  /// An operator, a bracket, or a separator.
  public static let punctuation = Self(styleRole: .syntaxPunctuation)
  /// Text in quotes.
  public static let string = Self(styleRole: .syntaxString)
  /// The name of a type.
  public static let type = Self(styleRole: .syntaxType)
  // swiftformat:sort:end

  /// The role this part of source code draws in.
  package let styleRole: StyleRole
}

/// A part of source code and what it is.
public struct SyntaxToken: Equatable, Sendable {
  /// UTF-8 offsets into the text the token belongs to.
  public var range: Range<Int>
  /// What it is.
  public var role: SyntaxRole

  /// The part at `range`, which is a `role`.
  public init(range: Range<Int>, role: SyntaxRole) {
    self.range = range
    self.role = role
  }
}

/// Source code as lines, each with its own tokens.
///
/// The tokens can come in any order and be of any quality. A token over several lines is
/// split between them. Where two overlap, the one that starts later is on top, as a call
/// inside a string is, and the other goes on after it; of two that start together the
/// shorter is, and of two the same the last. What reaches past the source is cut, and an
/// edge inside a character moves to where the character starts.
package struct SyntaxLines: Equatable, Sendable {
  package struct Line: Equatable, Sendable {
    /// The line without its end. It can hold tabs and control characters.
    package let text: String
    /// The line's tokens in order, none empty and none over another, with offsets into
    /// `text`.
    package let tokens: [SyntaxToken]
  }

  /// The lines. A last line break ends no further line, and an empty source has none. A
  /// source joined from lines, as those of a diff's hunk are, has as many lines as it was
  /// joined from when a line break ends each of them, the last one too.
  package let lines: [Line]

  package init(_ source: String, tokens: [SyntaxToken]) {
    let flat = Self.flattened(tokens, count: source.utf8.count)
    var lines: [Line] = []
    var first = 0
    var start = 0
    for part in source.utf8.split(separator: 0x0A, omittingEmptySubsequences: false) {
      let end = start + part.count
      if start == source.utf8.count {
        break
      }
      let text = Substring(part.last == 0x0D ? part.dropLast() : part)
      while first < flat.count, flat[first].range.upperBound <= start {
        first += 1
      }
      let inside = flat[first...].prefix { $0.range.lowerBound < end }
      lines.append(
        Line(text: String(text), tokens: Self.tokens(inside, of: text, at: start)))
      start = end + 1
    }
    self.lines = lines
  }

  /// The parts of `tokens` in `line`, which starts at `start`, between whole characters.
  private static func tokens(
    _ tokens: ArraySlice<SyntaxToken>, of line: Substring, at start: Int
  ) -> [SyntaxToken] {
    let count = line.utf8.count
    var edges = CharacterEdges(line)
    return tokens.compactMap { token in
      let lower = edges.edge(atOrBefore: max(token.range.lowerBound - start, 0))
      let upper = edges.edge(atOrBefore: min(token.range.upperBound - start, count))
      return lower < upper ? SyntaxToken(range: lower..<upper, role: token.role) : nil
    }
  }

  /// `tokens` in order, within `count`, and without overlaps.
  private static func flattened(_ tokens: [SyntaxToken], count: Int) -> [SyntaxToken] {
    let bounds = 0..<count
    var sorted = tokens.map {
      SyntaxToken(range: $0.range.clamped(to: bounds), role: $0.role)
    }
    sorted.removeAll(where: \.range.isEmpty)
    let isFlat = zip(sorted, sorted.dropFirst())
      .allSatisfy { $0.range.upperBound <= $1.range.lowerBound }
    guard isFlat == false else {
      return sorted
    }
    // The sort is stable, which puts the last of two equal tokens on top.
    sorted.sort {
      $0.range.lowerBound != $1.range.lowerBound
        ? $0.range.lowerBound < $1.range.lowerBound
        : $0.range.upperBound > $1.range.upperBound
    }
    var flat: [SyntaxToken] = []
    /// The tokens begun and not ended, the one on top last.
    var open: [SyntaxToken] = []
    var offset = 0
    func draw(to end: Int) {
      while let top = open.last, offset < end {
        let stop = min(top.range.upperBound, end)
        if offset < stop {
          flat.append(SyntaxToken(range: offset..<stop, role: top.role))
          offset = stop
        }
        if top.range.upperBound <= offset {
          open.removeLast()
        }
      }
    }
    for token in sorted {
      draw(to: token.range.lowerBound)
      offset = token.range.lowerBound
      open.append(token)
    }
    draw(to: count)
    return flat
  }
}

/// Where the characters of a line start, asked for in rising order.
private struct CharacterEdges {
  private let line: Substring
  private let isASCII: Bool
  private var index: Substring.Index
  private var offset = 0

  init(_ line: Substring) {
    self.line = line
    isASCII = line.utf8.allSatisfy { $0 < 0x80 }
    index = line.startIndex
  }

  /// The last edge at or before `target`, which is not before the one of the last call.
  mutating func edge(atOrBefore target: Int) -> Int {
    guard isASCII == false else {
      return target
    }
    while index < line.endIndex {
      let next = line.index(after: index)
      let length = line.utf8.distance(from: index, to: next)
      guard offset + length <= target else {
        break
      }
      index = next
      offset += length
    }
    return offset
  }
}
