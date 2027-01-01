import Foundation
import Testing

@testable import TesseraTerminalInput

/// Rules that hold for any bytes a terminal sends, checked on bytes nobody chose.
///
/// Each seed makes the same inputs on every run and every platform. To look further than a
/// normal run does, set `TESSERA_RANDOM_SEEDS` to the number of seeds to try.
struct InputParserRandomTests {
  private static let seeds: Range<UInt64> = {
    let setting = ProcessInfo.processInfo.environment["TESSERA_RANDOM_SEEDS"]
    return 0..<(setting.flatMap(UInt64.init) ?? 8)
  }()

  /// The events of `bytes` in one read that ends the input.
  private func events(from bytes: some Sequence<UInt8>) -> [InputEvent] {
    var parser = InputParser()
    return parser.feed(contentsOf: bytes) + parser.flush()
  }

  @Test(arguments: seeds)
  func `events do not depend on how the bytes are split between reads`(seed: UInt64) {
    check(seed: seed) { bytes, random in
      let expected = events(from: bytes)

      var single = InputParser()
      let byByte = bytes.flatMap { single.feed($0) } + single.flush()
      guard byByte == expected else {
        return "a byte at a time gives \(byByte), and one read gives \(expected)"
      }

      let reads = random.reads(of: bytes)
      var split = InputParser()
      let byRead = reads.flatMap { split.feed(contentsOf: $0) } + split.flush()
      guard byRead == expected else {
        return "reads of \(reads.map(\.count)) give \(byRead), and one gives \(expected)"
      }

      // An empty read is idle input, which ends things alike however the bytes came.
      var whole = InputParser()
      var pieces = InputParser()
      for (index, read) in reads.enumerated() {
        let events =
          read.isEmpty ? whole.flushPendingEscape() : whole.feed(contentsOf: read)
        let byPiece =
          read.isEmpty ? pieces.flushPendingEscape() : read.flatMap { pieces.feed($0) }
        guard events == byPiece else {
          return "read \(index), \(hex(read)): \(events), and by byte \(byPiece)"
        }
      }
      return nil
    }
  }

  @Test(arguments: seeds)
  func `a flushed parser reads what follows as a new one does`(seed: UInt64) {
    check(seed: seed) { bytes, random in
      let cut = Int.random(in: 0...bytes.count, using: &random)
      var used = InputParser()
      _ = used.feed(contentsOf: bytes[..<cut])
      _ = used.flush()

      let events = used.feed(contentsOf: bytes[cut...]) + used.flush()
      let expected = self.events(from: bytes[cut...])
      return events == expected
        ? nil : "flushed after \(cut) bytes: \(events), and a new one: \(expected)"
    }
  }

  @Test(arguments: seeds)
  func `unknown input is given back whole, and takes nothing after it along`(
    seed: UInt64
  ) {
    check(seed: seed) { bytes, _ in
      // CAN and SUB cancel a picture reply, and are the bytes that leave no event.
      var rest = bytes.filter { $0 != 0x18 && $0 != 0x1A }[...]
      while !rest.isEmpty {
        let events = events(from: rest)
        guard case .unknown(let run)? = events.first else {
          // What is left after any byte is an input like another.
          rest = rest.dropFirst()
          continue
        }
        guard !run.isEmpty, rest.starts(with: run) else {
          return "\(hex(rest)) gives \(hex(run)) as unknown"
        }
        guard self.events(from: run) == [.unknown(run)] else {
          return "\(hex(run)) parsed again gives \(self.events(from: run))"
        }
        rest = rest.dropFirst(run.count)
        let after = self.events(from: rest)
        guard Array(events.dropFirst()) == after else {
          return "after \(hex(run)) come \(events.dropFirst()), not \(after)"
        }
      }
      return nil
    }
  }

  @Test(arguments: seeds)
  func `whole sequences in a row each give their events`(seed: UInt64) {
    var random = RandomInput(seed: seed)
    for _ in 0..<500 {
      let cases = random.wholeSequences()
      var parser = InputParser()

      let events = parser.feed(contentsOf: cases.flatMap(\.bytes))

      let expected = cases.map(\.event)
      guard events == expected else {
        let input = hex(cases.flatMap(\.bytes))
        Issue.record("\(input) gives \(events), not \(expected)")
        return
      }
    }
  }

  @Test(arguments: seeds)
  func `every character is one key`(seed: UInt64) {
    var random = RandomInput(seed: seed)
    for _ in 0..<500 {
      let characters = (0..<8).map { _ in random.character() }
      var parser = InputParser()

      let events = parser.feed(contentsOf: characters.flatMap(\.utf8))

      let expected = characters.map { InputEvent.key(Key(code: .character($0))) }
      guard events == expected else {
        Issue.record("\(characters) give \(events)")
        return
      }
    }
  }

  /// What a terminal without the Kitty keyboard protocol sends for Alt and a letter such as é.
  @Test(arguments: seeds)
  func `every character beyond ASCII is one key with Alt`(seed: UInt64) {
    var random = RandomInput(seed: seed)
    for _ in 0..<500 {
      let character = random.character(beyondASCII: true)
      var parser = InputParser()

      let events = parser.feed(contentsOf: [0x1B] + Array(character.utf8))

      guard events == [.key(Key(code: .character(character), modifiers: .alt))] else {
        Issue.record("Alt and \(character) give \(events)")
        return
      }
    }
  }

  @Test(arguments: seeds)
  func `an arrow key is reported after any input but an open paste`(seed: UInt64) {
    check(seed: seed) { bytes, _ in
      let up = Array("\u{1B}[A".utf8)
      var parser = InputParser()
      _ = parser.feed(contentsOf: bytes)
      var flushed = parser
      if case .unknown(let run)? = flushed.flush().first, run.starts(with: pasteStart) {
        return nil
      }

      let events = parser.feed(contentsOf: up)
      return events.last == .key(Key(code: .up)) ? nil : "Up gives \(events)"
    }
  }

  @Test(arguments: seeds)
  func `a character is reported after any input but an open paste or picture reply`(
    seed: UInt64
  ) {
    check(seed: seed) { bytes, _ in
      var parser = InputParser()
      _ = parser.feed(contentsOf: bytes)
      var flushed = parser
      if case .unknown(let run)? = flushed.flush().first,
        run.starts(with: pasteStart) || run.starts(with: [0x1B, 0x5F, 0x47])
      {
        return nil
      }

      let events = parser.feed(contentsOf: Array("é".utf8))
      guard case .key(let key)? = events.last, key.code == .character("é") else {
        return "é gives \(events)"
      }
      return nil
    }
  }

  /// The parser gives up a control sequence or a picture reply of 4,096 bytes.
  @Test(arguments: ["\u{1B}[", "\u{1B}_G"], 4_093...4_097)
  func `an arrow key is reported after a sequence near the limit`(
    start: String, count: Int
  ) {
    var parser = InputParser()
    let digits = String(repeating: "1", count: count - start.utf8.count)
    _ = parser.feed(contentsOf: Array((start + digits).utf8))

    let events = parser.feed(contentsOf: Array("\u{1B}[A".utf8))

    #expect(events.last == .key(Key(code: .up)))
  }

  @Test(arguments: seeds)
  func `idle input after a reply's escape leaves it to the next byte`(seed: UInt64) {
    var random = RandomInput(seed: seed)
    for _ in 0..<500 {
      let reply = random.unendedReply()
      let next = random.bytes()
      guard let first = next.first else {
        continue
      }
      var parser = InputParser()
      var events = parser.feed(contentsOf: reply + [0x1B])
      for _ in 0..<Int.random(in: 1...3, using: &random) {
        events += parser.flushPendingEscape()
      }
      let early = events

      events += parser.feed(contentsOf: next) + parser.flush()

      let expected =
        first == 0x5C
        ? self.events(from: reply + [0x1B] + next)
        : [.unknown(reply), .key(Key(code: .escape))] + self.events(from: next)
      guard early.isEmpty, events == expected else {
        Issue.record("\(hex(reply)), idle, then \(hex(next)): \(events)")
        return
      }
    }
  }

  @Test(arguments: seeds)
  func `the scanner leaves a paste and finds the quit key as the parser does`(
    seed: UInt64
  ) {
    check(seed: seed) { bytes, random in
      var parser = InputParser()
      var scanner = QuitKeyScanner()
      var idleReads = 0
      var isStalled = false
      var sinceIdle: [UInt8] = []
      // The byte 0x1C is the same key, and the terminal device acts on that one itself.
      let bytes = bytes.filter { $0 != 0x1C }
      for (index, read) in random.reads(of: bytes).enumerated() {
        // An empty read is idle input, which both take as the end of a lone Escape.
        let events =
          read.isEmpty ? parser.flushPendingEscape() : parser.feed(contentsOf: read)
        let isReported = events.contains(where: isQuitKey)
        let isFound = scanner.scan(read)
        let isPasting = isInPaste(parser)
        var asked = scanner
        guard asked.endPaste() == isPasting else {
          return "read \(index), \(hex(read)): the parser is pasting: \(isPasting)"
        }
        // A stalled paste may never end, so the key is found there although the parser
        // takes it for a part of the paste.
        guard isFound == isReported || (isFound && isStalled) else {
          return "read \(index), \(hex(read)): found \(isFound), reported \(isReported)"
        }
        if read.isEmpty {
          idleReads = self.events(from: sinceIdle).allSatisfy(isControlC) ? idleReads : 0
          idleReads += 1
          sinceIdle = []
        } else {
          sinceIdle += read
        }
        isStalled = isPasting && (isStalled || idleReads >= 40)
      }
      return nil
    }
  }

  @Test(arguments: seeds)
  func `Ctrl-C on its own ends a stalled paste, and nothing else does`(seed: UInt64) {
    var random = RandomInput(seed: seed)
    for _ in 0..<500 {
      var parser = InputParser()
      var scanner = QuitKeyScanner()
      var taken = pasteStart + Array(random.pastedText().utf8)
      var events = parser.feed(contentsOf: taken)
      _ = scanner.scan(taken)
      var input = [hex(taken)]
      // The idle flushes in a row, but for Ctrl-C.
      var idleFlushes = 0
      var isStalled = false
      var interrupt: [UInt8] = []

      for step in 0...8 {
        var window: [UInt8] = []
        var isOther = false
        // The last step, if no other one has ended the paste, must.
        let kind = step == 8 ? 0 : Int.random(in: 0..<8, using: &random)
        switch kind {
        case 0..<3: window = random.interrupt()
        case 3: window = Array("\u{1B}[99;5:3u".utf8)
        case 4: (window, isOther) = (random.notInterrupt(), true)
        default: break
        }
        if step == 8, !isStalled {
          for _ in 0..<40 {
            events += parser.flushPendingEscape()
            _ = scanner.scan([])
          }
        }
        for read in random.pieces(of: window) {
          events += parser.feed(contentsOf: read)
          _ = scanner.scan(read)
        }
        let isEnd = (isStalled || step == 8) && kind < 3
        let idles =
          isEnd
          ? 1 : Int.random(in: 1...(step.isMultiple(of: 2) ? 45 : 8), using: &random)
        input.append("\(hex(window)) and \(idles) idle")
        let early = events
        for _ in 0..<idles {
          events += parser.flushPendingEscape()
          _ = scanner.scan([])
        }
        idleFlushes = (isOther ? 0 : idleFlushes) + idles
        isStalled = isStalled || idleFlushes >= 40
        if isEnd {
          interrupt = window
        } else {
          taken += window
        }

        let expected =
          isEnd ? [InputEvent.unknown(taken)] + self.events(from: interrupt) : []
        var asked = scanner
        let isSkipping = asked.endPaste()
        guard early.isEmpty, events == expected, isSkipping != isEnd else {
          Issue.record(
            "\(input): \(events), and the scanner is pasting: \(isSkipping)")
          return
        }
        if isEnd {
          break
        }
      }
    }
  }
}

private let pasteStart = Array("\u{1B}[200~".utf8)

/// Whether `event` is what the program sees for the key that ``QuitKeyScanner`` looks for.
private func isQuitKey(_ event: InputEvent) -> Bool {
  guard case .key(let reported) = event else {
    return false
  }
  let key = reported.standard
  return key.code == .character("\\") && key.kind != .release
    && key.modifiers.subtracting([.capsLock, .numLock]) == .control
}

/// Whether `parser` has a paste open, which the end of the input would give back.
private func isInPaste(_ parser: InputParser) -> Bool {
  var parser = parser
  guard case .unknown(let run)? = parser.flush().first else {
    return false
  }
  return run.starts(with: pasteStart)
}

private func isControlC(_ event: InputEvent) -> Bool {
  guard case .key(let reported) = event else {
    return false
  }
  let key = reported.standard
  return key.code == .character("c")
    && key.modifiers.subtracting([.capsLock, .numLock]) == .control
}

private func hex(_ bytes: some Sequence<UInt8>) -> String {
  "["
    + bytes.map { "0x" + String($0, radix: 16, uppercase: true) }.joined(separator: ", ")
    + "]"
}

/// Tries `rule` on random inputs, and reports the first that breaks it, made shorter.
///
/// `rule` says what is wrong, or `nil`. It gets a generator that starts the same way each
/// time, so that it makes the same choices for a shorter input.
private func check(
  seed: UInt64,
  sourceLocation: SourceLocation = #_sourceLocation,
  _ rule: ([UInt8], inout RandomInput) -> String?
) {
  var random = RandomInput(seed: seed)
  for _ in 0..<500 {
    let bytes = random.bytes()
    let choices = random.next()
    func problem(with bytes: [UInt8]) -> String? {
      var random = RandomInput(seed: choices)
      return rule(bytes, &random)
    }

    guard problem(with: bytes) != nil else {
      continue
    }
    let short = shortened(bytes) { problem(with: $0) != nil }
    Issue.record(
      "Seed \(seed), input \(hex(short)): \(problem(with: short) ?? "")",
      sourceLocation: sourceLocation)
    return
  }
}

/// Takes out of `bytes` every run, long ones first, that `stillFails` can do without.
private func shortened(
  _ bytes: [UInt8], while stillFails: ([UInt8]) -> Bool
) -> [UInt8] {
  var bytes = bytes
  var length = bytes.count
  while length > 0 {
    var start = 0
    var isShorter = false
    while start < bytes.count {
      var candidate = bytes
      candidate.removeSubrange(start..<min(start + length, bytes.count))
      if stillFails(candidate) {
        bytes = candidate
        isShorter = true
      } else {
        start += length
      }
    }
    // One byte gone can make another one needless, so single bytes go round again.
    if length > 1 || !isShorter {
      length /= 2
    }
  }
  return bytes
}

/// Makes input that gets past the first bytes of a sequence, which uniform bytes seldom do.
private struct RandomInput: RandomNumberGenerator {
  /// Sequences with the one event that each gives.
  private static let sequences: [ParserCase] = [
    csiKeyCases, modifiedCSIKeyCases, ss3KeyCases, tildeKeyCases, modifiedTildeKeyCases,
    focusCSIReportCases, privateModeStatusCases,
    [
      ParserCase("q", .key(Key(code: .character("q")))),
      ParserCase("é", .key(Key(code: .character("é")))),
      ParserCase("你", .key(Key(code: .character("你")))),
      ParserCase("🙂", .key(Key(code: .character("🙂")))),
      ParserCase("\r", .key(Key(code: .enter))),
      ParserCase("\u{1B}x", .key(Key(code: .character("x"), modifiers: .alt))),
      ParserCase("\u{1B}é", .key(Key(code: .character("é"), modifiers: .alt))),
    ],
  ].flatMap(\.self)

  /// Sequences, whole and not, whose events the rules do not need to know.
  private static let others: [[UInt8]] = [
    "\u{1B}[<0;5;3M", "\u{1B}[<35;1;1m", "\u{1B}[?997;1n", "\u{1B}[?62;22c",
    "\u{1B}[?31u", "\u{1B}[92;5u", "\u{1B}[92:124;133:1u", "\u{1B}[1098::92;5u",
    "\u{1B}[92;5:3u", "\u{1B}[97;1;97:98u", "\u{1B}]11;rgb:ffff/0000/8080\u{1B}\\",
    "\u{1B}]4;7;rgba:f/0/8/f\u{7}", "\u{1B}_Gi=31,p=4;OK\u{1B}\\", "\u{1B}[200~",
    "\u{1B}[201~", "\u{1B}[99999999999999999999;5u", "\u{1B}[<0;9223372036854775807;1M",
    "\u{3}", "\u{1B}[99;5u", "\u{1B}]11;rgb:ff\u{1B}", "\u{1B}_Gi=31\u{1B}",
    "\u{1B}]12;rgb:ffff/0000/8080\u{1B}\\", "\u{1B}_Gfoo\u{1B}\\",
  ].map { Array($0.utf8) }

  /// Bytes that start, part or end something.
  private static let markers: [UInt8] = [
    0x00, 0x03, 0x07, 0x18, 0x1B, 0x1C, 0x3A, 0x3B, 0x3C, 0x3F, 0x47, 0x4D, 0x4F,
    0x5B, 0x5C, 0x5D, 0x5F, 0x75, 0x7E, 0x7F, 0x80, 0xC3, 0xE4, 0xF0, 0xFF,
  ]

  /// SplitMix64: the same numbers from the same seed on every platform.
  private var state: UInt64

  init(seed: UInt64) {
    state = seed
  }

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
    return mixed ^ (mixed >> 31)
  }

  private mutating func pick<Element>(_ choices: [Element]) -> Element {
    choices[Int.random(in: choices.indices, using: &self)]
  }

  private mutating func byte() -> UInt8 {
    Bool.random(using: &self) ? pick(Self.markers) : .random(in: 0...0xFF, using: &self)
  }

  private mutating func sequence() -> [UInt8] {
    switch Int.random(in: 0..<8, using: &self) {
    case 0..<3: pick(Self.sequences).bytes
    case 3..<6: pick(Self.others)
    case 6: paste().bytes
    default: controlSequence()
    }
  }

  /// A paste of text that holds sequences and starts of the marker that ends it.
  private mutating func paste() -> ParserCase {
    let text = pastedText()
    return ParserCase("\u{1B}[200~\(text)\u{1B}[201~", .paste(text))
  }

  mutating func pastedText() -> String {
    let pieces = ["a", "é", "\r\n", "\u{1B}", "\u{1B}[20", "\u{1B}[A", "\u{1B}[200~"]
    let text = (0..<Int.random(in: 0...5, using: &self)).map { _ in pick(pieces) }
    return text.joined()
  }

  /// Input that is not Ctrl-C alone: keys, reports, and text that has a Ctrl-C in it.
  mutating func notInterrupt() -> [UInt8] {
    let pieces = [
      "x", "rm\r", "a\u{3}", "\u{3}rm\r", "\u{1B}[<35;1;1M", "\u{1B}[I",
      "\u{1B}[57442;5u", "\u{1B}[100;5u",
    ]
    return Array(pick(pieces).utf8)
  }

  /// Ctrl-C: the byte, or the key as the Kitty keyboard protocol sends it.
  mutating func interrupt() -> [UInt8] {
    let keys = [
      "\u{3}", "\u{3}\u{3}", "\u{1B}[99;5u", "\u{1B}[99;5:2u", "\u{1B}[99;133u",
      "\u{1B}[99;5u\u{1B}[99;5:3u", "\u{1B}[1089::99;5u",
    ]
    return Array(pick(keys).utf8)
  }

  /// A color or picture reply, which may or may not mean something, without its end.
  mutating func unendedReply() -> [UInt8] {
    let isColor = Bool.random(using: &self)
    let body: [Character] = Array(isColor ? "0123456789;:/abcdefrg" : "ipOK=;,012 ")
    var reply = isColor ? "\u{1B}]\(Int.random(in: 0...9, using: &self))" : "\u{1B}_G"
    for _ in 0..<Int.random(in: 0...20, using: &self) {
      reply.append(pick(body))
    }
    return Array(reply.utf8)
  }

  /// A control sequence of numbers that may or may not mean something.
  private mutating func controlSequence() -> [UInt8] {
    var text = "\u{1B}[" + pick(["", "", "<", "?"])
    for _ in 0..<Int.random(in: 0...5, using: &self) {
      switch Int.random(in: 0..<4, using: &self) {
      case 0: break
      case 1: text += String(Int.random(in: 57_340...57_460, using: &self))
      case 2: text += pick(["0", String(Int.max), String(UInt.max)])
      default: text += String(Int.random(in: 0...260, using: &self))
      }
      text += pick([";", ";", ":"])
    }
    text += String(Int.random(in: 0...130, using: &self))
    return Array((text + pick(["M", "m", "u", "~", "A", "c", "n", "$y"])).utf8)
  }

  /// A character of one code point that is not a control.
  mutating func character(beyondASCII: Bool = false) -> Character {
    // Half of them of one or two bytes, which are few among all there are.
    let last: UInt32 = Bool.random(using: &self) ? 0x7FF : 0x10_FFFF
    while true {
      let value = UInt32.random(in: (beyondASCII ? 0xA0 : 0x20)...last, using: &self)
      if !(0x7F..<0xA0).contains(value), let scalar = Unicode.Scalar(value) {
        return Character(scalar)
      }
    }
  }

  mutating func bytes() -> [UInt8] {
    var bytes: [UInt8] = []
    for _ in 0..<Int.random(in: 1...8, using: &self) {
      switch Int.random(in: 0..<64, using: &self) {
      case 0..<20:
        bytes += sequence()
      case 20..<30:
        bytes += sequence().dropLast(Int.random(in: 1...3, using: &self))
      case 30..<45:
        var piece = sequence()
        let place = piece.indices.randomElement(using: &self) ?? 0
        switch Int.random(in: 0..<3, using: &self) {
        case 0: piece.remove(at: place)
        case 1: piece.insert(byte(), at: place)
        default: piece[place] = byte()
        }
        bytes += piece
      case 45..<63:
        bytes.append(byte())
      default:
        // Around the 64 bytes that the parser keeps of a color reply. The other limits are
        // too long to reach here in good time, and have a test of their own.
        bytes += pick([[0x1B, 0x5B], [0x1B, 0x5D], [0x1B, 0x5F, 0x47]])
        bytes += repeatElement(0x31, count: .random(in: 58...66, using: &self))
      }
    }
    return bytes
  }

  /// `bytes` as they could arrive, with empty reads for idle input: one here and there,
  /// and now and then a second's worth or more.
  mutating func reads(of bytes: [UInt8]) -> [[UInt8]] {
    var reads: [[UInt8]] = []
    for piece in pieces(of: bytes) {
      let idle = Int.random(in: 0..<16, using: &self)
      if idle == 0 {
        reads += repeatElement([], count: .random(in: 40...45, using: &self))
      } else if idle < 3 {
        reads.append([])
      }
      reads.append(piece)
    }
    return reads
  }

  /// `bytes` as one read or several, short or long.
  mutating func pieces(of bytes: [UInt8]) -> [[UInt8]] {
    var pieces: [[UInt8]] = []
    var rest = bytes[...]
    while !rest.isEmpty {
      let count = Int.random(in: 1...(Bool.random(using: &self) ? 3 : 256), using: &self)
      pieces.append(Array(rest.prefix(count)))
      rest = rest.dropFirst(count)
    }
    return pieces
  }

  mutating func wholeSequences() -> [ParserCase] {
    (0..<Int.random(in: 1...12, using: &self)).map { _ in
      Int.random(in: 0..<8, using: &self) == 0 ? paste() : pick(Self.sequences)
    }
  }
}
