import InlineSnapshotTesting
import TesseraCore
import TesseraWidgets
import Testing

@Suite struct `Places in Markdown source` {
  @Test func `a span covers its source without the marks around it`() {
    assertPlaces(#"Ann &amp; \*Bo\* **see** `` a`b `` or $x$ <b> ![a *map*](m.png)"#) {
      #"""
      0..<17 "Ann & *Bo* " from "Ann &amp; \\*Bo\\* "
      19..<22 "see"
      24..<25 " "
      28..<31 "a`b"
      34..<38 " or "
      38..<41 "$x$"
      41..<42 " "
      42..<45 "<b>"
      45..<46 " "
      48..<54 "a map" from "a *map"
      """#
    }
  }

  @Test func `a mark left over from a closing run is its last`() {
    assertPlaces("*a**") {
      """
      1..<2 "a"
      3..<4 "*"
      """
    }
  }

  @Test func `text without the marks of its lines keeps its place`() {
    assertPlaces("\u{FEFF}> One\r\n>   two  \r\n> - [ ]  three\r\n") {
      #"""
      5..<8 "One"
      8..<10 "\n" from "\r\n"
      14..<17 "two"
      30..<35 "three"
      """#
    }
    assertPlaces("#  Title #\n\n| a\\|b | c |\n|---|---|\n|  d |") {
      #"""
      3..<8 "Title"
      14..<18 "a|b" from "a\\|b"
      21..<22 "c"
      38..<39 "d"
      """#
    }
  }

  @Test func `code, formulas and HTML that are blocks keep their place`() {
    assertPlaces("- ```\n  a\n\n    b\n  ```\n\n-\t\tcode\n\n$$\nx\n$$\n\n<div>\n  y") {
      #"""
      8..<16 "a\n\n  b" from "a\n\n    b"
      26..<31 "  code" from "\tcode"
      33..<40 "$$\nx\n$$"
      42..<51 "<div>\n  y"
      """#
    }
  }

  @Test func `a character leads to its source and back`() {
    let source = "é \u{1F600} &amp;\\*\u{1B}z"
    let origin = span(of: source).origin
    // The text is `é 😀 &*�z`; U+FFFD stands for the escape character.
    let places: [(text: Range<Int>, source: Range<Int>)] = [
      (0..<2, 0..<2), (3..<7, 3..<7), (8..<9, 8..<13), (9..<10, 14..<15),
      (10..<13, 15..<16), (13..<14, 16..<17), (7..<10, 7..<15), (0..<14, 0..<17),
    ]
    for place in places {
      #expect(origin.source(of: place.text) == place.source)
      #expect(origin.text(of: place.source) == place.text)
    }
  }

  @Test func `a part of the source that is no text of its own leads to what is near`() {
    let origin = span(of: "a &amp; \\*b").origin
    // Inside of the entity, on the backslash, and after the end.
    #expect(origin.text(of: 4..<5) == 2..<3)
    #expect(origin.text(of: 8..<9) == 4..<4)
    #expect(origin.text(of: 20..<30) == 6..<6)
    #expect(origin.text(of: .min ..< .max) == 0..<6)
    #expect(origin.source(of: .min ..< .max) == 0..<11)
    #expect(origin.source(of: 3..<3) == 7..<7)
    #expect(origin.source(of: 6..<6) == 11..<11)
  }

  @Test func `an offset converts to UTF-16`() {
    let source = "\u{1F600} **now**"
    guard case .paragraph(let spans) = MarkdownDocument(source).blocks[0].content else {
      Issue.record("expected a paragraph")
      return
    }
    let offset = spans[1].origin.range.lowerBound
    let index = source.utf8.index(source.startIndex, offsetBy: offset)
    #expect(offset == 7)
    #expect(source.utf16.distance(from: source.startIndex, to: index) == 5)
  }

  @Test func `a mark and the text beside it keep their places`() {
    let marks = MarkdownMarks([TextSpan("Bo")])
    assertPlaces("- &lt; Bo &gt;", marks: marks) {
      """
      2..<7 "< " from "&lt; "
      7..<9 "Bo"
      9..<14 " >" from " &gt;"
      """
    }
  }
}

/// The first span of `source`, a paragraph.
private func span(of source: String) -> MarkdownSpan {
  guard case .paragraph(let spans) = MarkdownDocument(source).blocks.first?.content,
    let span = spans.first
  else {
    Issue.record("expected a paragraph")
    return MarkdownSpan("")
  }
  return span
}

/// Asserts each text of the document that `source` holds and the source it came from.
private func assertPlaces(
  _ source: String,
  marks: MarkdownMarks = MarkdownMarks([]),
  matches expected: (() -> String)? = nil,
  fileID: StaticString = #fileID,
  file: StaticString = #filePath,
  function: StaticString = #function,
  line: UInt = #line,
  column: UInt = #column
) {
  let document = marks.applied(to: MarkdownDocument(source))
  let places = document.blocks.flatMap(\.places).map { text, origin in
    let start = source.utf8.index(source.startIndex, offsetBy: origin.range.lowerBound)
    let end = source.utf8.index(start, offsetBy: origin.range.count)
    let there = String(source[start..<end])
    return "\(origin.range) \(text.debugDescription)"
      + (there == text ? "" : " from \(there.debugDescription)")
  }
  assertInlineSnapshot(
    of: places.joined(separator: "\n"),
    as: .lines,
    syntaxDescriptor: InlineSnapshotSyntaxDescriptor(trailingClosureOffset: 0),
    matches: expected,
    fileID: fileID,
    file: file,
    function: function,
    line: line,
    column: column)
}

extension MarkdownBlock {
  fileprivate var places: [(String, MarkdownOrigin)] {
    switch content {
    case .callout(_, let blocks), .quote(let blocks): blocks.flatMap(\.places)
    case .code(let code): [(code.text, code.origin)]
    case .heading(_, let spans), .paragraph(let spans): spans.map { ($0.text, $0.origin) }
    case .html(let span), .math(let span): [(span.text, span.origin)]
    case .image(let image): [(image.description, image.origin)]
    case .list(let list): list.items.flatMap(\.blocks).flatMap(\.places)
    case .rule: []
    case .table(let table):
      ([table.header] + table.rows).joined().flatMap(\.spans).map { ($0.text, $0.origin) }
    }
  }
}
