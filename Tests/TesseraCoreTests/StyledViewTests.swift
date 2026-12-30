import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraCore

private enum TitleStyleKey: EnvironmentKey {
  static let defaultValue = "plain"
}

extension EnvironmentValues {
  fileprivate var titleStyle: String {
    get { self[TitleStyleKey.self] }
    set { self[TitleStyleKey.self] = newValue }
  }
}

/// A view that shows its style in all a graph reads of it.
private struct Title: StyledView {
  private(set) var style = "none"

  var viewDescription: ViewDescription {
    ViewDescription(role: "title", props: ["variant": .name(style)])
  }

  var body: some View { TextRows(style) }

  mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.titleStyle
  }
}

/// A title in the default style, then two inside a style, the first with one of its own.
private struct Titles: View {
  var body: some View {
    Title()
    inner.environment(\.titleStyle, "bold")
  }

  @ViewBuilder private var inner: some View {
    Title().environment(\.titleStyle, "thin")
    Title()
  }
}

private final class Page {
  var style = "bold"
}

@MainActor
private func sent(_ graph: ViewGraph) -> [DescriptionValue?] {
  graph.diagnostics.nodes.compactMap(\.viewDescription).map { $0.props["variant"] }
}

/// The first row `graph` draws, without the blanks after its text.
@MainActor
private func drawn(_ graph: ViewGraph, _ size: TerminalSize) -> String {
  let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer
  let characters = (0..<size.columns).compactMap { column -> String? in
    guard case .grapheme(let grapheme) = buffer[0, column].content, grapheme != " " else {
      return nil
    }
    return grapheme
  }
  return characters.joined()
}

@MainActor
@Suite
struct `Styled views` {
  @Test
  func `a view is drawn and sent in the nearest style around it`() {
    let graph = ViewGraph(root: { Titles() }, size: TerminalSize(columns: 8, rows: 3))
    graph.layoutIfNeeded()

    #expect(sent(graph) == [.name("plain"), .name("thin"), .name("bold")])
  }

  @Test
  func `a new style around a view that did not change draws and sends it anew`() {
    let page = Page()
    let size = TerminalSize(columns: 8, rows: 1)
    let graph = ViewGraph(
      root: { Title().environment(\.titleStyle, page.style) }, size: size)
    #expect(drawn(graph, size) == "bold")

    page.style = "thin"
    graph.update()

    #expect(drawn(graph, size) == "thin")
    #expect(sent(graph) == [.name("thin")])
  }
}
