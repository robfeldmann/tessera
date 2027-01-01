import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A field, or an editor, and what it has been made to hold.
@MainActor
private final class FieldApp: @MainActor Application {
  let isEditor: Bool
  var text = ""
  var submits = 0

  var body: some View {
    let binding = Binding(get: { self.text }, set: { self.text = $0 })
    if isEditor {
      Editor(text: binding)
    } else {
      Input(text: binding).onSubmit { self.submits += 1 }
    }
  }

  init(isEditor: Bool = false) {
    self.isEditor = isEditor
  }

  func apply(_ event: InputEvent) {}
}

/// The text a field holds after each of `sequences` is read and routed to it in turn.
@MainActor
private func texts(of app: FieldApp, after sequences: [String]) -> [String] {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: 40, rows: 4))
  graph.layoutIfNeeded()
  return sequences.map { sequence in
    var parser = InputParser()
    for event in parser.feed(contentsOf: Array(sequence.utf8)) {
      _ = Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }
    return app.text
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Fields and the standard key` {
  @Test
  func `a field takes the number pad as the keys it stands for`() {
    let app = FieldApp()

    let typed = texts(
      of: app,
      after: [
        // 1, 2, a decimal point and a minus sign, with Num Lock on.
        "\u{1B}[57400;129u\u{1B}[57401;129u\u{1B}[57409;129u\u{1B}[57412;129u",
        // Left, then 3.
        "\u{1B}[57417u\u{1B}[57402u",
        // Home, then Delete.
        "\u{1B}[57423u\u{1B}[57426u",
        // End, then Enter.
        "\u{1B}[57424u\u{1B}[57414;129u",
      ])

    expectNoDifference(typed, ["12.-", "12.3-", "2.3-", "2.3-"])
    #expect(app.submits == 1)
  }

  @Test
  func `an editor takes the number pad's Enter and arrows`() {
    let typed = texts(
      of: FieldApp(isEditor: true),
      after: ["a\u{1B}[57414u" + "b", "\u{1B}[57419u" + "c"])

    expectNoDifference(typed, ["a\nb", "ac\nb"])
  }

  @Test
  func `the keys that edit work by their place on a layout with another script`() {
    let typed = texts(
      of: FieldApp(),
      after: [
        "один два",
        // Ctrl-W, the word back.
        "\u{1B}[1094::119;5u",
        // Ctrl-A, the start of the row, then a letter.
        "\u{1B}[1092::97;5u" + "я",
        // Ctrl-K, the rest of the row.
        "\u{1B}[1083::107;5u",
      ])

    expectNoDifference(typed, ["один два", "один ", "яодин ", "я"])
  }
}
