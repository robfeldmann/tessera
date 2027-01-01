import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private var theirs: some View {
  Message("Noor", time: "15:04", side: .leading) {
    Text("It stops.")
  }
}

@MainActor private var mine: some View {
  Message("Ada", time: "15:05", side: .trailing) {
    Text("Where?")
  }
}

@Observable
private final class Model {
  var style = MessageStyle.automatic
  var text = ""
}

@MainActor
@Suite
struct `Message styles` {
  @Test
  func `a style reaches every message under it, and the nearest one wins`() {
    let view = VStack {
      theirs
      mine.messageStyle(.flat)
      VStack { theirs }.messageStyle(.automatic)
    }
    .messageStyle(.bubble)

    #expect(sentLooks(of: "message", in: view) == [.name("bubble"), .name("flat"), nil])
  }

  /// What the two messages show: a block stands a column in from each side of its words.
  @Test(
    arguments: [
      (
        MessageStyle.automatic, nil,
        [
          "     Noor  15:04",
          "     It stops.",
          "                       Where?",
          "                         15:05",
        ]
      ),
      (
        .bubble, "bubble",
        [
          "     Noor  15:04",
          "      It stops.",
          "                       Where?",
          "                         15:05",
        ]
      ),
      (
        .flat, "flat",
        [
          "     Noor  15:04",
          "     It stops.",
          "     Ada  15:05",
          "     Where?",
        ]
      ),
    ] as [(MessageStyle, String?, [String])])
  func `a message draws the look it is sent as`(
    style: MessageStyle, sent: String?, lines: [String]
  ) {
    let view = VStack {
      theirs
      mine
    }
    .messageStyle(style)

    let looks = sentLooks(of: "message", in: view)
    #expect(looks == Array(repeating: sent.map { .name($0) }, count: 2))
    let drawn = drawnText(view, columns: 30, rows: 8).split(separator: "\n").map(
      String.init)
    #expect(drawn == lines)
  }

  @Test(arguments: [MessageStyle.automatic, .bubble, .flat], [24, 80])
  func `a click lands on the reaction and the action drawn under it`(
    style: MessageStyle, columns: Int
  ) throws {
    var heard: [String] = []
    let screen = StyledScreen(columns: columns, rows: 10) {
      Message("Ada", time: "15:05", side: .trailing) {
        Text("Where does the lamp turn?")
      }
      .reactions(
        refusing([MessageReaction("Good idea", count: 1)]) {
          heard.append("\($0) \($1 ? "on" : "off")")
        }
      )
      .actions([IconAct("reply", help: "Reply")], reveal: .always)
      .onAction { heard.append($0.name) }
      .messageStyle(style)
    }
    try screen.click("Good idea")
    try screen.click("Reply")
    #expect(heard == ["Good idea on", "reply"])
  }

  @Test
  func `what a message holds keeps its focus and its text as the style changes`() {
    let model = Model()
    let screen = StyledScreen(columns: 30, rows: 8) {
      Message("Noor", side: .leading) {
        Input(text: model.text).onChange { model.text = $0 }
      }
      .messageStyle(model.style)
    }
    screen.press(.tab)
    screen.press(.character("a"))
    let focused = screen.graph.focusedIdentity

    for (style, typed) in [(MessageStyle.bubble, "b"), (.flat, "c"), (.automatic, "d")] {
      model.style = style
      _ = screen.text
      #expect(screen.graph.focusedIdentity == focused)
      screen.press(.character(Character(typed)))
    }
    #expect(focused != nil)
    #expect(model.text == "abcd")
  }
}
