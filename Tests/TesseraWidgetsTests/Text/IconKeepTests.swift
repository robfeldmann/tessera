import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private let keepCharsets: [Charset] = [.ascii, .unicode, .nerdFont]

/// How an icon span breaks across rows: it stays with the word after it when the two fit
/// a row, and no wrap, cut or key span leaves part of an icon or a key cap on a row.
@MainActor
@Suite
struct `Icon keeping` {
  private typealias Text = TesseraWidgets.Text

  private var key: TextSpan { TextSpan("ctrl+c", tokens: [.key]) }

  /// The spans the properties run over: each an icon with what follows or precedes it.
  private var samples: [(name: String, spans: [TextSpan], icons: Int, caps: Int)] {
    [
      ("icon then words", [icon(), word(" passing now")], 1, 0),
      ("words icon words", [word("3 "), icon(), word(" passing now ok")], 1, 0),
      ("icon then key", [icon(), key, word(" quits")], 1, 1),
      ("icon, key, words", [word("quit "), icon(), key, word(" now")], 1, 1),
      ("two icons", [icon(), icon(), word("ok")], 2, 0),
      ("icon ends the text", [word("build done "), icon()], 1, 0),
      (
        "icon then a long word", [word("a "), icon(), word("internationalization")], 1, 0
      ),
      ("key then icon", [key, word(" "), icon(), word(" ok")], 1, 1),
    ]
  }

  private func icon(_ text: String = "\u{F00C}") -> TextSpan {
    TextSpan(text, tokens: [.icon])
  }

  private func word(_ text: String) -> TextSpan { TextSpan(text) }

  private func glyph(_ charset: Charset) -> String {
    IconName.check.glyph(in: charset).text.trimmingCharacters(in: .whitespaces)
  }

  private func cap(_ charset: Charset) -> String {
    charset == .ascii ? "ctrl+C" : "\u{2303}C"
  }

  /// The rows `view` draws at `columns` in `charset`, up to its last drawn row.
  private func rows<V: View>(
    _ view: V, columns: Int, charset: Charset
  ) -> [String] {
    var picture = drawnText(
      view.environment(\.charset, charset), columns: columns, rows: 60
    ).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    while picture.last?.isEmpty == true {
      picture.removeLast()
    }
    return picture
  }

  private func firstWord(of row: String) -> Int {
    row.prefix { $0 != " " }.count
  }

  @Test(arguments: keepCharsets)
  func `a wrapped text breaks no icon and no key cap, and wastes no row`(
    charset: Charset
  ) {
    let mark = glyph(charset)
    for sample in samples {
      for columns in 1...30 {
        let picture = rows(Text(Spans(sample.spans)), columns: columns, charset: charset)
        let all = picture.joined(separator: "\n")
        let note = "\(charset) \(columns) \(sample.name): \(picture)"
        if columns >= mark.count {
          #expect(all.components(separatedBy: mark).count - 1 == sample.icons, "\(note)")
        }
        let whole = columns >= max(mark.count, cap(charset).count + 2)
        if columns >= cap(charset).count + 2 {
          #expect(
            all.components(separatedBy: cap(charset)).count - 1 == sample.caps, "\(note)")
        }
        if whole {
          let blank = picture.contains(where: \.isEmpty)
          #expect(!blank, "a blank row: \(note)")
          #expect(
            !picture.contains { $0.hasPrefix(" ") && !$0.hasPrefix(" " + cap(charset)) },
            "a row starts blank: \(note)")
        }
      }
    }
  }

  @Test(arguments: keepCharsets)
  func `no row ends in an icon while the icon and the word after it fit a row`(
    charset: Charset
  ) {
    let mark = glyph(charset)
    for sample in samples {
      for columns in max(mark.count, 1)...30 {
        let picture = rows(Text(Spans(sample.spans)), columns: columns, charset: charset)
        for (index, row) in picture.enumerated()
        where row.hasSuffix(mark)
          && index + 1 < picture.count
        {
          // The unit is the icon, its blank and what starts the next row: a key cap, which
          // starts with its blank, or a word. An icon there keeps with its own word instead.
          let next = picture[index + 1]
          guard !next.hasPrefix(mark) else {
            continue
          }
          let first = next.hasPrefix(" ") ? cap(charset).count + 2 : firstWord(of: next)
          let unit = mark.count + 1 + first
          #expect(
            unit > columns,
            "\(charset) \(columns) \(sample.name): `\(row)` ends in an icon, `\(next)` follows"
          )
        }
      }
    }
  }

  @Test(arguments: keepCharsets)
  func `a text measures the size it draws at`(charset: Charset) {
    for sample in samples {
      for columns in 1...30 {
        let view = Text(Spans(sample.spans)).environment(\.charset, charset)
        let size = measuredSize(view, ProposedSize(width: columns, height: nil))
        let picture = rows(Text(Spans(sample.spans)), columns: columns, charset: charset)
        #expect(
          size.rows == picture.count,
          "\(charset) \(columns) \(sample.name): \(size) \(picture)")
        #expect(
          size.columns >= (picture.map(\.count).max() ?? 0) && size.columns <= columns,
          "\(charset) \(columns) \(sample.name): \(size) \(picture)")
      }
    }
  }

  @Test
  func
    `an icon and its word keep to one row when they fit and part at the blank when not`()
  {
    let spans = Spans([word("3 "), icon(), word(" passing now")])
    let eight = rows(Text(spans), columns: 8, charset: .unicode)
    #expect(eight == ["3 \u{2714}", "passing", "now"])
    let nine = rows(Text(spans), columns: 9, charset: .unicode)
    #expect(nine == ["3", "\u{2714} passing", "now"])
    let long = rows(
      Text(Spans([icon(), word(" internationalization")])), columns: 8, charset: .unicode)
    #expect(long == ["\u{2714}", "internat", "ionaliza", "tion"])
  }

  @Test
  func `an icon and a key cap or another icon never split`() {
    let quit = rows(
      Text(Spans([icon(), key, word(" quits")])), columns: 4, charset: .unicode)
    #expect(quit == ["\u{2714}", " \u{2303}C", "quit", "s"])
    let two = rows(
      Text(Spans([icon(), icon(), word("ok")])), columns: 7, charset: .ascii)
    #expect(two == ["[ok]", "[ok] ok"])
  }

  @Test
  func `an icon ends a row with no blank after it`() {
    let done = rows(
      Text(Spans([word("build done "), icon()])), columns: 12, charset: .unicode)
    #expect(done == ["build done \u{2714}"])
    let broken = rows(
      Text(Spans([word("aa "), icon(), word("\nnext line")])), columns: 4, charset: .ascii
    )
    #expect(broken == ["aa", "[ok]", "next", "line"])
    let last = rows(Text(Spans([word("build "), icon()])), columns: 7, charset: .ascii)
    #expect(last == ["build", "[ok]"])
  }

  @Test(arguments: keepCharsets, [Truncation.end, .middle, .start])
  func `a one line text cut at any width leaves no part of an icon`(
    charset: Charset, truncation: Truncation
  ) {
    let mark = glyph(charset)
    let parts = Set(mark.filter { !$0.isLetter })
    let text = Spans([word("build "), icon(), word(" passing now ok")])
    for columns in 1...30 {
      let picture = rows(
        Text(text).lineLimit(1).truncationMode(truncation), columns: columns,
        charset: charset)
      let left = picture.joined().replacingOccurrences(of: mark, with: "")
      #expect(
        !left.contains { parts.contains($0) } || columns < mark.count,
        "\(charset) \(truncation) \(columns): \(picture)")
    }
  }

  @Test(arguments: keepCharsets)
  func `a clipped line leaves no part of an icon`(charset: Charset) {
    let mark = glyph(charset)
    let parts = Set(mark.filter { !$0.isLetter })
    let text = Spans([word("build "), icon(), word(" passing now ok")])
    for columns in mark.count...30 {
      let picture = rows(
        AnyView(Text(text).lineLimit(1)).truncationMode(.clip), columns: columns,
        charset: charset)
      let left = picture.joined().replacingOccurrences(of: mark, with: "")
      #expect(!left.contains { parts.contains($0) }, "\(charset) \(columns): \(picture)")
    }
  }
}
