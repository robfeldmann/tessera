@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraCore
import TesseraTerminalInput
import Testing

/// What the page shows and asks for.
private final class Form {
  /// The field asked for and which attempt asks, as a form that is saved has them.
  var asked: [String: Int] = [:]
  var disabled: Set<String> = []
  var inert: Set<String> = []
  var absent: Set<String> = []
  var isLayerOpen = false
  /// Whether the dialog's field takes focus, or its owner has the dialog's keys.
  var isDialogFocusable = true
  var note = "note"
  var scrollRow = 0

  var offset: Binding<TerminalPosition> {
    Binding(
      get: { TerminalPosition(column: 0, row: self.scrollRow) },
      set: { self.scrollRow = $0.row })
  }
}

private struct Field: DescribedView {
  let name: String
  var isFocusable = true

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var body: some View {
    Text(name)
  }
}

/// A line that opens a dialog of one field.
private struct DialogOwner: DescribedView {
  let note: String
  let isOpen: Bool
  let isContentFocusable: Bool

  var viewDescription: ViewDescription {
    ViewDescription(role: "owner")
  }

  var body: some View {
    Text(note)
      .layer(
        isOpen: isOpen, policy: .exclusive, placement: .screen(.center),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: { Field(name: "dialog", isFocusable: isContentFocusable) })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

private let tab = InputEvent.key(Key(code: .tab))

/// Four fields, of which two rows show at a time, and a dialog of one field over them.
@MainActor
private func page(_ form: Form) -> ViewGraph {
  let graph = ViewGraph(
    root: {
      VStack(spacing: 0) {
        ScrollView(offset: form.offset) {
          VStack(spacing: 0) {
            ForEach(["name", "email", "region", "notes"], id: \.self) { name in
              if !form.absent.contains(name) {
                Field(name: name, isFocusable: !form.disabled.contains(name))
                  .inert(form.inert.contains(name))
                  .takesFocus(on: form.asked[name])
              }
            }
          }
        }
        .frame(height: 2)
        DialogOwner(
          note: form.note, isOpen: form.isLayerOpen,
          isContentFocusable: form.isDialogFocusable)
      }
    }, size: TerminalSize(columns: 20, rows: 6))
  graph.layoutIfNeeded()
  return graph
}

/// Makes `change` in a step of its own, as a host does, and answers what has focus then.
@MainActor
@discardableResult
private func step(_ graph: ViewGraph, _ change: () -> Void = {}) -> String {
  graph.beginStep()
  change()
  graph.update()
  graph.layoutIfNeeded()
  return focused(graph)
}

@MainActor
private func focused(_ graph: ViewGraph) -> String {
  graph.focusedIdentity.flatMap { graph.view(at: $0) as? Field }?.name ?? "-"
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FocusRequestTests {
  @Test
  func `a request gives focus to a view out of sight and scrolls to it`() {
    let form = Form()
    let graph = page(form)

    #expect(step(graph) { form.asked = ["notes": 1] } == "notes")
    #expect(graph.focusChangesThisStep.map(\.cause) == [.programmatic])
    #expect(form.scrollRow == 2)
  }

  @Test
  func `each new value asks again, and the same value asks for nothing`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.asked = ["email": 1] }
    _ = graph.dispatch(tab)

    #expect(step(graph) { form.note = "other" } == "region")
    #expect(step(graph) { form.asked = ["email": 2] } == "email")
  }

  @Test
  func `a request for the focused view brings it back into sight`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.asked = ["name": 1] }
    step(graph) { form.scrollRow = 2 }
    #expect(form.scrollRow == 2)

    #expect(step(graph) { form.asked = ["name": 2] } == "name")
    #expect(form.scrollRow == 0)
  }

  @Test
  func `a request under an open layer waits for the layer to close`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }

    #expect(step(graph) { form.asked = ["region": 1] } == "dialog")
    #expect(step(graph) { form.isLayerOpen = false } == "region")
  }

  @Test
  func `a request in the update that closes a layer wins over the way back`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }

    let name = step(graph) {
      form.isLayerOpen = false
      form.asked = ["notes": 1]
    }

    #expect(name == "notes")
  }

  @Test(arguments: [true, false])
  func `a request as a layer closes for the view that had focus brings it into sight`(
    _ isDialogFocusable: Bool
  ) {
    let form = Form()
    form.isDialogFocusable = isDialogFocusable
    let graph = page(form)
    #expect(step(graph) { form.scrollRow = 2 } == "name")
    step(graph) { form.isLayerOpen = true }
    #expect(form.scrollRow == 2)

    let name = step(graph) {
      form.isLayerOpen = false
      form.asked = ["name": 1]
    }

    #expect(name == "name")
    #expect(form.scrollRow == 0)
  }

  @Test
  func `a request withdrawn while it waits leaves focus to go back where it was`() {
    let form = Form()
    let graph = page(form)
    _ = graph.dispatch(tab)
    step(graph) { form.isLayerOpen = true }
    step(graph) { form.asked = ["region": 1] }
    step(graph) { form.asked = [:] }

    #expect(step(graph) { form.isLayerOpen = false } == "email")
  }

  @Test
  func `a request withdrawn in the update that closes the layer moves no focus`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }
    step(graph) { form.asked = ["region": 1] }

    let name = step(graph) {
      form.isLayerOpen = false
      form.asked = [:]
    }

    #expect(name == "name")
  }

  @Test
  func `a view that goes takes its waiting request with it`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }
    step(graph) { form.asked = ["region": 1] }
    step(graph) { form.absent = ["region"] }
    step(graph) {
      form.absent = []
      form.asked = [:]
    }

    #expect(step(graph) { form.isLayerOpen = false } == "name")
  }

  @Test(arguments: [["below"], ["below", "above"]])
  func `requests withdrawn under a layer leave a popped screen its way back`(
    _ askers: [String]
  ) {
    let form = Form()
    var path: [Int] = []
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "above").takesFocus(on: form.asked["above"])
          NavigationStack(path: Binding(get: { path }, set: { path = $0 })) {
            Field(name: "first")
            Field(name: "second")
          } destination: { (_: Int) in
            Field(name: "pushed")
          }
          .frame(height: 3)
          Field(name: "below").takesFocus(on: form.asked["below"])
          DialogOwner(
            note: form.note, isOpen: form.isLayerOpen, isContentFocusable: true)
        }
      }, size: TerminalSize(columns: 20, rows: 8))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)
    _ = graph.dispatch(tab)
    #expect(focused(graph) == "second")
    #expect(step(graph) { path = [1] } == "pushed")
    step(graph) { form.isLayerOpen = true }
    step(graph) { path = [] }

    for asker in askers {
      step(graph) { form.asked[asker] = 1 }
    }
    step(graph) { form.asked = [:] }

    #expect(step(graph) { form.isLayerOpen = false } == "second")
  }

  @Test(arguments: ["email", "notes"])
  func `a view that stops asking withdraws no other view's request`(_ other: String) {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }
    step(graph) { form.asked = [other: 1] }
    step(graph) { form.asked = ["region": 1] }

    #expect(step(graph) { form.isLayerOpen = false } == "region")
  }

  @Test
  func `the value a view is first built with asks for nothing`() {
    let form = Form()
    form.asked = ["region": 1]
    form.absent = ["region"]
    let graph = page(form)

    #expect(focused(graph) == "name")
    #expect(step(graph) { form.absent = [] } == "name")
  }

  @Test(arguments: ["disabled", "inert", "absent"])
  func `a request for a view that takes no focus leaves focus where it is`(
    _ reason: String
  ) {
    let form = Form()
    switch reason {
    case "disabled": form.disabled = ["region"]
    case "inert": form.inert = ["region"]
    default: form.absent = ["region"]
    }
    let graph = page(form)
    _ = graph.dispatch(tab)

    #expect(step(graph) { form.asked = ["region": 1] } == "email")
    let later = step(graph) {
      form.disabled = []
      form.inert = []
      form.absent = []
    }
    #expect(later == "email")
  }

  @Test
  func `of two views asked in one update the first in the document has focus`() {
    let form = Form()
    let graph = page(form)

    #expect(step(graph) { form.asked = ["notes": 1, "email": 1] } == "email")
  }

  @Test
  func `a request for a group goes to its default field, in sight or not`() {
    var attempt: Int?
    var row = 0
    let graph = ViewGraph(
      root: {
        ScrollView(
          offset: Binding(
            get: { TerminalPosition(column: 0, row: row) }, set: { row = $0.row })
        ) {
          VStack(spacing: 0) {
            Field(name: "first")
            VStack(spacing: 0) {
              Field(name: "plain")
              Field(name: "preferred").prefersDefaultFocus()
            }
            .takesFocus(on: attempt)
          }
        }
      }, size: TerminalSize(columns: 20, rows: 1))
    graph.layoutIfNeeded()

    #expect(step(graph) { attempt = 1 } == "preferred")
    #expect(row == 2)
  }
}
