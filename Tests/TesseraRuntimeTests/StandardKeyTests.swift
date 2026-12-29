import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// One key as a terminal with the kitty keyboard protocol sends it, and the one pattern of
/// ``patterns`` that takes it.
private struct Sent: CustomTestStringConvertible {
  let sequence: String
  let taken: String

  var testDescription: String {
    "\(sequence.debugDescription) as \(taken)"
  }

  init(_ sequence: String, _ taken: String) {
    self.sequence = sequence
    self.taken = taken
  }
}

private let patterns: [(name: String, pattern: KeyPattern)] = [
  ("0", KeyPattern(.character("0"))), ("1", KeyPattern(.character("1"))),
  ("2", KeyPattern(.character("2"))), ("3", KeyPattern(.character("3"))),
  ("4", KeyPattern(.character("4"))), ("5", KeyPattern(.character("5"))),
  ("6", KeyPattern(.character("6"))), ("7", KeyPattern(.character("7"))),
  ("8", KeyPattern(.character("8"))), ("9", KeyPattern(.character("9"))),
  (".", KeyPattern(.character("."))), (",", KeyPattern(.character(","))),
  ("+", KeyPattern(.character("+"))), ("-", KeyPattern(.character("-"))),
  ("*", KeyPattern(.character("*"))), ("/", KeyPattern(.character("/"))),
  ("=", KeyPattern(.character("="))), ("enter", KeyPattern(.enter)),
  ("up", KeyPattern(.up)), ("down", KeyPattern(.down)), ("left", KeyPattern(.left)),
  ("right", KeyPattern(.right)), ("page up", KeyPattern(.pageUp)),
  ("page down", KeyPattern(.pageDown)), ("home", KeyPattern(.home)),
  ("end", KeyPattern(.end)), ("insert", KeyPattern(.insert)),
  ("delete", KeyPattern(.delete)),
  ("ctrl-enter", KeyPattern(.enter, modifiers: .control)),
  ("shift-up", KeyPattern(.up, modifiers: .shift)),
  ("ctrl-c", KeyPattern(.character("c"), modifiers: .control)),
  ("ctrl-z", KeyPattern(.character("z"), modifiers: .control)),
  ("ctrl-shift-z", KeyPattern(.character("z"), modifiers: [.control, .shift])),
  ("ctrl-a", KeyPattern(.character("a"), modifiers: .control)),
  ("ctrl-q", KeyPattern(.character("q"), modifiers: .control)),
  ("ctrl-#", KeyPattern(.character("#"), modifiers: .control)),
  ("ctrl-\\", KeyPattern(.character("\\"), modifiers: .control)),
  ("alt-c", KeyPattern(.character("c"), modifiers: .alt)),
  ("alt-es", KeyPattern(.character("с"), modifiers: .alt)),
]

/// The number pad, by the codes of the protocol from 57399, with Num Lock on and off.
private let numberPad: [Sent] = [
  "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "/", "*", "-", "+", "enter", "=",
  ",", "left", "right", "up", "down", "page up", "page down", "home", "end", "insert",
  "delete",
].enumerated().flatMap { offset, name in
  [
    Sent("\u{1B}[\(57_399 + offset)u", name),
    Sent("\u{1B}[\(57_399 + offset);129u", name),
  ]
}

/// Chords as a layout with another script, or another arrangement, sends them.
private let chords: [Sent] = [
  Sent("\u{1B}[57414;5u", "ctrl-enter"),
  Sent("\u{1B}[57419;2u", "shift-up"),
  Sent("\u{1B}[1089::99;5u", "ctrl-c"),
  Sent("\u{1B}[1103::122;5u", "ctrl-z"),
  Sent("\u{1B}[1103:1071:122;6u", "ctrl-shift-z"),
  Sent("\u{1B}[1103::122;6u", "ctrl-shift-z"),
  Sent("\u{1B}[1092::97;133u", "ctrl-a"),
  // A character in ASCII is its own, whatever a US layout has in its place.
  Sent("\u{1B}[97::113;5u", "ctrl-a"),
  Sent("\u{1B}[35::92;5u", "ctrl-#"),
  // Alt with a character outside ASCII is that character.
  Sent("\u{1B}[1089::99;3u", "alt-es"),
]

/// The events the input decoder reads from `bytes`.
private func decoded(_ bytes: String) -> [InputEvent] {
  var parser = InputParser()
  return parser.feed(contentsOf: Array(bytes.utf8))
}

/// A focusable view that declares `keys`, each an event of its own name, and records the
/// events it is told.
private struct Bound: DescribedView {
  final class Told {
    var names: [String] = []
  }

  let keys: [(name: String, pattern: KeyPattern)]
  var owned: [KeyPattern] = []
  var capturesInput = false
  let told: Told

  var viewDescription: ViewDescription {
    ViewDescription(role: "bound", label: "bound")
  }

  var isFocusable: Bool {
    true
  }

  var declaredKeys: [KeyDeclaration] {
    keys.map {
      KeyDeclaration($0.pattern, label: $0.name, event: DescribedEvent(name: $0.name))
    }
  }

  var ownedKeys: [KeyPattern] {
    owned
  }

  var body: some View {
    TextRows("bound")
  }

  /// A view that captures input takes every key.
  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    capturesInput ? DescribedEvent(name: "captured") : nil
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.names.append(event.name)
    return .handled
  }
}

/// An application whose view takes no key, which records the keys it applies.
private final class Applying: Application {
  private(set) var keys: [Key] = []

  var body: some View {
    TextRows("applying")
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event {
      keys.append(key)
    }
  }
}

/// A graph of one focused ``Bound``.
@MainActor
private func graph(_ view: Bound) -> ViewGraph {
  let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 20, rows: 2))
  graph.layoutIfNeeded()
  return graph
}

/// The names of the keys a view declaring `keys` is told as `bytes` are dispatched.
@MainActor
private func told(
  _ bytes: String, declaring keys: [(name: String, pattern: KeyPattern)]
) -> [String] {
  let told = Bound.Told()
  let graph = graph(Bound(keys: keys, told: told))
  for event in decoded(bytes) {
    _ = graph.dispatch(event)
  }
  return told.names
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct StandardKeyTests {
  @Test(arguments: numberPad + chords)
  fileprivate func `a key is taken as the key it stands for`(sent: Sent) {
    #expect(told(sent.sequence, declaring: patterns) == [sent.taken])
  }

  @Test(arguments: [
    // The number pad's Enter and right arrow, then the main arrow with Num Lock and with
    // Caps Lock on, then Ctrl-Q on a Cyrillic layout.
    ("\u{1B}[57414u", Key(code: .enter)),
    ("\u{1B}[57418;129u", Key(code: .right)),
    ("\u{1B}[1;129C", Key(code: .right)),
    ("\u{1B}[1;65C", Key(code: .right)),
    ("\u{1B}[1081::113;5u", Key(code: .character("q"), modifiers: .control)),
  ])
  func `an application applies the key a key stands for`(sequence: String, applied: Key) {
    let app = Applying()
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 20, rows: 2))
    graph.layoutIfNeeded()
    for event in decoded(sequence) {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    #expect(app.keys == [applied])
  }

  @Test
  func `a view that binds a number pad key keeps it from the key it stands for`() {
    let keys = [
      ("enter", KeyPattern(.enter)), ("pad enter", KeyPattern(.keypad(.enter))),
    ]

    #expect(told("\u{1B}[57414;129u\r", declaring: keys) == ["pad enter", "enter"])
  }

  @Test
  func
    `a view that binds the letter of another script keeps it from the one in its place`()
  {
    let keys = [
      ("z", KeyPattern(.character("z"), modifiers: .control)),
      ("ya", KeyPattern(.character("я"), modifiers: .control)),
    ]

    #expect(told("\u{1B}[1103::122;5u", declaring: keys) == ["ya"])
  }

  @Test(arguments: [
    // German Ctrl-ß, ö and ü are where a US layout has `-`, `;` and `[`.
    "\u{1B}[223::45;5u", "\u{1B}[246::59;5u", "\u{1B}[252::91;5u",
    // Spanish Ctrl-ç and the acute dead key, and Ctrl with the signs € and §.
    "\u{1B}[231::92;5u", "\u{1B}[180::39;5u", "\u{1B}[8364::53;5u", "\u{1B}[167::96;5u",
    // Hungarian ő and Vietnamese ạ.
    "\u{1B}[337::91;5u", "\u{1B}[7841::53;5u",
  ])
  func `a chord of a Latin layout is not taken by its place`(sequence: String) {
    let places = ["-", ";", "[", "\\", "'", "5", "`"].map {
      (name: $0, pattern: KeyPattern(.character(Character($0)), modifiers: .control))
    }

    #expect(told(sequence, declaring: places).isEmpty)
  }

  @Test(arguments: [
    // Greek, Hebrew, Arabic, and a Thai vowel, which is a mark and not a letter.
    "\u{1B}[968::99;5u", "\u{1B}[1489::99;5u", "\u{1B}[1572::99;5u", "\u{1B}[3636::99;5u",
  ])
  func `a chord of another script is taken by its place`(sequence: String) {
    let keys = [(name: "c", pattern: KeyPattern(.character("c"), modifiers: .control))]

    #expect(told(sequence, declaring: keys) == ["c"])
  }

  @Test(arguments: [
    // Cyrillic and Greek letters where a US layout has C.
    ("\u{1B}[1089::99;5u", true), ("\u{1B}[968::99;5u", true),
    ("\u{1B}[99::1089;5u", true),
    // Another ASCII letter where a US layout has C.
    ("\u{1B}[106::99;5u", false),
  ])
  func `ctrl-c by place interrupts`(sequence: String, isInterrupt: Bool) {
    let graph = graph(Bound(keys: [], told: Bound.Told()))
    for event in decoded(sequence) {
      _ = graph.dispatch(event)
    }

    #expect(graph.lastDispatch?.isUntakenInterrupt == isInterrupt)
    #expect(graph.lastDispatch?.isUntakenPause == false)
  }

  @Test
  func `ctrl-z by place pauses, unless a view owns ctrl-z`() {
    let events = decoded("\u{1B}[1103::122;5u")
    let plain = graph(Bound(keys: [], told: Bound.Told()))
    let owner = graph(
      Bound(
        keys: [], owned: [KeyPattern(.character("z"), modifiers: .control)],
        told: Bound.Told()))
    for event in events {
      _ = plain.dispatch(event)
    }

    #expect(plain.lastDispatch?.isUntakenPause == true)
    #expect(
      events.map { if case .key(let key) = $0 { owner.ownsKey(key) } else { false } }
        == [true])
  }

  @Test
  func `ctrl-c by place is not captured`() {
    let graph = graph(Bound(keys: [], capturesInput: true, told: Bound.Told()))
    let stages = decoded("\u{1B}[1089::99;5u\u{1B}[1103::122;5u").map { event in
      _ = graph.dispatch(event)
      return graph.lastDispatch?.stage
    }

    #expect(stages == [.focused, .inputCapture])
  }
}
