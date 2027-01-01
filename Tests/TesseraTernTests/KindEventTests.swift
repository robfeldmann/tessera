import CustomDump
import TernWire
import Tessera
import TesseraRuntime
import TesseraTern
@_spi(Kinds) import TesseraWidgets
import Testing

@testable import TesseraCore

/// What a handler heard, in the order it heard it.
@MainActor
final class Heard {
  var calls: [String] = []

  func note(_ values: Any...) {
    calls.append(values.map { "\($0)" }.joined(separator: " "))
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct KindEventTests {
  @Test
  func `an attachment hears remove, retry and its own acts`() {
    let heard = Heard()
    let attachment = Attachment("chart.png")
      .state(.failed)
      .removable()
      .actions([IconAct("open"), IconAct("share=chart")])
      .onAction { action in heard.note(action.name) }

    #expect(attachment.receive(action("remove")) == .handled)
    #expect(attachment.receive(action("retry")) == .handled)
    #expect(attachment.receive(action("share", value: .string("chart"))) == .handled)
    #expect(attachment.receive(action("delete")) == .ignored)
    expectNoDifference(heard.calls, ["remove", "retry", "share=chart"])
  }

  @Test
  func `an attachment takes remove and retry only when it offers them`() {
    let heard = Heard()
    let attachment = Attachment("chart.png").onAction { action in heard.note(action.name)
    }

    #expect(attachment.receive(action("remove")) == .ignored)
    #expect(attachment.receive(action("retry")) == .ignored)
    expectNoDifference(heard.calls, [])
  }

  @Test
  func `the button written as the whole act is taken before the bare one`() {
    let heard = Heard()
    let onAction: (ActionName) -> Void = { action in heard.note(action.name) }
    let both = Attachment("chart.png")
      .actions([IconAct("share"), IconAct("share=chart")])
      .onAction(onAction)
    let chartOnly = Attachment("chart.png")
      .actions([IconAct("share=chart")])
      .onAction(onAction)

    #expect(both.receive(action("share", value: .string("chart"))) == .handled)
    #expect(both.receive(action("share", value: .string("table"))) == .handled)
    #expect(chartOnly.receive(action("share", value: .string("table"))) == .ignored)
    #expect(chartOnly.receive(action("share")) == .ignored)
    expectNoDifference(heard.calls, ["share=chart", "share"])
  }

  @Test
  func `a message hears its action buttons and a reaction flipped on or off`() {
    let heard = Heard()
    let reactions = Binding(
      get: { [MessageReaction("👍", isOn: true)] },
      set: { heard.note($0[0].text, $0[0].isOn) })
    let message = Message { Text("Done.") }
      .actions([IconAct("retry"), IconAct(.copy)])
      .reactions(reactions)
      .onAction { action in heard.note(action.name) }

    #expect(message.receive(action("retry")) == .handled)
    #expect(message.receive(action("copy")) == .ignored)
    let reaction = ChangeEvent(
      surface: "s1", id: "main.0", value: .string("👍"), on: false)
    #expect(message.receive(DescribedEvent(wire: .change(reaction))) == .handled)
    let unknown = ChangeEvent(
      surface: "s1", id: "main.0", value: .string("👎"), on: true)
    #expect(message.receive(DescribedEvent(wire: .change(unknown))) == .ignored)
    expectNoDifference(heard.calls, ["retry", "👍 false"])
  }

  @Test
  func `a checklist hears its capsule opened or closed`() {
    let heard = Heard()
    let checklist = ChecklistControl(mode: .hud).onActivate { item in heard.note(item) }
    let activate = ItemEvent(surface: "s1", id: "main.0", item: .string("hud"))

    #expect(checklist.receive(DescribedEvent(wire: .activate(activate))) == .handled)
    expectNoDifference(heard.calls, ["hud"])
  }

  @Test
  func `a checklist takes no other event, no other item and nothing without a capsule`() {
    let heard = Heard()
    let onActivate: (String) -> Void = { item in heard.note(item) }
    let capsule = ChecklistControl(mode: .hud).onActivate(onActivate)
    let hud = ItemEvent(surface: "s1", id: "main.0", item: .string("hud"))
    let other = ItemEvent(surface: "s1", id: "main.0", item: .string("nope"))

    #expect(capsule.receive(DescribedEvent(wire: .select(hud))) == .ignored)
    #expect(capsule.receive(DescribedEvent(wire: .activate(other))) == .ignored)
    #expect(
      ChecklistControl(mode: .full).onActivate(onActivate)
        .receive(DescribedEvent(wire: .activate(hud))) == .ignored)
    expectNoDifference(heard.calls, [])
  }

  @Test
  func `a stack trace hears a frame selected and a frame activated`() {
    let heard = Heard()
    let trace = Stacktrace(
      frames: [
        StackFrame(function: "a"), StackFrame(function: "b"), StackFrame(function: "c"),
      ]
    )
    .onSelect { frame in heard.note("select", frame) }
    .onActivate { frame in heard.note("activate", frame) }
    // A stack trace keeps state, so an event reaches it with that state, as in a graph.
    var state = trace.makeViewState()
    trace.reconcile(&state, isFocused: false, in: EnvironmentValues())
    func hear(_ event: TernWire.Event) -> EventDisposition {
      var host = HostRequests(node: .root, copyLimit: nil)
      return trace.receive(DescribedEvent(wire: event), state: &state, asking: &host)
    }
    let selected = ItemEvent(surface: "s1", id: "main.0", item: .integer(2))
    let activated = ItemEvent(surface: "s1", id: "main.0", item: .string("0"))

    #expect(hear(.select(selected)) == .handled)
    #expect(hear(.activate(activated)) == .handled)
    for item in [TernWire.JSONValue.integer(3), .integer(-1), .string("+4")] {
      let missing = ItemEvent(surface: "s1", id: "main.0", item: item)
      #expect(hear(.select(missing)) == .ignored)
      #expect(hear(.activate(missing)) == .ignored)
    }
    let change = ChangeEvent(surface: "s1", id: "main.0", value: .integer(1))
    #expect(hear(.change(change)) == .ignored)
    expectNoDifference(heard.calls, ["select 2", "activate 0"])
  }

  @Test
  func `questions hear the acts that leave a question, with its id`() {
    let heard = Heard()
    let questions = questions().onAction { action, item in heard.note(action.name, item) }

    for act in ["next", "back", "skip"] {
      #expect(questions.receive(action(act, item: "boat")) == .handled)
      #expect(questions.receive(action(act, item: "raft")) == .ignored)
    }
    expectNoDifference(heard.calls, ["next boat", "back boat", "skip boat"])
  }

  @Test
  func `questions hear one answer and several picks`() {
    let heard = Heard()
    let questions = questions().onChange { item, value in
      heard.note(item, value.map { "\($0)" } ?? "none")
    }
    let one = ChangeEvent(
      surface: "s1", id: "main.0", value: .string("ketch"), item: "boat")
    let many = ChangeEvent(
      surface: "s1", id: "main.0", value: .array([.string("jib"), .string("main")]),
      item: "sails")

    #expect(questions.receive(DescribedEvent(wire: .change(one))) == .handled)
    #expect(questions.receive(DescribedEvent(wire: .change(many))) == .handled)
    expectNoDifference(
      heard.calls,
      [
        "boat \(QuestionsControlAnswer.one("ketch"))",
        "sails \(QuestionsControlAnswer.many(["jib", "main"]))",
      ])
  }

  @Test
  func `questions hear no answer for a change with no value or no picks`() {
    let heard = Heard()
    let questions = questions().onChange { item, value in
      heard.note(item, value.map { "\($0)" } ?? "none")
    }
    let takenBack = ChangeEvent(surface: "s1", id: "main.0", item: "boat")
    let unticked = ChangeEvent(
      surface: "s1", id: "main.0", value: .array([]), item: "sails")

    #expect(questions.receive(DescribedEvent(wire: .change(takenBack))) == .handled)
    #expect(questions.receive(DescribedEvent(wire: .change(unticked))) == .handled)
    expectNoDifference(heard.calls, ["boat none", "sails none"])
  }

  @Test
  func `questions hear no change for a question they lack or an answer they cannot read`()
  {
    let heard = Heard()
    let questions = questions().onChange { item, value in
      heard.note(item, value.map { "\($0)" } ?? "none")
    }
    let unknown = ChangeEvent(
      surface: "s1", id: "main.0", value: .string("ketch"), item: "raft")
    let mixed = ChangeEvent(
      surface: "s1", id: "main.0", value: .array([.string("jib"), .integer(1)]),
      item: "sails")

    #expect(questions.receive(DescribedEvent(wire: .change(unknown))) == .ignored)
    #expect(questions.receive(DescribedEvent(wire: .change(mixed))) == .ignored)
    expectNoDifference(heard.calls, [])
  }

  @Test
  func `questions hear the question opened in the list look`() {
    let heard = Heard()
    let questions = questions().onSelect { item in heard.note(item) }
    let selected = ItemEvent(surface: "s1", id: "main.0", item: .string("sails"))

    #expect(questions.receive(DescribedEvent(wire: .select(selected))) == .handled)
    let unknown = ItemEvent(surface: "s1", id: "main.0", item: .string("raft"))
    #expect(questions.receive(DescribedEvent(wire: .select(unknown))) == .ignored)
    #expect(questions.receive(DescribedEvent(wire: .activate(selected))) == .ignored)
    #expect(questions.receive(action("select", item: "sails")) == .ignored)
    expectNoDifference(heard.calls, ["sails"])
  }

  @Test
  func `questions hear a submit with every answer by its question's id`() {
    var submits: [[String: QuestionsControlAnswer]] = []
    let questions = questions().onSubmit { submits.append($0) }
    let answers: [String: TernWire.JSONValue] = [
      "boat": .string("ketch"), "sails": .array([.string("jib")]),
      "raft": .string("oar"),
    ]
    let carried = action("submit", value: .object(answers))
    // A form sends the same answers as its `values`.
    let form = DescribedEvent(
      wire: .action(
        ActionEvent(surface: "s1", id: "main.0", act: "submit", values: answers)))

    #expect(questions.receive(carried) == .handled)
    #expect(questions.receive(form) == .handled)
    let heard: [String: QuestionsControlAnswer] = [
      "boat": .one("ketch"), "sails": .many(["jib"]),
    ]
    expectNoDifference(submits, [heard, heard])
  }

  @Test
  func `a submit with an answer that cannot be read is ignored whole`() {
    var submits = 0
    let questions = questions().onSubmit { _ in submits += 1 }
    let submit = action(
      "submit", value: .object(["boat": .string("ketch"), "sails": .integer(4)]))

    #expect(questions.receive(submit) == .ignored)
    #expect(submits == 0)
  }

  @Test
  func `terminal output hears its preview opened, only when it has one`() {
    let heard = Heard()
    let output = ANSIText("one\ntwo")
    let held = Binding(get: { false }, set: { heard.note($0) })

    #expect(output.receive(other("preview", ["open": .bool(true)])) == .ignored)
    #expect(
      output.preview(lines: 1, isExpanded: held)
        .receive(other("preview", ["open": .bool(true)])) == .handled)
    #expect(
      output.preview(lines: 0, isExpanded: held)
        .receive(other("preview", ["open": .bool(true)])) == .ignored)
    #expect(
      output.preview(lines: 1, isExpanded: held)
        .receive(other("fold", ["open": .bool(true)]))
        == .ignored)
    expectNoDifference(heard.calls, ["true"])
  }

  @Test
  func `code hears its preview shown or folded`() throws {
    let heard = Heard()
    let code = Code("one\ntwo")
    let held = Binding(get: { false }, set: { heard.note($0) })
    let event = Event.other([
      "ev": .string("preview"), "sf": .string("s1"), "id": .string("main.0"),
      "open": .bool(true),
    ])
    func deliver(to code: Code) throws -> EventDisposition {
      let graph = ViewGraph(root: { code }, size: TerminalSize(columns: 20, rows: 6))
      graph.layoutIfNeeded()
      let view = SurfaceWalk().view(of: graph.describedNodes())
      return try view.deliver(
        event, to: "main.0", graph: graph, isolation: MainActor.shared)
    }

    #expect(try deliver(to: code) == .ignored)
    #expect(try deliver(to: code.preview(lines: 0, isExpanded: held)) == .ignored)
    #expect(try deliver(to: code.preview(lines: 1, isExpanded: held)) == .handled)
    // It shows already, so nothing changed.
    #expect(
      try deliver(to: code.preview(lines: 1, isExpanded: .constant(true))) == .ignored)
    expectNoDifference(heard.calls, ["true"])
  }

  @Test
  func `a fold pressed on the wire reaches the code that has it`() throws {
    var pressed: [CodeFold] = []
    var opened: [Bool] = []
    let folds = [CodeFold(2...3), CodeFold(4...5)]
    let graph = ViewGraph(
      root: {
        Code("one\ntwo\nthree\nfour\nfive")
          .folds(folds)
          .onFold { fold, isOpen in
            pressed.append(fold)
            opened.append(isOpen)
          }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let view = SurfaceWalk().view(of: graph.describedNodes())
    let event = Event.other([
      "ev": .string("fold"), "sf": .string("s1"), "id": .string("main.0"),
      "from": .integer(4), "open": .bool(true),
    ])

    let disposition = try view.deliver(
      event, to: "main.0", graph: graph, isolation: MainActor.shared)

    #expect(disposition == .handled)
    expectNoDifference(pressed, [folds[1]])
    expectNoDifference(opened, [true])
  }

  @Test
  func `a document hears its new source`() {
    let heard = Heard()
    let document = DocumentView("# Log").onChange { source in heard.note(source) }
    let change = ChangeEvent(surface: "s1", id: "main.0", text: "# Logbook")

    #expect(hear(.change(change), by: document) == .handled)
    expectNoDifference(heard.calls, ["# Logbook"])
  }

  @Test
  func `a document hears a new comment and a note rewritten`() {
    var targets: [DocumentCommentTarget] = []
    var notes: [String] = []
    let document = DocumentView("# Log").onComment { target, note in
      targets.append(target)
      notes.append(note)
    }
    let added = CommentEvent(
      surface: "s1", id: "main.0", target: .quote("Log", at: 2), note: "Whose?")
    let edited = CommentEvent(
      surface: "s1", id: "main.0", target: .existing("c1"), note: "Ours.")

    #expect(hear(.comment(added), by: document) == .handled)
    #expect(hear(.comment(edited), by: document) == .handled)
    expectNoDifference(targets, [.quote("Log", at: 2), .comment("c1")])
    expectNoDifference(notes, ["Whose?", "Ours."])
  }

  @Test
  func `a document hears a comment deleted, and editing starting and ending`() {
    let heard = Heard()
    let document = DocumentView("# Log")
      .onDeleteComment { id in heard.note("uncomment", id) }
      .onEditingChanged { isEditing in heard.note("editing", isEditing) }
    let uncomment = UncommentEvent(surface: "s1", id: "main.0", comment: "c1")

    #expect(hear(.uncomment(uncomment), by: document) == .handled)
    for isEditing in [true, false] {
      let editing = EditingEvent(surface: "s1", id: "main.0", on: isEditing)
      #expect(hear(.editing(editing), by: document) == .handled)
    }
    expectNoDifference(heard.calls, ["uncomment c1", "editing true", "editing false"])
  }

  /// A document keeps state, so an event reaches it with that state, as in a graph.
  private func hear(_ event: TernWire.Event, by document: DocumentView)
    -> EventDisposition
  {
    var state = document.makeViewState()
    document.reconcile(&state, isFocused: false, in: EnvironmentValues())
    var host = HostRequests(node: .root, copyLimit: nil)
    return document.receive(DescribedEvent(wire: event), state: &state, asking: &host)
  }

  private func questions() -> QuestionsControl<EmptyView> {
    QuestionsControl(
      items: [
        QuestionsControlItem(id: "boat", choices: ["ketch"]),
        QuestionsControlItem(id: "sails", choices: ["jib", "main"]).multi(),
      ])
  }

  private func action(
    _ act: String, value: TernWire.JSONValue? = nil, item: String? = nil
  ) -> DescribedEvent {
    DescribedEvent(
      wire: .action(
        ActionEvent(surface: "s1", id: "main.0", act: act, value: value, item: item)))
  }

  /// An event the wire has no type for, as the terminal's fields.
  private func other(_ name: String, _ fields: [String: TernWire.JSONValue])
    -> DescribedEvent
  {
    var fields = fields
    fields["ev"] = .string(name)
    fields["sf"] = .string("s1")
    fields["id"] = .string("main.0")
    return DescribedEvent(wire: .other(fields))
  }
}
