import CustomDump
import Testing

@testable import TesseraTerminalIO

struct UTF16KeyDecoderTests {
  @Test
  func `the two halves of a surrogate pair type one character`() {
    var decoder = UTF16KeyDecoder()

    let first = decoder.bytes(codeUnit: 0xD83D, repeatCount: 1)
    let second = decoder.bytes(codeUnit: 0xDE00, repeatCount: 1)

    expectNoDifference(first, [])
    expectNoDifference(second, [0xF0, 0x9F, 0x98, 0x80])
  }

  @Test
  func `a first half with no second does not swallow the next key`() {
    var decoder = UTF16KeyDecoder()

    _ = decoder.bytes(codeUnit: 0xD83D, repeatCount: 1)
    let key = decoder.bytes(codeUnit: 0x71, repeatCount: 1)
    // The dropped half takes no later second half either.
    let stray = decoder.bytes(codeUnit: 0xDE00, repeatCount: 1)

    expectNoDifference(key, Array("q".utf8))
    expectNoDifference(stray, [])
  }

  @Test
  func `a first half replaces one still waiting`() {
    var decoder = UTF16KeyDecoder()

    _ = decoder.bytes(codeUnit: 0xD840, repeatCount: 1)
    _ = decoder.bytes(codeUnit: 0xD83D, repeatCount: 1)
    let character = decoder.bytes(codeUnit: 0xDE00, repeatCount: 1)

    expectNoDifference(character, Array("😀".utf8))
  }

  @Test
  func `a held key types its character as often as the record says`() {
    var decoder = UTF16KeyDecoder()

    let letters = decoder.bytes(codeUnit: 0xE9, repeatCount: 3)
    _ = decoder.bytes(codeUnit: 0xD83D, repeatCount: 2)
    let emoji = decoder.bytes(codeUnit: 0xDE00, repeatCount: 2)

    expectNoDifference(letters, Array("ééé".utf8))
    expectNoDifference(emoji, Array("😀😀".utf8))
  }
}
