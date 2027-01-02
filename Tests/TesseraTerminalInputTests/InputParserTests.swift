import CustomDump
import Foundation
import InlineSnapshotTesting
import SnapshotTesting
import TesseraTerminalCore
import Testing

@testable import TesseraTerminalInput

struct ParserCase: Sendable {
  var bytes: [UInt8]
  var event: InputEvent

  init(_ string: String, _ event: InputEvent) {
    self.bytes = Array(string.utf8)
    self.event = event
  }

  init(bytes: [UInt8], _ event: InputEvent) {
    self.bytes = bytes
    self.event = event
  }
}

struct MouseReportCase: Sendable {
  var bytes: [UInt8]
  var event: MouseEvent

  init(_ string: String, _ event: MouseEvent) {
    self.bytes = Array(string.utf8)
    self.event = event
  }
}

let csiKeyCases: [ParserCase] = [
  ParserCase("\u{1B}[A", .key(Key(code: .up))),
  ParserCase("\u{1B}[B", .key(Key(code: .down))),
  ParserCase("\u{1B}[C", .key(Key(code: .right))),
  ParserCase("\u{1B}[D", .key(Key(code: .left))),
  ParserCase("\u{1B}[H", .key(Key(code: .home))),
  ParserCase("\u{1B}[F", .key(Key(code: .end))),
  ParserCase("\u{1B}[P", .key(Key(code: .function(1)))),
  ParserCase("\u{1B}[Q", .key(Key(code: .function(2)))),
  ParserCase("\u{1B}[S", .key(Key(code: .function(4)))),
  ParserCase("\u{1B}[1P", .key(Key(code: .function(1)))),
  ParserCase("\u{1B}[1Q", .key(Key(code: .function(2)))),
  ParserCase("\u{1B}[1S", .key(Key(code: .function(4)))),
  ParserCase("\u{1B}[Z", .key(Key(code: .tab, modifiers: .shift))),
]

let modifiedCSIKeyCases: [ParserCase] = [
  ParserCase("\u{1B}[1;2A", .key(Key(code: .up, modifiers: .shift))),
  ParserCase("\u{1B}[1;3A", .key(Key(code: .up, modifiers: .alt))),
  ParserCase("\u{1B}[1;4A", .key(Key(code: .up, modifiers: [.shift, .alt]))),
  ParserCase("\u{1B}[1;5A", .key(Key(code: .up, modifiers: .control))),
  ParserCase("\u{1B}[1;6A", .key(Key(code: .up, modifiers: [.shift, .control]))),
  ParserCase("\u{1B}[1;7A", .key(Key(code: .up, modifiers: [.alt, .control]))),
  ParserCase("\u{1B}[1;8A", .key(Key(code: .up, modifiers: [.shift, .alt, .control]))),
  ParserCase("\u{1B}[1;5B", .key(Key(code: .down, modifiers: .control))),
  ParserCase("\u{1B}[1;5C", .key(Key(code: .right, modifiers: .control))),
  ParserCase("\u{1B}[1;5D", .key(Key(code: .left, modifiers: .control))),
  ParserCase("\u{1B}[1;5H", .key(Key(code: .home, modifiers: .control))),
  ParserCase("\u{1B}[1;5F", .key(Key(code: .end, modifiers: .control))),
  ParserCase("\u{1B}[1;5P", .key(Key(code: .function(1), modifiers: .control))),
  ParserCase("\u{1B}[1;5Q", .key(Key(code: .function(2), modifiers: .control))),
  ParserCase("\u{1B}[1;5S", .key(Key(code: .function(4), modifiers: .control))),
]

let ss3KeyCases: [ParserCase] = [
  ParserCase("\u{1B}OA", .key(Key(code: .up))),
  ParserCase("\u{1B}OB", .key(Key(code: .down))),
  ParserCase("\u{1B}OC", .key(Key(code: .right))),
  ParserCase("\u{1B}OD", .key(Key(code: .left))),
  ParserCase("\u{1B}OP", .key(Key(code: .function(1)))),
  ParserCase("\u{1B}OQ", .key(Key(code: .function(2)))),
  ParserCase("\u{1B}OR", .key(Key(code: .function(3)))),
  ParserCase("\u{1B}OS", .key(Key(code: .function(4)))),
]

let tildeKeyCases: [ParserCase] = [
  ParserCase("\u{1B}[1~", .key(Key(code: .home))),
  ParserCase("\u{1B}[2~", .key(Key(code: .insert))),
  ParserCase("\u{1B}[3~", .key(Key(code: .delete))),
  ParserCase("\u{1B}[4~", .key(Key(code: .end))),
  ParserCase("\u{1B}[5~", .key(Key(code: .pageUp))),
  ParserCase("\u{1B}[6~", .key(Key(code: .pageDown))),
  ParserCase("\u{1B}[7~", .key(Key(code: .home))),
  ParserCase("\u{1B}[8~", .key(Key(code: .end))),
  ParserCase("\u{1B}[11~", .key(Key(code: .function(1)))),
  ParserCase("\u{1B}[12~", .key(Key(code: .function(2)))),
  ParserCase("\u{1B}[13~", .key(Key(code: .function(3)))),
  ParserCase("\u{1B}[14~", .key(Key(code: .function(4)))),
  ParserCase("\u{1B}[15~", .key(Key(code: .function(5)))),
  ParserCase("\u{1B}[17~", .key(Key(code: .function(6)))),
  ParserCase("\u{1B}[18~", .key(Key(code: .function(7)))),
  ParserCase("\u{1B}[19~", .key(Key(code: .function(8)))),
  ParserCase("\u{1B}[20~", .key(Key(code: .function(9)))),
  ParserCase("\u{1B}[21~", .key(Key(code: .function(10)))),
  ParserCase("\u{1B}[23~", .key(Key(code: .function(11)))),
  ParserCase("\u{1B}[24~", .key(Key(code: .function(12)))),
]

let modifiedTildeKeyCases: [ParserCase] = [
  ParserCase("\u{1B}[3;2~", .key(Key(code: .delete, modifiers: .shift))),
  ParserCase("\u{1B}[3;3~", .key(Key(code: .delete, modifiers: .alt))),
  ParserCase("\u{1B}[3;4~", .key(Key(code: .delete, modifiers: [.shift, .alt]))),
  ParserCase("\u{1B}[3;5~", .key(Key(code: .delete, modifiers: .control))),
  ParserCase("\u{1B}[3;6~", .key(Key(code: .delete, modifiers: [.shift, .control]))),
  ParserCase("\u{1B}[3;7~", .key(Key(code: .delete, modifiers: [.alt, .control]))),
  ParserCase(
    "\u{1B}[3;8~", .key(Key(code: .delete, modifiers: [.shift, .alt, .control]))),
  ParserCase("\u{1B}[5;5~", .key(Key(code: .pageUp, modifiers: .control))),
  ParserCase("\u{1B}[6;5~", .key(Key(code: .pageDown, modifiers: .control))),
  ParserCase("\u{1B}[11;5~", .key(Key(code: .function(1), modifiers: .control))),
]

let focusCSIReportCases: [ParserCase] = [
  ParserCase("\u{1B}[I", .focusGained),
  ParserCase("\u{1B}[O", .focusLost),
]

let byteSplitReportCases: [ParserCase] = [
  ParserCase(
    "\u{1B}[?1;2c",
    .primaryDeviceAttributes([1, 2])
  ),
  ParserCase(
    "\u{1B}[?5u",
    .kittyKeyboardEnhancementFlags(5)
  ),
  ParserCase(
    "\u{1B}[?2004;1$y",
    .privateModeStatus(PrivateModeStatus(mode: 2_004, state: .set))
  ),
  ParserCase(
    "\u{1B}[<0;5;3M",
    .mouse(
      MouseEvent(kind: .press(.left), position: TerminalPosition(column: 4, row: 2))
    )
  ),
  ParserCase(
    "\u{1B}[<35;6;4M",
    .mouse(MouseEvent(kind: .move, position: TerminalPosition(column: 5, row: 3)))
  ),
  ParserCase(
    "\u{1B}[107;17:2u",
    .key(Key(code: .character("k"), modifiers: .hyper, kind: .repeat))
  ),
  ParserCase(
    bytes: kittyGraphicsAPC("i=1;OK"),
    .kittyGraphicsResponse(
      KittyGraphicsResponse(id: KittyImageID(rawValue: 1), message: "OK")
    )
  ),
]

let malformedFocusCSIReportCases: [ParserCase] = [
  ParserCase("\u{1B}[1I", .unknown([0x1B, 0x5B, 0x31, 0x49])),
  ParserCase("\u{1B}[1O", .unknown([0x1B, 0x5B, 0x31, 0x4F])),
]

let malformedPrimaryDeviceAttributeCases: [ParserCase] = [
  ParserCase(
    "\u{1B}[c",
    .unknown(Array("\u{1B}[c".utf8))
  ),
  ParserCase(
    "\u{1B}[1;2c",
    .unknown(Array("\u{1B}[1;2c".utf8))
  ),
  ParserCase(
    "\u{1B}[?c",
    .unknown(Array("\u{1B}[?c".utf8))
  ),
  ParserCase(
    "\u{1B}[?1;c",
    .unknown(Array("\u{1B}[?1;c".utf8))
  ),
]

let kittyKeyboardEnhancementFlagCases: [ParserCase] = [
  ParserCase("\u{1B}[?0u", .kittyKeyboardEnhancementFlags(0)),
  ParserCase("\u{1B}[?5u", .kittyKeyboardEnhancementFlags(5)),
  ParserCase("\u{1B}[?127u", .kittyKeyboardEnhancementFlags(127)),
]

let malformedKittyKeyboardEnhancementFlagCases: [ParserCase] = [
  ParserCase(
    "\u{1B}[?u",
    .unknown(Array("\u{1B}[?u".utf8))
  ),
  ParserCase(
    "\u{1B}[?-1u",
    .unknown(Array("\u{1B}[?-1u".utf8))
  ),
  ParserCase(
    "\u{1B}[?1;2u",
    .unknown(Array("\u{1B}[?1;2u".utf8))
  ),
]

let privateModeStatusCases: [ParserCase] = [
  ParserCase(
    "\u{1B}[?2004;0$y",
    .privateModeStatus(PrivateModeStatus(mode: 2_004, state: .notRecognized))
  ),
  ParserCase(
    "\u{1B}[?1004;1$y",
    .privateModeStatus(PrivateModeStatus(mode: 1_004, state: .set))
  ),
  ParserCase(
    "\u{1B}[?1000;2$y",
    .privateModeStatus(PrivateModeStatus(mode: 1_000, state: .reset))
  ),
  ParserCase(
    "\u{1B}[?1002;3$y",
    .privateModeStatus(PrivateModeStatus(mode: 1_002, state: .permanentlySet))
  ),
  ParserCase(
    "\u{1B}[?1003;4$y",
    .privateModeStatus(PrivateModeStatus(mode: 1_003, state: .permanentlyReset))
  ),
  ParserCase(
    "\u{1B}[?1006;1$y",
    .privateModeStatus(PrivateModeStatus(mode: 1_006, state: .set))
  ),
  ParserCase(
    "\u{1B}[?2026;2$y",
    .privateModeStatus(PrivateModeStatus(mode: 2_026, state: .reset))
  ),
]

let malformedPrivateModeStatusCases: [ParserCase] = [
  ParserCase(
    "\u{1B}[?2004$y",
    .unknown(Array("\u{1B}[?2004$y".utf8))
  ),
  ParserCase(
    "\u{1B}[2004;1$y",
    .unknown(Array("\u{1B}[2004;1$y".utf8))
  ),
  ParserCase(
    "\u{1B}[?2004;5$y",
    .unknown(Array("\u{1B}[?2004;5$y".utf8))
  ),
  ParserCase(
    "\u{1B}[?;1$y",
    .unknown(Array("\u{1B}[?;1$y".utf8))
  ),
]

let mouseReportCases: [MouseReportCase] = [
  MouseReportCase(
    "\u{1B}[<0;12;34M",
    MouseEvent(kind: .press(.left), position: TerminalPosition(column: 11, row: 33))
  ),
  MouseReportCase(
    "\u{1B}[<1;2;3M",
    MouseEvent(kind: .press(.middle), position: TerminalPosition(column: 1, row: 2))
  ),
  MouseReportCase(
    "\u{1B}[<2;2;3M",
    MouseEvent(kind: .press(.right), position: TerminalPosition(column: 1, row: 2))
  ),
  MouseReportCase(
    "\u{1B}[<0;4;5m",
    MouseEvent(kind: .release(.left), position: TerminalPosition(column: 3, row: 4))
  ),
  MouseReportCase(
    "\u{1B}[<1;4;5m",
    MouseEvent(kind: .release(.middle), position: TerminalPosition(column: 3, row: 4))
  ),
  MouseReportCase(
    "\u{1B}[<2;4;5m",
    MouseEvent(kind: .release(.right), position: TerminalPosition(column: 3, row: 4))
  ),
  MouseReportCase(
    "\u{1B}[<3;4;5m",
    MouseEvent(kind: .release(nil), position: TerminalPosition(column: 3, row: 4))
  ),
  MouseReportCase(
    "\u{1B}[<32;8;9M",
    MouseEvent(kind: .drag(.left), position: TerminalPosition(column: 7, row: 8))
  ),
  MouseReportCase(
    "\u{1B}[<33;8;9M",
    MouseEvent(kind: .drag(.middle), position: TerminalPosition(column: 7, row: 8))
  ),
  MouseReportCase(
    "\u{1B}[<34;8;9M",
    MouseEvent(kind: .drag(.right), position: TerminalPosition(column: 7, row: 8))
  ),
  MouseReportCase(
    "\u{1B}[<35;10;11M",
    MouseEvent(kind: .move, position: TerminalPosition(column: 9, row: 10))
  ),
  MouseReportCase(
    "\u{1B}[<64;6;7M",
    MouseEvent(kind: .scroll(.up), position: TerminalPosition(column: 5, row: 6))
  ),
  MouseReportCase(
    "\u{1B}[<65;6;7M",
    MouseEvent(kind: .scroll(.down), position: TerminalPosition(column: 5, row: 6))
  ),
  MouseReportCase(
    "\u{1B}[<66;6;7M",
    MouseEvent(kind: .scroll(.left), position: TerminalPosition(column: 5, row: 6))
  ),
  MouseReportCase(
    "\u{1B}[<67;6;7M",
    MouseEvent(kind: .scroll(.right), position: TerminalPosition(column: 5, row: 6))
  ),
  MouseReportCase(
    "\u{1B}[<4;2;3M",
    MouseEvent(
      kind: .press(.left),
      position: TerminalPosition(column: 1, row: 2),
      modifiers: .shift
    )
  ),
  MouseReportCase(
    "\u{1B}[<8;2;3M",
    MouseEvent(
      kind: .press(.left),
      position: TerminalPosition(column: 1, row: 2),
      modifiers: .alt
    )
  ),
  MouseReportCase(
    "\u{1B}[<16;2;3M",
    MouseEvent(
      kind: .press(.left),
      position: TerminalPosition(column: 1, row: 2),
      modifiers: .control
    )
  ),
  MouseReportCase(
    "\u{1B}[<63;2;3M",
    MouseEvent(
      kind: .move,
      position: TerminalPosition(column: 1, row: 2),
      modifiers: [.shift, .alt, .control]
    )
  ),
]

let malformedMouseReportCases: [ParserCase] = [
  ParserCase(
    "\u{1B}[<0;0;1M",
    .unknown([0x1B, 0x5B, 0x3C, 0x30, 0x3B, 0x30, 0x3B, 0x31, 0x4D])
  ),
  ParserCase(
    "\u{1B}[<0;1;0M",
    .unknown([0x1B, 0x5B, 0x3C, 0x30, 0x3B, 0x31, 0x3B, 0x30, 0x4D])
  ),
  ParserCase(
    "\u{1B}[<128;1;1M",
    .unknown([
      0x1B, 0x5B, 0x3C, 0x31, 0x32, 0x38, 0x3B, 0x31, 0x3B, 0x31, 0x4D,
    ])
  ),
  ParserCase(
    "\u{1B}[<0;1M",
    .unknown([0x1B, 0x5B, 0x3C, 0x30, 0x3B, 0x31, 0x4D])
  ),
  ParserCase(
    "\u{1B}[<;1;1M",
    .unknown([0x1B, 0x5B, 0x3C, 0x3B, 0x31, 0x3B, 0x31, 0x4D])
  ),
]

let malformedKittyGraphicsAPCCases: [ParserCase] = [
  ParserCase(
    bytes: kittyGraphicsAPC("i=7OK"),
    .unknown(kittyGraphicsAPC("i=7OK"))
  ),
  ParserCase(
    bytes: kittyGraphicsAPC("i=not-a-number;OK"),
    .unknown(kittyGraphicsAPC("i=not-a-number;OK"))
  ),
]

@Test
func `parser maps q to a character key`() {
  #expect(InputParser.parse(0x71) == .key(Key(code: .character("q"))))
}

@Test
func `parser maps printable ascii bytes to character keys`() {
  var parser = InputParser()

  #expect(parser.feed(0x20) == [.key(Key(code: .character(" ")))])
  #expect(parser.feed(0x41) == [.key(Key(code: .character("A")))])
  #expect(parser.feed(0x7E) == [.key(Key(code: .character("~")))])
}

@Test
func `parser maps control bytes to key codes`() {
  var parser = InputParser()

  #expect(parser.feed(0x00) == [.key(Key(code: .character(" "), modifiers: .control))])
  #expect(parser.feed(0x01) == [.key(Key(code: .character("a"), modifiers: .control))])
  #expect(parser.feed(0x08) == [.key(Key(code: .character("h"), modifiers: .control))])
  #expect(parser.feed(0x0A) == [.key(Key(code: .character("j"), modifiers: .control))])
  #expect(parser.feed(0x1A) == [.key(Key(code: .character("z"), modifiers: .control))])
  #expect(parser.feed(0x1C) == [.key(Key(code: .character("\\"), modifiers: .control))])
  #expect(parser.feed(0x1D) == [.key(Key(code: .character("]"), modifiers: .control))])
  #expect(parser.feed(0x1E) == [.key(Key(code: .character("^"), modifiers: .control))])
  #expect(parser.feed(0x1F) == [.key(Key(code: .character("_"), modifiers: .control))])
}

@Test
func `parser maps tab enter and backspace controls to key codes`() {
  var parser = InputParser()

  #expect(parser.feed(0x09) == [.key(Key(code: .tab))])
  #expect(parser.feed(0x0D) == [.key(Key(code: .enter))])
  #expect(parser.feed(0x7F) == [.key(Key(code: .backspace))])
}

@Test
func `parser emits unknown for unsupported control and non ascii bytes`() {
  var parser = InputParser()

  #expect(parser.feed(0x80) == [.unknown([0x80])])
  #expect(parser.feed(0xFF) == [.unknown([0xFF])])
}

@Test
func `parser flushes bare escape as escape key`() {
  var parser = InputParser()

  #expect(parser.feed(0x1B).isEmpty)
  #expect(parser.flush() == [.key(Key(code: .escape))])
  #expect(parser.flush().isEmpty)
}

@Test
func `parser maps escape followed by printable character to alt key`() {
  var parser = InputParser()

  #expect(parser.feed(0x1B).isEmpty)
  #expect(parser.feed(0x61) == [.key(Key(code: .character("a"), modifiers: .alt))])
}

@Test(arguments: ["é" as Character, "ß", "ж", "你", "🙂"])
func `parser maps escape followed by a character beyond ASCII to alt key`(
  character: Character
) {
  let bytes = [0x1B] + Array(character.utf8)
  let key = InputEvent.key(Key(code: .character(character), modifiers: .alt))
  for cut in 1...bytes.count {
    var parser = InputParser()
    let events =
      parser.feed(contentsOf: bytes[..<cut]) + parser.feed(contentsOf: bytes[cut...])
    #expect(events == [key], "cut at \(cut)")
  }

  var parser = InputParser()
  #expect(parser.feed(contentsOf: bytes.dropLast()).isEmpty)
  #expect(parser.flush() == [.unknown(bytes.dropLast())])
}

@Test
func `parser maps escape followed by enter or backspace to alt key`() {
  var parser = InputParser()

  #expect(
    parser.feed(contentsOf: [0x1B, 0x0D]) == [.key(Key(code: .enter, modifiers: .alt))])
  #expect(
    parser.feed(contentsOf: [0x1B, 0x7F])
      == [.key(Key(code: .backspace, modifiers: .alt))])
  #expect(parser.feed(0x0D) == [.key(Key(code: .enter))])
}

/// The control bytes a key after Escape sends, and that key: no terminal sends Alt with them
/// as one key that is worth more than the two.
private let controlsAfterEscape: [(UInt8, Key)] = [
  (0x00, Key(code: .character(" "), modifiers: .control)),
  (0x03, Key(code: .character("c"), modifiers: .control)),
  (0x09, Key(code: .tab)),
  (0x13, Key(code: .character("s"), modifiers: .control)),
]

@Test(arguments: controlsAfterEscape)
func `parser reports escape and then the control key that follows it`(
  byte: UInt8, key: Key
) {
  let expected: [InputEvent] = [.key(Key(code: .escape)), .key(key)]
  var whole = InputParser()
  expectNoDifference(whole.feed(contentsOf: [0x1B, byte]), expected)
  expectNoDifference(whole.flush(), [])

  var split = InputParser()
  let first = split.feed(contentsOf: [0x1B])
  expectNoDifference(first + split.feed(contentsOf: [byte]), expected)
  expectNoDifference(split.flush(), [])
}

@Test
func `parser keeps escape separated when flushed before next character`() {
  var parser = InputParser()

  #expect(parser.feed(0x1B).isEmpty)
  #expect(parser.flush() == [.key(Key(code: .escape))])
  #expect(parser.feed(0x61) == [.key(Key(code: .character("a")))])
}

@Test
func `parser buffers csi sequences across feeds and emits unknown on final byte`() {
  var parser = InputParser()

  #expect(parser.feed(0x1B).isEmpty)
  #expect(parser.feed(contentsOf: [0x5B, 0x39, 0x39]).isEmpty)
  #expect(parser.feed(0x58) == [.unknown([0x1B, 0x5B, 0x39, 0x39, 0x58])])
}

@Test
func `parser flushes incomplete csi and ss3 sequences as unknown`() {
  var csiParser = InputParser()
  var ss3Parser = InputParser()

  #expect(csiParser.feed(contentsOf: [0x1B, 0x5B, 0x31]).isEmpty)
  #expect(csiParser.flush() == [.unknown([0x1B, 0x5B, 0x31])])

  #expect(ss3Parser.feed(contentsOf: [0x1B, 0x4F]).isEmpty)
  #expect(ss3Parser.flush() == [.unknown([0x1B, 0x4F])])
}

/// Bytes in which a key arrives while the parser is still in what came before it:
/// `events` come as they are fed, and `flushed` when input then goes idle.
struct RestartCase: Sendable {
  var bytes: [UInt8]
  var events: [InputEvent]
  var flushed: [InputEvent]

  init(_ bytes: [UInt8], _ events: [InputEvent], flushed: [InputEvent] = []) {
    self.bytes = bytes
    self.events = events
    self.flushed = flushed
  }
}

private let escapeKey = InputEvent.key(Key(code: .escape))
private let controlC = InputEvent.key(Key(code: .character("c"), modifiers: .control))
private let controlSpace = InputEvent.key(Key(code: .character(" "), modifiers: .control))
private let eAcute = InputEvent.key(Key(code: .character("é")))
private let altUnderscore = InputEvent.key(Key(code: .character("_"), modifiers: .alt))
private let controlUnderscore = InputEvent.key(
  Key(code: .character("_"), modifiers: .control))

private let restartCases: [RestartCase] = [
  RestartCase([0x1B, 0x1B], [escapeKey], flushed: [escapeKey]),
  RestartCase([0x1B, 0x1B, 0x1B], [escapeKey, escapeKey], flushed: [escapeKey]),
  RestartCase(
    [0x1B, 0x1B, 0x5B, 0x41], [escapeKey, .key(Key(code: .up))]),
  RestartCase([0x1B, 0x1B, 0x5B, 0x4F], [escapeKey, .focusLost]),
  // SS3, CSI, and UTF-8 cut short by an Escape.
  RestartCase(
    [0x1B, 0x4F, 0x1B], [.unknown([0x1B, 0x4F])], flushed: [escapeKey]),
  RestartCase(
    [0x1B, 0x5B, 0x31, 0x1B, 0x5B, 0x41],
    [.unknown([0x1B, 0x5B, 0x31]), .key(Key(code: .up))]),
  RestartCase([0xC3, 0x1B], [.unknown([0xC3])], flushed: [escapeKey]),
  // An OSC reply cut short by two Escapes.
  RestartCase(
    [0x1B, 0x5D, 0x31, 0x1B, 0x1B],
    [.unknown([0x1B, 0x5D, 0x31]), escapeKey],
    flushed: [escapeKey]),
  // SS3, CSI, and UTF-8 cut short by a control key.
  RestartCase([0x1B, 0x4F, 0x03], [.unknown([0x1B, 0x4F]), controlC]),
  RestartCase([0x1B, 0x4F, 0x00], [.unknown([0x1B, 0x4F]), controlSpace]),
  RestartCase([0x1B, 0x5B, 0x03], [.unknown([0x1B, 0x5B]), controlC]),
  RestartCase(
    [0x1B, 0x5B, 0x31, 0x3B, 0x03], [.unknown([0x1B, 0x5B, 0x31, 0x3B]), controlC]),
  RestartCase([0x1B, 0x5B, 0x00], [.unknown([0x1B, 0x5B]), controlSpace]),
  RestartCase([0xE2, 0x03], [.unknown([0xE2]), controlC]),
  RestartCase([0xE2, 0x82, 0x03], [.unknown([0xE2, 0x82]), controlC]),
  RestartCase([0xE2, 0x00], [.unknown([0xE2]), controlSpace]),
  RestartCase([0x1B, 0x4F, 0x1F], [.unknown([0x1B, 0x4F]), controlUnderscore]),
  RestartCase([0x1B, 0x5B, 0x1F], [.unknown([0x1B, 0x5B]), controlUnderscore]),
  RestartCase([0xE2, 0x1F], [.unknown([0xE2]), controlUnderscore]),
  RestartCase(
    [0x1B, 0x5F, 0x47, 0x1F], [.unknown([0x1B, 0x5F, 0x47]), controlUnderscore]),
  // Characters, whole and cut off, after a character, SS3, or CSI cut short.
  RestartCase([0xC3, 0xC3, 0xA9], [.unknown([0xC3]), eAcute]),
  RestartCase([0xF0, 0x9F, 0xC3, 0xA9], [.unknown([0xF0, 0x9F]), eAcute]),
  RestartCase([0xC3, 0xFF], [.unknown([0xC3]), .unknown([0xFF])]),
  RestartCase([0x1B, 0xE4, 0xBD, 0xC3, 0xA9], [.unknown([0x1B, 0xE4, 0xBD]), eAcute]),
  RestartCase([0x1B, 0x4F, 0xC3, 0xA9], [.unknown([0x1B, 0x4F]), eAcute]),
  RestartCase([0x1B, 0x5B, 0x31, 0xC3, 0xA9], [.unknown([0x1B, 0x5B, 0x31]), eAcute]),
  // Alt+`_` and what is typed after it, which starts as a Kitty graphics response does.
  RestartCase([0x1B, 0x5F], [], flushed: [altUnderscore]),
  RestartCase([0x1B, 0x5F, 0x03], [altUnderscore, controlC]),
  RestartCase([0x1B, 0x5F, 0x1B], [altUnderscore], flushed: [escapeKey]),
  RestartCase([0x1B, 0x5F, 0x1B, 0x5B, 0x41], [altUnderscore, .key(Key(code: .up))]),
  RestartCase(
    [0x1B, 0x5F, 0x68, 0x69],
    [
      altUnderscore, .key(Key(code: .character("h"))), .key(Key(code: .character("i"))),
    ]),
  // A Kitty graphics response cut short.
  RestartCase([0x1B, 0x5F, 0x47, 0x03], [.unknown([0x1B, 0x5F, 0x47]), controlC]),
  RestartCase([0x1B, 0x5F, 0x47, 0x00], [.unknown([0x1B, 0x5F, 0x47]), controlSpace]),
  RestartCase(
    [0x1B, 0x5F, 0x47, 0x69, 0x1B, 0x03],
    [.unknown([0x1B, 0x5F, 0x47, 0x69]), escapeKey, controlC]),
  RestartCase(
    [0x1B, 0x5F, 0x47, 0x69, 0x1B, 0x5B, 0x41],
    [.unknown([0x1B, 0x5F, 0x47, 0x69]), .key(Key(code: .up))]),
]

@Test(arguments: restartCases)
func `parser loses no key that cuts short what came before it`(_ testCase: RestartCase) {
  var parser = InputParser()
  let byteByByte = testCase.bytes.flatMap { parser.feed($0) }
  expectNoDifference(byteByByte, testCase.events)
  expectNoDifference(parser.flushPendingEscape(), testCase.flushed)

  // In two reads cut at every point, one of the two being empty at either end.
  for cut in 0...testCase.bytes.count {
    var parser = InputParser()
    let events =
      parser.feed(contentsOf: testCase.bytes[..<cut])
      + parser.feed(contentsOf: testCase.bytes[cut...])
    expectNoDifference(events, testCase.events, "cut at \(cut)")
    expectNoDifference(parser.flushPendingEscape(), testCase.flushed, "cut at \(cut)")
  }
}

/// Replies cut short, whole ones, and whole ones that Tessera does not decode, each
/// without the `\` that ends it and the ESC before that.
@Test(arguments: [
  "\u{1B}]11;rgb:ff", "\u{1B}]11;rgb:ff/00/80", "\u{1B}]12;rgb:ffff/0000/8080",
  "\u{1B}_Gi=31", "\u{1B}_Gi=31;OK", "\u{1B}_Gfoo",
])
func `parser waits past idle input for what follows a reply's escape`(reply: String) {
  let bytes = Array((reply + "\u{1B}").utf8)
  var whole = InputParser()
  let expected = whole.feed(contentsOf: bytes + [0x5C])

  var ended = InputParser()
  #expect(ended.feed(contentsOf: bytes).isEmpty)
  #expect(ended.flushPendingEscape().isEmpty)
  #expect(ended.feed(0x5C) == expected)

  // Another key says that the escape was one too, and not Alt with that key.
  var cut = InputParser()
  _ = cut.feed(contentsOf: bytes)
  _ = cut.flushPendingEscape()
  #expect(
    cut.feed(0x78) == [
      .unknown(bytes.dropLast()), escapeKey, .key(Key(code: .character("x"))),
    ])
  // The next reply starts afresh.
  _ = cut.feed(contentsOf: bytes)
  #expect(
    cut.feed(0x78) == [
      .unknown(bytes.dropLast()), .key(Key(code: .character("x"), modifiers: .alt)),
    ])
}

@Test(arguments: csiKeyCases)
func `parser maps csi key sequences`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: modifiedCSIKeyCases)
func `parser maps modified csi key sequences`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: ss3KeyCases)
func `parser maps ss3 key sequences`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: tildeKeyCases)
func `parser maps tilde key sequences`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: modifiedTildeKeyCases)
func `parser maps modified tilde key sequences`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: focusCSIReportCases)
func `parser maps focus reports in one feed`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: focusCSIReportCases + byteSplitReportCases)
func `parser maps each report whose bytes arrive one at a time`(_ testCase: ParserCase) {
  var parser = InputParser()
  let events = testCase.bytes.flatMap { parser.feed($0) }

  #expect(events == [testCase.event])
}

@Test
func `parser keeps keys around focus reports in order`() {
  var parser = InputParser()
  let bytes = Array("a\u{1B}[Ob".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    key(character("a"), modifiers: none)
    focus lost
    key(character("b"), modifiers: none)
    """
  }
}

@Test
func `parser emits repeated focus reports`() {
  var parser = InputParser()
  let bytes = Array("\u{1B}[I\u{1B}[I\u{1B}[O".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    focus gained
    focus gained
    focus lost
    """
  }
}

@Test(arguments: malformedFocusCSIReportCases)
func `parser emits unknown for malformed focus reports`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test
func `parser decodes primary device attributes response`() {
  var parser = InputParser()

  #expect(
    parser.feed(contentsOf: Array("\u{1B}[?1;2c".utf8)) == [
      .primaryDeviceAttributes([1, 2])
    ]
  )
}

@Test(arguments: malformedPrimaryDeviceAttributeCases)
func `parser emits unknown for malformed or non private primary device attributes`(
  _ testCase: ParserCase
) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: kittyKeyboardEnhancementFlagCases)
func `parser decodes Kitty keyboard enhancement flags response`(
  _ testCase: ParserCase
) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: malformedKittyKeyboardEnhancementFlagCases)
func `parser emits unknown for malformed Kitty keyboard enhancement flags responses`(
  _ testCase: ParserCase
) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: privateModeStatusCases)
func `parser decodes DEC private mode status responses`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: malformedPrivateModeStatusCases)
func `parser emits unknown for malformed DEC private mode status responses`(
  _ testCase: ParserCase
) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test(arguments: mouseReportCases)
func `parser maps SGR mouse reports`(_ testCase: MouseReportCase) throws {
  var parser = InputParser()

  let events = parser.feed(contentsOf: testCase.bytes)
  #expect(events.count == 1)
  let event = try #require(events.first)
  guard case .mouse(let mouse) = event else {
    Issue.record("Expected mouse event, got \(String(reflecting: event))")
    return
  }

  #expect(mouse.kind == testCase.event.kind)
  #expect(mouse.position == testCase.event.position)
  #expect(mouse.modifiers == testCase.event.modifiers)
}

@Test
func `parser keeps keys around mouse reports in order`() {
  var parser = InputParser()
  let bytes = Array("a\u{1B}[<0;5;3Mb".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    key(character("a"), modifiers: none)
    mouse(press(left) at column: 4, row: 2, modifiers: none)
    key(character("b"), modifiers: none)
    """
  }
}

@Test
func `parser keeps focus reports around mouse reports in order`() {
  var parser = InputParser()
  let bytes = Array("\u{1B}[I\u{1B}[<0;5;3M\u{1B}[O".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    focus gained
    mouse(press(left) at column: 4, row: 2, modifiers: none)
    focus lost
    """
  }
}

@Test
func `parser preserves adjacent move press and drag mouse reports`() {
  var parser = InputParser()
  let bytes = Array("\u{1B}[<35;10;4M\u{1B}[<0;10;4M\u{1B}[<32;11;4M".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    mouse(move at column: 9, row: 3, modifiers: none)
    mouse(press(left) at column: 9, row: 3, modifiers: none)
    mouse(drag(left) at column: 10, row: 3, modifiers: none)
    """
  }
}

@Test(arguments: malformedMouseReportCases)
func `parser emits unknown for malformed SGR mouse reports`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test
func `parser maps modified csi split across feeds`() {
  var parser = InputParser()

  #expect(parser.feed(0x1B).isEmpty)
  #expect(parser.feed(contentsOf: [0x5B, 0x31, 0x3B]).isEmpty)
  #expect(
    parser.feed(contentsOf: [0x35, 0x41]) == [
      .key(Key(code: .up, modifiers: .control))
    ])
}

@Test
func `parser feeds byte sequences in order`() {
  var parser = InputParser()

  let events = parser.feed(contentsOf: [0x61, 0x62, 0x0D])

  #expect(
    events == [
      .key(Key(code: .character("a"))),
      .key(Key(code: .character("b"))),
      .key(Key(code: .enter)),
    ])
}

@Test
func `parser assembles utf8 split across feeds`() {
  var parser = InputParser()

  #expect(parser.feed(0xE4).isEmpty)
  #expect(parser.feed(0xBD).isEmpty)
  #expect(parser.feed(0xA0) == [.key(Key(code: .character("你")))])
  #expect(
    parser.feed(contentsOf: Array("🙂".utf8)) == [.key(Key(code: .character("🙂")))])
}

@Test
func `parser flushes partial utf8 as unknown`() {
  var parser = InputParser()

  #expect(parser.feed(0xE4).isEmpty)
  #expect(parser.flush() == [.unknown([0xE4])])
  #expect(parser.flush().isEmpty)
}

@Test
func `parser emits unknown for invalid utf8`() {
  var parser = InputParser()

  #expect(parser.feed(0xE4).isEmpty)
  #expect(
    parser.feed(0x41) == [.unknown([0xE4]), .key(Key(code: .character("A")))])
  #expect(parser.feed(0x62) == [.key(Key(code: .character("b")))])
}

@Test
func `event log formats parser transcripts deterministically`() {
  let events: [InputEvent] = [
    .focusGained,
    .focusLost,
    .key(Key(code: .character("A"), modifiers: [.shift, .control])),
    .kittyGraphicsResponse(
      KittyGraphicsResponse(
        id: KittyImageID(rawValue: 31),
        placement: KittyPlacementID(rawValue: 4),
        message: "OK"
      )
    ),
    .primaryDeviceAttributes([1, 2]),
    .paste("line\nbreak"),
    .resize(TerminalSize(columns: 2, rows: 1)),
    .unknown([0x1B, 0x5B]),
  ]

  assertInlineSnapshot(of: eventLog(events), as: .lines) {
    """
    focus gained
    focus lost
    key(character("A"), modifiers: shift+control)
    kitty graphics response(id: 31, placement: 4, success: true, message: "OK")
    primary device attributes([1, 2])
    paste("line\\nbreak")
    resize(columns: 2, rows: 1)
    unknown(1B 5B)
    """
  }
}

@Test
func `parser emits one paste event for complete bracketed paste`() {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: bracketedPaste("hello")) == [.paste("hello")])
}

/// Ctrl-C as the byte, and as the Kitty keyboard protocol sends it, pressed and let go.
private let interrupts = ["\u{3}", "\u{1B}[99;5u", "\u{1B}[99;5:1u\u{1B}[99;5:3u"]

@Test(arguments: interrupts)
func `parser leaves a paste without an end at control c after a second without input`(
  interrupt: String
) {
  var parser = stalledPaste()

  #expect(parser.feed(contentsOf: Array(interrupt.utf8)).isEmpty)
  let events = parser.flushPendingEscape()

  #expect(events.first == .unknown(bracketedPasteStart + Array("text".utf8)))
  #expect(events.dropFirst().first == controlC)
  #expect(parser.feed(0x78) == [.key(Key(code: .character("x")))])
}

/// Input that arrives after a paste stalled, and before the Ctrl-C that ends it: a first
/// Ctrl-C among other bytes, a mouse report, a key, and Ctrl going down.
@Test(arguments: ["\u{3}x", "\u{1B}[<35;1;1M", "x", "\u{1B}[57442;5u"])
func `parser ends a stalled paste at control c after other input`(before: String) {
  var parser = stalledPaste()
  #expect(parser.feed(contentsOf: Array(before.utf8)).isEmpty)
  #expect(parser.flushPendingEscape().isEmpty)

  #expect(parser.feed(contentsOf: Array("\u{1B}[99;5u".utf8)).isEmpty)
  let events = parser.flushPendingEscape()

  let taken = bracketedPasteStart + Array(("text" + before).utf8)
  #expect(events == [.unknown(taken), controlC])
}

@Test
func `parser ends a stalled paste at a control c that arrives a byte at a time`() {
  var parser = stalledPaste()

  for byte in "\u{1B}[99;5u".utf8 {
    #expect(parser.feed(byte).isEmpty)
  }

  #expect(
    parser.flushPendingEscape()
      == [.unknown(bracketedPasteStart + Array("text".utf8)), controlC])
}

/// A run of Ctrl-C longer than any key ends a stalled paste only when it is no longer than a key.
@Test(arguments: [(64, true), (65, false)])
func `a run of control c longer than any key does not end a stalled paste`(
  count: Int, ends: Bool
) {
  var parser = stalledPaste()

  #expect(parser.feed(contentsOf: [UInt8](repeating: 0x03, count: count)).isEmpty)

  #expect(parser.flushPendingEscape().isEmpty == !ends)
}

@Test
func `parser reports a second control c as a key once the first ended the paste`() {
  var parser = stalledPaste()
  _ = parser.feed(0x03)
  _ = parser.flushPendingEscape()
  for _ in 0..<10 {
    _ = parser.flushPendingEscape()
  }

  #expect(parser.feed(0x03) == [controlC])
}

/// The rest of a slow paste, and a Ctrl-C key that was only let go.
@Test(
  arguments: ["rm\r", "a\u{3}b", "\u{3}rm\r", "\u{1B}", "\u{1B}[99;5:3u", ""])
func `parser keeps the rest of a slow paste out of the keys`(rest: String) {
  var parser = stalledPaste()

  var events = parser.feed(contentsOf: Array(rest.utf8))
  events += parser.flushPendingEscape()
  events += parser.feed(contentsOf: bracketedPasteEnd)

  #expect(events == [.paste("text" + rest)])
}

/// Ctrl-C pressed right after the paste froze, and again and again: the byte, and the key
/// with its release.
@Test(arguments: [["\u{3}"], ["\u{1B}[99;5u", "\u{1B}[99;5:3u"]])
func `parser ends a paste at control c pressed again and again from the start`(
  press: [String]
) {
  var parser = InputParser()
  var scanner = QuitKeyScanner()
  let start = bracketedPasteStart + Array("text".utf8)
  _ = parser.feed(contentsOf: start)
  _ = scanner.scan(start)
  _ = parser.flushPendingEscape()
  _ = scanner.scan([])

  var idleFlushes = 1
  var events: [InputEvent] = []
  while events.isEmpty, idleFlushes < 100 {
    for part in press where events.isEmpty {
      events = parser.feed(contentsOf: Array(part.utf8))
      _ = scanner.scan(Array(part.utf8))
      for _ in 0..<4 where events.isEmpty {
        events = parser.flushPendingEscape()
        _ = scanner.scan([])
        idleFlushes += 1
      }
    }
  }

  // The first press after a second, which the text's own flush starts.
  #expect((41...48).contains(idleFlushes))
  #expect(events.dropFirst() == [controlC])
  let isPasting = scanner.endPaste()
  #expect(!isPasting)
  #expect(parser.feed(0x78) == [.key(Key(code: .character("x")))])
}

@Test
func `parser ends no paste at control c before a second of idle flushes`() {
  var parser = InputParser()
  _ = parser.feed(contentsOf: bracketedPasteStart)
  for _ in 0..<PasteStall.idleLimit {
    #expect(parser.feed(0x03).isEmpty)
    #expect(parser.flushPendingEscape().isEmpty)
  }

  #expect(parser.feed(0x03).isEmpty)
  let taken = [UInt8](repeating: 0x03, count: PasteStall.idleLimit)
  #expect(
    parser.flushPendingEscape() == [
      .unknown(bracketedPasteStart + taken), controlC,
    ])
}

/// Keys, a Ctrl-C among other bytes, and the mouse.
@Test(arguments: ["x", "\u{3}x", "\u{1B}[<35;1;1M"])
func `parser starts the second over at input other than control c`(other: String) {
  var parser = InputParser()
  _ = parser.feed(contentsOf: bracketedPasteStart)
  for _ in 0..<30 {
    _ = parser.flushPendingEscape()
  }
  _ = parser.feed(contentsOf: Array(other.utf8))
  for _ in 1..<PasteStall.idleLimit {
    _ = parser.flushPendingEscape()
  }

  // A second counted from before `other` would be over, and this would end the paste.
  #expect(parser.feed(0x03).isEmpty)
  #expect(parser.flushPendingEscape().isEmpty)
  #expect(parser.feed(contentsOf: bracketedPasteEnd) == [.paste(other + "\u{3}")])
}

@Test
func `parser starts the next paste as one that has not stalled`() {
  var parser = stalledPaste()
  _ = parser.feed(contentsOf: bracketedPasteEnd + bracketedPasteStart)
  #expect(parser.flushPendingEscape().isEmpty)

  #expect(parser.feed(0x03).isEmpty)
  #expect(parser.flushPendingEscape().isEmpty)
  #expect(parser.feed(contentsOf: bracketedPasteEnd) == [.paste("\u{3}")])
}

/// A parser in a paste of `text` that a second of idle input followed.
private func stalledPaste() -> InputParser {
  var parser = InputParser()
  _ = parser.feed(contentsOf: bracketedPasteStart + Array("text".utf8))
  for _ in 0..<PasteStall.idleLimit {
    _ = parser.flushPendingEscape()
  }
  return parser
}

@Test
func `parser emits empty paste event for empty bracketed paste payload`() {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: bracketedPaste("")) == [.paste("")])
}

@Test
func `parser emits one paste event when bracketed paste arrives byte by byte`() {
  var parser = InputParser()
  var events: [InputEvent] = []

  for byte in bracketedPaste("bytewise") {
    events.append(contentsOf: parser.feed(byte))
  }

  #expect(events == [.paste("bytewise")])
}

@Test
func `parser recognizes bracketed paste start marker split across feeds`() {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: Array("\u{1B}[2".utf8)).isEmpty)
  #expect(parser.feed(contentsOf: Array("00~".utf8)).isEmpty)
  #expect(parser.feed(contentsOf: Array("split\u{1B}[201~".utf8)) == [.paste("split")])
}

@Test
func `parser recognizes bracketed paste end marker split across feeds`() {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: bracketedPasteStart + Array("payload".utf8)).isEmpty)
  #expect(parser.feed(contentsOf: Array("\u{1B}[20".utf8)).isEmpty)
  #expect(parser.feed(0x31).isEmpty)
  #expect(parser.feed(0x7E) == [.paste("payload")])
}

@Test
func `parser preserves multiline bracketed paste payloads`() {
  var parser = InputParser()

  #expect(
    parser.feed(contentsOf: bracketedPaste("one\ntwo\r\nthree")) == [
      .paste("one\ntwo\r\nthree")
    ])
}

@Test
func `parser decodes utf8 bracketed paste payloads`() {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: bracketedPaste("你好🙂")) == [.paste("你好🙂")])
}

@Test
func `parser decodes invalid utf8 paste payloads with replacement characters`() {
  var parser = InputParser()
  let bytes = bracketedPasteStart + [0xE4, 0x41] + bracketedPasteEnd

  #expect(parser.feed(contentsOf: bytes) == [.paste("\u{FFFD}A")])
}

@Test
func `parser treats ansi looking bytes inside bracketed paste as payload`() {
  var parser = InputParser()
  let payload = "\u{1B}[A\u{1B}[200~literal"

  #expect(parser.feed(contentsOf: bracketedPaste(payload)) == [.paste(payload)])
}

@Test
func `parser treats focus gained report inside bracketed paste as payload`() {
  var parser = InputParser()
  let payload = "before\u{1B}[Iafter"

  #expect(parser.feed(contentsOf: bracketedPaste(payload)) == [.paste(payload)])
}

@Test
func `parser treats focus lost report inside bracketed paste as payload`() {
  var parser = InputParser()
  let payload = "before\u{1B}[Oafter"

  #expect(parser.feed(contentsOf: bracketedPaste(payload)) == [.paste(payload)])
}

@Test
func `parser treats SGR mouse report inside bracketed paste as payload`() {
  var parser = InputParser()
  let payload = "before\u{1B}[<0;5;3Mafter"

  #expect(parser.feed(contentsOf: bracketedPaste(payload)) == [.paste(payload)])
}

@Test
func `parser treats bracketed paste start marker inside active paste as payload`() {
  var parser = InputParser()
  let payload = "before\u{1B}[200~after"

  #expect(parser.feed(contentsOf: bracketedPaste(payload)) == [.paste(payload)])
}

@Test
func `parser emits distinct events for consecutive bracketed pastes`() {
  var parser = InputParser()
  let bytes = bracketedPaste("first") + bracketedPaste("second")

  #expect(parser.feed(contentsOf: bytes) == [.paste("first"), .paste("second")])
}

@Test
func `parser keeps ordinary keys around bracketed paste separate`() {
  var parser = InputParser()
  let bytes = Array("a".utf8) + bracketedPaste("bulk") + Array("b".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    key(character("a"), modifiers: none)
    paste("bulk")
    key(character("b"), modifiers: none)
    """
  }
}

@Test
func `parser does not emit partial key events for incomplete bracketed paste`() {
  var parser = InputParser()

  #expect(
    parser.feed(contentsOf: bracketedPasteStart + Array("abc\u{1B}[A".utf8)).isEmpty)
}

@Test
func `parser does not flush pending escape while bracketed paste is active`() {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: bracketedPasteStart + Array("p".utf8)).isEmpty)
  #expect(parser.flushPendingEscape().isEmpty)
  #expect(parser.feed(contentsOf: bracketedPasteEnd) == [.paste("p")])
}

@Test
func `parser flushes unterminated bracketed paste as unknown bytes`() {
  var parser = InputParser()
  let bytes = bracketedPasteStart + Array("abc\u{1B}[20".utf8)

  #expect(parser.feed(contentsOf: bytes).isEmpty)
  #expect(parser.flush() == [.unknown(bytes)])
  #expect(parser.flush().isEmpty)
}

@Test
func `input event can represent paste resize and unknown sequences`() {
  let paste = InputEvent.paste("hello")
  let resize = InputEvent.resize(TerminalSize(columns: 80, rows: 24))
  let unknown = InputEvent.unknown([0x1B, 0x5B, 0x39, 0x39, 0x58])

  #expect(paste == .paste("hello"))
  #expect(resize == .resize(TerminalSize(columns: 80, rows: 24)))
  #expect(unknown == .unknown([0x1B, 0x5B, 0x39, 0x39, 0x58]))
}

@Test
func `key stores code modifiers and event kind`() {
  let key = Key(code: .up, modifiers: [.control, .shift], kind: .repeat)

  #expect(key.code == .up)
  #expect(key.kind == .repeat)
  #expect(key.modifiers.contains(.control))
  #expect(key.modifiers.contains(.shift))
  #expect(key.modifiers.contains(.alt) == false)
}

@Test
func `modifiers include kitty modifier bits`() {
  let modifiers: Modifiers = [
    .shift, .alt, .control, .super, .hyper, .meta, .capsLock, .numLock,
  ]

  #expect(modifiers.rawValue == 0b1111_1111)
}

@Test
func `parser decodes kitty printable key reports`() {
  var parser = InputParser()

  #expect(
    parser.feed(contentsOf: Array("\u{1B}[75u".utf8)) == [
      .key(Key(code: .character("K")))
    ])
  let expectedModifiedKey = InputEvent.key(
    Key(
      code: .character("k"),
      modifiers: [.shift, .alt, .control, .super, .hyper, .meta]
    )
  )
  #expect(parser.feed(contentsOf: Array("\u{1B}[107;64u".utf8)) == [expectedModifiedKey])
}

@Test
func `parser decodes kitty key event kinds`() {
  var parser = InputParser()

  #expect(
    parser.feed(contentsOf: Array("\u{1B}[107;1:1u".utf8)) == [
      .key(Key(code: .character("k"), kind: .press))
    ])
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[107;1:2u".utf8)) == [
      .key(Key(code: .character("k"), kind: .repeat))
    ])
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[107;1:3u".utf8)) == [
      .key(Key(code: .character("k"), kind: .release))
    ])
}

@Test
func `parser decodes kitty escape controls and lock keys`() {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: Array("\u{1B}[27u".utf8)) == [.key(Key(code: .escape))])
  #expect(parser.feed(contentsOf: Array("\u{1B}[9u".utf8)) == [.key(Key(code: .tab))])
  #expect(parser.feed(contentsOf: Array("\u{1B}[13u".utf8)) == [.key(Key(code: .enter))])
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[127u".utf8)) == [.key(Key(code: .backspace))]
  )
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[57358u".utf8)) == [
      .key(Key(code: .capsLock))
    ]
  )
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[57359u".utf8)) == [
      .key(Key(code: .scrollLock))
    ]
  )
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[57360u".utf8)) == [
      .key(Key(code: .numLock))
    ]
  )
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[57361u".utf8)) == [
      .key(Key(code: .printScreen))
    ]
  )
}

@Test
func `parser preserves malformed kitty reports as unknown`() {
  var parser = InputParser()

  #expect(
    parser.feed(contentsOf: Array("\u{1B}[107;0u".utf8)) == [
      .unknown(Array("\u{1B}[107;0u".utf8))
    ])
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[107;1:4u".utf8)) == [
      .unknown(Array("\u{1B}[107;1:4u".utf8))
    ])
  #expect(
    parser.feed(contentsOf: Array("\u{1B}[107;1:<u".utf8)) == [
      .unknown(Array("\u{1B}[107;1:<u".utf8))
    ])
}

/// Each holds one number that no `Int` holds: a first and a later CSI parameter, and a
/// subparameter, before each of the finals that reads numbers.
private let oversizedCSINumberSequences = [
  "\u{1B}[9999999999999999999A",
  "\u{1B}[9999999999999999999u",
  "\u{1B}[9999999999999999999~",
  "\u{1B}[1;9999999999999999999A",
  "\u{1B}[107;1:9999999999999999999u",
]

@Test(arguments: oversizedCSINumberSequences)
func `parser reports a CSI number too large to hold as unknown`(_ sequence: String) {
  var parser = InputParser()

  expectNoDifference(
    parser.feed(contentsOf: Array((sequence + "z").utf8)),
    [.unknown(Array(sequence.utf8)), .key(Key(code: .character("z")))])
}

@Test
func `parser keeps kitty reports isolated from paste and mixed protocol events`() {
  var parser = InputParser()
  let events = parser.feed(
    contentsOf: Array("\u{1B}[<0;1;1M\u{1B}[I\u{1B}[107;9:3u".utf8))

  assertInlineSnapshot(of: eventLog(events), as: .lines) {
    #"""
    mouse(press(left) at column: 0, row: 0, modifiers: none)
    focus gained
    key(character("k"), modifiers: super, kind: release)
    """#
  }

  #expect(
    parser.feed(contentsOf: bracketedPaste("\u{1B}[107;9:3u")) == [
      .paste("\u{1B}[107;9:3u")
    ])
}

@Test
func `parser decodes Kitty graphics response placement id`() throws {
  var parser = InputParser()

  let events = parser.feed(contentsOf: kittyGraphicsAPC("i=42,p=9;OK"))

  #expect(events.count == 1)
  let event = try #require(events.first)
  let response = try #require(kittyGraphicsResponse(from: event))
  #expect(response.id == KittyImageID(rawValue: 42))
  #expect(response.placement == KittyPlacementID(rawValue: 9))
  #expect(response.message == "OK")
  #expect(response.success)
}

@Test
func `parser decodes Kitty graphics error response with success false`() throws {
  var parser = InputParser()

  let events = parser.feed(contentsOf: kittyGraphicsAPC("i=7;ENOENT:no such image"))

  #expect(events.count == 1)
  let event = try #require(events.first)
  let response = try #require(kittyGraphicsResponse(from: event))
  #expect(response.id == KittyImageID(rawValue: 7))
  #expect(response.placement == nil)
  #expect(response.message == "ENOENT:no such image")
  #expect(response.success == false)
}

@Test
func `parser preserves foreign Kitty graphics responses as semantic events`() {
  var parser = InputParser()

  #expect(
    parser.feed(contentsOf: kittyGraphicsAPC("a=q,i=99;OK")) == [
      .kittyGraphicsResponse(
        KittyGraphicsResponse(
          id: KittyImageID(rawValue: 99),
          message: "OK"
        )
      )
    ]
  )
}

@Test(arguments: malformedKittyGraphicsAPCCases)
func `parser emits unknown for malformed KGP APC`(_ testCase: ParserCase) {
  var parser = InputParser()

  #expect(parser.feed(contentsOf: testCase.bytes) == [testCase.event])
}

@Test
func `parser aborts APC on CAN or SUB and returns to ground`() {
  for abortByte in [UInt8(0x18), UInt8(0x1A)] {
    var parser = InputParser()
    let events = parser.feed(contentsOf: [0x1B, 0x5F, 0x47, abortByte, 0x61])

    #expect(
      events == [
        .unknown([0x1B, 0x5F, 0x47]),
        .key(Key(code: .character("a"))),
      ])
  }
}

@Test
func `parser flushes unterminated APC as unknown bytes`() {
  var parser = InputParser()
  let bytes = [0x1B, 0x5F] + Array("Gi=1;OK".utf8)

  #expect(parser.feed(contentsOf: bytes).isEmpty)
  #expect(parser.flush() == [.unknown(bytes)])
  #expect(parser.flush().isEmpty)
}

@Test
func `parser emits unknown for APC byte cap overflow and resynchronizes`() {
  var parser = InputParser()
  let overflow = [0x1B, 0x5F, 0x47] + Array(repeating: UInt8(ascii: "x"), count: 4_093)
  let events = parser.feed(contentsOf: overflow + [UInt8(ascii: "z")])

  #expect(
    events == [
      .unknown(overflow),
      .key(Key(code: .character("z"))),
    ])
}

@Test
func `parser emits unknown for CSI byte cap overflow and resynchronizes`() {
  var parser = InputParser()
  let overflow = [0x1B, 0x5B] + Array(repeating: UInt8(ascii: "1"), count: 4_094)
  let events = parser.feed(contentsOf: overflow + [UInt8(ascii: "z")])

  expectNoDifference(
    events,
    [
      .unknown(overflow),
      .key(Key(code: .character("z"))),
    ])
}

@Test
func `parser keeps Kitty graphics APC literal inside bracketed paste`() throws {
  var parser = InputParser()
  let payloadBytes =
    Array("before".utf8) + kittyGraphicsAPC("i=2;OK") + Array("after".utf8)
  let bytes = bracketedPasteStart + payloadBytes + bracketedPasteEnd
  let payload = try #require(String(bytes: payloadBytes, encoding: .utf8))

  #expect(parser.feed(contentsOf: bytes) == [.paste(payload)])
}

@Test
func `parser keeps APC responses interleaved with ordinary keys in order`() {
  var parser = InputParser()
  let bytes =
    Array("a".utf8) + kittyGraphicsAPC("i=3;OK") + Array("b".utf8)
    + kittyGraphicsAPC("i=3")
    + Array("c".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    key(character("a"), modifiers: none)
    kitty graphics response(id: 3, placement: nil, success: true, message: "OK")
    key(character("b"), modifiers: none)
    unknown(1B 5F 47 69 3D 33 1B 5C)
    key(character("c"), modifiers: none)
    """
  }
}

@Test
func `parser preserves Kitty graphics response before following DA1`() {
  var parser = InputParser()
  let bytes = kittyGraphicsAPC("i=11;OK") + Array("\u{1B}[?1;2c".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    kitty graphics response(id: 11, placement: nil, success: true, message: "OK")
    primary device attributes([1, 2])
    """
  }
}

@Test
func `parser preserves Kitty keyboard flags before following DA1`() {
  var parser = InputParser()
  let bytes = Array("\u{1B}[?5u\u{1B}[?1;2c".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    kitty keyboard enhancement flags(5)
    primary device attributes([1, 2])
    """
  }
}

@Test
func `parser preserves DEC private mode status before following DA1`() {
  var parser = InputParser()
  let bytes = Array("\u{1B}[?2004;1$y\u{1B}[?1;2c".utf8)

  assertInlineSnapshot(of: eventLog(parser.feed(contentsOf: bytes)), as: .lines) {
    """
    private mode status(mode: 2004, state: set)
    primary device attributes([1, 2])
    """
  }
}

private func kittyGraphicsResponse(from event: InputEvent) -> KittyGraphicsResponse? {
  guard case .kittyGraphicsResponse(let response) = event else {
    return nil
  }
  return response
}

private func kittyGraphicsAPC(_ payload: String) -> [UInt8] {
  apc("G" + payload)
}

private func apc(_ payload: String) -> [UInt8] {
  [0x1B, 0x5F] + Array(payload.utf8) + [0x1B, 0x5C]
}

private let bracketedPasteStart = Array("\u{1B}[200~".utf8)
private let bracketedPasteEnd = Array("\u{1B}[201~".utf8)

private func bracketedPaste(_ string: String) -> [UInt8] {
  bracketedPasteStart + Array(string.utf8) + bracketedPasteEnd
}

private func eventLog(_ events: [InputEvent]) -> String {
  events.map(eventLogLine).joined(separator: "\n")
}

private func eventLogLine(_ event: InputEvent) -> String {
  switch event {
  case .colorReport(let reply):
    return "color report(\(reply.role), \(reply.color))"

  case .colorSchemeChanged(let scheme):
    return "color scheme changed(\(scheme))"

  case .focusGained:
    return "focus gained"

  case .focusLost:
    return "focus lost"

  case .key(let key):
    let kind = key.kind == .press ? "" : ", kind: \(key.kind)"
    return "key(\(key.code), modifiers: \(modifierLog(key.modifiers))\(kind))"

  case .kittyGraphicsResponse(let response):
    let id = response.id.map { String($0.rawValue) } ?? "nil"
    let placement = response.placement.map { String($0.rawValue) } ?? "nil"
    return
      "kitty graphics response(id: \(id), placement: \(placement), success: \(response.success), message: \(String(reflecting: response.message)))"

  case .kittyKeyboardEnhancementFlags(let flags):
    return "kitty keyboard enhancement flags(\(flags))"

  case .primaryDeviceAttributes(let attributes):
    let values = attributes.map { String($0) }.joined(separator: ", ")
    return "primary device attributes([\(values)])"

  case .privateModeStatus(let status):
    return "private mode status(mode: \(status.mode), state: \(status.state))"

  case .mouse(let mouse):
    return
      "mouse(\(mouseKindLog(mouse.kind)) at column: \(mouse.position.column), row: \(mouse.position.row), modifiers: \(modifierLog(mouse.modifiers)))"

  case .paste(let string):
    return "paste(\(String(reflecting: string)))"

  case .resize(let size):
    return "resize(columns: \(size.columns), rows: \(size.rows))"

  case .unknown(let bytes):
    return "unknown(\(hex(bytes)))"
  }
}
private func mouseKindLog(_ kind: MouseEventKind) -> String {
  switch kind {
  case .drag(let button):
    "drag(\(button))"
  case .move:
    "move"
  case .press(let button):
    "press(\(button))"
  case .release(let button):
    if let button {
      "release(\(button))"
    } else {
      "release(nil)"
    }
  case .scroll(let direction):
    "scroll(\(direction))"
  }
}

private func modifierLog(_ modifiers: Modifiers) -> String {
  var names: [String] = []
  if modifiers.contains(.shift) {
    names.append("shift")
  }
  if modifiers.contains(.alt) {
    names.append("alt")
  }
  if modifiers.contains(.control) {
    names.append("control")
  }
  if modifiers.contains(.super) {
    names.append("super")
  }
  if modifiers.contains(.hyper) {
    names.append("hyper")
  }
  if modifiers.contains(.meta) {
    names.append("meta")
  }
  if modifiers.contains(.capsLock) {
    names.append("capsLock")
  }
  if modifiers.contains(.numLock) {
    names.append("numLock")
  }
  return names.isEmpty ? "none" : names.joined(separator: "+")
}

private func hex(_ bytes: [UInt8]) -> String {
  bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
}

/// A chunk takes shortcuts that a byte on its own does not.
@Test(arguments: [
  "typed é✓ text", "\u{1B}[200~a\u{1B}[201x\u{1B}\u{1B}[201~b", "\u{1B}[200~cut",
  "\u{1B}[<35;10;5M\u{1B}[97;1:1u\u{1B}[12\u{1B}[A", "a\u{1B}[1;\u{3}b",
  "\u{1B}[200~\u{1B}[201~x",
  "\u{1B}[" + String(repeating: "1", count: 5_000) + "u",
])
func `a chunk parses as its bytes do one at a time`(input: String) {
  var whole = InputParser()
  var single = InputParser()

  let events = whole.feed(contentsOf: Array(input.utf8))

  expectNoDifference(events, input.utf8.flatMap { single.feed($0) })
  expectNoDifference(whole.flush(), single.flush())
}
