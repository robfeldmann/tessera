import CustomDump
import KindCatalogueStates
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
@_spi(Kinds) import TesseraWidgets
import Testing

private typealias JSONValue = TernWire.JSONValue

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TextSurfaceTests {
  @Test
  func `a text in a style no token says is sent as the lines its frame holds`() {
    expectNoDifference(
      sent { Text("ERROR", style: Style(foreground: .ansi(.red))) },
      ["kind": "rows", "cols": 5, "lines": ["\u{1B}[31mERROR\u{1B}[0m"]])
    expectNoDifference(
      sent { Text("title").bold() },
      ["kind": "rows", "cols": 5, "lines": ["\u{1B}[1mtitle\u{1B}[0m"]])
  }

  @Test
  func `a text takes the limit and the cut set around it where it sets none`() {
    let words = "alpha beta gamma delta epsilon"
    expectNoDifference(
      sent { Text(words).lineLimit(1) },
      ["kind": "text", "text": .string(words), "lines": 1])
    expectNoDifference(
      sent { Text(words).lineLimit(1).truncationMode(.head) },
      ["kind": "text", "text": .string(words), "lines": 1, "truncate": "start"])
  }

  /// The surface draws a text with a cut and nothing else on one line.
  @Test
  func `a cut is not sent for a text that wraps with no line limit`() {
    let words = "alpha beta gamma delta epsilon"
    let wraps: [String: JSONValue] = ["kind": "text", "text": .string(words)]

    expectNoDifference(sent { Text(words).truncationMode(.middle) }, wraps)
    expectNoDifference(sent { VStack { Text(words) }.truncationMode(.head) }, wraps)
    expectNoDifference(
      sent { VStack { Text(words).truncationMode(.middle) }.truncationMode(.head) }, wraps
    )
    expectNoDifference(
      sent { Text(words).truncationMode(.middle).lineLimit(nil) }, wraps)
    expectNoDifference(
      sent { Text(words).wrap(.none).truncationMode(.middle) },
      wraps.merging(["wrap": "none", "truncate": "middle"]) { $1 })
  }

  @Test
  func `a line limit set around a text is sent with the text's own cut`() {
    let words = "alpha beta gamma delta epsilon"
    expectNoDifference(
      sent { VStack { Text(words).truncationMode(.middle) }.lineLimit(2) },
      ["kind": "text", "text": .string(words), "lines": 2, "truncate": "middle"])
  }

  @Test
  func `what the kind around a text sets itself is not sent with it`() {
    expectNoDifference(
      texts { Message(side: .end, author: "rob") { Text("hi there") } }.map(sent(as:)),
      [["kind": "text", "text": "hi there"]])
    expectNoDifference(
      texts { Card(content: { EmptyView() }, header: { Text("head") }) }.map(sent(as:)),
      [["kind": "text", "text": "head", "key": "head"]])
  }

  @Test
  func `a kind's words are sent as text whatever their style`() throws {
    let state = try #require(
      Catalogue.states.first { $0.kind == "text" && $0.name == "tokens" })

    let sent = texts { state.view() }
    #expect(!sent.isEmpty)
    #expect(!sent.contains { $0.kind.rawValue == "rows" })
  }

  /// The text and rows nodes sent for `content`, at any depth.
  private func texts(@ViewBuilder _ content: @escaping () -> some View) -> [Node] {
    let graph = ViewGraph(root: content, size: TerminalSize(columns: 40, rows: 24))
    let regions = SurfaceRenderer(columns: 40).frame(of: graph).regions
    return [regions.main].compactMap(\.self)
      .flatMap(descendants(of:))
      .filter { ["text", "rows"].contains($0.kind.rawValue) }
  }

  @Test(arguments: [
    ("logo", "logo"), ("tern", "tern"), ("pi", "pi-mark"), ("docker", "app-docker"),
    ("no-such-name", "app-no-such-name"),
  ])
  func `a program's icon is sent by the name the surface has for it`(
    name: String, sent wireName: String
  ) {
    expectNoDifference(
      sent { Icon(.app(name)) }, ["kind": "icon", "name": .string(wireName)])
  }

  private func sent(as node: Node) -> [String: JSONValue] {
    var props = node.props
    props["kind"] = .string(node.kind.rawValue)
    return props
  }

  private func descendants(of node: Node) -> [Node] {
    [node] + node.children.flatMap(descendants(of:))
  }

  /// The one node `content` is sent as at 16 columns: its kind and its props.
  private func sent(
    @ViewBuilder _ content: @escaping () -> some View
  ) -> [String: JSONValue] {
    let graph = ViewGraph(root: content, size: TerminalSize(columns: 16, rows: 1))
    var main = SurfaceRenderer(columns: 16).frame(of: graph).regions.main
    while main?.kind == .col, let only = main?.children.first, main?.children.count == 1 {
      main = only
    }
    guard let main else {
      return [:]
    }
    var props = main.props
    props["kind"] = .string(main.kind.rawValue)
    return props
  }
}
