@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A list of `count` numbers under one key.
private func numbers(_ count: Int) -> String {
  "{\"values\": [\((0..<count).map(String.init).joined(separator: ", "))]}"
}

/// Counts the rows a ``JSON`` builds, or the times it lays a whole value out.
private final class Count: @unchecked Sendable {
  var value = 0
}

/// An application whose root is a `json` view of a text it can replace, alone, in a scroll
/// view, or in a stack that measures it.
@MainActor
private final class JSONApp: @MainActor Application {
  var text: String
  var open = 0
  var activation = RowActivation.secondPress
  var isScrolled = false
  var stack: Axis?
  var words = Wording()
  var isPartial = false
  var charset = Charset.unicode

  var body: some View {
    if isScrolled {
      ScrollView { view }
    } else if stack == .vertical {
      VStack(alignment: .leading, spacing: 0) {
        view
        Text("under")
      }
    } else if stack == .horizontal {
      HStack(spacing: 1) {
        view
        Text("beside")
      }
    } else {
      view
    }
  }

  private var view: some View {
    JSON(text: text).expanded(depth: open).partial(isPartial).rowActivates(on: activation)
      .wording(words).environment(\.charset, charset)
  }

  init(_ text: String) {
    self.text = text
  }

  func apply(_ event: InputEvent) {}
}

private func key(_ code: KeyCode) -> InputEvent { .key(Key(code: code)) }

/// The size of a graph, unless a test names another.
private let screen = TerminalSize(columns: 40, rows: 8)

/// A focused graph of `app`.
@MainActor
private func focusedGraph(for app: JSONApp, size: TerminalSize = screen) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: size)
  graph.layoutIfNeeded()
  Step.run(app, graph: graph, event: key(.tab), isolation: MainActor.shared)
  return graph
}

/// Runs `code` as a step of `graph` and returns the rows it then draws.
@MainActor
@discardableResult
private func press(
  _ code: KeyCode, _ app: JSONApp, _ graph: ViewGraph, size: TerminalSize = screen
) -> [Substring] {
  Step.run(app, graph: graph, event: key(code), isolation: MainActor.shared)
  return drawnText(of: graph, columns: size.columns, rows: size.rows)
    .split(separator: "\n", omittingEmptySubsequences: false)
}

/// A left click at a cell, run as two steps of `graph`.
@MainActor
private func click(_ app: JSONApp, _ graph: ViewGraph, column: Int, row: Int) {
  let position = TerminalPosition(column: column, row: row)
  for kind in [MouseEventKind.press(.left), .release(.left)] {
    Step.run(
      app, graph: graph, event: .mouse(MouseEvent(kind: kind, position: position)),
      isolation: MainActor.shared)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct JSONKindTests {
  @Test
  func `a value of thousands of entries builds only the rows in sight`() {
    let count = Count()
    let counted: @Sendable () -> Void = { count.value += 1 }
    let text = JSONDrawing.$onRow.withValue(counted) {
      drawnText(JSON(text: numbers(5_000)).expanded(depth: 1), columns: 40, rows: 10)
    }
    #expect(count.value == 10)
    #expect(text.hasPrefix("▌ ▾ values  (5000)"))
  }

  @Test
  func `a value of thousands of entries in a scroll view builds only the rows in sight`()
  {
    let count = Count()
    let counted: @Sendable () -> Void = { count.value += 1 }
    let text = JSONDrawing.$onRow.withValue(counted) {
      drawnText(
        ScrollView { JSON(text: numbers(5_000)).expanded(depth: 1) }, columns: 40,
        rows: 10)
    }
    #expect(count.value == 10)
    #expect(text.hasPrefix("▌ ▾ values  (5000)"))
  }

  @Test
  func `a cursor move in a value taller than its view lays no whole tree out again`() {
    let app = JSONApp(numbers(100))
    app.open = 1
    let graph = focusedGraph(for: app)
    let count = Count()
    let counted: @Sendable () -> Void = { count.value += 1 }

    let rows = JSONState.$onLayOut.withValue(counted) {
      press(.down, app, graph)
    }

    #expect(count.value == 0)
    #expect(rows[1].hasPrefix("▌ │    0  0"))
  }

  @Test(arguments: [Axis.vertical, .horizontal])
  func `a cursor move in a value a stack measures lays no whole tree out again`(
    stack: Axis
  ) {
    let app = JSONApp(numbers(100))
    app.open = 1
    app.stack = stack
    let graph = focusedGraph(for: app)
    press(.down, app, graph)
    let layouts = Count()
    let built = Count()

    let countLayout: @Sendable () -> Void = { layouts.value += 1 }
    let countRow: @Sendable () -> Void = { built.value += 1 }

    let rows = JSONState.$onLayOut.withValue(countLayout) {
      JSONDrawing.$onRow.withValue(countRow) { press(.down, app, graph) }
    }

    #expect(layouts.value == 0)
    #expect(built.value <= screen.rows)
    #expect(rows[2].hasPrefix("▌ │    1  1"))
  }

  @Test(arguments: [nil, Axis.vertical])
  func `a tree that returns after a piece that did not parse keeps its scroll place`(
    stack: Axis?
  ) {
    let app = JSONApp(numbers(30))
    app.open = 1
    app.stack = stack
    app.isPartial = true
    let graph = focusedGraph(for: app)
    for _ in 1...12 {
      press(.down, app, graph)
    }
    press(.up, app, graph)
    let before = press(.up, app, graph)

    app.text = String(numbers(30).dropLast(3))
    press(.character("x"), app, graph)
    app.text = numbers(30)
    let after = press(.character("x"), app, graph)

    #expect(after == before)
  }

  @Test
  func `a value in a stack that is resized draws as one made at that size`() {
    let text = #"{"a_key_that_is_much_longer_than_the_column_of_names":[1,2]}"#
    let narrow = TerminalSize(columns: 26, rows: screen.rows)
    let app = JSONApp(text)
    app.open = 1
    app.stack = .vertical
    let graph = focusedGraph(for: app, size: TerminalSize(columns: 60, rows: screen.rows))
    press(.character("x"), app, graph)

    Step.run(app, graph: graph, event: .resize(narrow), isolation: MainActor.shared)
    let resized = press(.character("x"), app, graph, size: narrow)

    let fresh = focusedGraph(for: app, size: narrow)
    #expect(resized == press(.character("x"), app, fresh, size: narrow))
  }

  @Test
  func `a stack measures a value anew for the words and the marks it is drawn with`() {
    let app = JSONApp(#"{"text": "one\ntwo"}"#)
    app.stack = .horizontal
    let graph = focusedGraph(for: app)
    press(.character("x"), app, graph)
    let count = Count()
    let counted: @Sendable () -> Void = { count.value += 1 }
    func layouts(after change: () -> Void) -> Int {
      count.value = 0
      change()
      JSONState.$onLayOut.withValue(counted) {
        _ = press(.character("x"), app, graph)
      }
      return count.value
    }

    #expect(layouts {} == 0)
    // One layout is the step's own for a new sentence, so the stack's are those above it.
    #expect(layouts { app.words.lines.inText = { "\($0) Zeilen" } } > 1)
    #expect(layouts { app.charset = .ascii } > 0)
  }

  @Test
  func `a value is laid out again for the sentence it holds and no other`() {
    let app = JSONApp(#"{"text": "one\ntwo"}"#)
    let graph = focusedGraph(for: app)
    let count = Count()
    let counted: @Sendable () -> Void = { count.value += 1 }

    JSONState.$onLayOut.withValue(counted) {
      app.words.lines.more = { "\($0)" }
      press(.down, app, graph)
      #expect(count.value == 0)
      app.words.lines.inText = { "\($0) Zeilen" }
      let rows = press(.down, app, graph)
      #expect(count.value == 1)
      #expect(rows.contains { $0.contains("2 Zeilen") })
    }
  }

  @Test
  func `a page in a scroll view moves the cursor by the rows on screen`() {
    let entries = (0..<30).map { "\"k\($0)\": \($0)" }.joined(separator: ", ")
    let app = JSONApp("{\(entries)}")
    app.isScrolled = true
    let size = TerminalSize(columns: 30, rows: 6)
    let graph = focusedGraph(for: app, size: size)

    let paged = press(.pageDown, app, graph, size: size)
    let stepped = press(.down, app, graph, size: size)
    let back = press(.pageUp, app, graph, size: size)

    #expect(paged.contains { $0.hasPrefix("▌   k5 ") })
    #expect(stepped.contains { $0.hasPrefix("▌   k6 ") })
    #expect(back.contains { $0.hasPrefix("▌   k1 ") })
  }

  @Test
  func `pages in a scroll view pass no line of a tall unfolded value, down or up`() {
    let lines = (0..<30).map { "line \($0)" }.joined(separator: "\\n")
    let app = JSONApp(
      "{\"s\": \"\(lines)\", \"t\": 1, \"u\": 2, \"v\": 3, \"w\": 4, \"x\": 5, \"y\": 6}")
    app.isScrolled = true
    let size = TerminalSize(columns: 30, rows: 6)
    let graph = focusedGraph(for: app, size: size)
    // Presses `code` often enough to cross the value, from the rows that `start` draws.
    func pages(
      _ code: KeyCode, after start: KeyCode
    ) -> (seen: Set<Int>, rows: [Substring]) {
      var rows = press(start, app, graph, size: size)
      var seen: Set<Int> = []
      for _ in 0..<14 {
        for row in rows {
          let words = row.split(separator: " ")
          if let word = words.firstIndex(of: "line") {
            seen.formUnion(Int(words[word + 1]).map { [$0] } ?? [])
          }
        }
        rows = press(code, app, graph, size: size)
      }
      return (seen, rows)
    }

    let down = pages(.pageDown, after: .enter)
    let up = pages(.pageUp, after: .end)

    #expect(down.seen == Set(0..<30))
    #expect(down.rows.contains { $0.hasPrefix("▌   y ") })
    #expect(up.seen == Set(0..<30))
    #expect(up.rows.contains { $0.hasPrefix("▌ ▾ s ") })
  }

  @Test
  func `a string that ends in a break unfolds to no blank row`() {
    let app = JSONApp("{\"note\": \"one\\ntwo\\n\", \"b\": 1}")
    let graph = focusedGraph(for: app)

    let rows = press(.right, app, graph)

    #expect(rows[0] == "▌ ▾ note  (2 lines)")
    #expect(rows[1].hasSuffix("one"))
    #expect(rows[2].hasSuffix("two"))
    #expect(rows[3].hasPrefix("    b "))
  }

  @Test
  func `a string cut where the rest would fit unfolds to all of it`() {
    // Characters that take no cell, more of them than the row has cells.
    let unseen = String(repeating: "\u{200B}", count: 60)
    let app = JSONApp("{\"note\": \"\(unseen)Gull Quay\"}")
    let graph = focusedGraph(for: app)

    let rows = press(.right, app, graph)

    #expect(rows.contains { $0.contains("Gull Quay") })
  }

  @Test
  func `a key cut where the rest would fit unfolds to all of it`() {
    let unseen = String(repeating: "\u{200B}", count: 30)
    let name = unseen + String(repeating: "cue", count: 14) + "_last"
    let app = JSONApp("{\"\(name)\": 1}")
    let graph = focusedGraph(for: app)

    let rows = press(.right, app, graph)

    #expect(rows.contains { $0.contains("_last") })
  }

  @Test
  func `an unfolded string writes its other control characters as escapes`() {
    let app = JSONApp("{\"log\": \"bell\\u0007\\nlamp\\u001b[31m\"}")
    let graph = focusedGraph(for: app)

    let rows = press(.right, app, graph)

    #expect(rows.contains { $0.hasSuffix(#"bell\u0007"#) })
    #expect(rows.contains { $0.hasSuffix(#"lamp\u001b[31m"#) })
  }

  @Test
  func `the key of an unfolded value wraps when its row cannot hold it`() {
    let app = JSONApp(
      "{\"second_act_cue_sheet_of_harbour_lights_as_noor_left_it\": [1, 2]}")
    let size = TerminalSize(columns: 30, rows: 8)
    let graph = focusedGraph(for: app, size: size)

    let rows = press(.right, app, graph, size: size)

    #expect(
      rows.prefix(5) == [
        "▌ ▾ second_act_cue_sheet_  (2)",
        "  │ of_harbour_lights_as_",
        "  │ noor_left_it",
        "  │   0  1",
        "  │   1  2",
      ])
  }

  @Test
  func `a cursor inside a value unfolded beside the mark stays there in a taller view`()
    throws
  {
    // `a` stands whole in 40 columns and is cut in the 38 a scroll mark leaves it.
    let content = JSON(
      text: """
        {"a": {"k": "\(String(repeating: "x", count: 25))"}, "b": 1, "c": 2, "d": 3}
        """
    ).content
    func drawing(_ state: JSONState) -> JSONDrawing {
      JSONDrawing(content: content, open: 0, state: state, isFocused: true)
    }
    var state = drawing(JSONState()).laid(width: 40, height: 2)
    let tree = try #require(state.tree)
    let fit = JSONLayout(tree: tree, width: state.width, wording: Wording()).fit
    let unfolded = state.toggle(fit: fit)
    let moved = state.moveDown()
    #expect(unfolded && moved)
    let inside = state.cursor

    let taller = drawing(state).laid(width: 40, height: 3)

    #expect(tree.path(of: inside).description == ".a.k")
    #expect(taller.cursor == inside)
    #expect(taller.lines.contains(inside))
  }

  @Test
  func `a key that would do nothing is left to the views around`() {
    let app = JSONApp("{\"a\": 1, \"b\": 2}")
    let graph = focusedGraph(for: app)
    let declared = graph.keyDeclarations().map(\.declaration.key.code)
    #expect(declared.contains(.down))
    // The cursor is on the first value, in sight: nothing is above it, and it has no
    // chevron to fold or unfold.
    let idle: [KeyCode] = [.up, .left, .right, .enter]
    #expect(!declared.contains(where: idle.contains))
  }

  @Test
  func `a value that fits its height leaves the wheel to the views around`() {
    let view = JSON(text: "{\"a\": 1, \"b\": 2}")
    func turn(rows: Int) -> PointerEvent {
      PointerEvent(
        kind: .scroll(.down), position: TerminalPosition(column: 0, row: 0),
        size: TerminalSize(columns: 40, rows: rows), charset: .unicode)
    }

    #expect(view.describedEvent(for: turn(rows: 2)) == nil)
    #expect(view.describedEvent(for: turn(rows: 1)) != nil)
  }

  @Test
  func `the keys and the pointer move, fold and scroll the rows`() {
    let app = JSONApp(
      "{\"a\": {\"name\": \"Gull Quay\", \"moored\": [\"Marigold\", \"Tern\", \"Old Bess\"]}, "
        + "\"b\": 2, \"c\": 3, \"d\": 4, \"e\": 5, \"f\": 6, \"g\": 7}")
    let size = TerminalSize(columns: 40, rows: 5)
    let graph = focusedGraph(for: app, size: size)
    func cursorRow(_ rows: [Substring]) -> Substring? { rows.first { $0.hasPrefix("▌") } }
    func send(_ event: InputEvent, time: Duration? = nil) -> [Substring] {
      Step.run(app, graph: graph, event: event, time: time, isolation: MainActor.shared)
      return drawnText(of: graph, columns: size.columns, rows: size.rows)
        .split(separator: "\n", omittingEmptySubsequences: false)
    }
    func mouse(_ kind: MouseEventKind, column: Int, row: Int) -> InputEvent {
      .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
    }

    // Enter and Space fold and unfold; the left arrow goes to the holder, then folds it.
    #expect(send(key(.enter))[0].contains("▾ a"))
    #expect(send(key(.character(" ")))[0].contains("▸ a"))
    _ = send(key(.enter))
    #expect(cursorRow(send(key(.right)))?.contains("name") == true)
    #expect(cursorRow(send(key(.left)))?.contains("▾ a") == true)
    #expect(cursorRow(send(key(.left)))?.contains("▸ a") == true)

    // End and Home reach the ends, and the up arrow moves one.
    #expect(cursorRow(send(key(.end)))?.contains("g") == true)
    #expect(cursorRow(send(key(.up)))?.contains("f") == true)
    #expect(cursorRow(send(key(.home)))?.contains("▸ a") == true)

    // The wheel moves the rows three and leaves the cursor.
    let turned = send(mouse(.scroll(.down), column: 4, row: 1))
    #expect(turned[0].contains("c"))
    #expect(cursorRow(turned) == nil)
    #expect(send(mouse(.scroll(.up), column: 4, row: 1))[0].contains("▸ a"))

    // A click brings the cursor; one on a chevron, or a double click, folds or unfolds.
    _ = send(mouse(.press(.left), column: 4, row: 2), time: .zero)
    let clicked = send(mouse(.release(.left), column: 4, row: 2), time: .zero)
    #expect(cursorRow(clicked)?.contains("c") == true)
    _ = send(mouse(.press(.left), column: 2, row: 0), time: .seconds(2))
    #expect(
      send(mouse(.release(.left), column: 2, row: 0), time: .seconds(2))[0].contains(
        "▾ a"))
    for time in [Duration.seconds(4), .milliseconds(4_100)] {
      _ = send(mouse(.press(.left), column: 6, row: 0), time: time)
      _ = send(mouse(.release(.left), column: 6, row: 0), time: time)
    }
    #expect(send(mouse(.move, column: 6, row: 4))[0].contains("▸ a"))
  }

  @Test
  func `under first press one click on a row unfolds it`() {
    let app = JSONApp(
      "{\"a\": 1, \"long\": [{\"name\": \"Gull Quay\"}, {\"name\": \"Old Mole\"}]}")
    app.activation = .firstPress
    let graph = focusedGraph(for: app)

    click(app, graph, column: 12, row: 1)

    #expect(drawnText(of: graph, columns: 40, rows: 8).contains("▾ long"))
  }

  @Test
  func `a changed text keeps the folds of the values it still has`() {
    let app = JSONApp(
      "{\"harbour\": {\"boats\": [\"Marigold\", \"Tern\", \"Old Bess\"]}}")
    let graph = focusedGraph(for: app)
    Step.run(app, graph: graph, event: key(.right), isolation: MainActor.shared)

    app.text = """
      {"added": true, "harbour": {"boats": ["Marigold", "Tern", "Old Bess", "Petrel"]}}
      """
    graph.update()
    graph.layoutIfNeeded()

    let text = drawnText(of: graph, columns: 40, rows: 8)
    #expect(text.contains("▾ harbour"))
    #expect(text.contains("boats  (4)"))
  }
}

@MainActor
@Test
func `a key and a value show the characters a terminal would obey as escapes`() {
  let text = #"{"a":"x\u202ey\u2028z","k\u200fy":1}"#
  let drawn = drawnText(JSON(text: text).expanded(depth: 1), columns: 40, rows: 4)

  #expect(drawn.contains(#"x\u202ey\u2028z"#))
  #expect(drawn.contains(#""k\u200fy""#))
}

@MainActor
@Test
func `an unfolded text shows the characters a terminal would obey as escapes`() {
  // Too long for its row, so it unfolds to its lines, unquoted, under its key.
  let app = JSONApp(#"{"b":"a first line that no row of the view can hold\nq\u2029r"}"#)
  let graph = focusedGraph(for: app)

  let rows = press(.right, app, graph)

  #expect(rows.contains { $0.hasSuffix(#"q\u2029r"#) })
}
