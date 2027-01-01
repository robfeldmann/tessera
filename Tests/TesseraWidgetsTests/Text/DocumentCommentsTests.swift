import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Suite
struct DocumentCommentsTests {
  private let twice = "the tide and the tide"

  private func anchored(_ comments: [DocumentComment], in source: String)
    -> [DocumentAnchoredComment]
  {
    var places = DocumentPlaces()
    _ = places.take(comments, of: source, in: source)
    return DocumentAnchoredComment.numbered(
      places.comments, at: places.places,
      words: MarkdownDocument(source).words(in: source), in: source)
  }

  /// Where the words are of those that have theirs.
  private func ranges(_ comments: [DocumentComment], in source: String) -> [Range<
    Int
  >] {
    anchored(comments, in: source).filter { !$0.isLost }.map(\.range)
  }

  /// Where the one comment stands, whose words are gone.
  private func standIn(_ comment: DocumentComment, in source: String) -> Range<Int>? {
    anchored([comment], in: source).first(where: \.isLost)?.range
  }

  private func comment(_ quote: String, at: Int? = nil, id: String = "a")
    -> DocumentComment
  {
    DocumentComment(id: id, quote: quote, at: at, note: "")
  }

  @Test
  func `a quote that is there twice stands at its place`() {
    #expect(ranges([comment("tide", at: 17)], in: twice) == [17..<21])
  }

  @Test
  func `a quote without a place stands at the first`() {
    #expect(ranges([comment("tide")], in: twice) == [4..<8])
  }

  @Test(arguments: [(-1, 4), (5, 4), (20, 17), (21, 17), (500, 17)])
  func `a quote that is not at its place stands at the nearest one`(at: Int, start: Int) {
    #expect(ranges([comment("tide", at: at)], in: twice) == [start..<start + 4])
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
  func `a comment whose quote is gone or empty is numbered where it stands`() {
    let comments = [
      comment("ebb", at: 17, id: "gone"), comment("", id: "empty"),
      comment("and", id: "here"),
    ]
    let anchored = anchored(comments, in: twice)
    #expect(anchored.map(\.comment.id) == ["empty", "here", "gone"])
    #expect(anchored.map(\.number) == [1, 2, 3])
    #expect(anchored.map(\.isLost) == [true, false, true])
  }

  @Test(arguments: [
    // In a word, between two, at the end of a line and at the start of one.
    (5, 4..<8), (8, 4..<8), (12, 9..<12), (15, 15..<18),
    // Before the text and after it.
    (-3, 0..<3), (99, 19..<22),
  ])
  func `a comment never found stands at the word nearest to its place`(
    at: Int, word: Range<Int>
  ) {
    #expect(standIn(comment("ebb", at: at), in: "The tide and.\n\nThe sky.") == word)
  }

  @Test
  func `a comment never found stands at its place in a source without words`() {
    #expect(standIn(comment("ebb", at: 9), in: "") == 0..<0)
    #expect(standIn(comment("ebb", at: 1), in: "---") == 1..<1)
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
