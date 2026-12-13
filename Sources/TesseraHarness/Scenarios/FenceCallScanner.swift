import Foundation

/// Finds the `Wireframe.fence("PAGE", "FENCE")` calls in Swift source that are code.
///
/// A call inside a `//` or `/* */` comment (which nest), or inside a string literal (a
/// single-line one, a `"""` one, or either with `#` delimiters), is text and not a call. A
/// call may follow a string on the same line, and its two arguments may sit on later lines;
/// the call's line is the line of `Wireframe.fence(`. Only arguments that are plain string
/// literals without escapes or interpolation name a page and a fence.
struct FenceCallScanner {
  /// One call: where it is and the page and fence it names.
  struct Call: Equatable {
    var line: Int
    var page: String
    var fence: String
  }

  private static let callPrefix = Array("Wireframe.fence(".utf8)

  private let bytes: [UInt8]
  private var index = 0
  private var line = 1
  private var calls: [Call] = []

  private init(bytes: [UInt8]) {
    self.bytes = bytes
  }

  /// The calls of `source` that are code, in order.
  static func calls(in source: String) -> [Call] {
    var scanner = Self(bytes: Array(source.utf8))
    scanner.scanCode(inInterpolation: false)
    return scanner.calls
  }

  private static func isIdentifier(_ byte: UInt8) -> Bool {
    byte == UInt8(ascii: "_")
      || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
      || (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte)
      || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte)
  }

  /// Scans code from `index`. Inside an interpolation it returns after the `)` that closes it.
  private mutating func scanCode(inInterpolation: Bool) {
    var depth = 0
    while index < bytes.count {
      switch bytes[index] {
      case UInt8(ascii: "\n"):
        line += 1
        index += 1
      case UInt8(ascii: "/"):
        if peek(1) == UInt8(ascii: "/") {
          while index < bytes.count, bytes[index] != UInt8(ascii: "\n") {
            index += 1
          }
        } else if peek(1) == UInt8(ascii: "*") {
          skipBlockComment()
        } else {
          index += 1
        }
      case UInt8(ascii: "#"), UInt8(ascii: "\""):
        if !skipStringLiteral() {
          index += 1
        }
      case UInt8(ascii: "("):
        depth += 1
        index += 1
      case UInt8(ascii: ")"):
        index += 1
        if depth > 0 {
          depth -= 1
        } else if inInterpolation {
          return
        }
      case UInt8(ascii: "W"):
        recordCall()
        index += 1
      default:
        index += 1
      }
    }
  }

  private func peek(_ offset: Int) -> UInt8? {
    index + offset < bytes.count ? bytes[index + offset] : nil
  }

  private func starts(with prefix: [UInt8], at position: Int) -> Bool {
    position + prefix.count <= bytes.count
      && bytes[position..<position + prefix.count].elementsEqual(prefix)
  }

  /// Skips the block comment at `index`, nested comments included.
  private mutating func skipBlockComment() {
    var depth = 0
    while index < bytes.count {
      if starts(with: Array("/*".utf8), at: index) {
        depth += 1
        index += 2
      } else if starts(with: Array("*/".utf8), at: index) {
        depth -= 1
        index += 2
        if depth == 0 {
          return
        }
      } else {
        if bytes[index] == UInt8(ascii: "\n") {
          line += 1
        }
        index += 1
      }
    }
  }

  /// Skips the string literal at `index`; `false` when none starts there.
  private mutating func skipStringLiteral() -> Bool {
    var hashes = 0
    while peek(hashes) == UInt8(ascii: "#") {
      hashes += 1
    }
    guard peek(hashes) == UInt8(ascii: "\"") else {
      return false
    }
    let quote = Array(repeating: UInt8(ascii: "\""), count: 1)
    let multiline = starts(with: quote + quote + quote, at: index + hashes)
    let closer =
      (multiline ? quote + quote + quote : quote)
      + Array(repeating: UInt8(ascii: "#"), count: hashes)
    index += hashes + (multiline ? 3 : 1)
    while index < bytes.count {
      let byte = bytes[index]
      if byte == UInt8(ascii: "\\"), isEscape(hashes: hashes) {
        index += 1 + hashes
        if peek(0) == UInt8(ascii: "(") {
          index += 1
          scanCode(inInterpolation: true)
        } else if index < bytes.count {
          if bytes[index] == UInt8(ascii: "\n") {
            line += 1
          }
          index += 1
        }
      } else if starts(with: closer, at: index) {
        index += closer.count
        return true
      } else if byte == UInt8(ascii: "\n") {
        guard multiline else {
          return true
        }
        line += 1
        index += 1
      } else {
        index += 1
      }
    }
    return true
  }

  /// Whether the backslash at `index` starts an escape: it is followed by the literal's `#`s.
  private func isEscape(hashes: Int) -> Bool {
    (0..<hashes).allSatisfy { peek(1 + $0) == UInt8(ascii: "#") }
  }

  /// Records the call that starts at `index`, when one does and names two plain strings.
  private mutating func recordCall() {
    guard starts(with: Self.callPrefix, at: index),
      index == 0 || !Self.isIdentifier(bytes[index - 1])
    else {
      return
    }
    var position = index + Self.callPrefix.count
    guard skipSpace(&position), let page = plainString(at: &position),
      skipSpace(&position), position < bytes.count, bytes[position] == UInt8(ascii: ","),
      skip(&position, by: 1), skipSpace(&position),
      let fence = plainString(at: &position)
    else {
      return
    }
    calls.append(Call(line: line, page: page, fence: fence))
  }

  /// Moves `position` past whitespace, including newlines; always `true`.
  private func skipSpace(_ position: inout Int) -> Bool {
    while position < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[position]) {
      position += 1
    }
    return true
  }

  private func skip(_ position: inout Int, by count: Int) -> Bool {
    position += count
    return true
  }

  /// The contents of the single-line string literal at `position`, when it has no escape.
  private func plainString(at position: inout Int) -> String? {
    guard position < bytes.count, bytes[position] == UInt8(ascii: "\"") else {
      return nil
    }
    var end = position + 1
    while end < bytes.count, bytes[end] != UInt8(ascii: "\"") {
      guard bytes[end] != UInt8(ascii: "\\"), bytes[end] != UInt8(ascii: "\n") else {
        return nil
      }
      end += 1
    }
    guard end < bytes.count else {
      return nil
    }
    defer { position = end + 1 }
    return String(bytes: bytes[position + 1..<end], encoding: .utf8)
  }
}
