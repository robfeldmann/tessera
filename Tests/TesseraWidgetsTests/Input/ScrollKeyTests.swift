import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Fixtures

private final class Offset {
  var position = TerminalPosition(column: 0, row: 0)
  var selected: [String] = []
  var quits = 0
  var isEnabled = true

  var binding: Binding<TerminalPosition> {
    Binding(get: { self.position }, set: { self.position = $0 })
  }
}

/// A view that is offered its key while no view has focus, and is no library fallback.
private struct OfferedWithoutFocusView<Content: View>: _ProgramKeyView, _StructuralView {
  typealias Body = Never

  var content: Content
  var tally: Offset

  var isFocusScoped: Bool { true }
  var offeredWithoutFocus: Bool { true }

  var programKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("z")), label: "zap",
        event: DescribedEvent(name: "zap"))
    ]
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    tally.selected.append("zap")
    return .handled
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .body, view: content, environment: environment,
        environmentOverrides: environmentOverrides))
  }
}

private let tall = (0..<20).map { "row \($0)" }.joined(separator: "\n")

@MainActor
private func routedGraph(
  columns: Int = 20, rows: Int = 6,
  @ViewBuilder _ root: @escaping @MainActor () -> some View
) -> ViewGraph {
  let graph = ViewGraph(
    root: root, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
@discardableResult
private func press(_ graph: ViewGraph, _ code: KeyCode) -> DispatchRecord {
  let event = InputEvent.key(Key(code: code))
  _ = graph.dispatch(event)
  // The program's offset is no state of the graph, so a move is read as an update.
  graph.update()
  graph.layoutIfNeeded()
  return graph.lastDispatch ?? DispatchRecord(event: event, disposition: .ignored)
}

@MainActor
private func legend(_ graph: ViewGraph) -> [String] {
  DeclaredKey.legendKeys(from: graph.keyDeclarations()).map(\.declaration.label)
}

// MARK: - Tests

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Scroll view keys` {
  @Test
  func `each key moves a scroll view while no view takes focus`() {
    let offset = Offset()
    let graph = routedGraph {
      ScrollView(.vertical, offset: offset.binding) { Text(tall) }
    }
    var seen: [Int] = []
    for code in [KeyCode.down, .down, .up, .pageDown, .pageDown, .pageUp, .end, .home] {
      press(graph, code)
      seen.append(offset.position.row)
    }

    #expect(seen == [1, 2, 1, 6, 11, 6, 14, 0])
  }

  @Test
  func `a scroll view of columns moves with Left and Right and Home and End`() {
    let offset = Offset()
    let graph = routedGraph(columns: 8, rows: 3) {
      ScrollView(.horizontal, offset: offset.binding) {
        Text("0123456789ABCDEFGHIJ")
      }
    }
    var seen: [Int] = []
    for code in [KeyCode.right, .right, .left, .end, .home] {
      press(graph, code)
      seen.append(offset.position.column)
    }

    #expect(seen == [1, 2, 1, 12, 0])
    #expect(legend(graph) == ["scroll"])
    #expect(press(graph, .down).disposition == .ignored)
  }

  @Test
  func `a key that moves nothing is not consumed`() {
    let offset = Offset()
    let graph = routedGraph {
      ScrollView(.vertical, offset: offset.binding) { Text(tall) }
    }

    #expect(press(graph, .up).disposition == .ignored)
    #expect(press(graph, .home).disposition == .ignored)
    #expect(press(graph, .down).disposition == .handled)
    press(graph, .end)
    #expect(press(graph, .down).disposition == .ignored)
    #expect(press(graph, .pageDown).disposition == .ignored)
  }

  @Test
  func `a scroll view declares no key while its content fits`() {
    let graph = routedGraph {
      ScrollView(.vertical) { Text("one\ntwo") }
    }

    #expect(graph.keyDeclarations().isEmpty)
    #expect(legend(graph).isEmpty)
    #expect(press(graph, .down).disposition == .ignored)
  }

  @Test
  func `the legend lists one entry for a scroll view's keys`() {
    let graph = routedGraph {
      ScrollView(.all) { Text(tall) }
    }
    let listed = DeclaredKey.legendKeys(from: graph.keyDeclarations())

    #expect(listed.map(\.declaration.label) == ["scroll"])
    #expect(listed.map(\.declaration.key) == [KeyPattern(.pageDown)])
  }

  @Test
  func `a scroll view that holds the focused view takes the keys the view passes on`() {
    let offset = Offset()
    let graph = routedGraph {
      ScrollView(.vertical, offset: offset.binding) {
        VStack(alignment: .leading, spacing: 0) {
          List(selection: "a") { Item("one").id("a") }
          Text(tall)
        }
      }
    }
    #expect(graph.focusedIdentity != nil)
    let record = press(graph, .down)

    #expect(offset.position.row == 1)
    #expect(record.stage == .program)
  }

  @Test
  func `a scroll view does not take keys while focus is outside it`() {
    let offset = Offset()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        List(selection: "a") { Item("one").id("a") }
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
      }
    }
    #expect(graph.focusedIdentity != nil)
    let record = press(graph, .down)

    #expect(offset.position.row == 0)
    #expect(record.disposition == .ignored)
    #expect(graph.keyOffers(for: Key(code: .down)).isEmpty)
    #expect(legend(graph).isEmpty)
  }

  @Test
  func `a list inside a scroll view takes its own arrows first`() {
    let offset = Offset()
    let graph = routedGraph(rows: 4) {
      ScrollView(.vertical, offset: offset.binding) {
        VStack(alignment: .leading, spacing: 0) {
          List(selection: "a") {
            Item("one").id("a")
            Item("two").id("b")
          }
          .onSelect { offset.selected.append($0) }
          Text(tall)
        }
      }
    }
    let record = press(graph, .down)

    #expect(offset.selected == ["b"])
    #expect(offset.position.row == 0)
    #expect(record.stage == .focused)
  }

  @Test
  func `the inner of two scroll views hands a key it cannot use to the outer`() {
    let inner = Offset()
    let outer = Offset()
    let graph = routedGraph(rows: 8) {
      ScrollView(.vertical, offset: outer.binding) {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView(.vertical, offset: inner.binding) { Text(tall) }
            .frame(height: 3)
          Text(tall)
        }
      }
    }
    press(graph, .end)
    #expect(inner.position.row == 17)
    #expect(outer.position.row == 0)

    press(graph, .down)
    #expect(inner.position.row == 17)
    #expect(outer.position.row == 1)
  }

  @Test
  func `a key binding with the focused scope is still not offered without focus`() {
    let offset = Offset()
    let graph = routedGraph {
      ScrollView(.vertical, offset: offset.binding) { Text(tall) }
        .keyBinding("x", label: "mark", when: .focused) { offset.quits += 1 }
    }

    #expect(legend(graph) == ["scroll"])
    #expect(graph.keyOffers(for: Key(code: .character("x"))).isEmpty)
    #expect(graph.keyOffers(for: Key(code: .down)).count == 1)
  }

  @Test
  func `a key the program declares around a scroll view beats the scroll view's`() {
    let offset = Offset()
    let graph = routedGraph {
      ScrollView(.vertical, offset: offset.binding) { Text(tall) }
        .keyBinding("pagedown", label: "next", isEnabled: offset.isEnabled) {
          offset.quits += 1
        }
    }
    let record = press(graph, .pageDown)

    #expect(offset.quits == 1)
    #expect(offset.position.row == 0)
    #expect(record.stage == .program)
    #expect(legend(graph) == ["next"])
    #expect(press(graph, .down).disposition == .handled)
    #expect(offset.position.row == 1)

    offset.isEnabled = false
    graph.update()
    graph.layoutIfNeeded()
    #expect(legend(graph) == ["scroll"])
    press(graph, .pageDown)
    #expect(offset.quits == 1)
    #expect(offset.position.row == 6)
  }

  @Test
  func `a key the program declares beats a scroll view that holds the focused view`() {
    let offset = Offset()
    let graph = routedGraph {
      ScrollView(.vertical, offset: offset.binding) {
        VStack(alignment: .leading, spacing: 0) {
          List(selection: "a") { Item("one").id("a") }
          Text(tall)
        }
      }
      .keyBinding("pagedown", label: "next") { offset.quits += 1 }
    }
    #expect(graph.focusedIdentity != nil)
    press(graph, .pageDown)

    #expect(offset.quits == 1)
    #expect(offset.position.row == 0)
  }

  @Test
  func `without focus only the first scroll view of siblings takes keys`() {
    let first = Offset()
    let second = Offset()
    let graph = routedGraph(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.vertical, offset: first.binding) { Text(tall) }.frame(height: 3)
        ScrollView(.vertical, offset: second.binding) { Text(tall) }.frame(height: 3)
      }
    }
    press(graph, .end)
    press(graph, .down)
    press(graph, .down)
    press(graph, .up)

    #expect(first.position.row == 16)
    #expect(second.position.row == 0)
  }

  @Test
  func `with no focus an inner scroll view takes a key before the outer around it`() {
    let inner = Offset()
    let outer = Offset()
    let graph = routedGraph(rows: 8) {
      ScrollView(.vertical, offset: outer.binding) {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView(.vertical, offset: inner.binding) { Text(tall) }
            .frame(height: 3)
          Text(tall)
        }
      }
    }
    press(graph, .down)

    #expect(inner.position.row == 1)
    #expect(outer.position.row == 0)
  }

  @Test
  func
    `a view offered without focus alone is neither a fallback nor cut off by a scroll view`()
  {
    let offset = Offset()
    let tally = Offset()
    let graph = routedGraph(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }.frame(height: 3)
        OfferedWithoutFocusView(content: Text("zap"), tally: tally)
      }
      .keyBinding("z", label: "outer") { tally.quits += 1 }
    }
    let offers = graph.keyOffers(for: Key(code: .character("z")))
    _ = graph.dispatch(.key(Key(code: .character("z"))))

    #expect(offers.count == 2)
    #expect(tally.selected == ["zap"])
    #expect(tally.quits == 0)
  }
}

/// An editor, focused, under a companion layer that shows a list of `rows` rows, which
/// pages only while the three lines it has do not hold them.
private struct Companioned: DescribedView {
  var text: Binding<String>
  var rows: Int

  var viewDescription: ViewDescription {
    ViewDescription(role: "companioned")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Editor(text)
    }
    .layer(
      isOpen: true, policy: .companion, placement: .screen(.bottom),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: {
        List(selection: "1") {
          ForEach(0..<rows, id: \.self) { Item("card \($0)").id("\($0)") }
        }
        .max(.lines(3))
        .onSelect { _ in }
      })
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Page keys beside a companion layer` {
  @Test(arguments: [(2, DispatchStage.focused), (20, DispatchStage.companion)])
  func `a layer takes a page key only while a view in it pages`(
    rows: Int, stage: DispatchStage
  ) {
    var text = tall
    let graph = routedGraph(rows: 10) {
      Companioned(text: Binding(get: { text }, set: { text = $0 }), rows: rows)
    }

    // The list pages down and back; the editor, whose cursor starts at the end of its
    // text, moves up only when the list does not page.
    let down = press(graph, .pageDown)
    let up = press(graph, .pageUp)
    press(graph, .character("x"))

    #expect(down.stage == stage)
    #expect(up.stage == stage)
    #expect(text.hasSuffix("x") == (stage == .companion), "\(text)")
  }
}
