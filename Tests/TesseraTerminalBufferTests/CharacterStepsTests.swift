import CustomDump
import Testing

@testable import TesseraTerminalBuffer

struct CharacterStepsTests {
  @Test(arguments: [
    "", "plain text", "e\u{301}a", "a\u{200D}b", "1\u{FE0F}\u{20E3}", "a\r\nb\nc\r",
    "\t\u{7F}x",
    "né ✓ 👩‍👩‍👧 界 end", "\u{301}a", "a\u{1F3FD}", "🇫🇷🇩🇪x",
  ])
  func `the steps through a string are its characters`(string: String) {
    let steps = Array(CharacterSteps(string))

    expectNoDifference(
      steps.map { String(string[$0.range]) }, string.map { String($0) })
    for step in steps {
      if let ascii = step.ascii {
        expectNoDifference(String(string[step.range]), String(Unicode.Scalar(ascii)))
      }
    }
  }

  @Test
  func `a cell stores the same for a plain character as for any other`() {
    for value in UInt8(0)..<0x80 {
      let string = String(Unicode.Scalar(value))
      let steps = Array(CharacterSteps(string))
      let stored = string.storedGrapheme(at: steps[0])

      expectNoDifference(
        stored?.grapheme, storedCellWidth(of: string).map { _ in string })
      expectNoDifference(stored?.width, storedCellWidth(of: string))
    }
  }
}
