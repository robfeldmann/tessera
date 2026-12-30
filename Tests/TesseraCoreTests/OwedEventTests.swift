import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraCore

@Suite("Owed event")
@MainActor
struct OwedEventTests {
  /// A field that tells the program when the focus leaves it.
  private struct Draft: StatefulView, Equatable {
    struct ViewState: Equatable, Sendable {
      var isWriting = false
      var owes = false
    }

    nonisolated(unsafe) let log: Log
    var viewState = ViewState()

    var isFocusable: Bool { true }

    var viewDescription: ViewDescription { ViewDescription(role: "draft") }

    var owedEvent: DescribedEvent? {
      viewState.owes ? DescribedEvent(name: "ended") : nil
    }

    var body: some View { TextRows("draft") }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.viewState == rhs.viewState }

    func reconcile(_ state: inout ViewState, isFocused: Bool) {
      state.owes = state.owes || state.isWriting && !isFocused
      state.isWriting = isFocused
    }

    func receive(
      _ event: DescribedEvent, state: inout ViewState
    ) -> EventDisposition {
      guard event.name == "ended" else {
        return .ignored
      }
      state.owes = false
      log.events.append("ended")
      return .handled
    }
  }

  private final class Log {
    var events: [String] = []
  }

  private struct Page: View {
    let log: Log

    var body: some View {
      Draft(log: log)
      Draft(log: Log())
    }
  }

  private func draw(_ graph: ViewGraph) {
    graph.update()
    _ = withTestFrame(size: TerminalSize(columns: 10, rows: 2)) { graph.render(into: $0) }
  }

  @Test
  func `a view tells the program once what it found as the focus left it`() {
    let log = Log()
    let graph = ViewGraph(
      root: { Page(log: log) }, size: TerminalSize(columns: 10, rows: 2))
    draw(graph)
    #expect(log.events.isEmpty)

    _ = graph.dispatch(.key(Key(code: .tab)))
    draw(graph)
    #expect(log.events == ["ended"])

    draw(graph)
    #expect(log.events == ["ended"])
  }
}
