import CustomDump
import ReplayBench
import TernWire
import Tessera
import Testing

@testable import ProgramHost

@MainActor
final class ProgramSessionTests {
  private static let opened =
    message("o", #"{"id":"s:1","mode":"inline"}"#)
    + message(
      "f",
      #"{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,{"id":"main","k":"col"}],["add","go","main",null,{"id":"go","k":"button","p":{"label":"Go"}}],["add","box","main",null,{"id":"box","k":"card","p":{"head":"Box","collapsible":true},"c":[{"id":"in","k":"text","p":{"text":"in"}}]}]]}"#
    )

  private var session = ProgramSession(columns: 60, kindNames: ["text", "card"])

  private var shown: Surface? { session.shown }
  private var log: [String] { session.log(last: 5) }
  private var drawsCells: Bool { session.drawsCells }

  private static func message(_ verb: String, _ body: String) -> String {
    "\u{1B}_tsp;\(verb);\(body)\u{1B}\\"
  }

  private func click(_ id: String, modifiers: Modifiers = []) -> String {
    // swiftlint:disable:next optional_data_string_conversion
    String(decoding: session.click(id, modifiers: modifiers), as: UTF8.self)
  }

  private func press(_ key: Key) -> [UInt8] { session.press(key) }

  private func resize(columns: Int) -> String {
    // swiftlint:disable:next optional_data_string_conversion
    String(decoding: session.resize(columns: columns), as: UTF8.self)
  }

  private func expireChunks(at seconds: Int) -> [UInt8] {
    session.expireChunks(at: .seconds(seconds))
  }

  /// What the terminal answers `text`, read as the program reads it.
  private func answers(to text: String) -> [String] {
    let bytes = session.read(Array(text.utf8))
    // swiftlint:disable:next optional_data_string_conversion
    return String(decoding: bytes, as: UTF8.self).split(separator: "\u{1B}").map(
      String.init
    )
    .filter { $0 != "\\" }
  }

  @Test
  func `hello is answered before the device attributes that end the probe`() {
    let answers = answers(to: Self.message("q", #"{"q":"hello","v":[1]}"#) + "\u{1B}[c")
    #expect(answers.count == 2)
    #expect(answers.first?.contains(#""term":"tessera""#) == true)
    #expect(answers.first?.contains(#""cols":60"#) == true)
    #expect(answers.last == "[?62;c")
  }

  @Test
  func `a version the host does not speak gets no hello`() {
    #expect(
      answers(to: Self.message("q", #"{"q":"hello","v":[2]}"#) + "\u{1B}[c") == ["[?62;c"]
    )
  }

  @Test
  func `a frame is acknowledged once it is applied`() {
    let answers = answers(to: Self.opened)
    #expect(answers.contains { $0.contains(#""ev":"resize""#) && $0.contains("60") })
    #expect(answers.last?.contains(#""ev":"ack""#) == true)
    #expect(shown?.document.regions.map(\.id) == ["main"])
  }

  @Test
  func `an operation that fails is reported by its place and the frame goes on`() {
    _ = answers(to: Self.opened)
    let answers = answers(
      to: Self.message(
        "f", #"{"sf":"s:1","s":2,"ops":[["set","go",{"label":"Now"}],["del","nope"]]}"#))
    #expect(answers.count == 2)
    #expect(answers.first?.contains(#""ev":"error""#) == true)
    #expect(answers.first?.contains(#""op":1"#) == true)
    #expect(answers.last?.contains(#""ev":"ack""#) == true)
  }

  @Test
  func `a frame for a surface that is not open asks for it again`() {
    let answers = answers(to: Self.message("f", #"{"sf":"s:9","s":1,"ops":[]}"#))
    #expect(answers.count == 1)
    #expect(answers.first?.contains(#""msg":"unknown surface s:9""#) == true)
  }

  @Test
  func `a click answers for the nearest node that takes one`() {
    _ = answers(to: Self.opened)
    let pressed = click("go", modifiers: .shift)
    #expect(pressed.contains(#""ev":"action""#))
    #expect(pressed.contains(#""id":"go""#))
    #expect(pressed.contains(#""mods":["shift"]"#))
    #expect(click("in").isEmpty)
    #expect(click("box").contains(#""collapsed":true"#))
    #expect(click("box").contains(#""collapsed":false"#))
  }

  @Test
  func `a new width is told once to each open surface`() {
    _ = answers(to: Self.opened)
    #expect(resize(columns: 60).isEmpty)
    #expect(resize(columns: 40).contains("40"))
  }

  @Test
  func `plain text is a log and its control sequences are dropped`() {
    #expect(
      answers(to: "one\r\n\u{1B}[1;31mtw\u{1B}[0mo\r\n50%\r100%\u{1B}]0;title\u{7}")
        .isEmpty)
    expectNoDifference(log, ["one", "two", "100%"])
  }

  @Test
  func `a program that draws its own cells is said to`() {
    _ = answers(to: "\u{1B}[?1049hcells")
    #expect(drawsCells)
    #expect(log.isEmpty)
    _ = answers(to: "\u{1B}[?1049l")
    #expect(!drawsCells)
  }

  @Test
  func `keys follow the flags the program pushed and popped`() {
    let escape = Key(code: .escape)
    #expect(answers(to: "\u{1B}[>1u\u{1B}[?u") == ["[?1u"])
    #expect(press(escape) == Array("\u{1B}[27u".utf8))
    _ = answers(to: "\u{1B}[<u")
    #expect(press(escape) == [0x1B])
  }

  @Test
  func `a chunked message left unfinished is dropped after its time`() {
    let whole = Self.message("o", #"{"id":"s:1"}"#)
    #expect(answers(to: "\u{1B}_tsp;o;c=1;m=1;{\"id\"\u{1B}\\").isEmpty)
    #expect(expireChunks(at: 1).isEmpty)
    #expect(!expireChunks(at: 3).isEmpty)
    _ = answers(to: whole)
    #expect(shown?.id == "s:1")
  }

  @Test
  func `a line without an end keeps its last characters`() {
    for _ in 0..<5_000 { _ = answers(to: "aé") }
    let line = String(repeating: "aé", count: 5_000) + "!!!"
    _ = answers(to: "!!!")
    // The first byte of the last 4,096 is the second half of a character.
    expectNoDifference(log, [String(line.utf8.suffix(4_095)) ?? ""])
    _ = answers(to: "\nnext")
    expectNoDifference(log, [String(line.utf8.suffix(4_095)) ?? "", "next"])
  }

  @Test(arguments: [1_000, 262_144, 1_000_000])
  func `a message over the protocol's limit is dropped to its end`(piece: Int) {
    var rest = Array(
      ("before\n\u{1B}_tsp;f;" + String(repeating: "x", count: 600_000)
        + "\u{1B}\\after\n" + Self.opened).utf8)[...]
    while !rest.isEmpty {
      _ = session.read(Array(rest.prefix(piece)))
      rest = rest.dropFirst(piece)
    }
    expectNoDifference(log, ["before", "after"])
    #expect(shown?.document.regions.map(\.id) == ["main"])
  }
}
