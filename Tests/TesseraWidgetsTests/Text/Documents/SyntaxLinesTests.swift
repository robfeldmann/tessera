import InlineSnapshotTesting
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Highlights a toy language: `{ … }` is a comment, over lines too, `'…'` a string, digits a
/// constant, and `sail` a keyword.
private struct Shanty: SyntaxHighlighter {
  func tokens(for source: String, language: String) -> [SyntaxToken] {
    guard language == "shanty" else {
      return []
    }
    var tokens: [SyntaxToken] = []
    let bytes = Array(source.utf8)
    var offset = 0
    func skip(while isInside: (UInt8) -> Bool) {
      while offset < bytes.count, isInside(bytes[offset]) {
        offset += 1
      }
    }
    while offset < bytes.count {
      let start = offset
      offset += 1
      switch Character(Unicode.Scalar(bytes[start])) {
      case "{":
        skip { $0 != UInt8(ascii: "}") }
        offset = min(offset + 1, bytes.count)
        tokens.append(SyntaxToken(range: start..<offset, role: .comment))
      case "'":
        skip { $0 != UInt8(ascii: "'") }
        offset = min(offset + 1, bytes.count)
        tokens.append(SyntaxToken(range: start..<offset, role: .string))
      case "0"..."9":
        skip { Character(Unicode.Scalar($0)).isNumber }
        tokens.append(SyntaxToken(range: start..<offset, role: .constant))
      case "a"..."z":
        skip { Character(Unicode.Scalar($0)).isLowercase }
        if bytes[start..<offset].elementsEqual("sail".utf8) {
          tokens.append(SyntaxToken(range: start..<offset, role: .keyword))
        }
      default:
        break
      }
    }
    return tokens
  }
}

private let song = "sail 'Gull' 12\n{ over\r\n\n  the é sea } sail 3\n'open"

private func name(_ role: SyntaxRole) -> String {
  let names: [SyntaxRole: String] = [
    .comment: "comment", .constant: "constant", .function: "function",
    .keyword: "keyword", .plain: "plain", .punctuation: "punctuation",
    .string: "string", .type: "type",
  ]
  return names[role] ?? "?"
}

/// Each line with its tokens between brackets, each before its role.
private func drawn(_ source: String, _ tokens: [SyntaxToken]) -> String {
  SyntaxLines(source, tokens: tokens).lines.map { line in
    var bytes = Array(line.text.utf8)
    for token in line.tokens.reversed() {
      bytes.insert(contentsOf: "]\(name(token.role))".utf8, at: token.range.upperBound)
      bytes.insert(UInt8(ascii: "["), at: token.range.lowerBound)
    }
    // swiftlint:disable:next optional_data_string_conversion
    return String(decoding: bytes, as: UTF8.self)
  }
  .joined(separator: "\n")
}

private func token(_ range: Range<Int>, _ role: SyntaxRole) -> SyntaxToken {
  SyntaxToken(range: range, role: role)
}

@Suite
struct `Syntax lines` {
  @Test
  func `a token over several lines is on each of them`() {
    let tokens = Shanty().tokens(for: song, language: "shanty")
    assertInlineSnapshot(of: drawn(song, tokens), as: .lines) {
      """
      [sail]keyword ['Gull']string [12]constant
      [{ over]comment

      [  the é sea }]comment [sail]keyword [3]constant
      ['open]string
      """
    }
  }

  @Test
  func `source without tokens is its lines`() {
    let tokens = Shanty().tokens(for: song, language: "unheard")
    #expect(
      SyntaxLines(song, tokens: tokens).lines.map(\.text)
        == ["sail 'Gull' 12", "{ over", "", "  the é sea } sail 3", "'open"]
    )
    #expect(SyntaxLines("", tokens: []).lines.isEmpty)
    #expect(SyntaxLines("a\n\n", tokens: []).lines.map(\.text) == ["a", ""])
  }

  @Test
  func `tokens in any order are put in order`() {
    #expect(
      drawn("ab cd", [token(3..<5, .type), token(0..<2, .keyword)])
        == "[ab]keyword [cd]type"
    )
  }

  @Test
  func `of tokens over each other the later start is on top, then the shorter one`() {
    #expect(
      drawn("abcdefgh", [token(2..<4, .constant), token(0..<8, .string)])
        == "[ab]string[cd]constant[efgh]string"
    )
    #expect(
      drawn("abcdefgh", [token(0..<5, .string), token(3..<8, .type)])
        == "[abc]string[defgh]type"
    )
    #expect(
      drawn("abcd", [token(0..<2, .keyword), token(0..<4, .type)])
        == "[ab]keyword[cd]type"
    )
    #expect(
      drawn("ab", [token(0..<2, .type), token(0..<2, .function)]) == "[ab]function")
  }

  @Test
  func `a token past the source is cut to it, and an empty one is dropped`() {
    #expect(
      drawn(
        "abcd",
        [token(-9..<1, .type), token(2..<2, .string), token(3..<Int.max, .keyword)]
      ) == "[a]typebc[d]keyword"
    )
    #expect(drawn("ab\n", [token(2..<9, .comment), token(7..<9, .string)]) == "ab")
  }

  @Test
  func `an edge inside a character moves to where it starts`() {
    let source = "é👩🏽‍🚀x"
    let count = source.utf8.count
    #expect(
      drawn(source, [token(1..<6, .type), token(6..<count, .string)])
        == "[é]type[👩🏽‍🚀x]string"
    )
    #expect(drawn(source, [token(3..<7, .type)]) == source)
  }

  @Test
  func `any tokens give lines whose tokens are in order and inside the text`() {
    let count = song.utf8.count
    for first in -1...count {
      for last in first...count + 1 {
        let tokens = [token(first..<last, .type), token(5..<30, .comment)]
        for line in SyntaxLines(song, tokens: tokens).lines {
          var end = 0
          for token in line.tokens {
            #expect(token.range.lowerBound >= end && token.range.isEmpty == false)
            end = token.range.upperBound
          }
          #expect(end <= line.text.utf8.count)
        }
      }
    }
  }
}
