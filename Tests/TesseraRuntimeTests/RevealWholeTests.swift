import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// Where the program's scroll view stands.
private final class Page {
  var row = 0
}

/// A control that takes focus and is one row.
private struct Control: DescribedView {
  let name: String
  var takesFocus = true

  var viewDescription: ViewDescription {
    ViewDescription(role: "control", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var body: some View {
    TextRows(name)
  }
}

/// A view brought into sight whole: a label, then what it holds.
private struct Whole<Content: View>: _RevealsWhole {
  @ViewBuilder let content: Content

  var body: some View {
    VStack(spacing: 0) {
      TextRows("label")
      Slot(content)
    }
  }
}

/// Rows of text that take no focus.
private struct Filler: View {
  let rows: Int

  var body: some View {
    VStack(spacing: 0) {
      ForEach(0..<rows, id: \.self) { row in
        TextRows("row \(row)")
      }
    }
  }
}

private let tab = InputEvent.key(Key(code: .tab))
private let backTab = InputEvent.key(Key(code: .tab, modifiers: .shift))

/// A graph six rows high that shows `content` in a scroll view standing where `page` says.
@MainActor
private func scrolled<Content: View>(
  _ page: Page, @ViewBuilder content: @escaping () -> Content
) -> ViewGraph {
  let graph = ViewGraph(
    root: {
      ScrollView(
        offset: Binding(
          get: { TerminalPosition(column: 0, row: page.row) },
          set: { page.row = $0.row })
      ) {
        VStack(spacing: 0) {
          content()
        }
      }
    }, size: TerminalSize(columns: 20, rows: 6))
  graph.layoutIfNeeded()
  return graph
}

/// Scrolls `graph` to `row`, as the program does.
@MainActor
private func scroll(_ graph: ViewGraph, _ page: Page, to row: Int) {
  page.row = row
  graph.update()
  graph.layoutIfNeeded()
}

/// Delivers `event` and brings the graph up to date, as the runtime does for one step, and
/// answers the row the scroll view then stands at.
@MainActor
private func step(_ event: InputEvent, in graph: ViewGraph, _ page: Page) -> Int {
  _ = graph.dispatch(event)
  graph.update()
  graph.layoutIfNeeded()
  return page.row
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct RevealWholeTests {
  @Test
  func `focus landing on a view shows the whole view that holds it, from both sides`() {
    let page = Page()
    // Rows: 0 first, 1...3 filler, 4 label, 5 a, 6 off, 7 b, 8 note, 9...18 filler.
    let graph = scrolled(page) {
      Control(name: "first")
      Filler(rows: 3)
      Whole {
        Control(name: "a")
        Control(name: "off", takesFocus: false)
        Control(name: "b")
        TextRows("note")
      }
      Filler(rows: 10)
    }

    // "a" shows at the bottom edge; the note, three rows under it, comes into sight too.
    #expect(step(tab, in: graph, page) == 3)
    #expect(step(tab, in: graph, page) == 3)
    // Up to "a" from a port that stands past the label.
    scroll(graph, page, to: 5)
    #expect(step(backTab, in: graph, page) == 4)
  }

  @Test
  func `a view taller than the port shows its first row when the focused view fits`() {
    let page = Page()
    // Rows: 0 first, 1...3 filler, 4 label, 5 a, 6...15 filler, 16...25 filler.
    let graph = scrolled(page) {
      Control(name: "first")
      Filler(rows: 3)
      Whole {
        Control(name: "a")
        Filler(rows: 10)
      }
      Filler(rows: 10)
    }
    // The port stands inside the view, with "a" on its first row and the label above it.
    scroll(graph, page, to: 5)

    #expect(step(tab, in: graph, page) == 4)
  }

  @Test
  func `the focused view wins over the first row where the port cannot show both`() {
    let page = Page()
    // Rows: 0 first, 1 label, 2...11 filler, 12...13 the control, 14...23 filler.
    let graph = scrolled(page) {
      Control(name: "first")
      Whole {
        Filler(rows: 10)
        Control(name: "a\nmore")
      }
      Filler(rows: 10)
    }
    // Only the control's first row shows.
    scroll(graph, page, to: 7)

    #expect(step(tab, in: graph, page) == 8)
  }

  @Test
  func `of a view within another, the inner one is shown whole`() {
    let page = Page()
    // Rows: 0 first, 1 outer label, 2...11 filler, 12 inner label, 13 a, 14 note.
    let graph = scrolled(page) {
      Control(name: "first")
      Whole {
        Filler(rows: 10)
        Whole {
          Control(name: "a")
          TextRows("note")
        }
      }
      Filler(rows: 10)
    }
    scroll(graph, page, to: 8)

    #expect(step(tab, in: graph, page) == 9)
  }
}
