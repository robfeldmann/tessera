import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The Work page's kinds as the reference lists them, in its order, each prop under its wire
/// name beside the kind's.
let workTable: [KindTableRow] = [
  KindTableRow(
    "stacktrace",
    Stacktrace.self,
    props: [
      TableProp("error", "error", .record, fields: spelled("message", "type")),
      TableProp(
        "frames",
        "frames",
        .list,
        fields: spelled("app", "code", "col", "file", "fn", "line")
      ),
      TableProp("selected", "selected", .integer),
      TableProp("lang", "language", .string),
      TableProp("variant", "variant", .name, names: spelled("frames", "mono", "split")),
    ]
  ),
  KindTableRow(
    "checklist",
    ChecklistControl.self,
    props: [
      TableProp(
        "phases", "phases", .list, fields: spelled("collapsed", "id", "items", "title")),
      TableProp("mode", "mode", .name, names: spelled("full", "hud", "reminder")),
      TableProp("note", "note", .spans),
    ]
  ),
  KindTableRow(
    "message",
    Message<EmptyView, EmptyView>.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("auto", "bubble", "flat")),
      TableProp("side", "side", .name, names: spelled("end", "start")),
      TableProp("author", "author", .string),
      TableProp("time", "time", .string),
      TableProp("continued", "continued", .bool),
      TableProp("reactions", "reactions", .list, fields: spelled("count", "on", "text")),
      TableProp("actions", "actions", .list, fields: SharedSpellings.iconActFields),
      TableProp("reveal", "reveal", .name, names: spelled("always", "hover")),
      TableProp("status", "status", .string),
      TableProp("pending", "pending", .bool),
    ],
    slots: ["avatar": "avatar"],
    common: ["key"]
  ),
  KindTableRow(
    "questions",
    QuestionsControl<EmptyView>.self,
    props: [
      TableProp(
        "items",
        "items",
        .list,
        fields: spelled(
          "choices", "description", "id", "multi", "other", "prompt", "required"
        )
      ),
      TableProp("step", "step", .integer),
      TableProp(
        "answers",
        "answers",
        .list,
        fields: ["<question id>": "question", "<answer>": "answer"]
      ),
      TableProp("variant", "variant", .name, names: spelled("inline", "list", "steps")),
      TableProp("hint", "hint", .string),
      TableProp("submit", "submit", .string),
    ]
  ),
]

/// Views that together set every prop and fill every slot of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    Stacktrace(
      StackError(type: "TypeError", message: "x is not a function"),
      frames: [
        StackFrame(function: "main", file: "app.swift", line: 3, column: 1)
          .library(false)
          .source(StackSource(["let x = 1", "x()"], firstLine: 1, failedLine: 2))
      ],
      selection: .constant(0)
    )
    .language("swift")
    .stacktraceStyle(.split),
    ChecklistControl(
      mode: .reminder,
      phases: [
        ChecklistControlPhase(
          "build",
          title: "Build",
          items: [
            ChecklistControlStep("Compile", id: "compile", status: .running, note: "slow")
          ]
        )
        .collapsed()
      ]
    )
    .note("1/3"),
    Message("Ana", time: "14:02", side: .trailing) {
      TextRows("hi")
    } avatar: {
      TextRows("A")
    }
    .continued()
    .reactions(refusing([MessageReaction("👍", count: 2, isOn: true)]))
    .actions([IconAct("copy", icon: .folder, help: "Copy")], reveal: .hover)
    .status("Seen 16:28")
    .pending()
    .messageStyle(.bubble),
    QuestionsControl(
      items: [
        QuestionsControlItem(
          id: "color",
          prompt: "Which color?",
          choices: [
            "red", QuestionsControlChoice(value: "blue", label: "Blue", detail: "Cool"),
          ]
        )
        .description("Pick one")
        .multi()
        .other(.placeholder("Another"))
        .required()
      ],
      step: 0,
      answers: ["color": ["red"]],
      hint: "Press a key",
      submit: "Send"
    )
    .questionsStyle(.steps),
  ]
}

@MainActor
@Suite
struct `Work kinds` {
  @Test
  func `every Work kind states and describes the props and slots its page lists`()
    throws
  {
    try checkTable(workTable, page: .work, samples: samples)
  }

  @Test
  func `the Work page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(WorkKinds.kinds) == 0)
  }

  @Test
  func `a questionnaire's answers describe in the order of the question ids`() throws {
    let questions = QuestionsControl(answers: ["b": "x", "a": ["y", "z"]])
    let description = try #require(describedRoot(questions).viewDescription)
    #expect(
      description.props["answers"]
        == .list([
          .record([
            "question": .string("a"),
            "answer": .record(["many": .list([.string("y"), .string("z")])]),
          ]),
          .record(["question": .string("b"), "answer": .record(["one": .string("x")])]),
        ])
    )
  }
}
