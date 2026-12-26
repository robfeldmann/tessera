import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `code` that its design page draws: `draw.py`, which draws the harbours of a
// map and stops at line 23.

extension TextPage {
  /// A block with lines too wide for a phone, one that fits and can be copied, a field, and
  /// under them the keys that no view took, in order.
  @MainActor
  package final class DrivenCode: Application {
    private var leftOver: [String] = []

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        DrawFile.excerpt(17...25)
        Code(DrawFile.source([27, 28]))
          .path(DrawFile.path)
          .copyable()
        Input()
        Text("left over: \(leftOver.joined(separator: " "))")
      }
      .syntaxHighlighter(DrawHighlighter())
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      guard case .key(let key) = event else {
        return
      }
      switch key.code {
      case .character(let character): leftOver.append(String(character))
      case .left: leftOver.append("Left")
      case .right: leftOver.append("Right")
      default: break
      }
    }
  }

  /// The states the page of `code` draws, by name.
  static var codeStates: [KindState] {
    [
      KindState("code", "copyable") {
        codeSample(DrawFile.excerpt(21...23).path(DrawFile.path).copyable())
      },
      KindState("code", "empty") { codeSample(Code("").numbers()) },
      KindState("code", "excerpt") {
        codeSample(
          Code(DrawFile.source(DrawFile.excerptNumbers))
            .path(DrawFile.path)
            .numbers()
            .nums(DrawFile.excerptNumbers)
            .marks([CodeMark(line: 23, tone: .error)])
            .folds([CodeFold(from: 5, to: 16)]))
      },
      KindState("code", "failing") { codeSample(DrawFile.excerpt(17...25)) },
      KindState("code", "focused", rows: 9) {
        DrawFile.whole.frame(height: 9).syntaxHighlighter(DrawHighlighter())
      },
      KindState("code", "fold-mark") {
        codeSample(DrawFile.excerpt(21...25).folds([DrawFile.drawing]))
      },
      KindState("code", "fold-open") {
        codeSample(
          DrawFile.excerpt(21...25)
            .marks([CodeMark(line: 23, tone: .error, ranges: [28..<38])])
            .folds([DrawFile.drawing.open()]))
      },
      KindState("code", "narrow") {
        codeSample(Code(DrawFile.source([1, 2, 3])).language("py").numbers())
      },
      KindState("code", "overview", rows: 9) {
        codeSample(DrawFile.whole.overview().frame(height: 9))
      },
      KindState("code", "preview-closed") {
        codeSample(DrawFile.excerpt(17...25).preview(lines: 3))
      },
      KindState("code", "preview-open") {
        codeSample(DrawFile.excerpt(17...25).preview(lines: 3, open: true))
      },
      KindState("code", "wrapped") { codeSample(DrawFile.excerpt(19...25).wrap()) },
    ]
  }

  /// `code` as it stands without the focus.
  private static func codeSample(_ code: some View) -> some View {
    code.syntaxHighlighter(DrawHighlighter()).inert()
  }
}

/// `draw.py`, by its lines.
private enum DrawFile {
  static let path = "labs/noor/draw.py"

  // The Python shown prints.
  // swiftlint:disable no_print
  static let lines = [
    "import json",
    "",
    "def lamp(colour):",
    "    for step in range(5):",
    "        width = 5 - step",
    "        left = \" \" * step",
    "        beam = \"-\" * width",
    "        print(left, beam, colour)",
    "",
    "def water(tide):",
    "    print(\"~\" * tide)",
    "",
    "def sky(weather):",
    "    print(weather)",
    "",
    "",
    "def main():",
    "    with open(\"harbours.json\") as file:",
    "        harbours = json.load(file)[\"harbours\"]",
    "    print(\"Reading harbours.json:\", len(harbours), \"harbours\")",
    "    for harbour in harbours:",
    "        sky(harbour[\"weather\"])",
    "        lamp(harbour[\"lamp\"][\"colour\"])",
    "        water(harbour[\"tide\"])",
    "        save(harbour[\"name\"])",
    "",
    "def save(name):",
    "    print(\"Saved\", name)",
    "",
    "if __name__ == \"__main__\":",
    "    main()",
  ]
  // swiftlint:enable no_print

  /// The numbers of the page's excerpt, which jump over the lines left out.
  static let excerptNumbers = Array(3...17) + Array(21...23)

  /// The lines the loop draws with, as a fold.
  static let drawing = CodeFold(from: 22, to: 24, label: "what is drawn", note: "3 lines")

  /// The whole file from line 17, with line 5 marked too.
  static var whole: Code {
    Code(source(Array(1...lines.count)))
      .language("py")
      .numbers()
      .marks([CodeMark(line: 5, tone: .warning), CodeMark(line: 23, tone: .error)])
      .top(.constant(17))
  }

  /// The lines numbered `numbers`.
  static func source(_ numbers: [Int]) -> String {
    numbers.map { lines[$0 - 1] }.joined(separator: "\n")
  }

  /// The numbered lines of `numbers`, the one that stopped the program marked.
  static func excerpt(_ numbers: ClosedRange<Int>) -> Code {
    Code(source(Array(numbers)))
      .language("py")
      .numbers()
      .start(numbers.lowerBound)
      .marks([CodeMark(line: 23, tone: .error)])
  }
}

/// Colours the little Python of ``DrawFile``, a line at a time.
struct DrawHighlighter: SyntaxHighlighter {
  private static let keywords: Set<String> = [
    "as", "def", "for", "if", "import", "in", "with",
  ]

  func tokens(for source: String, language: String) -> [SyntaxToken] {
    guard language == "py" || language == "python" else {
      return []
    }
    let bytes = Array(source.utf8)
    var tokens: [SyntaxToken] = []
    var index = 0
    func end(from start: Int, while isIn: (UInt8) -> Bool) -> Int {
      bytes[start...].firstIndex { !isIn($0) } ?? bytes.count
    }
    while index < bytes.count {
      let start = index
      let byte = bytes[index]
      if byte == UInt8(ascii: "\"") {
        index = min(end(from: start + 1) { $0 != UInt8(ascii: "\"") } + 1, bytes.count)
        tokens.append(SyntaxToken(range: start..<index, role: .string))
      } else if isNumber(byte) {
        index = end(from: start, while: isNumber)
        tokens.append(SyntaxToken(range: start..<index, role: .constant))
      } else if isWord(byte) {
        index = end(from: start) { isWord($0) || isNumber($0) }
        let isKeyword = Self.keywords.contains {
          $0.utf8.elementsEqual(bytes[start..<index])
        }
        let isCall = index < bytes.count && bytes[index] == UInt8(ascii: "(")
        tokens.append(
          SyntaxToken(
            range: start..<index,
            role: isKeyword ? .keyword : isCall ? .function : .plain))
      } else {
        index += 1
        if byte > UInt8(ascii: " ") {
          tokens.append(SyntaxToken(range: start..<index, role: .punctuation))
        }
      }
    }
    return tokens
  }

  private func isNumber(_ byte: UInt8) -> Bool {
    (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
  }

  private func isWord(_ byte: UInt8) -> Bool {
    byte == UInt8(ascii: "_") || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte)
      || (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte)
  }
}
