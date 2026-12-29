import Foundation
import KindCatalogueStates
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

/// An application that shows every state of one catalogue page, one under another, below a
/// heading drawn as cells, which is wider than the narrower widths the script resizes to.
final class CataloguePageApp: Application {
  let title: String
  let states: [KindState]

  var body: some View {
    VStack(alignment: .leading) {
      TextRows(
        "Tessera's kind catalogue, the \(title) page: each state of its kinds, "
          + "one under another")
      ForEach(states, id: \.appName) { state in
        state.view()
      }
    }
  }

  init(title: String, states: [KindState]) {
    self.title = title
    self.states = states
  }

  func apply(_ event: InputEvent) {}
}

/// A terminal that plays a script against a host, recording both sides.
@MainActor
private struct ScriptedTerminal<App: Application>: ~Copyable {
  let host: TernHost<App>
  var recording = TernRecording()
  var time = 0.0

  init(host: TernHost<App>) {
    self.host = host
  }

  /// Starts the session.
  mutating func start() throws {
    recording.programWrote(try host.start().bytes, at: time)
    time += 0.25
  }

  /// Sends one message, and acknowledges the frames the host sends back.
  mutating func send(_ verb: String, _ body: String) throws {
    let message = try TerminalMessage(verb: verb, body: Array(body.utf8))
    recording.terminalWrote(message, at: time)
    let output = try host.read(message.encoded(), at: .seconds(time))
    recording.programWrote(output.bytes, at: time)
    var sequence = 0
    for write in output.writes {
      if case .frame(let frame) = write.message {
        sequence = frame.sequence
      }
    }
    time += 0.25
    if sequence > 0 {
      try send("e", #"{"ev":"ack","sf":"s1","s":\#(sequence)}"#)
    }
  }

  /// Closes the session and gives the recording.
  consuming func finish() -> TernRecording {
    recording.programWrote(host.close().bytes, at: time)
    return recording
  }
}

/// One catalogue page run over a scripted session: a terminal that answers `hello` at 80
/// columns with two credits, acknowledges every frame, is resized to 60 columns and then to
/// 100, and closes the surface.
@MainActor
func record(_ page: Catalogue.Page) throws -> TernRecording {
  var terminal = ScriptedTerminal(
    host: TernHost(
      app: CataloguePageApp(title: page.title, states: page.states),
      hello: HelloQuery(versions: [1], app: "tessera-kinds"),
      surface: ProgramSession.SurfaceOptions(mode: .flow, title: page.title)))
  try terminal.start()
  try terminal.send(
    "r", #"{"r":"hello","v":1,"term":"tessera-script","cols":80,"credits":2}"#)
  try terminal.send("e", #"{"ev":"resize","sf":"s1","cols":60}"#)
  try terminal.send("e", #"{"ev":"resize","sf":"s1","cols":100}"#)
  return terminal.finish()
}

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct TernRecordingTests {
  /// Where `mise run tern:record` asks the recordings to be written.
  static let directory = ProcessInfo.processInfo.environment["TESSERA_TERN_RECORDINGS"]

  /// The bytes of each recording made so far, by the title of its page.
  private static var recordings: [String: (raw: [UInt8], messages: [UInt8])] = [:]

  /// The bytes of the recording of the page called `title`, which is made once for all the
  /// tests that read it.
  static func recording(of title: String) throws -> (raw: [UInt8], messages: [UInt8]) {
    if let recording = recordings[title] {
      return recording
    }
    let page = try #require(Catalogue.pages.first { $0.title == title })
    let recorded = try record(page)
    let recording = (raw: recorded.raw, messages: recorded.messages)
    recordings[title] = recording
    return recording
  }

  @Test(arguments: Catalogue.pages.map(\.title))
  func `a scripted session of a catalogue page records each message the program wrote`(
    title: String
  ) throws {
    let recording = try Self.recording(of: title)

    let lines = try recording.messages.split(separator: UInt8(ascii: "\n")).map { line in
      try JSONValue(parsing: Array(line))
    }
    let verbs = lines.map { line -> String in
      guard case .object(let fields) = line, case .string(let verb)? = fields["verb"]
      else {
        return ""
      }
      return verb
    }
    #expect(verbs == ["q", "r", "o", "f", "e", "f", "e", "f", "x"])
    var decoder = ProgramStreamDecoder()
    let written = decoder.feed(recording.raw).filter { item in
      if case .message = item {
        return true
      }
      return false
    }
    #expect(written.count == verbs.count { $0 != "e" && $0 != "r" })
    if let directory = Self.directory {
      let name = "tessera-kinds-\(title.lowercased())"
      let folder = URL(fileURLWithPath: directory, isDirectory: true)
      try FileManager.default.createDirectory(
        at: folder, withIntermediateDirectories: true)
      try Data(recording.raw).write(to: folder.appendingPathComponent("\(name).raw"))
      try Data(recording.messages).write(
        to: folder.appendingPathComponent("\(name).jsonl"))
    }
  }
}
