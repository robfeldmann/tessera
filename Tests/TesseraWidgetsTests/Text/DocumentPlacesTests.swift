import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraCore
@_spi(Kinds) @testable import TesseraWidgets

private func comment(at place: Int?, id: String = "a", quote: String = "tide")
  -> DocumentMarginComment
{
  DocumentMarginComment(id: id, quote: quote, at: place, note: "")
}

private func document(_ source: String, _ comments: [DocumentMarginComment])
  -> DocumentView
{
  DocumentView(source).edit().comment().comments(comments)
}

extension DocumentState {
  /// Starts the editing with the caret at `place`.
  fileprivate mutating func edit(at place: Int) {
    _ = doublePress(row: 0, column: 0, at: place)
    layOutSource()
  }

  /// Selects `count` characters after the caret, or before it when negative.
  fileprivate mutating func select(_ count: Int) {
    for _ in 0..<abs(count) {
      _ = send(count < 0 ? .left : .right, .shift)
    }
  }

  fileprivate mutating func paste(_ text: String) {
    _ = send(event(for: .paste(text)))
  }

  /// Where the words of each comment that has them are once the editing has ended, by its
  /// id.
  fileprivate mutating func ranges() -> [String: Range<Int>] {
    _ = escape()
    return Dictionary(
      uniqueKeysWithValues: comments.filter { !$0.isLost }.map {
        ($0.comment.id, $0.range)
      })
  }
}

// MARK: - Words that come back

@Suite
struct DocumentPlacesTests {
  private static let source = "tide and tide"
  private static let both = [comment(at: 0), comment(at: 9, id: "b")]

  private func editing(
    _ source: String = source, _ comments: [DocumentMarginComment] = both,
    at place: Int = 0
  ) -> DocumentState {
    var state = DocumentState()
    state.reconcile(with: document(source, comments))
    state.edit(at: place)
    return state
  }

  @Test(arguments: [[both[0]], [both[1]], both], [0, 2, 9])
  func `a deletion taken back puts each comment on its own words`(
    comments: [DocumentMarginComment], from place: Int
  ) {
    var state = editing(Self.source, comments, at: place)
    _ = state.send(.end, [.control, .shift])
    _ = state.send(.backspace)
    state.undo()
    #expect(state.source == Self.source)
    let passes = state.sourcePasses
    let ranges = state.ranges()
    #expect(ranges.count == comments.count)
    for comment in comments {
      #expect(ranges[comment.id]?.lowerBound == comment.at)
    }
    // The document and its words are read again, and nothing is looked for.
    #expect(state.sourcePasses == passes + 2)
  }

  @Test
  func `all that was cut and pasted back has its comments`() {
    var state = editing()
    _ = state.send(.end, [.control, .shift])
    _ = state.send(.character("x"), .control)
    #expect(state.source.isEmpty)
    state.paste(Self.source)
    #expect(state.ranges() == ["a": 0..<4, "b": 9..<13])
  }

  @Test
  func `words cut and pasted among others are found as far into them as they were`() {
    var state = editing()
    _ = state.send(.end, [.control, .shift])
    _ = state.send(.backspace)
    _ = state.type("a very long and ")
    state.paste(Self.source)
    #expect(state.ranges() == ["a": 16..<20, "b": 25..<29])
  }

  @Test
  func `words cut take what is written before them along`() {
    var state = editing(
      "a tide and tide", [comment(at: 2), comment(at: 11, id: "b")], at: 2)
    _ = state.send(.end, [.control, .shift])
    _ = state.send(.backspace)
    _ = state.send(.home, .control)
    _ = state.type("12345678")
    _ = state.send(.end, .control)
    state.paste(Self.source)
    #expect(state.ranges() == ["a": 10..<14, "b": 19..<23])
  }

  @Test
  func `of two places with the words the nearer one has the comment`() {
    var state = editing()
    _ = state.send(.end, [.control, .shift])
    _ = state.send(.backspace)
    state.paste("tide tide and tide")
    // The second word was at 9, and there is one at 5 and one at 14.
    #expect(state.ranges() == ["a": 0..<4, "b": 5..<9])
  }

  @Test
  func `of two places as near the first one has the comment`() {
    var state = editing("12345tide", [comment(at: 5)])
    state.select(9)
    _ = state.send(.backspace)
    state.paste("123tidetide")
    #expect(state.ranges() == ["a": 3..<7])
  }

  @Test
  func `a word that came back by what was written before it is the comment's`() {
    var state = editing(at: 9)
    state.select(4)
    _ = state.send(.backspace)
    _ = state.type("a tide")
    for _ in 0..<4 {
      _ = state.send(.left)
    }
    _ = state.type("tide ")
    #expect(state.source == "tide and a tide tide")
    #expect(state.ranges()["b"] == 16..<20)
  }

  @Test
  func `words without a letter left are found as far on as they were`() {
    var state = editing("tide and tide tide", [comment(at: 9)], at: 9)
    state.select(4)
    _ = state.send(.backspace)
    _ = state.send(.home, .shift)
    _ = state.send(.backspace)
    #expect(state.source == " tide")
    state.paste("tide or tide")
    #expect(state.ranges() == ["a": 8..<12])
  }

  @Test
  func `words that lack their first letter are those with their last one`() {
    var state = editing(at: 9)
    state.select(1)
    state.paste("tide t")
    #expect(state.source == "tide and tide tide")
    #expect(state.ranges() == ["a": 0..<4, "b": 14..<18])
  }

  @Test
  func `a comment whose words are deleted does not go to those that follow`() {
    var state = editing("tide and tide tide", [comment(at: 9)], at: 9)
    state.select(5)
    _ = state.send(.backspace)
    #expect(state.source == Self.source)
    #expect(state.ranges().isEmpty)
  }

  @Test
  func `an edit taken back, made again and taken back has its comments`() {
    var state = editing()
    _ = state.send(.end, [.control, .shift])
    _ = state.send(.backspace)
    state.undo()
    _ = state.send(.character("y"), .control)
    #expect(state.source.isEmpty)
    state.undo()
    #expect(state.ranges() == ["a": 0..<4, "b": 9..<13])
  }

  @Test
  func `a text that comes back after many edits has its places, moved ones too`() {
    var state = editing(at: 13)
    state.reconcile(with: document(Self.source, [comment(at: 9), Self.both[1]]))
    for _ in 0..<40 {
      _ = state.type("x")
    }
    for _ in 0..<53 {
      _ = state.send(.backspace)
    }
    #expect(state.source.isEmpty)
    _ = state.type(Self.source)
    #expect(state.ranges() == ["a": 9..<13, "b": 9..<13])
  }

  /// `tide tide`, whose second word has the comment, without the first word, and then with
  /// another one written behind.
  private func rewritten() -> DocumentState {
    var state = editing("tide tide", [comment(at: 5)])
    state.select(5)
    _ = state.send(.backspace)
    _ = state.send(.end)
    _ = state.type(" tide")
    return state
  }

  @Test
  func `a text that is written again leaves words on their place`() {
    var state = rewritten()
    #expect(state.source == "tide tide")
    _ = state.type(" is high")
    #expect(state.ranges() == ["a": 0..<4])
    state = rewritten()
    #expect(state.ranges() == ["a": 0..<4])
  }

  @Test
  func `undo and redo tell a text from the same one before`() {
    var state = rewritten()
    for text in ["tide ", "tide", "tide tide"] {
      state.undo()
      #expect(state.source == text)
    }
    var early = state
    #expect(early.ranges() == ["a": 5..<9])
    for _ in 0..<3 {
      _ = state.send(.character("y"), .control)
    }
    #expect(state.source == "tide tide")
    #expect(state.ranges() == ["a": 0..<4])
  }

  @Test
  func `undo goes to the nearest of two same texts`() {
    var state = editing("tide tide", [comment(at: 5)], at: 0)
    state.select(5)
    _ = state.send(.backspace)
    _ = state.send(.end)
    state.paste(" tide")
    _ = state.type("x")
    state.undo()
    #expect(state.source == "tide tide")
    #expect(state.ranges() == ["a": 0..<4])
  }

  @Test
  func `undo does not go to what a new edit dropped`() {
    var state = editing("tide tide", [comment(at: 5)], at: 0)
    state.paste("x")
    state.paste("x")
    state.undo()
    state.undo()
    #expect(state.source == "tide tide")
    state.select(5)
    _ = state.send(.backspace)
    _ = state.send(.end)
    state.paste(" tide")
    state.paste("z")
    state.undo()
    #expect(state.source == "tide tide")
    #expect(state.ranges() == ["a": 0..<4])
  }

  @Test
  func `undo gives back the words another text took`() {
    var state = editing("tide tide", [comment(at: 5)], at: 9)
    state.select(-4)
    _ = state.send(.backspace)
    _ = state.type("tide ")
    _ = state.send(.home)
    state.select(5)
    _ = state.send(.backspace)
    #expect(state.source == "tide ")
    _ = state.send(.end)
    _ = state.type("tide")
    // Both texts were there twice, with the comment on another word.
    for text in ["tide ", "tide tide ", "tide ", "tide tide"] {
      state.undo()
      #expect(state.source == text)
    }
    #expect(state.ranges() == ["a": 5..<9])
  }

  // MARK: Whole characters

  @Test(arguments: [true, false])
  func `words that end inside a character are not there`(isAnother: Bool) {
    let source = isAnother ? "cafe cafe" : "cafe"
    let comments = [comment(at: 0, quote: "cafe")]
    var state = editing(source, comments, at: 4)
    state.paste("\u{301}")
    #expect(state.source.utf16.count == source.utf16.count + 1)
    #expect(state.ranges().isEmpty)

    state = editing(source, comments, at: 4)
    state.paste("\u{301}")
    state.undo()
    #expect(state.ranges() == ["a": 0..<4])
  }

  @Test
  func `words whose accent is taken off again have their comment`() {
    var state = editing("cafe", [comment(at: 0, quote: "cafe")], at: 4)
    state.paste("\u{301}")
    #expect(state.ranges().isEmpty)
    state.edit(at: 5)
    _ = state.send(.backspace)
    _ = state.type("e")
    #expect(state.source == "cafe")
    #expect(state.ranges() == ["a": 0..<4])
  }

  // MARK: The real edit

  @Test(arguments: [true, false])
  func `the words written over themselves with others before them are the last`(
    isPasted: Bool
  ) {
    var state = editing(at: 9)
    state.select(4)
    if isPasted {
      state.paste("The tide")
    } else {
      _ = state.type("The tide")
    }
    #expect(state.source == "tide and The tide")
    #expect(state.ranges() == ["a": 0..<4, "b": 13..<17])
  }

  @Test(arguments: [true, false])
  func `the same word put before the commented one is none of it`(isPasted: Bool) {
    var state = editing("x tide now", [comment(at: 2)], at: 2)
    if isPasted {
      state.paste("tide ")
    } else {
      _ = state.type("tide ")
    }
    #expect(state.ranges() == ["a": 7..<11])
  }

  @Test
  func `the same word put into the commented one and taken out is none of it`() {
    var state = editing("tide", [comment(at: 0)], at: 2)
    _ = state.type("x")
    state.paste("tide")
    _ = state.send(.home, .control)
    _ = state.type("tide ")
    // "tide tixtidede", from the end of what was put in.
    for _ in 0..<7 {
      _ = state.send(.right)
    }
    state.select(-5)
    _ = state.send(.backspace)
    #expect(state.source == "tide tide")
    #expect(state.ranges() == ["a": 5..<9])
  }

  @Test
  func `letters put beside what is left of the words are none of them`() {
    var state = editing("tide", [comment(at: 0)], at: 2)
    _ = state.type("x")
    _ = state.send(.home, .control)
    state.paste("tide")
    _ = state.send(.end, .control)
    state.paste("tide")
    #expect(state.source == "tidetixdetide")
    for _ in 0..<7 {
      _ = state.send(.left)
    }
    #expect(state.caret == 6)
    _ = state.send(.right)
    _ = state.send(.backspace)
    #expect(state.source == "tidetidetide")
    #expect(state.ranges() == ["a": 4..<8])
  }

  // MARK: Late answers

  /// `xy` typed before `tide and tide`, whose second word has the comment, with the answer
  /// to `x` that gives these comments.
  private func late(
    _ comments: [DocumentMarginComment], stated: [DocumentMarginComment] = [both[1]]
  )
    -> DocumentState
  {
    var state = editing(Self.source, stated)
    _ = state.type("xy")
    state.reconcile(with: document("x" + Self.source, comments))
    return state
  }

  @Test
  func `the place in a late answer is one in the draft it answers`() {
    let answered = [comment(at: 10, id: "b")]
    var state = late(answered)
    #expect(state.ranges() == ["b": 11..<15])

    state = late(answered)
    _ = state.send(.backspace)
    #expect(state.ranges() == ["b": 10..<14])
    state.reconcile(with: document("x" + Self.source, answered))
    #expect(state.comments.map(\.range) == [10..<14])
  }

  @Test
  func `a comment that a late answer adds or moves is taken along`() {
    var added = late([Self.both[1], comment(at: 10)])
    #expect(added.ranges() == ["a": 11..<15, "b": 11..<15])

    var moved = late([comment(at: 1, id: "b")])
    #expect(moved.ranges() == ["b": 2..<6])

    var isFirst = late([comment(at: nil)], stated: [])
    #expect(isFirst.ranges() == ["a": 2..<6])
  }

  @Test
  func `a comment that a late answer adds is there in the drafts before and after`() {
    var state = editing(Self.source, [])
    _ = state.type("xy")
    _ = state.send(.end, [.control, .shift])
    _ = state.send(.backspace)
    state.reconcile(with: document("x" + Self.source, [comment(at: 10)]))
    state.undo()
    #expect(state.source == "xy" + Self.source)
    #expect(state.ranges() == ["a": 11..<15])

    state.edit(at: 0)
    _ = state.send(.delete)
    _ = state.send(.delete)
    #expect(state.source == Self.source)
    #expect(state.ranges() == ["a": 9..<13])
  }

  /// `xy` typed before `tide and tide`, and all of it deleted and put back.
  private func putBack(isPasted: Bool) -> DocumentState {
    var state = editing(Self.source, [])
    _ = state.type("x")
    // The caret moves, so that undo takes back only what is typed next.
    _ = state.send(.right)
    _ = state.send(.left)
    _ = state.type("y")
    _ = state.send(.home, .control)
    _ = state.send(.end, [.control, .shift])
    _ = state.send(.backspace)
    if isPasted {
      state.paste("xy" + Self.source)
    } else {
      state.undo()
    }
    #expect(state.source == "xy" + Self.source)
    return state
  }

  @Test(arguments: [true, false])
  func `a late comment is on words that were deleted and put back since`(isPasted: Bool) {
    var state = putBack(isPasted: isPasted)
    state.reconcile(with: document("x" + Self.source, [comment(at: 1)]))
    // The same word before it is not its own, as it is there whole.
    _ = state.send(.home, .control)
    _ = state.send(.right)
    _ = state.send(.right)
    _ = state.type("tide ")
    #expect(state.ranges() == ["a": 7..<11])
  }

  @Test(arguments: [true, false])
  func `a late comment is there before its words were deleted and put back`(
    isPasted: Bool
  ) {
    var state = putBack(isPasted: isPasted)
    state.reconcile(with: document("xy" + Self.source, [comment(at: 2)]))
    while state.source != "x" + Self.source {
      state.undo()
    }
    _ = state.send(.home, .control)
    _ = state.send(.right)
    _ = state.type("tide ")
    #expect(state.ranges() == ["a": 6..<10])
  }

  @Test
  func `a late comment stays on its words when a text is written again`() {
    var state = editing("tide tid", [], at: 8)
    _ = state.type("e")
    _ = state.send(.home, .control)
    state.select(5)
    _ = state.send(.backspace)
    _ = state.send(.end)
    state.paste(" tide")
    #expect(state.source == "tide tide")
    state.reconcile(with: document("tide tid", [comment(at: 5, quote: "tid")]))
    #expect(state.ranges() == ["a": 0..<3])
  }

  @Test
  func `a late comment is on the word it was given for in every text`() {
    var state = editing("tide tide", [], at: 5)
    for _ in 0..<5 {
      _ = state.send(.backspace)
    }
    _ = state.send(.end)
    state.paste(" tide")
    _ = state.type("xy")
    // The word is the second one, which came first when the other was written again.
    state.reconcile(with: document("tide tidex", [comment(at: 0)]))
    while state.undo().isHandled {}
    #expect(state.source == "tide tide")
    #expect(state.ranges() == ["a": 5..<9])
  }

  @Test
  func `a late comment is not on another word where undo takes its own away`() {
    var state = editing("tide tide!", [], at: 10)
    for _ in 0..<6 {
      _ = state.send(.backspace)
    }
    _ = state.send(.home)
    state.paste("tide ")
    #expect(state.source == "tide tide")
    state.undo()
    #expect(state.source == "tide")
    state.reconcile(with: document("tide tide!", [comment(at: 5)]))
    // The word that is left is the first one, so the second is known when it is back.
    _ = state.send(.end)
    state.paste(" a tide")
    #expect(state.ranges() == ["a": 7..<11])
  }

  @Test
  func `a late comment without a place is on the first words of the answer`() {
    var state = editing(Self.source, [])
    _ = state.type("xtide ")
    state.reconcile(with: document("x" + Self.source, [comment(at: nil)]))
    #expect(state.source == "xtide tide and tide")
    #expect(state.ranges() == ["a": 6..<10])
  }

  @Test
  func `a late comment is on words taken apart and put together since`() {
    var state = editing(Self.source, [], at: 11)
    _ = state.type("x")
    _ = state.send(.home, .control)
    _ = state.type("y")
    for _ in 0..<11 {
      _ = state.send(.right)
    }
    _ = state.send(.delete)
    #expect(state.source == "y" + Self.source)
    state.reconcile(with: document(Self.source, [comment(at: 9)]))
    #expect(state.ranges() == ["a": 10..<14])
  }

  @Test
  func `a comment on words deleted since has lost them when the editing ends`() {
    var state = editing(Self.source, [], at: 13)
    _ = state.type("x")
    state.select(-5)
    _ = state.send(.backspace)
    let passes = state.sourcePasses
    state.reconcile(with: document(Self.source + "x", [comment(at: 9)]))
    #expect(state.sourcePasses == passes)
    #expect(state.ranges().isEmpty)
  }

  // MARK: Texts of the program

  @Test(
    arguments: [
      // The words are there, among one change or several.
      (["a\n\nmy tide\n\nb", "x\n\na\n\nmy tide\n\nb tide"], nil, "tide", 9, false),
      (["a\n\nmy tide\n\nb", "tide\n\na\n\nthis tide is\n\nb"], nil, "tide", 14, false),
      (["a\n\ntide is\n\nb", "a\n\nthe sky\n\ntide is\n\nb"], nil, "tide", 12, false),
      (["a\n\nthe sky\n\ntide is\n\nb", "a\n\ntide is\n\nb"], nil, "tide", 3, false),
      (
        ["a\n\nmy tide\n\nb tide", "x\n\na\n\nmy tide\n\nb tide c"], nil, "tide", 9, false
      ),
      // Characters that share a part.
      (["\u{E9} tide", "\u{E8}\u{1F44D} tide \u{E9}"], nil, "tide", 4, false),
      (["\u{1F44D} tide", "\u{14D} tide"], nil, "tide", 2, false),
      (["\u{65E5} tide", "\u{1F5E5} tide"], nil, "tide", 3, false),
      (["\u{1F44D} tide, tide", "\u{1F44E} tide, tide"], nil, "tide", 3, false),
      // Their paragraph is now two, is elsewhere, or has other lines.
      (
        ["a\n\nmy tide is in\n\nb", "a\n\nmy tide\n\nis in\n\nb c"], nil, "tide", 6, false
      ),
      (["my tide\n\na one", "a one\n\nmy tide"], nil, "tide", 10, false),
      (["my tide\n\na tide", "a tide\n\nmy tide"], nil, "tide", 11, false),
      (["one two\nmy tide is\nin", "one\ntwo my\ntide\nis\nin"], nil, "tide", 11, false),
      (["one two\nmy tide is\nin", "one two my tide is in"], nil, "tide", 11, false),
      // The text was away.
      (["my tide\n\nb", "", "my tide\n\nb"], nil, "tide", 3, false),
      (["a tide\n\nmy tide", "", "a tide\n\nmy tide"], 11, "tide", 11, false),
      // The words come to where the program said they are.
      (["A tide.", "A tide. My tide."], 11, "tide", 11, false),
      // They are gone, and stand elsewhere as before.
      (["a\n\nmy tide\n\nb tide", "a\n\nmy sea\n\nb tide"], nil, "sea", 6, true),
      (["a\n\nmy tide\nb tide", "a\n\nmy sea\nb tide c"], nil, "sea", 6, true),
      (
        ["a\n\nmy tide is\n\nb tide", "a\n\nthe tide\n\nmy sea is\n\nb tide"],
        nil, "the", 3, true
      ),
    ] as [([String], Int?, String, Int, Bool)])
  func `a comment stays with its words in a text of the program`(
    texts: [String], at: Int?, words: String, start: Int, isLost: Bool
  ) {
    var state = DocumentState()
    for text in texts {
      state.reconcile(with: document(text, [comment(at: at)]))
    }
    #expect(state.comments.map(\.range) == [start..<start + words.utf16.count])
    #expect(state.comments.map(\.isLost) == [isLost])
  }

  @Test
  func `a comment whose words were deleted stays in its paragraph as others are written`()
  {
    var state = editing("a\n\ntide is\n\nb", [comment(at: 3)], at: 3)
    state.select(5)
    _ = state.send(.backspace)
    _ = state.escape()
    #expect(state.source == "a\n\nis\n\nb")
    for (text, start) in [
      ("a\n\nis\n\nb\n\nthe tide", 3), ("a\n\nit\n\nis\n\nb\n\nthe tide", 7),
      ("x\n\na\n\nit\n\nis\n\nb", 10),
    ] {
      state.reconcile(with: document(text, [comment(at: 3)]))
      #expect(state.comments.map(\.range) == [start..<start + 2])
      #expect(state.comments.map(\.isLost) == [true])
    }
    state.reconcile(with: document("x\n\na\n\nit\n\ntide is\n\nb", [comment(at: 3)]))
    #expect(state.comments.map(\.range) == [10..<14])
    #expect(state.comments.map(\.isLost) == [false])
  }

  @Test
  func `a place the program does not follow is no place in its next text`() {
    var state = editing("tide b", [comment(at: 0)])
    _ = state.type("tide ")
    _ = state.escape()
    state.reconcile(with: document("tide tide b", [comment(at: 0)]))
    state.reconcile(with: document("tide tide b c", [comment(at: 0)]))
    #expect(state.comments.map(\.range) == [5..<9])
    state.reconcile(with: document("tide tide b c d", [comment(at: 0, id: "b")]))
    #expect(state.comments.map(\.range) == [0..<4])
  }

  @Test
  func `an answer that does not follow the edits leaves the comments on their words`() {
    // Neither place has the word in the answer, nor in the draft.
    var state = late([comment(at: 9, id: "b")])
    #expect(state.ranges() == ["b": 11..<15])
    state = late([comment(at: 7, id: "b")])
    #expect(state.ranges() == ["b": 11..<15])
  }

  @Test
  func `a program that keeps its text can add a comment to the draft that shows`() {
    var state = editing(Self.source, [])
    _ = state.type("xy")
    _ = state.escape()
    state.reconcile(with: document(Self.source, [comment(at: 11)]))
    #expect(state.ranges() == ["a": 11..<15])
  }

  @Test
  func `a comment added with an answer to a forgotten draft is looked for at the end`() {
    var state = editing("", [])
    _ = state.type("tide")
    for _ in 0..<DocumentPlaces.draftLimit + 100 {
      _ = state.type("x")
    }
    // The program never answers, and its text is older than any draft that is known.
    state.reconcile(with: document("", [comment(at: nil)]))
    #expect(state.ranges() == ["a": 0..<4])
  }

  @Test
  func `an edit taken back to a forgotten draft leaves the comments on their words`() {
    var state = editing(at: 13)
    for _ in 0..<DocumentPlaces.draftLimit + 7 {
      _ = state.type("x")
    }
    state.undo()
    #expect(state.source == Self.source)
    #expect(state.ranges() == ["a": 0..<4, "b": 9..<13])
  }

  @Test
  func `the oldest draft known still has its places`() {
    var state = editing(at: 13)
    for _ in 0..<DocumentPlaces.draftLimit + 7 {
      _ = state.type("x")
    }
    // The first draft that is known, seven edits after the first.
    let text = Self.source + "xxxxxxx"
    state.reconcile(with: document(text + "x", [comment(at: 9), Self.both[1]]))
    #expect(state.ranges() == ["a": 9..<13, "b": 9..<13])
  }
}

// MARK: - Search

@Suite
struct DocumentSearchTests {
  @Test
  func `each quote is found at all its places in one pass`() {
    let text = "tide, tides and é tide"
    #expect(
      text.starts(of: ["tide", "", "t", "é", "ebb", "tide"])
        == [[0, 6, 18], [], [0, 6, 18], [16], [], [0, 6, 18]])
    #expect(
      text.starts(of: ["tide", "é"], isFirstEnough: true) == [[0], [16]])
    #expect(text.starts(of: ["tide", "e"], in: 1..<10) == [[6], [3, 9]])
  }

  @Test
  func `a quote is found only as whole characters`() {
    #expect("cafe\u{301} e".starts(of: ["e", "\u{301} e"]) == [[6], []])
    #expect("a\r\nb\n".starts(of: ["\n", "a\r"]) == [[4], []])
    #expect(!"cafe\u{301} e".holds("cafe", at: 0))
    #expect(!"cafe\u{301} e".holds("\u{301} e", at: 4))
    #expect("cafe\u{301} e".holds("cafe\u{301}", at: 0))
    #expect(!"a\r\nb\n".holds("\n", at: 2))
  }
}

// MARK: - Random runs

@Suite(.timeLimit(.minutes(2)))
struct DocumentPlacesRandomTests {
  /// SplitMix64: the same numbers from the same seed on every platform.
  private struct Generator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
      state &+= 0x9E37_79B9_7F4A_7C15
      var mixed = state
      mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
      mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
      return mixed ^ (mixed >> 31)
    }
  }

  /// A text whose every character has a number of its own, which it keeps while it is
  /// there, and the numbers each comment is on.
  private struct Marked {
    private(set) var text: [Character]
    private var numbers: [Int]
    var marks: [String: [Int]] = [:]
    /// What each comment is on.
    private var quotes: [String: String] = [:]

    init(_ text: [Character]) {
      self.text = text
      numbers = Array(text.indices)
    }

    /// Puts `new` in the place of `range`, with the numbers from `first` on.
    mutating func replace(_ range: Range<Int>, with new: String, numberedFrom first: Int)
    {
      text.replaceSubrange(range, with: new)
      numbers.replaceSubrange(range, with: first..<first + new.count)
    }

    /// Where a comment's own characters stand side by side; `nil` when they do not.
    func start(of id: String) -> Int? {
      guard let marks = marks[id], let first = marks.first,
        let start = numbers.firstIndex(of: first), start + marks.count <= numbers.count,
        Array(numbers[start..<start + marks.count]) == marks
      else {
        return nil
      }
      return start
    }

    /// Puts a comment on the characters with these numbers, which are its `quote`.
    mutating func put(_ id: String, on numbers: [Int], of quote: String) {
      marks[id] = numbers
      quotes[id] = quote
    }

    /// Takes the comments along to `next`, which `text` made of this one, and `earlier`
    /// was the last time it was there.
    ///
    /// Words that were whole and still are have only moved. Those that are not take their
    /// place in the same text before. Without marks it is not known where the words are:
    /// they may have been written again, which these numbers do not tell.
    func carried(to next: Self, seen earlier: Self) -> Self {
      var next = next
      for (id, quote) in quotes {
        let wasWhole = start(of: id) != nil
        if wasWhole, next.start(of: id) != nil {
          continue
        }
        if !wasWhole, !places(of: quote).isEmpty {
          next.marks[id] = nil
        } else {
          next.marks[id] = earlier.start(of: id).map {
            next.numbers(from: $0, count: quote.count)
          }
        }
      }
      return next
    }

    /// The numbers of the characters from `start` on.
    func numbers(from start: Int, count: Int) -> [Int] {
      Array(numbers[start..<start + count])
    }

    /// The UTF-16 offset of the character `index`.
    func offset(_ index: Int) -> Int {
      String(text[..<index]).utf16.count
    }

    /// Where `quote` stands, counted in characters.
    func places(of quote: String) -> [Int] {
      let quote = Array(quote)
      return text.indices.filter { text[$0...].starts(with: quote) }
    }
  }

  private static let quotes = ["ab", "a", "bab", "é b"]

  /// Runs a person and a program and compares the places with the marks at the end of each
  /// editing. Answers how many places were compared.
  private func run(seed: UInt64) -> Int {
    var random = Generator(state: seed)
    var stated = "ab é bab a👍b ab"
    var now = Marked(Array(stated))
    /// Each text as it was when it was last there.
    var seen = [stated: now]
    /// The texts that undo and redo go back to, as they were, the nearest last.
    var undone: [Marked] = []
    var done: [Marked] = []
    /// The drafts the program has not looked at.
    var inbox: [String] = []
    var comments: [DocumentMarginComment] = []
    var added = 0
    var compared = 0
    var state = DocumentState()
    state.reconcile(with: document(stated, comments))

    /// Puts a comment on these characters in every text.
    func mark(_ id: String, _ quote: String, _ numbers: [Int]) {
      now.put(id, on: numbers, of: quote)
      for text in seen.keys {
        seen[text, default: now].put(id, on: numbers, of: quote)
      }
      for index in done.indices {
        done[index].put(id, on: numbers, of: quote)
      }
      for index in undone.indices {
        undone[index].put(id, on: numbers, of: quote)
      }
    }

    /// Goes from the present text to the nearest of `texts` that is the document's.
    func goBack(in texts: inout [Marked], leaving left: inout [Marked]) {
      left.append(now)
      while let text = texts.popLast() {
        if String(text.text) == state.source {
          now = text
          return
        }
        left.append(text)
      }
      #expect(Bool(false), "seed \(seed): no text to go back to")
    }

    for step in 0..<300 {
      let at: Comment = "seed \(seed), step \(step)"
      if state.editing == nil {
        let place = Int.random(in: 0...now.text.count, using: &random)
        state.edit(at: now.offset(place))
      }
      guard let selection = selection(in: state) else {
        #expect(Bool(false), at)
        return compared
      }
      let before = state.source
      /// What a key puts in the place of what.
      var edit = (range: selection, new: "")
      var key: TextEditHistoryKey?
      switch Int.random(in: 0..<100, using: &random) {
      case 0..<30:
        edit.new = ["a", "b", " ", "é", "👍"].randomElement(using: &random) ?? "a"
        _ = state.type(edit.new)
      case 30..<38:
        edit.new = ["ab", "bab ", "é b", "a"].randomElement(using: &random) ?? "a"
        state.paste(edit.new)
      case 38..<50:
        if selection.isEmpty {
          edit.range = max(0, selection.lowerBound - 1)..<selection.upperBound
        }
        _ = state.send(.backspace)
      case 50..<58:
        state.select(Int.random(in: -4...4, using: &random))
      case 58..<66:
        _ = state.send(Bool.random(using: &random) ? .left : .right)
      case 66..<76:
        state.undo()
        key = .undo
      case 76..<80:
        _ = state.send(.character("y"), .control)
        key = .redo
      case 80..<94:
        // The program answers a draft, with some left out, or none.
        inbox = Array(inbox.dropFirst(Int.random(in: 0..<3, using: &random)))
        if !inbox.isEmpty, Int.random(in: 0..<4, using: &random) > 0 {
          stated = inbox.removeFirst()
        }
        guard let text = seen[stated] else {
          #expect(Bool(false), at)
          return compared
        }
        // It says where the words are in that one, if it follows them.
        let before = comments
        if Bool.random(using: &random) {
          comments = comments.map { old in
            let start = text.start(of: old.id).map(text.offset)
            return comment(at: start ?? old.at, id: old.id, quote: old.quote)
          }
        }
        let quote = Self.quotes.randomElement(using: &random) ?? "a"
        if let start = text.places(of: quote).randomElement(using: &random) {
          let place = text.offset(start)
          // The same place as in its last answer would be one it did not follow.
          let moved = comments.indices.first {
            comments[$0].quote == quote && before[$0].at != place
              && text.start(of: comments[$0].id).map(text.offset) != place
          }
          if comments.count < 4 {
            added += 1
            comments.append(comment(at: place, id: "\(added)", quote: quote))
            mark("\(added)", quote, text.numbers(from: start, count: quote.count))
          } else if let moved {
            let id = comments[moved].id
            comments[moved] = comment(at: place, id: id, quote: quote)
            mark(id, quote, text.numbers(from: start, count: quote.count))
          } else {
            comments.remove(at: Int.random(in: comments.indices, using: &random))
          }
          comments.shuffle(using: &random)
        }
        state.reconcile(with: document(stated, comments))
      default:
        let ranges = state.ranges()
        (done, undone) = ([], [])
        for comment in comments {
          let range = ranges[comment.id]
          if let start = now.start(of: comment.id) {
            compared += 1
            #expect(range?.lowerBound == now.offset(start), at)
            continue
          }
          // The words were gone, so the marks go where they are back, if they are.
          let places = now.places(of: comment.quote)
          let start = places.first { now.offset($0) == range?.lowerBound }
          #expect((start == nil) == (range == nil), at)
          now.marks[comment.id] = start.map {
            now.numbers(from: $0, count: comment.quote.count)
          }
        }
        seen[state.source] = now
        if stated == state.source {
          // The program has it all, so what was before is forgotten.
          seen = [stated: now]
          inbox = []
        }
      }
      guard state.source != before else {
        continue
      }
      inbox.append(state.source)
      switch key {
      case .undo:
        goBack(in: &done, leaving: &undone)
      case .redo:
        goBack(in: &undone, leaving: &done)
      case nil:
        var next = now
        next.replace(edit.range, with: edit.new, numberedFrom: 100 + 10 * step)
        #expect(String(next.text) == state.source, at)
        if let earlier = seen[state.source] {
          next = now.carried(to: next, seen: earlier)
        }
        done.append(now)
        undone = []
        now = next
      }
      seen[state.source] = now
    }
    return compared
  }

  /// The selected characters, or an empty range at the caret.
  private func selection(in state: DocumentState) -> Range<Int>? {
    state.editing.map { editing in
      let bytes = editing.text.edit.selection
      let start = state.source.index(atUTF8: bytes.lowerBound)
      let end = state.source.index(atUTF8: bytes.upperBound)
      let before = state.source[..<start].count
      return before..<before + state.source[start..<end].count
    }
  }

  @Test(arguments: 1...100)
  func `the places are those of marked characters`(seed: UInt64) {
    #expect(run(seed: seed) > 0)
  }
}
