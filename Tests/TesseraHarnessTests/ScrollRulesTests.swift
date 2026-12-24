import CustomDump
import InlineSnapshotTesting
import SnapshotTesting
import SnapshotTestingCustomDump
import Testing

@testable import TesseraHarness

/// The two rules that read a scrolling view's state, and `focused-visible`'s reading of
/// `wheeled`, run on projections written by hand.
struct ScrollRulesTests {
  private func box(_ column: Int, _ row: Int, _ columns: Int, _ rows: Int)
    -> Projection.Box
  {
    Projection.Box(column: column, row: row, columns: columns, rows: rows)
  }

  private func node(
    _ path: String, parent: String? = nil, focused: Bool = false,
    frame: Projection.Box? = nil, clip: Projection.Box? = nil,
    state: [String: String] = [:]
  ) -> Projection.Node {
    let frame = frame ?? box(0, 0, 10, 3)
    return Projection.Node(
      path: path, parent: parent, children: [], depth: 0, paintOrder: 0, type: "List",
      module: "TesseraWidgets", layout: nil, isList: false, proposal: nil, measured: nil,
      frame: frame, clip: clip ?? frame, needsLayout: false, needsRender: false,
      environmentOverrides: [], handlerKinds: [], focusable: true, focused: focused,
      requirements: [], text: nil, role: "list", state: state.isEmpty ? nil : state)
  }

  private func projection(_ nodes: [Projection.Node], focused: String? = nil)
    -> Projection
  {
    Projection(
      pass: 1, nodes: nodes,
      requirements: Projection.Requirements(effective: nil, requested: []),
      screen: Projection.Screen(
        columns: 10, cursor: Projection.Screen.Cursor(column: 0, row: 0, visible: false),
        rows: [],
        styles: []),
      statistics: Projection.Statistics(
        bodyEvaluations: 0, equatableSkips: 0, focusChanges: 0, invalidationReasons: [],
        leafUpdates: 0, measurements: 0, nodesCreated: 0, nodesDestroyed: 0,
        nodesUpdated: 0, placements: 0, renderedNodes: 0, terminalRequirementChanges: 0),
      focus: Projection.Focus(focused: focused, order: nodes.map(\.path)))
  }

  private func run(_ rule: CheckRule, _ projection: Projection) -> [Violation] {
    Checker.run([rule], on: projection)
  }

  // MARK: scroll-offset-within-content

  @Test
  func `an offset past the last row that fits, or below zero, fails and names the axis`()
  {
    let past = projection([
      node("a", state: ["scroll": "8", "content": "10", "viewport": "3"])
    ])
    let below = projection([
      node("a", state: ["scroll": "-1", "content": "10", "viewport": "3"])
    ])
    let wide = projection([
      node(
        "a",
        state: [
          "scroll": "0", "content": "10", "viewport": "3", "scrollColumns": "30",
          "contentColumns": "40", "viewportColumns": "20",
        ])
    ])

    assertInlineSnapshot(
      of: [
        run(.scrollOffsetWithinContent, past), run(.scrollOffsetWithinContent, below),
        run(.scrollOffsetWithinContent, wide),
      ],
      as: .customDump
    ) {
      """
      [
        [0]: [
          [0]: Violation(
            rule: "scroll-offset-within-content",
            severity: "error",
            node: "a",
            detail: "`scroll` is 8, outside 0...7: `content` is 10 and `viewport` is 3"
          )
        ],
        [1]: [
          [0]: Violation(
            rule: "scroll-offset-within-content",
            severity: "error",
            node: "a",
            detail: "`scroll` is -1, outside 0...7: `content` is 10 and `viewport` is 3"
          )
        ],
        [2]: [
          [0]: Violation(
            rule: "scroll-offset-within-content",
            severity: "error",
            node: "a",
            detail: "`scrollColumns` is 30, outside 0...20: `contentColumns` is 40 and `viewportColumns` is 20"
          )
        ]
      ]
      """
    }
  }

  @Test
  func `offsets inside the range, content that fits, and a node with a key missing pass`()
  {
    let nodes = [
      node("first", state: ["scroll": "0", "content": "10", "viewport": "3"]),
      node("last", state: ["scroll": "7", "content": "10", "viewport": "3"]),
      // Content shorter than the viewport leaves room for only offset 0.
      node("short", state: ["scroll": "0", "content": "2", "viewport": "3"]),
      // A node that does not show all three keys of an axis is not judged on it.
      node("partial", state: ["scroll": "99", "content": "10"]),
      node("plain"),
    ]

    #expect(run(.scrollOffsetWithinContent, projection(nodes)).isEmpty)
  }

  @Test
  func `content that fits cannot hold a scrolled offset`() {
    let found = run(
      .scrollOffsetWithinContent,
      projection([node("a", state: ["scroll": "1", "content": "2", "viewport": "3"])]))

    expectNoDifference(
      found.map(\.detail),
      ["`scroll` is 1, outside 0...0: `content` is 2 and `viewport` is 3"])
  }

  // MARK: selection-visible

  @Test
  func `a focused list whose selected row is outside its viewport warns`() {
    let above = projection(
      [node("a", focused: true, state: selected(row: 1, scroll: 4))], focused: "a")
    let below = projection(
      [node("a", focused: true, state: selected(row: 7, scroll: 4))], focused: "a")

    assertInlineSnapshot(
      of: [run(.selectionVisible, above), run(.selectionVisible, below)], as: .customDump
    ) {
      """
      [
        [0]: [
          [0]: Violation(
            rule: "selection-visible",
            severity: "warning",
            node: "a",
            detail: "is focused and its selected row 1 is outside its viewport: rows 4..<7 show"
          )
        ],
        [1]: [
          [0]: Violation(
            rule: "selection-visible",
            severity: "warning",
            node: "a",
            detail: "is focused and its selected row 7 is outside its viewport: rows 4..<7 show"
          )
        ]
      ]
      """
    }
  }

  @Test
  func `the mended list, its row scrolled into the viewport, passes`() {
    let broken = projection(
      [node("a", focused: true, state: selected(row: 7, scroll: 4))], focused: "a")
    let mended = projection(
      [node("a", focused: true, state: selected(row: 7, scroll: 5))], focused: "a")

    #expect(run(.selectionVisible, broken).count == 1)
    #expect(run(.selectionVisible, mended).isEmpty)
  }

  @Test
  func `a selected row drawn on a line the clip cuts away warns`() {
    // The list's frame is three lines tall at row 2, and a clip ends the screen at row 4: the
    // selected row 2 of the viewport is drawn on line 4.
    let frame = box(0, 2, 10, 3)
    let cut = projection(
      [
        node(
          "a", focused: true, frame: frame, clip: box(0, 0, 10, 4),
          state: selected(row: 2, scroll: 0))
      ], focused: "a")
    let whole = projection(
      [
        node(
          "a", focused: true, frame: frame, clip: box(0, 0, 10, 5),
          state: selected(row: 2, scroll: 0))
      ], focused: "a")

    expectNoDifference(
      run(.selectionVisible, cut).map(\.detail),
      ["is focused and its selected row 2 is drawn on line 4, outside its clip 0,0,10x4"])
    #expect(run(.selectionVisible, whole).isEmpty)
  }

  @Test
  func `only the focused node, one that shows a cell and a selected row, is judged`() {
    let state = selected(row: 9, scroll: 0)
    let unfocused = projection([node("a", focused: false, state: state)], focused: "b")
    let hidden = projection(
      [
        node(
          "a", focused: true, frame: box(0, 0, 10, 3), clip: box(20, 0, 2, 2),
          state: state)
      ], focused: "a")
    let noSelection = projection(
      [
        node("a", focused: true, state: ["scroll": "0", "content": "9", "viewport": "3"])
      ],
      focused: "a")

    #expect(run(.selectionVisible, unfocused).isEmpty)
    #expect(run(.selectionVisible, hidden).isEmpty)
    #expect(run(.selectionVisible, noSelection).isEmpty)
  }

  // MARK: wheeled

  @Test
  func `a list the user wheeled is not held to its selected row, nor to being on screen`()
  {
    var wheeled = selected(row: 9, scroll: 0)
    wheeled["wheeled"] = "true"
    let list = node("a", focused: true, state: wheeled)
    #expect(run(.selectionVisible, projection([list], focused: "a")).isEmpty)

    var away = node(
      "a", focused: true, frame: box(0, 0, 4, 1), clip: box(8, 0, 2, 1),
      state: ["wheeled": "true"])
    #expect(run(.focusedVisible, projection([away], focused: "a")).isEmpty)

    away.state = ["wheeled": "false"]
    #expect(run(.focusedVisible, projection([away], focused: "a")).count == 1)
    away.state = nil
    #expect(run(.focusedVisible, projection([away], focused: "a")).count == 1)
  }

  @Test
  func
    `a focused node inside a scroll view the user wheeled is not reported scrolled away`()
  {
    func tree(wheeled: String) -> Projection {
      var scroll = node("scroll", state: ["wheeled": wheeled])
      scroll.children = ["scroll/field"]
      let field = node(
        "scroll/field", parent: "scroll", focused: true, frame: box(0, 6, 4, 1),
        clip: box(0, 0, 10, 4))
      return projection([scroll, field], focused: "scroll/field")
    }

    #expect(run(.focusedVisible, tree(wheeled: "true")).isEmpty)
    expectNoDifference(
      run(.focusedVisible, tree(wheeled: "false")).map(\.node), ["scroll/field"])
  }

  // MARK: where the viewport starts and who is judged

  @Test
  func `a table with a header held at an offset is judged on the line its row is drawn`()
  {
    // A table 30 wide and 8 tall under a scroll view held two lines down: the table's frame
    // starts at row -2, its header takes two lines, and row 0 is drawn on screen line 0.
    func tree(viewportLine: String?) -> Projection {
      var scroll = node("scroll", frame: box(0, 0, 30, 8), state: ["wheeled": "false"])
      scroll.children = ["scroll/table"]
      var state = selected(row: 0, scroll: 0)
      state["viewport"] = "6"
      state["viewportLine"] = viewportLine
      let table = node(
        "scroll/table", parent: "scroll", focused: true, frame: box(0, -2, 30, 8),
        clip: box(0, 0, 30, 8), state: state)
      return projection([scroll, table], focused: "scroll/table")
    }

    #expect(run(.selectionVisible, tree(viewportLine: "2")).isEmpty)
    // A node that does not show the key counts as drawing its rows from its first line.
    expectNoDifference(
      run(.selectionVisible, tree(viewportLine: nil)).map(\.detail),
      ["is focused and its selected row 0 is drawn on line -2, outside its clip 0,0,30x8"]
    )
  }

  @Test
  func `a table whose header pushes the selected row below the clip is reported`() {
    // The table is 8 tall in a scroll view 4 tall at its top: with two header lines, row 3 is
    // drawn on line 5, below the clip's last line.
    func tree(viewportLine: String?) -> Projection {
      var scroll = node("scroll", frame: box(0, 0, 30, 4), state: ["wheeled": "false"])
      scroll.children = ["scroll/table"]
      var state = selected(row: 3, scroll: 0)
      state["viewport"] = "6"
      state["viewportLine"] = viewportLine
      let table = node(
        "scroll/table", parent: "scroll", focused: true, frame: box(0, 0, 30, 8),
        clip: box(0, 0, 30, 4), state: state)
      return projection([scroll, table], focused: "scroll/table")
    }

    expectNoDifference(
      run(.selectionVisible, tree(viewportLine: "2")).map(\.detail),
      ["is focused and its selected row 3 is drawn on line 5, outside its clip 0,0,30x4"])
    #expect(run(.selectionVisible, tree(viewportLine: "0")).isEmpty)
  }

  @Test
  func `a table with no header draws row after row from the first line of its frame`() {
    // Headerless, the table shows `viewportLine` 0: row 3 is on line 3, inside a clip of four
    // lines, and row 4 on line 4, outside it.
    func tree(row: Int) -> Projection {
      var state = selected(row: row, scroll: 0)
      state["viewport"] = "8"
      state["viewportLine"] = "0"
      let table = node(
        "table", focused: true, frame: box(0, 0, 30, 8), clip: box(0, 0, 30, 4),
        state: state)
      return projection([table], focused: "table")
    }

    #expect(run(.selectionVisible, tree(row: 3)).isEmpty)
    expectNoDifference(
      run(.selectionVisible, tree(row: 4)).map(\.detail),
      ["is focused and its selected row 4 is drawn on line 4, outside its clip 0,0,30x4"])
  }

  @Test
  func `a list that does not show wheeled is not judged, and one that shows it false is`()
  {
    let state = selected(row: 9, scroll: 0)
    var unknown = state
    unknown["wheeled"] = nil
    var known = state
    known["wheeled"] = "false"

    #expect(
      run(
        .selectionVisible,
        projection([node("a", focused: true, state: unknown)], focused: "a")
      )
      .isEmpty)
    #expect(
      run(
        .selectionVisible,
        projection([node("a", focused: true, state: known)], focused: "a")
      )
      .count == 1)
  }

  @Test
  func `a scroll view the user wheeled skips the clip test, not the node's own viewport`()
  {
    func tree(row: Int) -> Projection {
      var scroll = node("scroll", frame: box(0, 0, 30, 4), state: ["wheeled": "true"])
      scroll.children = ["scroll/table"]
      var state = selected(row: row, scroll: 0)
      state["viewport"] = "3"
      state["viewportLine"] = "0"
      let table = node(
        "scroll/table", parent: "scroll", focused: true, frame: box(0, 0, 30, 8),
        clip: box(0, 0, 30, 2), state: state)
      return projection([scroll, table], focused: "scroll/table")
    }

    // Row 2 is inside the table's viewport and is cut by the outer clip: the scroll view moved
    // it, so it is not judged on the clip.
    #expect(run(.selectionVisible, tree(row: 2)).isEmpty)
    // Row 5 is outside the table's own viewport, whoever moved the scroll view.
    expectNoDifference(
      run(.selectionVisible, tree(row: 5)).map(\.detail),
      ["is focused and its selected row 5 is outside its viewport: rows 0..<3 show"])
  }

  private func selected(row: Int, scroll: Int) -> [String: String] {
    [
      "selectedRow": "\(row)", "scroll": "\(scroll)", "content": "20", "viewport": "3",
      "wheeled": "false",
    ]
  }
}
