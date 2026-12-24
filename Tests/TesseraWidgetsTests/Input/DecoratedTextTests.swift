import Testing

@_spi(Kinds) @testable import TesseraWidgets

private func hide(_ from: Int, _ to: Int) -> EditorDecor {
  EditorDecor(from: from, to: to, .hide)
}

@Suite
struct `a text with ranges decor hides` {
  @Test
  func `a text with nothing hidden is drawn as it is given`() {
    let text = DecoratedText("héllo", decorations: [EditorDecor(from: 1, to: 3, .accent)])

    #expect(text.text == "héllo")
    #expect(text.styles == [DecoratedText.Styled(range: 1..<3, tokens: [.accent])])
    // The byte inside the accented letter is after it.
    #expect((0...6).map(text.drawn) == [0, 1, 3, 3, 4, 5, 6])
    #expect((0...6).map(text.source) == Array(0...6))
  }

  @Test
  func `a hidden range is left out, and places cross it`() {
    let text = DecoratedText("!git status", decorations: [hide(0, 1)])

    #expect(text.text == "git status")
    #expect(Array(text.hiddenBytes) == [0..<1])
    #expect([0, 1, 4].map(text.drawn) == [0, 0, 3])
    #expect([0, 3, 10].map(text.source) == [1, 4, 11])
  }

  @Test
  func `hidden ranges that touch or overlap are one`() {
    let text = DecoratedText(
      "abcdefgh", decorations: [hide(4, 6), hide(1, 3), hide(2, 4)])

    #expect(text.text == "agh")
    #expect(Array(text.hiddenBytes) == [1..<6])
    #expect((0...8).map(text.drawn) == [0, 1, 1, 1, 1, 1, 1, 2, 3])
    #expect((0...3).map(text.source) == [0, 6, 7, 8])
  }

  @Test
  func `decor counts UTF-16 units and places count bytes`() {
    // é is one unit and two bytes, 🚀 two units and four bytes.
    let text = DecoratedText(
      "é🚀é!x", decorations: [hide(1, 3), EditorDecor(from: 3, to: 5, .accent)])

    #expect(text.text == "éé!x")
    #expect(Array(text.hiddenBytes) == [2..<6])
    #expect(text.styles == [DecoratedText.Styled(range: 1..<3, tokens: [.accent])])
    #expect([2, 6, 8, 9].map(text.drawn) == [2, 2, 4, 5])
    #expect([2, 4, 5].map(text.source) == [6, 8, 9])
  }

  @Test
  func `a style loses what is hidden of it, and one hidden whole is dropped`() {
    let text = DecoratedText(
      "abcdefgh",
      decorations: [
        EditorDecor(from: 0, to: 4, .accent), EditorDecor(from: 3, to: 5, .strong),
        hide(2, 5),
      ])

    #expect(text.styles == [DecoratedText.Styled(range: 0..<2, tokens: [.accent])])
  }

  @Test
  func
    `a range past the text ends with it, and a range that ends before it starts is none`()
  {
    let text = DecoratedText(
      "abc", decorations: [hide(2, 9), hide(-4, 1), hide(2, 1)])

    #expect(text.text == "b")
    #expect(Array(text.hiddenBytes) == [0..<1, 2..<3])
    #expect(text.source(9) == 3)
  }

  @Test
  func `an offset inside a character of two units is taken as its start`() {
    let text = DecoratedText(
      "a🚀bc", decorations: [hide(0, 2), EditorDecor(from: 3, to: 4, .accent)])

    #expect(text.text == "🚀bc")
    #expect(text.styles == [DecoratedText.Styled(range: 2..<3, tokens: [.accent])])
  }

  @Test
  func `every range of a text agrees with its characters taken one by one`() {
    let characters: [Character] = ["a", "é", "\n", "🚀", "b", "語"]
    let source = String(characters)
    let units = characters.map { String($0).utf16.count }
    let bytes = characters.map { String($0).utf8.count }
    for first in 0...characters.count {
      for end in first...characters.count {
        let text = DecoratedText(
          source,
          decorations: [hide(units[..<first].reduce(0, +), units[..<end].reduce(0, +))])
        let shown = characters.indices.filter { !(first..<end).contains($0) }

        #expect(text.text == String(shown.map { characters[$0] }))
        for place in 0...characters.count {
          let before = shown.filter { $0 < place }.reduce(0) { $0 + bytes[$1] }
          #expect(text.drawn(bytes[..<place].reduce(0, +)) == before)
        }
        for place in 0...shown.count {
          // A place where a range was hidden is after it.
          let next = place < shown.count ? shown[place] : characters.count
          let taken = next == end && first < end ? end : next
          #expect(
            text.source(shown[..<place].reduce(0) { $0 + bytes[$1] })
              == bytes[..<taken].reduce(0, +))
        }
      }
    }
  }
}
