import CustomDump
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

import struct TesseraWidgets.KeyLegend

/// An application whose one view is the fixture list.
final class ChoicesApp: Application {
  let selection = Selection()

  var body: some View {
    Choices(items: ["a", "b"], selection: selection)
  }

  func apply(_ event: InputEvent) {}
}

/// A focusable view that declares `s`, recording what it received and the focus its body
/// last read.
struct Knob: DescribedView {
  let app: KnobApp

  var viewDescription: ViewDescription {
    ViewDescription(role: "knob", label: "knob")
  }

  var isFocusable: Bool {
    true
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("s")), label: "spin", event: .init(name: "spin"))
    ]
  }

  var body: some View {
    EnvironmentReader { environment in
      Text(app.read(focused: environment.isFocused))
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    app.received.append(event.name)
    return .handled
  }
}

/// An application whose one view is a focusable knob, recording the input it applied.
final class KnobApp: Application {
  var applied: [InputEvent] = []
  var received: [String] = []
  var focusRead: [Bool] = []

  var body: some View {
    Knob(app: self)
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }

  /// The knob's text, recording that its body read `focused`.
  func read(focused: Bool) -> String {
    focusRead.append(focused)
    return "knob"
  }
}

/// A view that takes no focus and declares `s`, above a key legend.
struct SpinStrip: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "strip", label: "strip")
  }

  var isFocusable: Bool {
    false
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("s")), label: "spin", event: .init(name: "spin"))
    ]
  }

  var body: some View {
    Text("strip")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// An application whose legend would list the strip's key where the graph routes keys.
final class LegendStripApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SpinStrip()
      KeyLegend()
    }
  }

  func apply(_ event: InputEvent) {}
}

/// An application whose one view has no wire form.
final class BannerApp: Application {
  var body: some View {
    Text("alpha beta gamma")
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TernHostTests {
  @Test
  func `the first frame opens the surface at the width the hello reply names`() throws {
    let host = TernHost(app: BannerApp(), hello: HelloQuery(versions: [1], app: "test"))

    let hello = try host.start()
    let opened = try host.read(Wire.reply(columns: 12))

    #expect(hello.writes.map(\.message.verb) == ["q"])
    #expect(opened.writes.map(\.message.verb) == ["o", "f"])
    #expect(host.columns == 12)
    expectNoDifference(Wire.lines(in: opened), [["alpha beta", "gamma"]])
  }

  @Test
  func `a select on the wire changes the selection and sends the minimal diff`() throws {
    let app = ChoicesApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))
    var reconciler = Reconciler(surface: "s1")
    _ = try reconciler.reconcile(host.frame.regions)

    let selected = try host.read(
      Wire.event(#"{"ev":"select","sf":"s1","id":"main.0","item":"b"}"#))

    #expect(app.selection.item == "b")
    #expect(selected.rejected.isEmpty)
    let operations = try reconciler.reconcile(host.frame.regions)
    expectNoDifference(Wire.operations(in: selected), operations)
    expectNoDifference(operations, [.set(id: "main.0", props: ["selected": "b"])])
  }

  @Test
  func `a cells node is sent again at the new width after a resize`() throws {
    let host = TernHost(app: BannerApp(), hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 40))

    let resized = try host.read(Wire.event(#"{"ev":"resize","sf":"s1","cols":10}"#))

    #expect(host.columns == 10)
    expectNoDifference(
      Wire.operations(in: resized),
      [.set(id: "main.0", props: ["cols": 10, "lines": ["alpha beta", "gamma"]])])
  }

  @Test
  func `an event for a node the last frame did not hold is rejected and changes nothing`()
    throws
  {
    let app = ChoicesApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))

    let output = try host.read(
      Wire.event(#"{"ev":"select","sf":"s1","id":"main.7","item":"b"}"#))

    #expect(output.rejected == [.unknownNode("main.7")])
    #expect(output.writes.isEmpty)
    #expect(app.selection.item == nil)
  }

  @Test
  func `an event for a surface that is not open reaches no view`() throws {
    let app = ChoicesApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))

    let selected = try host.read(
      Wire.event(#"{"ev":"select","sf":"s9","id":"main.0","item":"b"}"#))
    let resized = try host.read(Wire.event(#"{"ev":"resize","sf":"s9","cols":10}"#))

    #expect(app.selection.item == nil)
    #expect(selected.writes.isEmpty)
    #expect(resized.writes.isEmpty)
    #expect(host.columns == 20)
  }

  @Test
  func `a resize without a surface sets the surface's width`() throws {
    let host = TernHost(app: BannerApp(), hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 40))

    _ = try host.read(Wire.event(#"{"ev":"resize","cols":10}"#))

    #expect(host.columns == 10)
  }

  @Test
  func `a terminal error reaches the owner whether or not it names a node`() throws {
    let app = ChoicesApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))

    let output = try host.read(
      Wire.event(#"{"ev":"error","sf":"s1","id":"main.0","msg":"bad prop"}"#)
        + Wire.event(#"{"ev":"error","msg":"bad frame"}"#))

    expectNoDifference(
      output.errors,
      [
        ErrorEvent(surface: "s1", id: "main.0", message: "bad prop"),
        ErrorEvent(message: "bad frame"),
      ])
    #expect(output.rejected.isEmpty)
    #expect(output.writes.isEmpty)
  }

  @Test
  func `a raw key reaches the app untouched by focus or declared keys`() throws {
    let app = KnobApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))
    var reconciler = Reconciler(surface: "s1")
    _ = try reconciler.reconcile(host.frame.regions)

    _ = try host.read(Array("\ts".utf8))

    #expect(
      app.applied == [.key(Key(code: .tab)), .key(Key(code: .character("s")))])
    #expect(app.received.isEmpty)
    #expect(!app.focusRead.isEmpty)
    #expect(!app.focusRead.contains(true))
    #expect(try reconciler.reconcile(host.frame.regions).isEmpty)
  }

  @Test
  func `a control c the app leaves says the program ends, and the keys behind it stop`()
    throws
  {
    let app = KnobApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))

    let before = try host.read(Array("s".utf8))
    let output = try host.read([0x03] + Array("s".utf8))

    #expect(!before.isInterrupted)
    #expect(output.isInterrupted)
    expectNoDifference(
      app.applied,
      [
        .key(Key(code: .character("s"))),
        .key(Key(code: .character("c"), modifiers: .control)),
      ])
  }

  @Test
  func `two escapes read together both reach the app`() throws {
    let app = KnobApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))

    _ = try host.read([0x1B, 0x1B])
    _ = try host.timeOut(.undecidedInput)

    expectNoDifference(
      app.applied, [.key(Key(code: .escape)), .key(Key(code: .escape))])
  }

  @Test
  func `alt underscore reaches the app when input goes idle after it`() throws {
    let app = KnobApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))

    _ = try host.read([0x1B, 0x5F])
    _ = try host.timeOut(.undecidedInput)

    expectNoDifference(
      app.applied, [.key(Key(code: .character("_"), modifiers: .alt))])
  }

  @Test
  func `the legend lists no key on a surface where the terminal owns focus`() throws {
    let host = TernHost(
      app: LegendStripApp(), hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()

    let opened = try host.read(Wire.reply(columns: 40))

    // The legend is the one node that draws text lines, and its one row is blank.
    expectNoDifference(Wire.lines(in: opened), [[""]])
  }

  @Test
  func `a gone reaches the owner and stops the surface it names`() throws {
    let app = ChoicesApp()
    let host = TernHost(app: app, hello: HelloQuery(versions: [1], app: "test"))
    _ = try host.start()
    _ = try host.read(Wire.reply(columns: 20))

    let output = try host.read(Wire.event(#"{"ev":"gone","ids":["s1"]}"#))
    let after = try host.read(
      Wire.event(#"{"ev":"select","sf":"s1","id":"main.0","item":"b"}"#))

    expectNoDifference(output.gone, [GoneEvent(ids: ["s1"])])
    #expect(app.selection.item == nil)
    #expect(after.writes.isEmpty)
  }
}

/// The terminal's side of a scripted session, and what a host's output holds.
enum Wire {
  /// A `hello` reply naming `columns`, with credits for every frame a test sends.
  static func reply(columns: Int) -> [UInt8] {
    message("r", #"{"r":"hello","v":1,"term":"test","cols":\#(columns),"credits":8}"#)
  }

  /// An event the terminal sends, its body as JSON.
  static func event(_ body: String) -> [UInt8] {
    message("e", body)
  }

  private static func message(_ verb: String, _ body: String) -> [UInt8] {
    // The bodies are literal JSON a test writes, so reading them cannot fail.
    // swiftlint:disable:next force_try
    try! TerminalMessage(verb: verb, body: Array(body.utf8)).encoded()
  }

  /// The operations of every frame `output` sends.
  static func operations(in output: TernHostOutput) -> [FrameOperation] {
    output.writes.flatMap { write -> [FrameOperation] in
      guard case .frame(let frame) = write.message else {
        return []
      }
      return frame.operations
    }
  }

  /// The lines of every cells node `output` adds, at any depth.
  static func lines(in output: TernHostOutput) -> [[String]] {
    var found: [[String]] = []
    func visit(_ node: Node) {
      if case .array(let lines)? = node.props["lines"] {
        found.append(
          lines.compactMap { line in
            guard case .string(let text) = line else {
              return nil
            }
            return text
          })
      }
      node.children.forEach(visit)
    }
    for case .add(_, _, _, let node) in operations(in: output) {
      visit(node)
    }
    return found
  }
}
