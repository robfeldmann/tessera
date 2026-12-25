import CustomDump
import TernWire
import Tessera
import TesseraCore
import TesseraRuntime
import TesseraTern
@_spi(Kinds) import TesseraWidgets
import Testing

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
      .state(.error)
      .removable()
      .actions([IconAct("open"), IconAct("share=chart")])
      .onAction { act in heard.note(act.name) }

    #expect(attachment.receive(action("remove")) == .handled)
    #expect(attachment.receive(action("retry")) == .handled)
    #expect(attachment.receive(action("share", value: .string("chart"))) == .handled)
    #expect(attachment.receive(action("delete")) == .ignored)
    expectNoDifference(heard.calls, ["remove", "retry", "share=chart"])
  }

  @Test
  func `a message hears its action buttons and a reaction flipped on or off`() {
    let heard = Heard()
    let message = Message { Text("Done.") }
      .actions([IconAct("retry"), IconAct(.copy)])
      .onAction { act in heard.note(act.name) }
      .onChange { value, isOn in heard.note(value, isOn) }

    #expect(message.receive(action("retry")) == .handled)
    #expect(message.receive(action("copy")) == .ignored)
    let reaction = ChangeEvent(
      surface: "s1", id: "main.0", value: .string("👍"), on: false)
    #expect(message.receive(DescribedEvent(wire: .change(reaction))) == .handled)
    expectNoDifference(heard.calls, ["retry", "👍 false"])
  }

  @Test
  func `a checklist hears its capsule opened or closed`() {
    let heard = Heard()
    let checklist = Checklist(mode: .hud).onActivate { item in heard.note(item) }
    let activate = ItemEvent(surface: "s1", id: "main.0", item: .string("hud"))

    #expect(checklist.receive(DescribedEvent(wire: .activate(activate))) == .handled)
    expectNoDifference(heard.calls, ["hud"])
  }

  @Test
  func `a stack trace hears a frame selected and a frame activated`() {
    let heard = Heard()
    let trace = Stacktrace()
      .onSelect { frame in heard.note("select", frame) }
      .onActivate { frame in heard.note("activate", frame) }
    let selected = ItemEvent(surface: "s1", id: "main.0", item: .integer(2))
    let activated = ItemEvent(surface: "s1", id: "main.0", item: .string("0"))

    #expect(trace.receive(DescribedEvent(wire: .select(selected))) == .handled)
    #expect(trace.receive(DescribedEvent(wire: .activate(activated))) == .handled)
    expectNoDifference(heard.calls, ["select 2", "activate 0"])
  }

  @Test
  func `questions hear the acts that leave a question, with its id`() {
    let heard = Heard()
    let questions = Questions().onAction { act, item in heard.note(act.name, item) }

    for act in ["next", "back", "skip"] {
      #expect(questions.receive(action(act, item: "boat")) == .handled)
    }
    expectNoDifference(heard.calls, ["next boat", "back boat", "skip boat"])
  }

  @Test
  func `questions hear one answer and several picks`() {
    let heard = Heard()
    let questions = Questions().onChange { item, value in heard.note(item, value) }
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
        "boat \(QuestionAnswer.one("ketch"))",
        "sails \(QuestionAnswer.many(["jib", "main"]))",
      ])
  }

  @Test
  func `questions hear the question opened in the list look`() {
    let heard = Heard()
    let questions = Questions().onSelect { item in heard.note(item) }
    let selected = ItemEvent(surface: "s1", id: "main.0", item: .string("sails"))

    #expect(questions.receive(DescribedEvent(wire: .select(selected))) == .handled)
    expectNoDifference(heard.calls, ["sails"])
  }

  @Test
  func `questions hear a submit with every answer by its question's id`() {
    var answers: [String: QuestionAnswer] = [:]
    let questions = Questions().onSubmit { answers = $0 }
    let submit = ActionEvent(
      surface: "s1", id: "main.0", act: "submit",
      values: ["boat": .string("ketch"), "sails": .array([.string("jib")])])

    #expect(questions.receive(DescribedEvent(wire: .action(submit))) == .handled)
    expectNoDifference(answers, ["boat": .one("ketch"), "sails": .many(["jib"])])
  }

  @Test
  func `terminal output hears its preview opened, only when it has one`() {
    let heard = Heard()
    let output = Ansi("one\ntwo").onPreview { isOpen in heard.note(isOpen) }

    #expect(output.receive(other("preview", ["open": .bool(true)])) == .ignored)
    #expect(
      output.preview(lines: 1).receive(other("preview", ["open": .bool(true)]))
        == .handled)
    expectNoDifference(heard.calls, ["true"])
  }

  @Test
  func `code hears its preview shown or folded`() {
    let heard = Heard()
    let code = Code("one\ntwo").preview(lines: 1).onPreview { isOpen in heard.note(isOpen)
    }

    #expect(code.receive(other("preview", ["open": .bool(false)])) == .handled)
    expectNoDifference(heard.calls, ["false"])
  }

  @Test
  func `a fold pressed on the wire reaches the code that has it`() throws {
    var pressed: [CodeFold] = []
    var opened: [Bool] = []
    let fold = CodeFold(from: 2, to: 3)
    let graph = ViewGraph(
      root: {
        Code("one\ntwo\nthree")
          .folds([fold])
          .onFold { fold, isOpen in
            pressed.append(fold)
            opened.append(isOpen)
          }
      },
      size: TerminalSize(columns: 20, rows: 4))
    graph.layoutIfNeeded()
    let view = SurfaceWalk().view(of: graph.describedNodes())
    let event = Event.other([
      "ev": .string("fold"), "sf": .string("s1"), "id": .string("main.0"),
      "from": .integer(2), "open": .bool(true),
    ])

    let disposition = try view.deliver(
      event, to: "main.0", graph: graph, isolation: MainActor.shared)

    #expect(disposition == .handled)
    expectNoDifference(pressed, [fold])
    expectNoDifference(opened, [true])
  }

  @Test
  func `a document hears its new source`() {
    let heard = Heard()
    let doc = Doc("# Log").onChange { source in heard.note(source) }
    let change = ChangeEvent(surface: "s1", id: "main.0", text: "# Logbook")

    #expect(doc.receive(DescribedEvent(wire: .change(change))) == .handled)
    expectNoDifference(heard.calls, ["# Logbook"])
  }

  @Test
  func `a document hears a new comment and a note rewritten`() {
    var targets: [DocCommentTarget] = []
    var notes: [String] = []
    let doc = Doc("# Log").onComment { target, note in
      targets.append(target)
      notes.append(note)
    }
    let added = CommentEvent(
      surface: "s1", id: "main.0", target: .quote("Log", at: 2), note: "Whose?")
    let edited = CommentEvent(
      surface: "s1", id: "main.0", target: .existing("c1"), note: "Ours.")

    #expect(doc.receive(DescribedEvent(wire: .comment(added))) == .handled)
    #expect(doc.receive(DescribedEvent(wire: .comment(edited))) == .handled)
    expectNoDifference(targets, [.quote("Log", at: 2), .comment("c1")])
    expectNoDifference(notes, ["Whose?", "Ours."])
  }

  @Test
  func `a document hears a comment deleted, and editing starting and ending`() {
    let heard = Heard()
    let doc = Doc("# Log")
      .onUncomment { id in heard.note("uncomment", id) }
      .onEditing { isEditing in heard.note("editing", isEditing) }
    let uncomment = UncommentEvent(surface: "s1", id: "main.0", comment: "c1")

    #expect(doc.receive(DescribedEvent(wire: .uncomment(uncomment))) == .handled)
    for isEditing in [true, false] {
      let editing = EditingEvent(surface: "s1", id: "main.0", on: isEditing)
      #expect(doc.receive(DescribedEvent(wire: .editing(editing))) == .handled)
    }
    expectNoDifference(heard.calls, ["uncomment c1", "editing true", "editing false"])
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
