import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@testable import TesseraWidgets

private struct Job: Identifiable {
  var id: String
  var status: WorkStatus?
}

/// An id whose text does not tell one value from another.
private struct Ticket: Hashable, CustomStringConvertible {
  var number: Int
  var description: String { "ticket" }
  var steps: [String] { ["\(number)"] }
}

private struct Stage: Identifiable {
  var id: String
  var jobs: [Job]
}

private let allStages = [
  Stage(id: "Pack", jobs: [Job(id: "Crate", status: .done)]),
  Stage(id: "Load", jobs: [Job(id: "Ramp", status: .failed), Job(id: "Straps")]),
]

@MainActor
private final class Board: @MainActor Application {
  var stages: [Stage]
  var open: Set<String> = ["Load"]
  /// What the program does when it hears the key `x`.
  var change: (@MainActor (Board) -> Void)?
  var make: @MainActor (Board) -> AnyView = { board in
    AnyView(
      Checklist(
        board.stages, steps: \.jobs,
        phase: { ChecklistPhase($0.id) },
        step: { ChecklistItem($0.id).status($0.status) }))
  }

  var body: some View { make(self) }

  init(_ stages: [Stage] = allStages) {
    self.stages = stages
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("x") {
      change?(self)
    }
  }
}

private let down = InputEvent.key(Key(code: .down))
private let left = InputEvent.key(Key(code: .left))
private let enter = InputEvent.key(Key(code: .enter))
private let escape = InputEvent.key(Key(code: .escape))
private let change = InputEvent.key(Key(code: .character("x")))

/// The rows `board` shows after `events`, without the blanks that end them.
@MainActor
private func rows(
  _ board: Board, _ events: [InputEvent] = [], columns: Int = 40, height: Int = 10
) async throws -> [String] {
  try await listScreen(of: { board }, columns: columns, rows: height, keys: events)
    .textRows.map { String($0.reversed().drop(while: \.isWhitespace).reversed()) }
}

/// Whether the row of the step `name` is among `rows`.
private func shows(_ name: String, in rows: [String]) -> Bool {
  rows.contains { $0.contains(name) }
}

@MainActor
struct `a checklist of the program's values` {
  @Test
  func `draws each phase with its count and folds the finished ones`() async throws {
    let drawn = try await rows(Board())

    #expect(shows("Pack", in: drawn))
    #expect(shows("1/1", in: drawn))
    #expect(!shows("Crate", in: drawn))
    #expect(shows("Ramp  failed", in: drawn))
    #expect(shows("Straps", in: drawn))
    #expect(shows("0/2", in: drawn))
  }

  @Test
  func `draws steps without phases as one list`() async throws {
    let board = Board()
    board.make = { board in
      AnyView(
        Checklist(board.stages[1].jobs) { job in
          ChecklistItem(job.id).status(job.status).note(job.status.map { _ in "Bent" })
        })
    }

    let drawn = try await rows(board).filter { !$0.isEmpty }

    #expect(drawn.count == 3)
    #expect(drawn[0].contains("Ramp  failed"))
    #expect(drawn[1].contains("Bent"))
    #expect(drawn[2].contains("Straps"))
  }

  @Test
  func `draws nothing without a step, in every style`() async throws {
    let board = Board([])
    board.make = { board in
      let list = Checklist(
        board.stages, steps: \.jobs, phase: { ChecklistPhase($0.id) },
        step: { ChecklistItem($0.id) })
      return AnyView(
        VStack(alignment: .leading, spacing: 0) {
          list
          list.checklistStyle(.capsule)
          list.checklistStyle(.reminder)
          Text("after")
        })
    }

    #expect(try await rows(board).first == "after")
  }

  @Test
  func `keeps a fold through a change of the steps under it`() async throws {
    let board = Board()
    board.change = { $0.stages[1].jobs.append(Job(id: "Tarp")) }

    let drawn = try await rows(board, [.tab, down, left, change])

    #expect(shows("0/3", in: drawn))
    #expect(!shows("Tarp", in: drawn))
  }

  @Test
  func `folds one of two phases whose ids read alike`() async throws {
    let board = Board()
    board.make = { _ in
      AnyView(
        Checklist(
          [Ticket(number: 1), Ticket(number: 2)], id: \.self, steps: \.steps,
          stepID: \.self
        ) {
          ChecklistPhase("Gate \($0.number)")
        } step: {
          ChecklistItem("Ramp \($0)")
        })
    }

    let drawn = try await rows(board, [.tab, left])

    #expect(!shows("Ramp 1", in: drawn))
    #expect(shows("Ramp 2", in: drawn))
  }

  @Test
  func `is cut to the one row a list gives it`() async throws {
    let board = Board()
    let make = board.make
    board.make = { board in
      AnyView(
        List(selection: .constant(Optional(9))) {
          make(board).id(0)
          Text("other").id(1)
          Text("third").id(2)
        })
    }

    let drawn = try await rows(board)

    #expect(drawn.contains { $0.hasSuffix("other") })
    #expect(drawn.contains { $0.hasSuffix("third") })
    #expect(!shows("Ramp", in: drawn))
  }

  @Test
  func `gets every row in a scroll view and in a split pane`() async throws {
    let board = Board()
    let make = board.make
    board.make = { board in
      AnyView(
        SplitView {
          ScrollView { make(board) }
          make(board)
        })
    }

    let drawn = try await rows(board, columns: 60)

    #expect(drawn.count { $0.components(separatedBy: "Straps").count == 3 } == 1)
  }

  @Test
  func `moves the cursor to the phase above one that is taken away`() async throws {
    let board = Board()
    board.change = { $0.stages.removeLast() }

    // The finished phase above is folded, so Enter opens it.
    let drawn = try await rows(board, [.tab, down, change, enter])

    #expect(shows("Crate", in: drawn))
  }

  @Test(arguments: [20, 40, 80, 120])
  func `keeps the counts at any width`(columns: Int) async throws {
    let drawn = try await rows(Board(), columns: columns)

    #expect(shows("1/1", in: drawn))
    #expect(shows("0/2", in: drawn))
    #expect(shows("Straps", in: drawn))
  }

  @Test
  func `shows the folds its binding names, and writes a person's`() async throws {
    let board = Board()
    board.make = { board in
      AnyView(
        Checklist(
          board.stages, steps: \.jobs, phase: { ChecklistPhase($0.id) },
          step: { ChecklistItem($0.id).status($0.status) }
        )
        .expanded(Binding(get: { board.open }, set: { board.open = $0 })))
    }
    board.change = { $0.open = ["Pack"] }

    let written = try await rows(board, [.tab, enter])
    #expect(board.open == ["Pack", "Load"])
    #expect(shows("Crate", in: written))

    board.open = ["Load"]
    let named = try await rows(board, [change])
    #expect(shows("Crate", in: named))
    #expect(!shows("Straps", in: named))
  }

  @Test
  func `leaves no way to fold under a constant binding`() async throws {
    let board = Board()
    board.make = { board in
      AnyView(
        Checklist(
          board.stages, steps: \.jobs, phase: { ChecklistPhase($0.id) },
          step: { ChecklistItem($0.id) }
        )
        .expanded(.constant(["Load"])))
    }
    let click = InputEvent.mouse(
      MouseEvent(kind: .press(.left), position: TerminalPosition(column: 1, row: 1)))
    let release = InputEvent.mouse(
      MouseEvent(kind: .release(.left), position: TerminalPosition(column: 1, row: 1)))

    let drawn = try await rows(board, [.tab, down, enter, left, click, release])

    #expect(shows("Straps", in: drawn))
    #expect(!shows("Crate", in: drawn))
  }

  @Test
  func `opens its list from the capsule and closes it again`() async throws {
    let board = Board()
    board.make = { board in
      AnyView(
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(0..<9), id: \.self) { Text("page \($0)") }
          Checklist(board.stages[1].jobs) { ChecklistItem($0.id).status($0.status) }
            .checklistStyle(.capsule)
        })
    }

    let shut = try await rows(board, [.tab])
    #expect(shows("Ramp", in: shut))
    #expect(shows("0/2", in: shut))
    #expect(!shows("Straps", in: shut))

    let open = try await rows(board, [.tab, enter])
    #expect(shows("Straps", in: open))

    let closed = try await rows(board, [.tab, enter, escape])
    #expect(!shows("Straps", in: closed))
  }

  @Test
  func `counts the open steps as a reminder, with its note`() async throws {
    let board = Board()
    board.make = { board in
      AnyView(
        Checklist(board.stages[1].jobs) { ChecklistItem($0.id).status($0.status) }
          .note("by noon")
          .checklistStyle(.reminder))
    }

    let drawn = try await rows(board)

    #expect(shows("2 steps still open", in: drawn))
    #expect(shows("by noon", in: drawn))
  }

  @Test
  func `draws in ASCII alone`() async throws {
    let board = Board()
    let make = board.make
    board.make = { board in AnyView(make(board).environment(\.charset, .ascii)) }

    let drawn = try await rows(board, [.tab])

    #expect(drawn.allSatisfy { $0.allSatisfy(\.isASCII) })
    #expect(shows("[ ] Straps", in: drawn))
  }
}

extension InputEvent {
  fileprivate static var tab: InputEvent { .key(Key(code: .tab)) }
}
