/// Shell-style tokenizer: whitespace separated, `"…"` with escapes, `'…'` literal,
/// `#` starts a comment at a token boundary.
///
/// A carriage return is whitespace, so a line read from a CRLF file tokenizes as it would
/// from an LF file.
enum Tokenizer {
  struct Failure: Error {
    var message: String
  }

  /// One token and whether any part of it was quoted, so a statement that reads a value can
  /// tell the text `"3"` from the number `3`.
  struct Word: Equatable {
    var text: String
    var isQuoted: Bool
  }

  /// The escapes a double-quoted string accepts, for the error that names them.
  static let escapes = #"\n \t \" \\ \xHH"#

  /// `text` in double quotes with the escapes ``words(in:)`` reads, so a report prints no
  /// control character and its text can be pasted into a statement.
  ///
  /// A control character above ASCII is written as `\xHH` too, which ``words(in:)`` refuses,
  /// because a terminal may act on the character itself.
  static func quoted(_ text: String) -> String {
    var result = "\""
    for scalar in text.unicodeScalars {
      switch scalar {
      case "\"": result += "\\\""
      case "\\": result += "\\\\"
      case "\n": result += "\\n"
      case "\t": result += "\\t"
      case "\0"..."\u{1F}", "\u{7F}"..."\u{9F}":
        let digits = String(scalar.value, radix: 16)
        result += digits.count == 1 ? "\\x0\(digits)" : "\\x\(digits)"
      default: result.unicodeScalars.append(scalar)
      }
    }
    return result + "\""
  }

  static func words(in line: String) throws -> [Word] {
    try wordsWithEnds(in: line).map(\.word)
  }

  /// The words of `line`, each with `end`: the number of characters of `line` up to where
  /// the word ends, so the rest of the line, as written, is `line.dropFirst(end)`. With
  /// `groupsBrackets`, a `#` inside an unquoted `[…]` is text, so a list value that holds
  /// one is not cut short as a comment.
  static func wordsWithEnds(in line: String, groupsBrackets: Bool = false) throws
    -> [(word: Word, end: Int)]
  {
    var tokens: [(word: Word, end: Int)] = []
    var current = ""
    var inToken = false
    var isQuoted = false
    var iterator = line.makeIterator()
    var pulled = 0
    var depth = 0
    func advance() -> Character? {
      let next = iterator.next()
      if next != nil {
        pulled += 1
      }
      return next
    }
    var pending = advance()

    func flush(end: Int) {
      if inToken {
        tokens.append((Word(text: current, isQuoted: isQuoted), end))
        current = ""
        inToken = false
        isQuoted = false
      }
    }

    while let character = pending {
      pending = advance()
      switch character {
      case " ", "\t", "\r":
        flush(end: pulled - (pending == nil ? 1 : 2))
      case "#" where !inToken && depth == 0:
        pending = nil
      case "\"":
        inToken = true
        isQuoted = true
        var closed = false
        while let next = pending {
          pending = advance()
          if next == "\"" {
            closed = true
            break
          }
          if next == "\\" {
            guard let escaped = pending else {
              throw Failure(message: "dangling backslash in quoted string")
            }
            pending = advance()
            switch escaped {
            case "n": current.append("\n")
            case "t": current.append("\t")
            case "\"", "\\": current.append(escaped)
            case "x":
              guard let high = pending?.hexDigitValue else {
                throw Failure(message: "`\\x` needs two hex digits, as in `\\x1b`")
              }
              pending = advance()
              guard let low = pending?.hexDigitValue else {
                throw Failure(message: "`\\x` needs two hex digits, as in `\\x1b`")
              }
              pending = advance()
              let value = high * 16 + low
              guard value < 0x80 else {
                throw Failure(
                  message:
                    "`\\x` escapes are ASCII (00 to 7f); write a non-ASCII character itself"
                )
              }
              current.append(Character(Unicode.Scalar(UInt8(value))))
            default:
              throw Failure(
                message: "unknown escape `\\\(escaped)`; accepted: \(escapes)")
            }
          } else {
            current.append(next)
          }
        }
        guard closed else { throw Failure(message: "unterminated double quote") }
      case "'":
        inToken = true
        isQuoted = true
        var closed = false
        while let next = pending {
          pending = advance()
          if next == "'" {
            closed = true
            break
          }
          current.append(next)
        }
        guard closed else { throw Failure(message: "unterminated single quote") }
      default:
        inToken = true
        current.append(character)
        if groupsBrackets {
          if character == "[" {
            depth += 1
          } else if character == "]" {
            depth = max(0, depth - 1)
          }
        }
      }
    }
    flush(end: pulled)
    return tokens
  }
}
