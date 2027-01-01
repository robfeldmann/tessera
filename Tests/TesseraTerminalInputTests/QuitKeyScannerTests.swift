import CustomDump
import TesseraTerminalInput
import Testing

struct QuitKeyScannerTests {
  @Test(arguments: [
    "\u{1B}[92;5u",
    "\u{1B}[92;5:1u",
    "\u{1B}[92;5:2u",
    // Shifted and base-layout alternates.
    "\u{1B}[92:124;5u",
    "\u{1B}[92::92;5u",
    // A Cyrillic layout, with ъ where US keyboards have the backslash.
    "\u{1B}[1098::92;5u",
    // Caps Lock, Num Lock, and both.
    "\u{1B}[92;69u",
    "\u{1B}[92;133u",
    "\u{1B}[92;197u",
    // Other bytes in the same read.
    "abc\u{1B}[92;5udef",
    "\u{1B}[A\u{1B}[92;5u\u{1B}[B",
    "\u{1B}\u{1B}[92;5u",
    "\u{1B}[12\u{1B}[92;5u",
  ])
  func `control backslash sent as a key is found`(input: String) {
    var scanner = QuitKeyScanner()

    let found = scanner.scan(Array(input.utf8))

    #expect(found)
  }

  @Test(arguments: [
    // Released.
    "\u{1B}[92;5:3u",
    "\u{1B}[92:124;5:3u",
    // With no modifier, Shift, Alt, Control-Shift, Control-Alt, Super.
    "\u{1B}[92u",
    "\u{1B}[92;2u",
    "\u{1B}[92;3u",
    "\u{1B}[92;6u",
    "\u{1B}[92:124;6u",
    "\u{1B}[92;7u",
    "\u{1B}[92;13u",
    // Another key, one in the backslash's place on a layout that types ASCII there.
    "\u{1B}[35:126:92;5u",
    // A Spanish layout has ç there, a letter of its own.
    "\u{1B}[231::92;5u",
    "\u{1B}[99;5u",
    "\u{1B}[124;5u",
    // Its bytes without the sequence they are part of.
    "[92;5u",
    "\u{1B}O[92;5u",
    "\u{1B}[92;5~",
    "\u{1B}[?92;5u",
    "\u{1B}[92;5\u{7}u",
  ])
  func `what is not a control backslash going down is passed over`(input: String) {
    var scanner = QuitKeyScanner()

    let found = scanner.scan(Array(input.utf8))

    #expect(!found)
  }

  @Test(arguments: ["\u{1B}[92;5u", "\u{1B}[92:124;133:1u", "ab\u{1B}[92;5ucd"])
  func `a key split over two reads is found`(input: String) {
    let bytes = Array(input.utf8)
    for split in 1..<bytes.count {
      var scanner = QuitKeyScanner()

      let first = scanner.scan(Array(bytes[..<split]))
      let second = scanner.scan(Array(bytes[split...]))

      #expect(first != second, "split at \(split)")
    }
  }

  @Test
  func `a key that arrives a byte at a time is found`() {
    var scanner = QuitKeyScanner()

    let found = "\u{1B}[92;5u".utf8.map { scanner.scan([$0]) }

    expectNoDifference(found, [false, false, false, false, false, false, true])
  }

  @Test
  func `a bracketed paste that holds the key does not count, however it is split`() {
    let bytes = Array(
      "\u{1B}[200~a\u{1B}[92;5u\u{1B}[201\u{1B}\u{1B}[92;5ub\u{1B}[201~".utf8)
    for split in 1..<bytes.count {
      var scanner = QuitKeyScanner()

      let first = scanner.scan(Array(bytes[..<split]))
      // A paste under way goes on past a wait for more of it.
      let idle = split >= "\u{1B}[200~".utf8.count && scanner.scan([])
      let second = scanner.scan(Array(bytes[split...]))

      #expect(!first && !idle && !second, "split at \(split)")
    }
  }

  @Test
  func `a key that follows a paste is found`() {
    var scanner = QuitKeyScanner()

    let found = [
      Array("\u{1B}[200~".utf8), Array(repeating: UInt8(ascii: "a"), count: 4_096),
      Array("\u{1B}[201~\u{1B}[92;5u".utf8),
    ].map { scanner.scan($0) }

    expectNoDifference(found, [false, false, true])
  }

  /// An empty chunk is 25 ms without input.
  @Test
  func `an unfinished paste stops hiding the key after a second without input`() {
    var scanner = QuitKeyScanner()
    let key = Array("\u{1B}[92;5u".utf8)
    _ = scanner.scan(Array("\u{1B}[200~abc\u{1B}[20".utf8))

    for _ in 0..<39 {
      _ = scanner.scan([])
    }
    let early = scanner.scan(key)
    for _ in 0..<40 {
      _ = scanner.scan([])
    }
    let late = scanner.scan(key)

    #expect(!early)
    #expect(late)
  }

  /// The parser leaves such a paste, so its reader needs no marker to leave it again.
  @Test(arguments: ["\u{3}", "\u{1B}[99;5u"])
  func `a paste cut off that control c ended is none to end`(interrupt: String) {
    var scanner = QuitKeyScanner()
    _ = scanner.scan(Array("\u{1B}[200~abc".utf8))
    for _ in 0..<40 {
      _ = scanner.scan([])
    }
    _ = scanner.scan(Array(interrupt.utf8))
    _ = scanner.scan([])

    let ended = scanner.endPaste()

    #expect(!ended)
  }

  /// Ctrl-C ends a paste only if it stalled, and a new one has not.
  @Test(
    arguments: [
      // The paste that stalled ended, and another began.
      ("\u{1B}[201~\u{1B}[200~", true),
      // Within the paste that stalled, the start of a paste is part of it.
      ("\u{1B}[200~", false),
    ])
  func `a stall lasts until the paste ends`(input: String, isPasting: Bool) {
    var scanner = QuitKeyScanner()
    _ = scanner.scan(Array("\u{1B}[200~abc".utf8))
    for _ in 0..<40 {
      _ = scanner.scan([])
    }
    _ = scanner.scan(Array(input.utf8))
    _ = scanner.scan([])
    _ = scanner.scan([0x03])
    _ = scanner.scan([])

    let ended = scanner.endPaste()

    #expect(ended == isPasting)
  }

  @Test(arguments: 1..<6)
  func `an end marker split by a second without input ends the paste`(count: Int) {
    var scanner = QuitKeyScanner()
    let end = QuitKeyScanner.pasteEnd
    _ = scanner.scan(Array("\u{1B}[200~abc".utf8) + end.prefix(count))
    for _ in 0..<80 {
      _ = scanner.scan([])
    }
    _ = scanner.scan(Array(end.dropFirst(count)))

    let ended = scanner.endPaste()

    #expect(!ended)
  }

  @Test(arguments: [0, 40])
  func `a paste cut off is one to end, once`(idleChunks: Int) {
    var scanner = QuitKeyScanner()
    _ = scanner.scan(Array("\u{1B}[200~abc".utf8))
    for _ in 0..<idleChunks {
      _ = scanner.scan([])
    }

    let ended = [scanner.endPaste(), scanner.endPaste()]
    let found = scanner.scan(Array("\u{1B}[92;5u".utf8))

    expectNoDifference(ended, [true, false])
    #expect(found)
  }

  @Test(arguments: [0, 40])
  func `a paste whose end arrived is none to end`(idleChunks: Int) {
    var scanner = QuitKeyScanner()
    _ = scanner.scan(Array("\u{1B}[200~abc".utf8))
    for _ in 0..<idleChunks {
      _ = scanner.scan([])
    }
    _ = scanner.scan(Array("\u{1B}[201~".utf8))

    let ended = scanner.endPaste()

    #expect(!ended)
  }

  @Test
  func `an escape that nothing followed does not start a sequence`() {
    var scanner = QuitKeyScanner()

    let found = [[0x1B], [], Array("[92;5u".utf8)].map { scanner.scan($0) }

    expectNoDifference(found, [false, false, false])
  }

  /// The parser is what tells the program which keys arrived, so the two must agree on
  /// where a key is one.
  @Test(arguments: [
    "\u{1B}[200~\u{1B}[92;5u\u{1B}[201~",
    "\u{1B}[92;5u",
    "\u{1B}[12\u{1B}[92;5u",
    "\u{1B}]0;x\u{7}\u{1B}[92;5u",
    "\u{1B}P1+r\u{1B}\\\u{1B}[92;5u",
    "\u{1B}_Gi=1;OK\u{1B}\\\u{1B}[92;5u",
    "\u{1B}[<0;3;4M\u{1B}[92;5u",
    "é\u{1B}[92;5u",
  ])
  func `the key is found where the parser reports it`(input: String) {
    var scanner = QuitKeyScanner()
    var parser = InputParser()

    let parsed = parser.feed(contentsOf: Array(input.utf8)).contains { event in
      guard case .key(let key) = event else {
        return false
      }
      return key.code == .character("\\") && key.modifiers == .control
    }

    let found = scanner.scan(Array(input.utf8))

    #expect(found == parsed)
  }
}
