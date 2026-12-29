import CustomDump
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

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
