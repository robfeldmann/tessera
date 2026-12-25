import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraCore
@_spi(Kinds) @testable import TesseraWidgets

private func comment(at place: Int?, id: String = "a", quote: String = "tide")
  -> DocMarginComment
{
  DocMarginComment(id: id, quote: quote, at: place, note: "")
}

private func doc(_ source: String, _ comments: [DocMarginComment]) -> Doc {
  Doc(source).edit().comment().comments(comments)
}

extension DocState {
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

  /// Where each comment is once the editing has ended, by its id.
  fileprivate mutating func ranges() -> [String: Range<Int>] {
    _ = escape()
    return Dictionary(uniqueKeysWithValues: comments.map { ($0.comment.id, $0.range) })
  }
}

// MARK: - Words that come back

@Suite
struct DocPlacesTests {
  private static let source = "tide and tide"
  private static let both = [comment(at: 0), comment(at: 9, id: "b")]

  private func editing(
    _ source: String = source, _ comments: [DocMarginComment] = both, at place: Int = 0
  ) -> DocState {
    var state = DocState()
    state.reconcile(with: doc(source, comments))
    state.edit(at: place)
    return state
  }

  @Test(arguments: [[both[0]], [both[1]], both], [0, 2, 9])
  func `a deletion taken back puts each comment on its own words`(
    comments: [DocMarginComment], from place: Int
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
  func `words that lack their first letter are those with their last one`() {
    var state = editing(at: 9)
    state.select(1)
    state.paste("tide t")
    #expect(state.source == "tide and tide tide")
    #expect(state.ranges() == ["a": 0..<4, "b": 14..<18])
  }

  @Test
  func `a comment whose words are gone is where the program says`() {
    var state = editing("tide and tide tide", [comment(at: 9)], at: 9)
    state.select(5)
    _ = state.send(.backspace)
    #expect(state.source == Self.source)
    #expect(state.ranges() == ["a": 9..<13])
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
    state.reconcile(with: doc(Self.source, [comment(at: 9), Self.both[1]]))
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
    _ comments: [DocMarginComment], stated: [DocMarginComment] = [both[1]]
  )
    -> DocState
  {
    var state = editing(Self.source, stated)
    _ = state.type("xy")
    state.reconcile(with: doc("x" + Self.source, comments))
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
    state.reconcile(with: doc("x" + Self.source, answered))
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
    state.reconcile(with: doc("x" + Self.source, [comment(at: 10)]))
    state.undo()
    #expect(state.source == "xy" + Self.source)
    #expect(state.ranges() == ["a": 11..<15])

    state.edit(at: 0)
    _ = state.send(.delete)
    _ = state.send(.delete)
    #expect(state.source == Self.source)
    #expect(state.ranges() == ["a": 9..<13])
  }

  @Test
  func `a late comment without a place is on the first words of the answer`() {
    var state = editing(Self.source, [])
    _ = state.type("xtide ")
    state.reconcile(with: doc("x" + Self.source, [comment(at: nil)]))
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
    state.reconcile(with: doc(Self.source, [comment(at: 9)]))
    #expect(state.ranges() == ["a": 10..<14])
  }

  @Test
  func `a comment on words deleted since is looked for when the editing ends`() {
    var state = editing(Self.source, [], at: 13)
    _ = state.type("x")
    state.select(-5)
    _ = state.send(.backspace)
    let passes = state.sourcePasses
    state.reconcile(with: doc(Self.source + "x", [comment(at: 9)]))
    #expect(state.sourcePasses == passes)
    #expect(state.ranges() == ["a": 0..<4])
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
    state.reconcile(with: doc(Self.source, [comment(at: 11)]))
    #expect(state.ranges() == ["a": 11..<15])
  }

  @Test
  func `a comment added with an answer to a forgotten draft is looked for at the end`() {
    var state = editing("", [])
    _ = state.type("tide")
    for _ in 0..<DocPlaces.draftLimit + 100 {
      _ = state.type("x")
    }
    // The program never answers, and its text is older than any draft that is known.
    state.reconcile(with: doc("", [comment(at: nil)]))
    #expect(state.ranges() == ["a": 0..<4])
  }

  @Test
  func `the oldest draft known still has its places`() {
    var state = editing(at: 13)
    for _ in 0..<DocPlaces.draftLimit + 7 {
      _ = state.type("x")
    }
    // The first draft that is known, seven edits after the first.
    let text = Self.source + "xxxxxxx"
    state.reconcile(with: doc(text + "x", [comment(at: 9), Self.both[1]]))
    #expect(state.ranges() == ["a": 9..<13, "b": 9..<13])
  }
}

// MARK: - Search

@Suite
struct DocSearchTests {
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
  }
}

// MARK: - Random runs

@Suite(.timeLimit(.minutes(2)))
struct DocPlacesRandomTests {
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
    /// The drafts the program has not looked at.
    var inbox: [String] = []
    var comments: [DocMarginComment] = []
    var added = 0
    var compared = 0
    var state = DocState()
    state.reconcile(with: doc(stated, comments))

    /// Puts a comment on these characters in every text.
    func mark(_ id: String, _ numbers: [Int]) {
      now.marks[id] = numbers
      for text in seen.keys {
        seen[text]?.marks[id] = numbers
      }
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
        #expect(seen[state.source] != nil, at)
      case 76..<80:
        _ = state.send(.character("y"), .control)
        #expect(seen[state.source] != nil, at)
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
            mark("\(added)", text.numbers(from: start, count: quote.count))
          } else if let moved {
            let id = comments[moved].id
            comments[moved] = comment(at: place, id: id, quote: quote)
            mark(id, text.numbers(from: start, count: quote.count))
          } else {
            comments.remove(at: Int.random(in: comments.indices, using: &random))
          }
          comments.shuffle(using: &random)
        }
        state.reconcile(with: doc(stated, comments))
      default:
        let ranges = state.ranges()
        for comment in comments {
          let range = ranges[comment.id]
          if let start = now.start(of: comment.id) {
            compared += 1
            #expect(range?.lowerBound == now.offset(start), at)
            continue
          }
          // The words were gone, so the marks go where the document found the quote.
          let places = now.places(of: comment.quote)
          let start = places.first { now.offset($0) == range?.lowerBound }
          #expect((start == nil) == places.isEmpty, at)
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
      if let earlier = seen[state.source] {
        now = earlier
      } else {
        now.replace(edit.range, with: edit.new, numberedFrom: 100 + 10 * step)
        #expect(String(now.text) == state.source, at)
        seen[state.source] = now
      }
    }
    return compared
  }

  /// The selected characters, or an empty range at the caret.
  private func selection(in state: DocState) -> Range<Int>? {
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
