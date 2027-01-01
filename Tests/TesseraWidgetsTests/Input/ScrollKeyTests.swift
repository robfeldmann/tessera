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
private func press(
  _ graph: ViewGraph, _ code: KeyCode, kind: KeyEventKind = .press
) -> DispatchRecord {
  let event = InputEvent.key(Key(code: code, kind: kind))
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
          List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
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
          List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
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
      Editor(text: text)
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
    // text, moves up and back down only when the list does not page.
    if stage == .focused {
      press(graph, .pageUp)
    }
    let down = press(graph, .pageDown)
    let up = press(graph, .pageUp)
    press(graph, .character("x"))

    #expect(down.stage == stage)
    #expect(up.stage == stage)
    #expect(text.hasSuffix("x") == (stage == .companion), "\(text)")
  }
}

/// A page under a layer of `policy` while `isOpen`.
private struct Layered<Page: View, Layer: View>: DescribedView {
  var isOpen = true
  var policy: LayerPolicy
  @ViewBuilder let page: Page
  @ViewBuilder let layer: () -> Layer

  var viewDescription: ViewDescription {
    ViewDescription(role: "layered")
  }

  var body: some View {
    page.layer(
      isOpen: isOpen, policy: policy, placement: .screen(.bottom),
      closeEvent: { _ in DescribedEvent(name: "close") }, content: layer)
  }
}

/// A view that takes focus and pasted text and no key.
private struct PasteField: DescribedView {
  var isFocusable: Bool { true }

  var viewDescription: ViewDescription {
    ViewDescription(role: "pasteField")
  }

  var body: some View { Text("paste here") }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    if case .paste = input { DescribedEvent(name: "paste") } else { nil }
  }
}

/// A view that takes focus and has Down as its fallback key.
private struct FallbackTaker: DescribedView {
  var isFocusable: Bool { true }

  var viewDescription: ViewDescription {
    ViewDescription(role: "fallbackTaker")
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.down), label: "last resort", event: DescribedEvent(name: "resort"),
        isFallback: true)
    ]
  }

  var body: some View { Text("focused") }

  func receive(_ event: DescribedEvent) -> EventDisposition { .handled }
}

/// The keys the legend's entry for scrolling names, and whether each needs spare room.
@MainActor
private func scrollHint(_ graph: ViewGraph) -> (keys: [KeyPattern], spare: [KeyPattern]) {
  let entry = KeyLegendEntry.entries(from: graph.keyDeclarations())
    .first { $0.label == "scroll" }
  return (entry?.keys ?? [], entry?.spareKeys ?? [])
}

/// A list of two rows, which takes the focus.
@MainActor
private func twoRows(_ chosen: Offset) -> some View {
  List(selection: chosen.selected.last ?? "a") {
    Item("one").id("a")
    Item("two").id("b")
  }
  .onSelect { chosen.selected.append($0) }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Scroll keys while focus is elsewhere` {
  @Test
  func `a scroll view beside the focused list takes the keys the list leaves`() {
    let offset = Offset()
    let graph = routedGraph(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        twoRows(offset)
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
      }
    }
    #expect(graph.focusedIdentity != nil)
    #expect(legend(graph).filter { $0 == "scroll" }.count == 1)

    #expect(press(graph, .pageDown).stage == .program)
    #expect(offset.position.row == 5)
    press(graph, .character("g"))
    #expect(offset.position.row == 0)

    #expect(press(graph, .down).stage == .focused)
    #expect(offset.selected == ["b"])
    #expect(offset.position.row == 0)
    // The last row is chosen, so the list leaves the next Down.
    press(graph, .down)
    #expect(offset.selected == ["b"])
    #expect(offset.position.row == 1)
  }

  @Test(arguments: [KeyCode.down, .character("j")])
  func `a held key that moved the list stops at its end until it is pressed anew`(
    code: KeyCode
  ) {
    let offset = Offset()
    let graph = routedGraph(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        twoRows(offset)
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
      }
    }
    press(graph, code)
    for _ in 0..<3 {
      #expect(press(graph, code, kind: .repeat).disposition == .ignored)
    }
    #expect(offset.selected == ["b"])
    #expect(offset.position.row == 0)

    press(graph, code, kind: .release)
    press(graph, code)
    press(graph, code, kind: .repeat)
    #expect(offset.position.row == 2)
  }

  @Test
  func `a held Down stops at the end of a list inside the page`() {
    let offset = Offset()
    let graph = routedGraph {
      ScrollView(.vertical, offset: offset.binding) {
        VStack(alignment: .leading, spacing: 0) {
          twoRows(offset)
          Text(tall)
        }
      }
    }
    press(graph, .down)
    for _ in 0..<3 {
      #expect(press(graph, .down, kind: .repeat).disposition == .ignored)
    }
    #expect(offset.selected == ["b"])
    #expect(offset.position.row == 0)

    press(graph, .down)
    press(graph, .down, kind: .repeat)
    #expect(offset.position.row == 2)
  }

  @Test
  func `a fallback key of the focused view comes after a scroll view elsewhere`() {
    let offset = Offset()
    offset.position = TerminalPosition(column: 0, row: 14)
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        FallbackTaker()
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
      }
    }
    #expect(!legend(graph).contains("last resort"))
    #expect(press(graph, .down).stage == .program)
    #expect(offset.position.row == 15)
    // The repeats stay with the scroll view, which is at its end.
    #expect(press(graph, .down, kind: .repeat).disposition == .ignored)
    press(graph, .down, kind: .release)
    #expect(press(graph, .down).stage == .focused)
  }

  @Test
  func `a held Down stops at the end of a list inside a companion layer`() {
    let offset = Offset()
    let graph = routedGraph(rows: 12) {
      Layered(policy: .companion) {
        Text("page")
      } layer: {
        VStack(alignment: .leading, spacing: 0) {
          twoRows(offset)
          ScrollView(.vertical, offset: offset.binding) { Text(tall) }.frame(height: 3)
        }
      }
    }
    press(graph, .down)
    for _ in 0..<3 {
      press(graph, .down, kind: .repeat)
    }
    #expect(offset.selected == ["b"])
    #expect(offset.position.row == 0)

    press(graph, .down, kind: .release)
    press(graph, .down)
    #expect(offset.position.row == 1)
  }

  @Test
  func `a dialog that only scrolls keeps its scroll keys beside a companion layer`() {
    let offset = Offset()
    let graph = routedGraph(rows: 12) {
      Layered(policy: .exclusive) {
        twoRows(Offset())
      } layer: {
        Layered(policy: .companion) {
          ScrollView(.vertical, offset: offset.binding) { Text(tall) }.frame(height: 6)
        } layer: {
          Text("card")
        }
      }
    }
    #expect(scrollHint(graph).keys == [KeyPattern(.pageDown)])
    press(graph, .pageDown)
    #expect(offset.position.row == 5)
  }

  @Test
  func `a held key stops at the end of the inner of two scroll views`() {
    let inner = Offset()
    let outer = Offset()
    inner.position = TerminalPosition(column: 0, row: 16)
    let graph = routedGraph(rows: 8) {
      ScrollView(.vertical, offset: outer.binding) {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView(.vertical, offset: inner.binding) { Text(tall) }.frame(height: 3)
          Text(tall)
        }
      }
    }
    press(graph, .down)
    #expect(press(graph, .down, kind: .repeat).disposition == .ignored)
    #expect([inner.position.row, outer.position.row] == [17, 0])

    press(graph, .down)
    press(graph, .down, kind: .repeat)
    #expect([inner.position.row, outer.position.row] == [17, 2])
  }

  @Test
  func `a letter sent as text long after its press is a new press`() {
    let offset = Offset()
    let graph = routedGraph(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        twoRows(offset)
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
      }
    }
    func send(_ letter: Character, _ kind: KeyEventKind, at milliseconds: Int) {
      _ = graph.dispatch(
        .key(Key(code: .character(letter), kind: kind)), at: .milliseconds(milliseconds))
      graph.update()
      graph.layoutIfNeeded()
    }
    // The terminal reports releases, so a letter that comes again may be its repeat.
    send("x", .press, at: 0)
    send("x", .release, at: 50)
    send("j", .press, at: 100)
    send("j", .press, at: 600)
    #expect(offset.selected == ["b"])
    #expect(offset.position.row == 0)

    send("j", .press, at: 2_000)
    #expect(offset.position.row == 1)
  }

  @Test(arguments: [false, true])
  func `each key goes to the first scroll view that declares it`(hasList: Bool) {
    let columns = Offset()
    let rows = Offset()
    let graph = routedGraph(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        if hasList {
          List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
        }
        ScrollView(.horizontal, offset: columns.binding) {
          Text(String(repeating: "0123456789", count: 6))
        }
        .frame(height: 2)
        ScrollView(.vertical, offset: rows.binding) { Text(tall) }
      }
    }
    #expect((graph.focusedIdentity != nil) == hasList)
    #expect(scrollHint(graph).keys == [KeyPattern(.right), KeyPattern(.pageDown)])

    press(graph, .pageDown)
    #expect(rows.position.row > 0)
    press(graph, .right)
    #expect(columns.position.column == 1)
    // Both declare End, which is the first one's also once it is at its end.
    let row = rows.position.row
    press(graph, .end)
    #expect(columns.position.column == 40)
    #expect(press(graph, .end).disposition == .ignored)
    #expect(rows.position.row == row)
  }

  @Test
  func `a key of the pane with focus never scrolls another`() {
    let left = Offset()
    let right = Offset()
    let graph = routedGraph(columns: 30) {
      HStack(alignment: .top, spacing: 0) {
        ScrollView(.vertical, offset: left.binding) { Text(tall) }
        ScrollView(.vertical, offset: right.binding) {
          VStack(alignment: .leading, spacing: 0) {
            List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
            Text(tall)
          }
        }
      }
    }
    #expect(graph.focusedIdentity != nil)
    press(graph, .end)
    #expect(right.position.row > 0)
    for code in [KeyCode.end, .down, .pageDown] {
      #expect(press(graph, code).disposition == .ignored)
    }
    #expect(left.position.row == 0)
  }

  @Test
  func `the page around the focus scrolls beside a companion layer`() {
    let page = Offset()
    let beside = Offset()
    let graph = routedGraph(rows: 12) {
      Layered(policy: .companion) {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView(.horizontal, offset: beside.binding) {
            Text(String(repeating: "0123456789", count: 6))
          }
          .frame(height: 2)
          ScrollView(.vertical, offset: page.binding) {
            VStack(alignment: .leading, spacing: 0) {
              List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
              Text(tall)
            }
          }
        }
      } layer: {
        Text("card")
      }
    }
    press(graph, .pageDown)
    #expect(page.position.row > 0)
    #expect(press(graph, .right).disposition == .ignored)
    #expect(beside.position.column == 0)
  }

  @Test
  func `a letter scrolls nothing while a view that takes pastes has focus`() {
    let offset = Offset()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        PasteField()
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
      }
    }
    #expect(graph.focusedIdentity != nil)
    #expect(press(graph, .character("j")).disposition == .ignored)
    #expect(offset.position.row == 0)
    press(graph, .down)
    #expect(offset.position.row == 1)
  }

  @Test
  func `a scroll view out of sight leaves its keys to one in sight`() {
    let hidden = Offset()
    let page = Offset()
    let graph = routedGraph(rows: 8) {
      ScrollView(.vertical, offset: page.binding) {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView(.vertical, offset: hidden.binding) {
            VStack(alignment: .leading, spacing: 0) {
              List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
              Text(tall)
            }
          }
          .frame(height: 3)
          Text(tall)
        }
      }
    }
    page.position = TerminalPosition(column: 0, row: 10)
    graph.update()
    graph.layoutIfNeeded()
    #expect(graph.focusedIdentity != nil)
    press(graph, .down)
    #expect(page.position.row == 11)
    #expect(hidden.position.row == 0)
  }

  @Test
  func `an editor leaves the page keys it has no use for, and the legend says so`() {
    func page(
      _ text: String, cursor: Int
    ) -> (hint: [KeyPattern], record: DispatchRecord, row: Int) {
      let offset = Offset()
      let graph = routedGraph(rows: 10) {
        VStack(alignment: .leading, spacing: 0) {
          Editor(text: text).cursor(cursor).frame(height: 5)
          ScrollView(.vertical, offset: offset.binding) { Text(tall) }
        }
      }
      let hint = scrollHint(graph).keys
      return (hint, press(graph, .pageDown), offset.position.row)
    }
    let short = page("abc", cursor: 3)
    #expect(short.hint == [KeyPattern(.pageDown)])
    #expect(short.record.stage == .program)
    #expect(short.row > 0)

    let long = page(tall, cursor: tall.count)
    #expect(long.hint == [KeyPattern(.pageDown)])
    #expect(long.record.stage == .program)
    #expect(long.row > 0)

    // A caret with rows below it takes the key.
    let first = page(tall, cursor: 0)
    #expect(first.hint.isEmpty)
    #expect(first.record.stage == .focused)
    #expect(first.row == 0)
  }

  @Test
  func `the hint of a scroll view names the way back at its end`() {
    let rows = Offset()
    let page = routedGraph { ScrollView(.vertical, offset: rows.binding) { Text(tall) } }
    #expect(scrollHint(page).keys == [KeyPattern(.pageDown)])
    press(page, .down)
    #expect(scrollHint(page).keys == [KeyPattern(.pageDown)])
    press(page, .end)
    #expect(scrollHint(page).keys == [KeyPattern(.pageUp)])

    let columns = Offset()
    let row = routedGraph {
      ScrollView(.horizontal, offset: columns.binding) {
        Text(String(repeating: "0123456789", count: 6))
      }
    }
    #expect(scrollHint(row).keys == [KeyPattern(.right)])
    press(row, .end)
    #expect(scrollHint(row).keys == [KeyPattern(.left)])
  }

  @Test
  func `the hint of a scroll view is the first to go only while a view has focus`() {
    func spare(hasList: Bool) -> [KeyPattern] {
      scrollHint(
        routedGraph {
          VStack(alignment: .leading, spacing: 0) {
            if hasList {
              List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
            }
            ScrollView(.vertical) { Text(tall) }
          }
        }
      ).spare
    }
    #expect(spare(hasList: true) == [KeyPattern(.pageDown)])
    #expect(spare(hasList: false).isEmpty)
  }

  /// The hint outranks `r` and drops with `n`, its equal, then has the room `q` leaves:
  /// `n next · ⇟ scroll · q quit now` is 30 columns and `⇟ scroll · q quit now` is 21.
  @Test(arguments: [
    (30, ["next", "scroll", "quit"]), (29, ["scroll", "quit"]), (21, ["scroll", "quit"]),
    (20, ["quit"]),
  ])
  func `with no focus the hint of a scroll view outranks lower keys and fills spare room`(
    columns: Int, shown: [String]
  ) async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        KeyLegend()
        ScrollView(.vertical) { Text(tall) }
      }
      .keyBinding("n", label: "next") {}
      .keyBinding("r", label: "refresh", priority: -4) {}
      .keyBinding("q", label: "quit now", priority: 1) {},
      columns: columns, rows: 6)
    #expect(
      ["next", "refresh", "scroll", "quit"].filter(picture.rows[0].contains) == shown)
  }

  @Test(arguments: [(24, ["quit"]), (25, ["optional extra", "quit"])])
  func `a program's key of the lowest priority is listed where it fits`(
    columns: Int, shown: [String]
  ) async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        KeyLegend()
        Text("page")
      }
      .keyBinding("o", label: "optional extra", priority: -.infinity) {}
      .keyBinding("q", label: "quit") {},
      columns: columns, rows: 3)
    #expect(["optional extra", "quit"].filter(picture.rows[0].contains) == shown)
  }

  /// `→ scroll · q quit now` is 21 columns, so Page Down, which joins the entry of the
  /// block's Right, gives way before the entry and the program's key do.
  @Test(arguments: [(21, false), (22, false), (23, true)])
  func `a page's key that joins a block's entry pushes nothing out`(
    columns: Int, showsPageDown: Bool
  ) async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        KeyLegend()
        Code(String(repeating: "0123456789", count: 6))
        ScrollView(.vertical) { Text(tall) }
      }
      .keyBinding("q", label: "quit now") {},
      columns: columns, rows: 7)
    #expect(picture.rows[0].contains("q quit now"))
    #expect(picture.rows[0].contains("scroll"))
    #expect(picture.rows[0].contains("⇟") == showsPageDown)
  }

  @Test
  func `the hint of a scroll view has only the room the others leave`() async throws {
    func hints(columns: Int) async throws -> [String] {
      let picture = try await drawnPicture(
        VStack(alignment: .leading, spacing: 0) {
          KeyLegend()
          PasteField()
          ScrollView(.vertical) { Text(tall) }
        }
        .keyBinding("q", label: "leave the page") {}
        .keyBinding("n", label: "next person", priority: -4) {},
        columns: columns, rows: 6)
      return ["leave the page", "next person", "scroll"].filter(picture.rows[0].contains)
    }

    #expect(try await hints(columns: 43) == ["leave the page", "next person", "scroll"])
    #expect(try await hints(columns: 42) == ["leave the page", "next person"])
    #expect(try await hints(columns: 31) == ["leave the page", "scroll"])
    #expect(try await hints(columns: 26) == ["leave the page"])
  }

  @Test
  func `a field keeps its letters and leaves the page keys to a scroll view`() {
    let offset = Offset()
    var text = ""
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Input(text: Binding(get: { text }, set: { text = $0 }))
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
      }
    }
    for letter in "jGkghl" {
      press(graph, .character(letter))
    }
    #expect(text == "jGkghl")
    #expect(offset.position.row == 0)
    let letters = graph.keyDeclarations().filter {
      $0.declaration.event.isScroll && $0.declaration.key == KeyPattern(.character("j"))
    }
    #expect(letters.isEmpty)

    press(graph, .pageDown)
    #expect(offset.position.row > 0)
    press(graph, .pageUp)
    #expect(offset.position.row == 0)
    #expect(text == "jGkghl")
  }

  @Test
  func `scroll views around the focus come before one elsewhere`() {
    let elsewhere = Offset()
    let inner = Offset()
    let outer = Offset()
    let graph = routedGraph(rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.vertical, offset: elsewhere.binding) { Text(tall) }.frame(height: 3)
        ScrollView(.vertical, offset: outer.binding) {
          VStack(alignment: .leading, spacing: 0) {
            ScrollView(.vertical, offset: inner.binding) {
              VStack(alignment: .leading, spacing: 0) {
                List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
                Text(tall)
              }
            }
            .frame(height: 4)
            Text(tall)
          }
        }
      }
    }
    #expect(graph.focusedIdentity != nil)
    func rows() -> [Int] {
      [inner, outer, elsewhere].map(\.position.row)
    }
    press(graph, .end)
    #expect(rows() == [17, 0, 0])
    press(graph, .end)
    #expect(rows() == [17, 15, 0])
    #expect(press(graph, .end).disposition == .ignored)
    #expect(rows() == [17, 15, 0])
  }

  @Test
  func `of two scroll views without focus only the first takes keys`() {
    let first = Offset()
    let second = Offset()
    let graph = routedGraph(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
        ScrollView(.vertical, offset: first.binding) { Text(tall) }.frame(height: 3)
        ScrollView(.vertical, offset: second.binding) { Text(tall) }.frame(height: 3)
      }
    }
    #expect(press(graph, .end).disposition == .handled)
    #expect(press(graph, .end).disposition == .ignored)
    #expect(first.position.row == 17)
    #expect(second.position.row == 0)
  }

  @Test
  func `a focus group moves focus before a scroll view elsewhere scrolls`() {
    let around = Offset()
    let beside = Offset()
    let graph = routedGraph(rows: 9) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.vertical, offset: around.binding) {
          VStack(alignment: .leading, spacing: 0) {
            List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
            List(selection: "b") { Item("two").id("b") }.onActivate { _ in }
          }
          .focusGroup()
        }
        .frame(height: 3)
        ScrollView(.vertical, offset: beside.binding) { Text(tall) }
      }
    }
    let first = graph.focusedIdentity
    #expect(press(graph, .down).stage == .focusMove)
    let second = graph.focusedIdentity
    #expect(second != first)
    #expect(beside.position.row == 0)
    #expect(press(graph, .down).stage == .program)
    #expect(graph.focusedIdentity == second)
    #expect(beside.position.row == 1)
  }

  @Test(arguments: [LayerPolicy.exclusive, .companion])
  func `the page under an open layer does not scroll`(policy: LayerPolicy) {
    let offset = Offset()
    let graph = routedGraph(rows: 10) {
      Layered(policy: policy) {
        VStack(alignment: .leading, spacing: 0) {
          Input(text: "")
          ScrollView(.vertical, offset: offset.binding) { Text(tall) }
        }
      } layer: {
        List(selection: "a") { Item("card").id("a") }.onActivate { _ in }
      }
    }
    for code in [KeyCode.down, .pageDown, .end] {
      #expect(graph.keyOffers(for: Key(code: code)).allSatisfy { $0.stage != .program })
      press(graph, code)
    }
    #expect(offset.position.row == 0)
    #expect(!legend(graph).contains("scroll"))
  }

  @Test
  func `a scroll view in a layer scrolls while a view beside it there has focus`() {
    let page = Offset()
    let layer = Offset()
    let graph = routedGraph(rows: 14) {
      Layered(policy: .exclusive) {
        ScrollView(.vertical, offset: page.binding) { Text(tall) }
      } layer: {
        VStack(alignment: .leading, spacing: 0) {
          List(selection: "a") { Item("card").id("a") }.onActivate { _ in }
          ScrollView(.vertical, offset: layer.binding) { Text(tall) }.frame(height: 3)
        }
      }
    }
    press(graph, .end)
    press(graph, .end)
    #expect(layer.position.row == 17)
    #expect(page.position.row == 0)
  }

  @Test
  func `a disabled scroll view takes no key`() {
    let offset = Offset()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
          .disabledAround(true)
      }
    }
    #expect(graph.focusedIdentity != nil)
    #expect(press(graph, .pageDown).disposition == .ignored)
    #expect(offset.position.row == 0)
    #expect(!legend(graph).contains("scroll"))
  }

  @Test
  func `a key the program declares beats a scroll view elsewhere`() {
    let offset = Offset()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
        ScrollView(.vertical, offset: offset.binding) { Text(tall) }
      }
      .keyBinding("pagedown", label: "next") { offset.quits += 1 }
    }
    press(graph, .pageDown)
    #expect(offset.quits == 1)
    #expect(offset.position.row == 0)
    press(graph, .end)
    #expect(offset.position.row > 0)
  }

  @Test
  func `a key no scroll view can use reaches the program`() {
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        List(selection: "a") { Item("one").id("a") }.onActivate { _ in }
        ScrollView(.vertical) { Text("fits") }
      }
    }
    #expect(press(graph, .pageDown).disposition == .ignored)
    #expect(!legend(graph).contains("scroll"))
  }

  @Test
  func `a focused block scrolled out of sight leaves its scroll keys`() {
    let page = Offset()
    let beside = Offset()
    let wide = String(repeating: "0123456789", count: 6)
    let graph = routedGraph(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.vertical, offset: page.binding) {
          VStack(alignment: .leading, spacing: 0) {
            Code(wide).copyable()
            Text(tall)
          }
        }
        .frame(height: 5)
        ScrollView(.horizontal, offset: beside.binding) { Text(wide) }
      }
    }
    #expect(graph.focusedIdentity != nil)
    #expect(press(graph, .right).stage == .focused)
    let rightKeys = {
      graph.keyDeclarations().filter { $0.declaration.key == KeyPattern(.right) }
        .map(\.stage)
    }
    #expect(rightKeys().contains(.focused))

    press(graph, .end)
    #expect(graph.focusedIdentity != nil)
    #expect(!rightKeys().contains(.focused))
    #expect(press(graph, .right).stage == .program)
    #expect(beside.position.column == 1)
    // The block's copy key scrolls nothing, so it is the block's wherever the block is.
    #expect(press(graph, .character("c")).stage == .focused)

    press(graph, .home)
    #expect(press(graph, .right).stage == .focused)
  }

  @Test
  func `a focused table scrolled out of sight leaves Right and the legend's hint`() {
    let page = Offset()
    let cells = Array(repeating: "wide", count: 12).joined(separator: " | ")
    let rule = Array(repeating: "---", count: 12).joined(separator: " | ")
    let graph = routedGraph(columns: 40, rows: 16) {
      ScrollView(.vertical, offset: page.binding) {
        VStack(alignment: .leading, spacing: 0) {
          MarkdownView("| \(cells) |\n| \(rule) |\n| \(cells) |")
          Text(tall)
        }
      }
    }
    #expect(graph.focusedIdentity != nil)
    #expect(press(graph, .right).stage == .focused)
    #expect(scrollHint(graph).keys.contains(KeyPattern(.right)))

    press(graph, .end)
    #expect(page.position.row > 5)
    #expect(graph.focusedIdentity != nil)
    #expect(scrollHint(graph).keys == [KeyPattern(.pageUp)])
    #expect(press(graph, .right).disposition == .ignored)
  }

  @Test
  func `the keys that scroll two views are one entry of the legend`() {
    let wide = String(repeating: "0123456789", count: 6)
    let graph = routedGraph {
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 0) {
          Code(wide)
          Text(tall)
        }
      }
    }
    let scrolls = KeyLegendEntry.entries(from: graph.keyDeclarations())
      .filter { $0.label == "scroll" }
    #expect(scrolls.map(\.keys) == [[KeyPattern(.right), KeyPattern(.pageDown)]])
  }
}
