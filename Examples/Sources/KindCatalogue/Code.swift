import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `code` that its design page draws: `draw.py`, which draws the harbours of a
// map and stops at line 23.

extension TextPage {
  /// A short Tessera program to read: its source, and under it the parts worth knowing.
  /// Choosing a part brings its lines into view and marks them.
  @MainActor
  package final class DrivenCode: @MainActor Application {
    /// The width that the longest line needs beside the numbers, the ring and the scroll
    /// mark. A wider page has no line to wrap.
    private static let columnsForLongestLine = 94

    private var isWrapped = false
    private var part = WaterProgram.Part.state
    private var size = TerminalSize(columns: 80, rows: 24)
    /// The number of the first line in view.
    private var top = WaterProgram.Part.state.lines.lowerBound
    package private(set) var isFinished = false

    package var body: some View {
      DemoFrame(
        "Water", goal: "a whole Tessera program, to read and to copy",
        quit: finish
      ) {
        FillingCard("Source") {
          source
        }
        .keyBinding(
          "w", label: isWrapped ? "unwrap" : "wrap", priority: 490,
          isEnabled: size.columns < Self.columnsForLongestLine
        ) {
          self.isWrapped.toggle()
        }
        Card("Parts") {
          parts
        }
        .inset()
      }
      .syntaxHighlighter(DrawHighlighter())
    }

    private var parts: some View {
      List(selection: part.rawValue) {
        ForEach(WaterProgram.Part.all, id: \.self) { part in
          Item(part.title)
            .detail(part.summary)
            .value("line \(part.lines.lowerBound)")
            .id(part.rawValue)
        }
      }
      .onSelect { self.show($0) }
      .prefersDefaultFocus()
      .tabStopName("parts")
    }

    private var source: some View {
      Code(WaterProgram.source)
        .path(WaterProgram.path)
        .lineNumbers()
        .marks(part.lines.map { CodeMark(line: $0) })
        .longLines(isWrapped ? .wrap : .scroll)
        .copyable()
        .scrollPosition(line: Binding(get: { self.top }, set: { self.top = $0 }))
        .tabStopName("source")
        // A new part starts at the first column too, however far the lines were moved.
        .id(part)
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      if case .resize(let size) = event {
        self.size = size
      }
    }

    private func finish() {
      isFinished = true
    }

    private func show(_ id: String) {
      guard let part = WaterProgram.Part(rawValue: id) else {
        return
      }
      self.part = part
      top = part.lines.lowerBound
    }
  }

  /// The states the page of `code` draws, by name.
  static var codeStates: [KindState] {
    [
      KindState("code", "copyable") {
        codeSample(DrawFile.excerpt(21...23).path(DrawFile.path).copyable())
      },
      KindState("code", "empty") { codeSample(Code("").lineNumbers()) },
      KindState("code", "excerpt") {
        codeSample(
          Code(DrawFile.source(DrawFile.excerptNumbers))
            .path(DrawFile.path)
            .lineNumbers(DrawFile.excerptNumbers)
            .marks([CodeMark(line: 23, tone: .error)])
            .folds([CodeFold(5...16)]))
      },
      KindState("code", "failing") { codeSample(DrawFile.excerpt(17...25)) },
      KindState("code", "focused", rows: 9) {
        DrawFile.whole.frame(height: 9).syntaxHighlighter(DrawHighlighter())
      },
      KindState("code", "fold-focused") {
        DrawFile.excerpt(21...25).folds([DrawFile.drawing])
          .syntaxHighlighter(DrawHighlighter())
      },
      KindState("code", "fold-mark") {
        codeSample(DrawFile.excerpt(21...25).folds([DrawFile.drawing]))
      },
      KindState("code", "fold-open") {
        codeSample(
          DrawFile.excerpt(21...25)
            .marks([CodeMark(line: 23, tone: .error, ranges: [28..<38])])
            .folds([DrawFile.drawing.expanded()]))
      },
      KindState("code", "narrow") {
        codeSample(Code(DrawFile.source([1, 2, 3])).language("py").lineNumbers())
      },
      KindState("code", "overview", rows: 9) {
        codeSample(DrawFile.whole.overview().frame(height: 9))
      },
      KindState("code", "preview-closed") {
        codeSample(DrawFile.excerpt(17...25).preview(lines: 3))
      },
      KindState("code", "preview-open") {
        codeSample(
          DrawFile.excerpt(17...25).preview(lines: 3, isExpanded: .constant(true)))
      },
      KindState("code", "wrapped") {
        codeSample(DrawFile.excerpt(19...25).longLines(.wrap))
      },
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
  static let drawing = CodeFold(22...24, label: "what is drawn", note: "3 lines")

  /// The whole file from line 17, with line 5 marked too.
  static var whole: Code {
    Code(source(Array(1...lines.count)))
      .language("py")
      .lineNumbers()
      .marks([CodeMark(line: 5, tone: .warning), CodeMark(line: 23, tone: .error)])
      .scrollPosition(line: .constant(17))
  }

  /// The lines numbered `numbers`.
  static func source(_ numbers: [Int]) -> String {
    numbers.map { lines[$0 - 1] }.joined(separator: "\n")
  }

  /// The numbered lines of `numbers`, the one that stopped the program marked.
  static func excerpt(_ numbers: ClosedRange<Int>) -> Code {
    Code(source(Array(numbers)))
      .language("py")
      .lineNumbers(from: numbers.lowerBound)
      .marks([CodeMark(line: 23, tone: .error)])
  }
}

/// Colours the little Python of ``DrawFile`` and the Swift of ``WaterProgram``.
struct DrawHighlighter: SyntaxHighlighter {
  private static let keywords: [String: Set<String>] = [
    "py": ["as", "def", "for", "if", "import", "in", "with"],
    "swift": [
      "async", "await", "class", "enum", "final", "func", "import", "let", "private",
      "return", "self", "set", "some", "static", "var",
    ],
  ]

  func tokens(for source: String, language: String) -> [SyntaxToken] {
    guard let keywords = Self.keywords[language == "python" ? "py" : language] else {
      return []
    }
    let isSwift = language == "swift"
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
      } else if isSwift, bytes[start...].starts(with: Array("//".utf8)) {
        index = end(from: start) { $0 != UInt8(ascii: "\n") }
        tokens.append(SyntaxToken(range: start..<index, role: .comment))
      } else if isNumber(byte) {
        index = end(from: start, while: isNumber)
        tokens.append(SyntaxToken(range: start..<index, role: .constant))
      } else if isWord(byte) {
        index = end(from: start) { isWord($0) || isNumber($0) }
        let isKeyword = keywords.contains {
          $0.utf8.elementsEqual(bytes[start..<index])
        }
        let isType = isSwift && (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte)
        let isCall = index < bytes.count && bytes[index] == UInt8(ascii: "(")
        tokens.append(
          SyntaxToken(
            range: start..<index,
            role: isKeyword ? .keyword : isType ? .type : isCall ? .function : .plain))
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
