import Synchronization
import Tessera
import Testing

@testable import TesseraCore

/// A page that counts how often it is evaluated.
private final class CountingPage {
  private(set) var evaluations = 0

  var body: some View {
    evaluations += 1
    return Text("page")
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct WakeSignalTests {
  /// How often the host was told, from any thread.
  private final class Counter: Sendable {
    private let total = Atomic(0)

    var count: Int { total.load(ordering: .relaxed) }

    func add() {
      total.add(1, ordering: .relaxed)
    }
  }

  private let page = CountingPage()
  private let told = Counter()

  private func makeGraph() -> ViewGraph {
    let graph = ViewGraph(
      root: { [page] in page.body }, size: TerminalSize(columns: 10, rows: 1))
    graph.layoutIfNeeded()
    return graph
  }

  @Test
  func `many wakes before a frame tell the host once and cost one evaluation`() async {
    let graph = makeGraph()
    let signal = graph.wakeSignal
    signal.setHandler { [told] in told.add() }
    let before = page.evaluations

    await withTaskGroup { group in
      for _ in 0..<20 {
        group.addTask { signal.wake() }
      }
    }
    #expect(told.count == 1)
    while signal.isOwed {
      graph.update()
    }

    #expect(page.evaluations == before + 1)
    signal.wake()
    #expect(told.count == 2)
  }

  @Test
  func `an evaluation for another reason pays what a wake asked for`() {
    let graph = makeGraph()
    graph.wakeSignal.wake()

    graph.update()

    #expect(!graph.wakeSignal.isOwed)
  }

  @Test
  func `a host that comes after a wake is told, and one that ended is not`() {
    let graph = makeGraph()
    graph.wakeSignal.wake()
    graph.wakeSignal.setHandler { [told] in told.add() }
    #expect(told.count == 1)
    graph.update()

    graph.wakeSignal.setHandler(nil)
    graph.wakeSignal.wake()

    #expect(told.count == 1)
  }

  @Test
  func `a handler that wakes as it is let go does not stop the host`() {
    /// Something that wakes the graph as its last holder lets go.
    final class Parting: Sendable {
      let signal: WakeSignal

      init(_ signal: WakeSignal) {
        self.signal = signal
      }

      deinit {
        signal.wake()
      }
    }

    let signal = WakeSignal()
    signal.setHandler { [parting = Parting(signal)] in _ = parting }
    signal.setHandler(nil)

    #expect(signal.isOwed)
  }
}
