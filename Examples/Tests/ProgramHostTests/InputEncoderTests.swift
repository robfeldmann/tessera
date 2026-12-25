import Tessera
import Testing

@testable import ProgramHost

struct InputEncoderTests {
  @Test(arguments: [
    (Key(code: .character("a")), "a"),
    (Key(code: .character("a"), modifiers: .shift), "A"),
    (Key(code: .character("a"), modifiers: .control), "\u{1}"),
    (Key(code: .character("a"), modifiers: .alt), "\u{1B}a"),
    (Key(code: .enter), "\r"),
    (Key(code: .escape), "\u{1B}"),
    (Key(code: .tab, modifiers: .shift), "\u{1B}[Z"),
    (Key(code: .up), "\u{1B}[A"),
    (Key(code: .left, modifiers: .control), "\u{1B}[1;5D"),
    (Key(code: .delete), "\u{1B}[3~"),
    (Key(code: .function(1)), "\u{1B}OP"),
  ])
  func `a program that asked for nothing gets the keys every terminal sends`(
    key: Key, bytes: String
  ) {
    #expect(InputEncoder.bytes(for: key, flags: []) == Array(bytes.utf8))
  }

  @Test(arguments: [
    (Key(code: .character("a")), "a"),
    (Key(code: .character("A"), modifiers: .shift), "A"),
    (Key(code: .character("c"), modifiers: .control), "\u{1B}[99;5u"),
    (Key(code: .enter), "\r"),
    (Key(code: .enter, modifiers: .shift), "\u{1B}[13;2u"),
    (Key(code: .escape), "\u{1B}[27u"),
  ])
  func `a program that asked for no ambiguity gets escape codes where keys were alike`(
    key: Key, bytes: String
  ) {
    #expect(InputEncoder.bytes(for: key, flags: .disambiguate) == Array(bytes.utf8))
  }

  @Test
  func `a release sends nothing`() {
    #expect(InputEncoder.bytes(for: Key(code: .enter, kind: .release), flags: []).isEmpty)
  }

  @Test
  func `a paste cannot end its own brackets`() {
    #expect(
      InputEncoder.paste("a\u{1B}[201~\nb", bracketed: true)
        == Array("\u{1B}[200~a\nb\u{1B}[201~".utf8))
    #expect(
      InputEncoder.paste("a\u{1B}[20\u{1B}[201~1~b", bracketed: true)
        == Array("\u{1B}[200~ab\u{1B}[201~".utf8))
    #expect(
      InputEncoder.paste("a\u{1B}[201~\u{301}", bracketed: true)
        == Array("\u{1B}[200~a\u{301}\u{1B}[201~".utf8))
    #expect(InputEncoder.paste("a\nb", bracketed: false) == Array("a\rb".utf8))
  }
}
