import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Suite
struct DocCommentsTests {
  private let twice = "the tide and the tide"

  private func anchored(_ comments: [DocMarginComment], in source: String)
    -> [DocAnchoredComment]
  {
    var places = DocPlaces()
    _ = places.take(comments, of: source, in: source)
    return DocAnchoredComment.numbered(places.comments, at: places.places)
  }

  private func ranges(_ comments: [DocMarginComment], in source: String) -> [Range<Int>] {
    anchored(comments, in: source).map(\.range)
  }

  private func comment(_ quote: String, at: Int? = nil, id: String = "a")
    -> DocMarginComment
  {
    DocMarginComment(id: id, quote: quote, at: at, note: "")
  }

  @Test
  func `a quote that is there twice stands at its place`() {
    #expect(ranges([comment("tide", at: 17)], in: twice) == [17..<21])
  }

  @Test
  func `a quote without a place stands at the first`() {
    #expect(ranges([comment("tide")], in: twice) == [4..<8])
  }

  @Test(arguments: [-1, 5, 20, 21, 500])
  func `a quote that is not at its place stands at the first`(at: Int) {
    #expect(ranges([comment("tide", at: at)], in: twice) == [4..<8])
  }

  @Test
  func `places count UTF-16 units`() {
    #expect(ranges([comment("tide")], in: "👩‍👩‍👧 é tide") == [11..<15])
    #expect(ranges([comment("b", at: 3)], in: "👍 b b") == [3..<4])
  }

  @Test
  func `a place inside a character is not a place`() {
    #expect(ranges([comment("b", at: 1)], in: "👍b") == [2..<3])
  }

  @Test
  func `a quote is not found in a part of a character`() {
    #expect(ranges([comment("e")], in: "cafe\u{301}").isEmpty)
    #expect(ranges([comment("e")], in: "cafe\u{301} e") == [6..<7])
    #expect(ranges([comment("\u{301}x")], in: "e\u{301}x").isEmpty)
  }

  @Test
  func `a comment whose quote is gone or empty is not drawn and takes no number`() {
    let comments = [
      comment("ebb", id: "gone"), comment("", id: "empty"), comment("and", id: "here"),
    ]
    let anchored = anchored(comments, in: twice)
    #expect(anchored.map(\.comment.id) == ["here"])
    #expect(anchored.map(\.number) == [1])
  }

  @Test
  func `comments are numbered in the order of their words`() {
    let comments = [
      comment("tide", at: 17, id: "last"),
      comment("tide and", id: "long"),
      comment("tide", id: "short"),
      comment("tide", id: "same"),
      comment("and", id: "ends with long"),
      comment("the tide and", id: "first"),
    ]
    let anchored = anchored(comments, in: twice)
    #expect(
      anchored.map(\.comment.id)
        == ["first", "short", "same", "long", "ends with long", "last"])
    #expect(anchored.map(\.number) == Array(1...6))
  }
}
