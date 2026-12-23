import TesseraTerminalInput
import Testing

@testable import TesseraHarness

@Test
func `every control byte is the key a scenario's Ctrl names`() throws {
  // Tab, Enter and Escape have bytes of their own in this range or past it.
  for (byte, letter) in zip(UInt8(0x01)..., "abcdefghijklmnopqrstuvwxyz")
  where byte != 0x09 && byte != 0x0D {
    var parser = InputParser()
    #expect(try parser.feed(byte) == [.key(KeyName.parse("Ctrl+\(letter)"))])
  }
  var parser = InputParser()
  #expect(try parser.feed(0x00) == [.key(KeyName.parse("Ctrl+Space"))])
}
