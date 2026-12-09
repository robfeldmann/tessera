import TernWire

/// A recording of one session, in the two files of the reference terminal's recordings.
///
/// ``raw`` is every byte the program wrote, in order, and ``messages`` is the list of
/// protocol messages, one JSON object per line: each message the program wrote, a chunked
/// one joined, with its `verb`, its `params` other than the chunking ones as `key=value`,
/// the length of its body as `bytes`, and its `body` parsed; and each reply (`r`) and event
/// (`e`) the terminal sent, with its `verb` and `body`, except the `ack` events. Every line
/// has `t`, the seconds since the session started.
package struct TernRecording: ~Copyable {
  /// Every byte the program wrote.
  package private(set) var raw: [UInt8] = []

  /// The protocol messages, one JSON object per line, each line ending in a newline.
  package private(set) var messages: [UInt8] = []

  private var decoder = ProgramStreamDecoder()

  package init() {}

  /// The body of `message` as its line holds it: a blob as its length and type, a JSON
  /// body parsed, and any other body as its text.
  private static func body(of message: ProgramMessage) -> JSONValue {
    if case .blob(let blob) = message {
      var fields: [String: JSONValue] = ["bytes": .integer(blob.bytes.count)]
      fields["mime"] = blob.mime.map(JSONValue.string)
      return .object(fields)
    }
    let body = message.encodedBody()
    if let json = try? JSONValue(parsing: body) {
      return json
    }
    // A body that is not JSON is kept as the text its bytes hold.
    // swiftlint:disable:next optional_data_string_conversion
    return .string(String(decoding: body, as: UTF8.self))
  }

  /// Records bytes the program wrote at `time` seconds into the session.
  package mutating func programWrote(_ bytes: [UInt8], at time: Double) {
    raw += bytes
    for case .message(let message) in decoder.feed(bytes) {
      let parameters = message.parameters.map {
        JSONValue.string("\($0.key)=\($0.value)")
      }
      append([
        "t": .number(time), "verb": .string(message.verb), "params": .array(parameters),
        "bytes": .integer(message.encodedBody().count), "body": Self.body(of: message),
      ])
    }
  }

  /// Records a message the terminal sent at `time` seconds into the session.
  package mutating func terminalWrote(_ message: TerminalMessage, at time: Double) {
    switch message {
    case .event(.ack):
      return
    case .event(let event):
      append(["t": .number(time), "verb": "e", "body": event.json])
    case .reply(let reply):
      append(["t": .number(time), "verb": "r", "body": reply.json])
    case .other:
      return
    }
  }

  private mutating func append(_ fields: [String: JSONValue]) {
    messages += JSONValue.object(fields).encoded()
    messages.append(UInt8(ascii: "\n"))
  }
}
