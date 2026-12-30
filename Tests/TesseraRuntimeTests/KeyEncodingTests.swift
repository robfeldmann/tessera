import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// One key as a terminal sends it, and the names of the patterns that take it when each
/// is the only key declared.
private struct Encoding {
  enum Bytes {
    case kitty(code: String, modifiers: Int)
    case legacy(String)
  }

  /// The key code parameter of the kitty sequence, or the bytes of a key sent without it.
  let bytes: Bytes
  let taken: Set<String>

  static func kitty(_ code: String, _ modifiers: Int, _ taken: Set<String>) -> Self {
    Self(bytes: .kitty(code: code, modifiers: modifiers), taken: taken)
  }

  static func legacy(_ bytes: String, _ taken: Set<String>) -> Self {
    Self(bytes: .legacy(bytes), taken: taken)
  }
}

/// The modifier bits of the kitty keyboard protocol.
private let shift = 1
private let alt = 2
private let control = 4
private let capsLock = 64
private let numLock = 128

private let patterns: [(name: String, pattern: KeyPattern)] = [
  ("ctrl-z", KeyPattern(.character("z"), modifiers: .control)),
  ("ctrl-shift-z", KeyPattern(.character("z"), modifiers: [.control, .shift])),
  ("ctrl-Z", KeyPattern(.character("Z"), modifiers: .control)),
  ("ctrl-_", KeyPattern(.character("_"), modifiers: .control)),
  ("ctrl-minus", KeyPattern(.character("-"), modifiers: .control)),
  ("alt-a", KeyPattern(.character("a"), modifiers: .alt)),
  ("alt-A", KeyPattern(.character("A"), modifiers: .alt)),
  ("?", KeyPattern(.character("?"))),
]

private let undo: Set = ["ctrl-shift-z", "ctrl-Z"]

private let encodings: [Encoding] = [
  .kitty("122", control, ["ctrl-z"]),
  .kitty("122", control | shift, undo),
  .kitty("122:90", control | shift, undo),
  .legacy("\u{1A}", ["ctrl-z"]),
  .kitty("45", control, ["ctrl-_", "ctrl-minus"]),
  .kitty("45", control | shift, ["ctrl-_", "ctrl-minus"]),
  .kitty("45:95", control | shift, ["ctrl-_"]),
  .kitty("95", control, ["ctrl-_"]),
  .legacy("\u{1F}", ["ctrl-_"]),
  .kitty("97", alt, ["alt-a"]),
  .kitty("97", alt | shift, ["alt-A"]),
  .kitty("97:65", alt | shift, ["alt-A"]),
  .legacy("\u{1B}a", ["alt-a"]),
  .legacy("\u{1B}A", ["alt-A"]),
  .kitty("47:63", shift, ["?"]),
  .legacy("?", ["?"]),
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

  var body: some View {
    TextRows("bound")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.names.append(event.name)
    return .handled
  }
}

/// A page that declares Ctrl-minus under an open layer that declares Ctrl-_.
private struct Layered: DescribedView {
  let told: Bound.Told

  var viewDescription: ViewDescription {
    ViewDescription(role: "layered", label: "layered")
  }

  var body: some View {
    Bound(keys: [("minus", KeyPattern(.character("-"), modifiers: .control))], told: told)
      .layer(
        isOpen: true, policy: .exclusive, placement: .screen(.center),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: {
          Bound(
            keys: [("underscore", KeyPattern(.character("_"), modifiers: .control))],
            told: told)
        })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// The names of the keys a view declaring `keys` is told as `events` are dispatched.
@MainActor
private func told(
  _ events: [InputEvent], declaring keys: [(name: String, pattern: KeyPattern)]
) -> [String] {
  let told = Bound.Told()
  let graph = ViewGraph(
    root: { Bound(keys: keys, told: told) }, size: TerminalSize(columns: 20, rows: 2))
  graph.layoutIfNeeded()
  for event in events {
    _ = graph.dispatch(event)
  }
  return told.names
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct KeyEncodingTests {
  @Test
  func `each encoding of a key is taken by the patterns that name it`() {
    var wrong: [String] = []
    for encoding in encodings {
      // A key sent as bytes of its own says nothing of the locks or of a repeat.
      let variants: [(bytes: String, isRelease: Bool)] =
        switch encoding.bytes {
        case .legacy(let bytes):
          [(bytes, false)]
        case .kitty(let code, let modifiers):
          [0, capsLock, numLock, capsLock | numLock].flatMap { locks in
            (1...3).map { kind in
              ("\u{1B}[\(code);\(1 + modifiers + locks):\(kind)u", kind == 3)
            }
          }
        }
      for (bytes, isRelease) in variants {
        let events = decoded(bytes)
        let taken = Set(
          patterns.filter { !told(events, declaring: [$0]).isEmpty }.map(\.name))
        let expected = isRelease ? [] : encoding.taken
        if events.count != 1 || taken != expected {
          wrong.append(
            "\(bytes.debugDescription): \(taken.sorted()), not \(expected.sorted())")
        }
      }
    }

    #expect(wrong.isEmpty)
  }

  @Test
  func `a chord on a letter is taken where the layout's capital is another letter's`() {
    // Turkish pairs `i` with `İ` and `ı` with `I`, and Greek ends a word on `ς`, whose
    // capital `Σ` is the capital of `σ` too.
    for (letter, sent) in [("i", "105:304"), ("ı", "305:73"), ("ς", "962:931")] {
      let chord = KeyPattern(
        .character(Character(letter)), modifiers: [.control, .shift])

      #expect(
        told(decoded("\u{1B}[\(sent);6u"), declaring: [(letter, chord)]) == [letter])
    }
  }

  @Test
  func `ctrl-minus reaches ctrl-underscore inside an open layer`() {
    let told = Bound.Told()
    let graph = ViewGraph(
      root: { Layered(told: told) }, size: TerminalSize(columns: 20, rows: 3))
    graph.layoutIfNeeded()
    for event in decoded("\u{1B}[45;5u") {
      _ = graph.dispatch(event)
    }

    // The layer keeps the page's keys out, so the page's ctrl-minus does not count.
    #expect(told.names == ["underscore"])
  }

  @Test
  func `a view that declares ctrl-minus keeps it from ctrl-underscore`() {
    let minus = ("minus", KeyPattern(.character("-"), modifiers: .control))
    let underscore = ("underscore", KeyPattern(.character("_"), modifiers: .control))
    let events = [
      "\u{1B}[45;5u", "\u{1B}[45;6u", "\u{1B}[45:95;6u", "\u{1B}[95;5u", "\u{1F}",
    ].flatMap(decoded)

    #expect(
      told(events, declaring: [underscore, minus])
        == ["minus", "underscore", "underscore", "underscore", "underscore"])
  }
}
