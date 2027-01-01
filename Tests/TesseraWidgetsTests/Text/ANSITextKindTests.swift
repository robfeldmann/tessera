import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// What the page's run prints: green ticks, a red cross and error, and a bold last line.
private let run = [
  "Reading harbours.json: 5 harbours",
  "\u{1B}[32m✓\u{1B}[0m Gull Quay    \u{1B}[32mgreen\u{1B}[0m lamp  tide 3.1 m",
  "\u{1B}[32m✓\u{1B}[0m Old Mole     \u{1B}[31mred\u{1B}[0m lamp    tide 2.4 m",
  "\u{1B}[32m✓\u{1B}[0m Fennick      white lamp  tide 0.9 m",
  "\u{1B}[31m✗\u{1B}[0m Skerry Point",
  "\u{1B}[31mTypeError: 'NoneType' object is not subscriptable\u{1B}[0m",
  "\u{1B}[1mStopped after 3 of 5 pictures\u{1B}[0m",
]

/// The first `count` lines of the run, printed over again past its end.
private func output(_ count: Int = run.count) -> String {
  (0..<count).map { run[$0 % run.count] + "\n" }.joined()
}

/// A program whose run prints two lines more when `a` is pressed, beside a button that
/// takes the focus first.
@MainActor
private final class RunApp: @MainActor Application {
  var count: Int
  /// How tall the output may be: six rows once `t` is pressed.
  private var height = 4
  /// The lines of the preview, none when zero.
  private var preview: Int
  /// The `open` of the preview, which `o` gives.
  private var opened: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  private let isExpanded: Binding<Bool>

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      // Takes the focus the app starts with, so that the output shows as it does without it.
      Toggle("Run", isOn: Binding(get: { false }, set: { _ in }))
      ANSIText(output(count))
        .followsEnd(preview == 0)
        .preview(
          lines: preview,
          isExpanded: Binding(
            get: { self.opened ?? self.isExpanded.wrappedValue },
            set: { self.isExpanded.wrappedValue = $0 })
        )
        .frame(maxHeight: .lines(height))
    }
  }

  init(
    count: Int = run.count, preview: Int = 0,
    opens: Opens = Opens()
  ) {
    self.count = count
    self.preview = preview
    isExpanded = opens.binding
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("a") {
      count += 2
    }
    if case .key(let key) = event, key.code == .character("t") {
      height = 6
    }
    if case .key(let key) = event, key.code == .character("p") {
      preview = 10
    }
    if case .key(let key) = event, key.code == .character("o") {
      opened = true
    }
  }
}

/// The rows `screen` shows, without the blanks that end them.
private func rows(of screen: ScreenGrid) -> [String] {
  screen.rows.map { row in
    var line = String(row.filter { !$0.isContinuation }.map(\.cell.character))
    while line.last == " " {
      line.removeLast()
    }
    return line
  }
}

@MainActor
private func screen<Root: View>(
  columns: Int, rows count: Int, keys: [InputEvent] = [],
  _ root: @escaping @MainActor () -> Root
) async throws -> [String] {
  try await rows(
    of: listScreen(
      of: { ListViewApp(root) }, columns: columns, rows: count, keys: keys))
}

/// A state reconciled with `ansi` as laid out in `columns` by `height` rows.
private func reconciled(
  _ ansi: ANSIText, columns: Int, rows height: Int, _ state: inout ANSITextState
) {
  state.reconcile(with: ansi, geometry: geometry(columns: columns, rows: height))
}

private func geometry(columns: Int, rows: Int) -> LaidOutGeometry {
  LaidOutGeometry(
    size: TerminalSize(columns: columns, rows: rows),
    visible: Rect(column: 0, row: 0, columns: columns, rows: rows), charset: .unicode)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `ANSIText kind` {
  @Test
  func `output at its full height is drawn as the page draws it`() async throws {
    for (id, columns, profile) in [
      ("run-80", 80, listProbe), ("run-40", 40, listProbe),
      ("run-mono-40", 40, listNoColour),
    ] {
      let difference = try await listDifference(
        kind: "ansi", id: id, columns: columns, profile: profile
      ) { ANSIText(output()) }

      #expect(difference == nil, "\(id): \(String(describing: difference))")
    }
  }

  @Test
  func `a preview counts the lines it keeps back where they are`() async throws {
    for (id, columns, follows, profile) in [
      ("preview-80", 80, false, listProbe),
      ("preview-follow-80", 80, true, listProbe),
      ("run-ascii-40", 40, false, listProbeASCII),
    ] {
      let difference = try await listDifference(
        kind: "ansi", id: id, columns: columns, profile: profile
      ) {  // The page draws the row without the cursor a lone view is given at launch.
        ANSIText(output()).preview(lines: 4).followsEnd(follows).inert()
      }

      #expect(difference == nil, "\(id): \(String(describing: difference))")
    }
  }

  @Test
  func `a preview row with the focus is filled from edge to edge`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/ansi.md", "preview-focused-49")
    let shot = try await listScreen(
      of: { ListViewApp { ANSIText(output()).preview(lines: 4) } }, columns: 49, rows: 5)
    let difference = wireframe.difference(
      from: shot, column: 0, row: 0, isWholeScreen: true)

    #expect(difference == nil, "\(String(describing: difference))")
  }

  @Test
  func `the wheel moves followed output a row, and at its end nothing`() async throws {
    let wheel = { (direction: MouseScrollDirection) in
      InputEvent.mouse(
        MouseEvent(
          kind: .scroll(direction), position: TerminalPosition(column: 2, row: 2)))
    }
    let shown = { (keys: [InputEvent]) in
      try await rows(
        of: listScreen(of: { RunApp() }, columns: 80, rows: 5, keys: keys))
    }

    let end = try await shown([])
    let past = try await shown([wheel(.down)])
    let back = try await shown([wheel(.up)])
    let followed = try await shown([wheel(.up), wheel(.down), listKey("a")])

    #expect(past == end, "\(past)")
    // The pill and the scroll mark end the rows, past the text.
    #expect(
      back[2..<5].map { $0.prefix(60) } == end[1..<4].map { $0.prefix(60) }, "\(back)")
    #expect(!followed.joined().contains("new"), "\(followed)")
  }

  @Test
  func `a press on the pill goes to the newest line`() async throws {
    let away: [InputEvent] = [listKey(.tab), listKey(.up), listKey("a")]

    let counted = try await rows(
      of: listScreen(of: { RunApp(count: 5) }, columns: 80, rows: 5, keys: away))
    let pressed = try await rows(
      of: listScreen(
        of: { RunApp(count: 5) }, columns: 80, rows: 5,
        keys: away + [
          listClick(column: 70, row: 4),
          .mouse(
            MouseEvent(
              kind: .release(.left), position: TerminalPosition(column: 70, row: 4))),
        ]))

    #expect(counted[4].contains("new lines"), "\(counted)")
    #expect(!pressed.joined().contains("new lines"), "\(pressed)")
    #expect(pressed[4].hasPrefix("Stopped after 3 of 5 pictures"), "\(pressed)")
  }

  @Test
  func `a preview the program opens reports nothing`() async throws {
    let opens = Opens()
    let app = { @MainActor in RunApp(count: 3, preview: 2, opens: opens) }

    let folded = try await rows(of: listScreen(of: app, columns: 80, rows: 9))
    let opened = try await rows(
      of: listScreen(of: app, columns: 80, rows: 9, keys: [listKey("o")]))

    #expect(folded.joined().contains("1 more line"), "\(folded)")
    #expect(opened.joined().contains("Show less"), "\(opened)")
    #expect(opens.calls.isEmpty)
  }

  @Test
  func `output in a height shows its end beside a scroll mark`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/ansi.md", "follow-80")
    let shot = try await listScreen(
      of: { RunApp() }, columns: 80, rows: 5)
    let difference = wireframe.difference(
      from: shot, column: 0, row: 1, isWholeScreen: false)

    #expect(difference == nil, "\(String(describing: difference))")
  }

  @Test
  func `lines that come while the reader is away are counted on a pill`() async throws {
    // Away from the end of five lines, two more come, and the reader moves down one row.
    let away: [InputEvent] = [
      listKey(.tab), listKey(.up), listKey("a"), listKey(.down),
    ]
    // Each fence is named where it is loaded, which is how `tessera conform` finds it.
    let states = [
      (try Wireframe.fence("docs/design/kinds/ansi.md", "focused-80"), away),
      (
        try Wireframe.fence("docs/design/kinds/ansi.md", "follow-up-80"),
        away + [listKey(.tab)]
      ),
    ]
    for (wireframe, keys) in states {
      let shot = try await listScreen(
        of: { RunApp(count: 5) }, columns: 80, rows: 5, keys: keys)
      let difference = wireframe.difference(
        from: shot, column: 0, row: 1, isWholeScreen: false)

      #expect(difference == nil, "\(wireframe.id): \(String(describing: difference))")
    }
  }

  @Test
  func `output followed again takes the lines that come`() async throws {
    let shown = try await rows(
      of: listScreen(
        of: { RunApp(count: 3) }, columns: 80, rows: 5,
        keys: [listKey("a"), listKey(.tab), listKey(.home), listKey(.end), listKey("a")]))

    #expect(shown[4].hasPrefix("Stopped after 3 of 5 pictures"))
    #expect(!shown.joined().contains("new"))
  }

  @Test
  func `the count of new lines goes down as they come into view`() {
    var state = ANSITextState()
    let followed = { (count: Int) in ANSIText(output(count)).followsEnd() }
    reconciled(followed(7), columns: 80, rows: 4, &state)
    _ = state.scroll(.home, in: state.plan(in: geometry(columns: 80, rows: 4)))
    reconciled(followed(10), columns: 80, rows: 4, &state)
    #expect(state.newLines == 3)

    let counts = [ANSITextMove.down, .down, .down, .down, .down, .up].map { move in
      _ = state.scroll(move, in: state.plan(in: geometry(columns: 80, rows: 4)))
      return state.newLines
    }
    // The fourth move is the first to show a line that came since.
    #expect(counts == [3, 3, 3, 2, 1, 1])

    // A view that gets taller shows lines too.
    _ = state.scroll(.home, in: state.plan(in: geometry(columns: 80, rows: 4)))
    reconciled(followed(13), columns: 80, rows: 4, &state)
    #expect(state.newLines == 4)
    reconciled(followed(13), columns: 80, rows: 11, &state)
    #expect(state.newLines == 2)
  }

  @Test
  func `a view that got taller follows again at its end`() async throws {
    // The pill lies at the right of the last row of the six, beside the scroll mark.
    let pill = [
      listClick(column: 77, row: 6),
      InputEvent.mouse(
        MouseEvent(kind: .release(.left), position: TerminalPosition(column: 77, row: 6))),
    ]
    for toEnd in [[listKey(.end)], pill] {
      let keys = [listKey(.tab), listKey(.up), listKey("t")] + toEnd + [listKey("a")]
      let shown = try await rows(
        of: listScreen(of: { RunApp(count: 7) }, columns: 80, rows: 7, keys: keys))

      #expect(shown[6].contains("Gull Quay"), "\(shown)")
      #expect(!shown.joined().contains("new"), "\(shown)")
    }
  }

  @Test
  func `the row drawn after a view got taller is the one held`() {
    var state = ANSITextState()
    let followed = { (count: Int) in ANSIText(output(count)).followsEnd() }
    reconciled(followed(7), columns: 80, rows: 4, &state)
    _ = state.scroll(.up, in: state.plan(in: geometry(columns: 80, rows: 4)))
    // Two rows taller, the view has one row too few below the held one, and draws it lower.
    reconciled(followed(7), columns: 80, rows: 6, &state)
    #expect(state.plan(in: geometry(columns: 80, rows: 6)).offset == 1)

    // Shrunk back with nothing new, it shows the rows it showed before.
    #expect(state.plan(in: geometry(columns: 80, rows: 4)).offset == 2)

    reconciled(followed(9), columns: 80, rows: 6, &state)
    #expect(state.plan(in: geometry(columns: 80, rows: 6)).offset == 1)
  }

  @Test
  func `opening or lengthening a preview after a resize keeps the rows where they are`()
    async throws
  {
    // Ten lines, eight in the preview: at the end of four rows, then two rows taller, the
    // view draws the fourth line at its top and the preview's row at its foot.
    let press = [
      listClick(column: 2, row: 6),
      InputEvent.mouse(
        MouseEvent(kind: .release(.left), position: TerminalPosition(column: 2, row: 6))),
    ]
    for change in [press, [listKey("o")], [listKey("p")]] {
      let keys = [listKey(.tab), listKey(.end), listKey("t")] + change
      let shown = try await rows(
        of: listScreen(
          of: { RunApp(count: 10, preview: 8) }, columns: 80, rows: 7, keys: keys))

      #expect(shown[1].contains("Fennick"), "\(shown)")
    }
  }

  @Test
  func `the preview row is described in the words it is drawn with`() {
    for follows in [false, true] {
      var state = ANSITextState()
      let ansi = ANSIText(output()).preview(lines: 4).followsEnd(follows)
      reconciled(ansi, columns: 80, rows: 8, &state)
      var view = ansi
      view.viewState = state
      let parts = view.describedParts(
        in: TerminalSize(columns: 80, rows: 5), charset: .unicode)

      #expect(parts.map(\.label) == [follows ? "3 earlier lines" : "3 more lines"])
      #expect(parts.map(\.role) == ["codePreview"])
    }
  }

  @Test
  func `a press on output that scrolls gives it the focus`() async throws {
    let shown = try await rows(
      of: listScreen(
        of: {
          ListViewApp {
            VStack(alignment: .leading, spacing: 0) {
              ANSIText(output()).followsEnd().frame(maxHeight: .lines(3))
              ANSIText(output()).followsEnd().frame(maxHeight: .lines(3))
            }
          }
        }, columns: 80, rows: 6, keys: [listClick(column: 2, row: 4), listKey(.up)]))

    // The second output took the key, and the first stands where it did.
    #expect(shown[0].contains("Skerry Point"), "\(shown)")
    #expect(shown[3].contains("Fennick"), "\(shown)")
  }

  @Test
  func `output that grows is measured and wrapped from where it ended`() {
    let line = String(repeating: "harbour ", count: 12) + "\n"
    var text = String(repeating: line, count: 1_000)
    var state = ANSITextState()
    reconciled(ANSIText(text).followsEnd(), columns: 40, rows: 8, &state)
    let measured = state.lines.linesMeasured
    let wrapped = state.rows.kept.map(\.linesWrapped)

    text += line
    reconciled(ANSIText(text).followsEnd(), columns: 40, rows: 8, &state)

    #expect(state.lines.linesMeasured == measured + 1)
    #expect(!wrapped.isEmpty)
    #expect(state.rows.kept.map(\.linesWrapped) == wrapped.map { $0 + 1 })

    // The view that is measured and drawn takes the rows the state wrapped.
    var cache = ANSITextRowsCache()
    cache.adopt(state.rows)
    _ = ANSITextDrawing(state: state, isFocused: false, hovered: nil).size(
      for: ProposedSize(width: 40, height: 8), rows: &cache,
      in: EnvironmentValues())

    #expect(
      cache.kept.first { $0.columns == 39 }?.linesWrapped
        == state.rows.kept.first { $0.columns == 39 }?.linesWrapped)
  }

  @Test
  func `no escape or control character of the program reaches the screen`() async throws {
    let hostile = [
      "a\u{1B}[2Jb\u{1B}[Hc\u{1B}]0;title\u{07}d\u{1B}Pq#0\u{1B}\\e",
      "\u{9B}31mf\u{9D}0;t\u{9C}g\u{85}h\u{7F}i\u{0}j\u{0C}k",
      "\u{1B}]8;;http://a\u{1B}\\link\u{1B}]8;;\u{1B}\\ l\u{1B}]8;;x\u{9B}y\u{07}m",
      "n\u{1B}[",
      "o\u{1B}",
    ].joined(separator: "\n")
    let shot = try await listScreen(
      of: { ListViewApp { ANSIText(hostile) } }, columns: 40, rows: 8)
    let controls = shot.rows.joined().flatMap { cell in
      cell.cell.character.unicodeScalars.filter {
        $0.value < 0x20 || (0x7F...0x9F).contains($0.value)
      }
    }

    // The harness screen keeps no links, so they are read where the drawing takes them from.
    let links = ANSIOutput(hostile).lines.joined().compactMap(\.style.hyperlink?.uri)

    #expect(controls.isEmpty)
    // A URL that holds a control character is no link.
    #expect(Set(links) == ["http://a"])
    #expect(
      rows(of: shot).filter { !$0.isEmpty } == [
        "abcde", "fg", "hij", "k", "link lm", "n", "o",
      ])
  }

  @Test
  func `a press on the more row opens the preview and folds it again`() async throws {
    let opens = Opens()
    let press = { (row: Int) in
      [
        listClick(column: 2, row: row),
        InputEvent.mouse(
          MouseEvent(
            kind: .release(.left), position: TerminalPosition(column: 2, row: row))
        ),
      ]
    }
    let app = { @MainActor in
      let isExpanded = opens.binding
      return ListViewApp { ANSIText(output()).preview(lines: 4, isExpanded: isExpanded) }
    }

    let open = try await rows(
      of: listScreen(of: app, columns: 80, rows: 9, keys: press(4)))
    let folded = try await rows(
      of: listScreen(of: app, columns: 80, rows: 9, keys: press(4) + press(7)))

    // The row opens on the press, before the button is let go.
    let held = try await rows(
      of: listScreen(
        of: app, columns: 80, rows: 9, keys: [listClick(column: 2, row: 4)]))

    #expect(held[7] == "▾ Show less")
    #expect(open[4].hasPrefix("✗ Skerry Point"))
    #expect(open[7] == "▾ Show less")
    #expect(folded[4] == "▸ 3 more lines")
    #expect(opens.calls == [true, true, false, true])
  }

  @Test
  func `a key that moves no row is left to the views around`() {
    var state = ANSITextState()
    reconciled(ANSIText(output()), columns: 80, rows: 4, &state)
    let laidOut = geometry(columns: 80, rows: 4)
    let plan = state.plan(in: laidOut)

    let moved = [ANSITextMove.up, .home].map { state.scroll($0, in: plan) }
    let paged = state.scroll(.pageDown, in: plan)
    let end = state.plan(in: laidOut)
    let further = state.scroll(.down, in: end)

    #expect(moved == [false, false])
    #expect(paged)
    #expect(end.offset == 3)
    #expect(!further)
  }

  @Test
  func `output takes the focus only while rows of it are out of sight`() {
    var state = ANSITextState()
    reconciled(ANSIText(output()), columns: 80, rows: 7, &state)
    var whole = ANSIText(output())
    whole.viewState = state

    #expect(!whole.takesFocus)
    #expect(whole.keyBindings.isEmpty)

    reconciled(ANSIText(output()), columns: 80, rows: 4, &state)
    var cut = ANSIText(output())
    cut.viewState = state

    #expect(cut.takesFocus)
    #expect(!cut.keyBindings.isEmpty)
  }

  @Test
  func `Enter and Space open and fold a preview by a row that shows the cursor`()
    async throws
  {
    let opens = Opens()
    let app = { @MainActor in
      let isExpanded = opens.binding
      return ListViewApp { ANSIText(output()).preview(lines: 4, isExpanded: isExpanded) }
    }

    let open = try await listScreen(
      of: app, columns: 80, rows: 9, profile: listNoColour,
      keys: [listKey(.tab), listKey(.enter)])
    let folded = try await listScreen(
      of: app, columns: 80, rows: 9, profile: listNoColour,
      keys: [listKey(.tab), listKey(.enter), listKey(" ")])

    #expect(rows(of: open)[7] == "▾ Show less")
    #expect(rows(of: folded)[4] == "▸ 3 more lines")
    #expect(opens.calls == [true, true, false])
    // The row is filled from end to end, here without colour to fill with.
    let cursor = folded.rows[4].map(\.cell.reverse)
    let above = folded.rows[3].map(\.cell.reverse)
    let width = rows(of: folded).map(\.count).max() ?? 0
    #expect(!cursor.prefix(width).contains(false), "\(cursor)")
    #expect(!above.contains(true))
  }

  @Test
  func `a preview whose binding takes no write stays as it says`() async throws {
    let app = { @MainActor in
      ListViewApp { ANSIText(output()).preview(lines: 2, isExpanded: .constant(false)) }
    }

    let shown = try await rows(
      of: listScreen(of: app, columns: 80, rows: 12, keys: [listKey(.enter)]))

    #expect(shown.joined().contains("more lines"), "\(shown)")
  }

  @Test
  func `Enter is left alone until the preview row is in view, then opens and folds`()
    async throws
  {
    let opens = Opens()
    let app = { @MainActor in
      let isExpanded = opens.binding
      return ListViewApp {
        ANSIText(output()).preview(lines: 4, isExpanded: isExpanded)
          .frame(maxHeight: .lines(3))
      }
    }

    _ = try await listScreen(
      of: app, columns: 80, rows: 3, keys: [listKey(.tab), listKey(.enter)])
    #expect(opens.calls.isEmpty)

    let shown = try await rows(
      of: listScreen(
        of: app, columns: 80, rows: 3,
        keys: [
          listKey(.tab), listKey(.end), listKey(.enter), listKey(.end),
          listKey(.enter),
        ]))

    #expect(opens.calls == [true, false])
    #expect(shown[2].hasPrefix("▸ 3 more lines"), "\(shown)")
  }

  @Test(arguments: [false, true])
  func `a preview leaves the first focus to a followed log that is first or preferred`(
    logIsFirst: Bool
  ) async throws {
    let opens = Opens()
    let app = { @MainActor in
      let isExpanded = opens.binding
      return ListViewApp {
        VStack(alignment: .leading, spacing: 0) {
          let log = ANSIText(output()).followsEnd().frame(maxHeight: .lines(3))
          let preview = ANSIText(output()).preview(lines: 2, isExpanded: isExpanded)
          if logIsFirst {
            log
            preview
          } else {
            preview
            log.prefersDefaultFocus()
          }
        }
      }
    }

    // Enter folds nothing and opens nothing: the focus is on the log.
    _ = try await listScreen(of: app, columns: 80, rows: 12, keys: [listKey(.enter)])
    #expect(opens.calls.isEmpty)
  }

  @Test
  func `Enter is left alone while a scroll view around has the preview row out of sight`()
    async throws
  {
    let opens = Opens()
    let app = { @MainActor in
      let isExpanded = opens.binding
      return ListViewApp {
        ScrollView { ANSIText(output(12)).preview(lines: 9, isExpanded: isExpanded) }
      }
    }

    _ = try await listScreen(
      of: app, columns: 80, rows: 6, keys: [listKey(.home), listKey(.enter)])
    #expect(opens.calls.isEmpty)

    // Open, the row is at the end, under the rows the reader is at.
    _ = try await listScreen(
      of: app, columns: 80, rows: 6, keys: [listKey(.enter), listKey(.enter)])
    #expect(opens.calls == [true])
  }

  @Test
  func `a scroll view shows the preview row on focus and fold and stays on opening`()
    async throws
  {
    let app = { @MainActor in
      ListViewApp { ScrollView { ANSIText(output(12)).preview(lines: 9) } }
    }
    // Without the scroll mark, whose thumb follows the length of the content.
    func shown(_ keys: [InputEvent]) async throws -> [String] {
      try await rows(of: listScreen(of: app, columns: 80, rows: 6, keys: keys))
        .map { String($0.dropLast()) }
    }

    let focused = try await shown([])
    let opened = try await shown([listKey(.enter)])
    let folded = try await shown([listKey(.enter), listKey(.end), listKey(.enter)])

    #expect(focused[5].hasPrefix("▸ 3 more lines"), "\(focused)")
    // The line that stood where the row did follows the ones that were there.
    #expect(opened[0..<5] == focused[0..<5], "\(opened)")
    #expect(!opened[5].contains("more lines"), "\(opened)")
    #expect(folded.contains { $0.hasPrefix("▸ 3 more lines") }, "\(folded)")
  }

  @Test
  func `output that arrives under an open preview does not move a scroll view`()
    async throws
  {
    let app = { @MainActor in ScrollingRunApp() }
    let opened = try await rows(
      of: listScreen(of: app, columns: 80, rows: 4, keys: [listKey(.enter)]))
    let grown = try await rows(
      of: listScreen(
        of: app, columns: 80, rows: 4, keys: [listKey(.enter), listKey("a")]))

    // The scroll mark's thumb follows the length of the content.
    #expect(grown.map { $0.dropLast() } == opened.map { $0.dropLast() })
  }

  @Test
  func `a preview opens and folds by key while its output is still arriving`()
    async throws
  {
    // Two lines arrive under the open preview before the reader goes down to fold it.
    let shown = try await rows(
      of: listScreen(
        of: { RunApp(count: 7, preview: 2) }, columns: 80, rows: 7,
        keys: [
          listKey(.tab), listKey(.enter), listKey("a"), listKey(.end), listKey(.enter),
        ]))

    #expect(shown[3].hasPrefix("▸ 7 more lines"), "\(shown)")
  }

  @Test
  func `the legend of followed output names a page key that moves, and End on a pill`() {
    var state = ANSITextState()
    let followed = ANSIText(output()).followsEnd()
    let laidOut = geometry(columns: 80, rows: 4)
    func listed() -> [String] {
      var view = followed
      view.viewState = state
      view.laidOut = laidOut
      return view.keyBindings.filter(\.isListed).map { "\($0.key.code) \($0.label)" }
    }
    reconciled(followed, columns: 80, rows: 4, &state)
    let atEnd = listed()
    _ = state.scroll(.up, in: state.plan(in: laidOut))
    let away = listed()

    #expect(atEnd == ["pageUp scroll"])
    #expect(away == ["pageDown scroll", "end newest"])
  }
}

/// A program whose run, previewed in a scroll view, prints two lines more on `a`.
@MainActor
private final class ScrollingRunApp: @MainActor Application {
  private var count = 7

  var body: some View {
    ScrollView { ANSIText(output(count)).preview(lines: 5) }
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("a") {
      count += 2
    }
  }
}

/// What a preview told the program.
@MainActor
private final class Opens {
  var calls: [Bool] = []
  /// What was written last, until the next app starts.
  private var isOpen = false

  /// A binding for a preview of an app that starts, folded.
  var binding: Binding<Bool> {
    isOpen = false
    return Binding(get: { self.isOpen }, set: self.note)
  }

  func note(_ isOpen: Bool) {
    self.isOpen = isOpen
    calls.append(isOpen)
  }
}

@Test
func `a line or paragraph separator in a program's output ends a line`() {
  let lines = ANSIOutput("one\u{2028}two\u{2029}three").lines

  #expect(lines.map { $0.map(\.content).joined() } == ["one", "two", "three"])
}

@MainActor
@Test(arguments: [0, -4])
func `fewer than one column sets no limit on the output`(columns: Int) {
  let drawn = drawnText(ANSIText("harbour lamp").columns(columns), columns: 30, rows: 2)

  #expect(drawn.contains("harbour lamp"))
}

/// The rows of output built, told of on the task that draws.
private final class Built: @unchecked Sendable {
  var rows = 0
}

@MainActor
@Test
func `output in a scroll view builds only the rows in sight`() {
  let text = (0..<5_000).map { "line \($0)\n" }.joined()
  let built = Built()
  let counted: @Sendable (Int) -> Void = { built.rows += $0 }
  let graph = ViewGraph(
    root: { ScrollView { ANSIText(text) } }, size: TerminalSize(columns: 30, rows: 10))

  let drawn = ANSITextDrawing.$onRows.withValue(counted) {
    drawnText(of: graph, columns: 30, rows: 10)
  }

  #expect(drawn.contains("line 9"))
  #expect(built.rows == 10)
}

@MainActor
@Test
func `completing a cut character keeps the count of new lines`() {
  let read = (0..<10).map { "line \($0)\n" }.joined()
  var state = ANSITextState()
  func take(_ text: String) {
    reconciled(ANSIText(text).followsEnd(), columns: 20, rows: 4, &state)
  }
  take(read)
  _ = state.scroll(.home, in: state.plan(in: geometry(columns: 20, rows: 4)))
  take(read + "a\nb\nc\ntide \u{FFFD}")
  #expect(state.newLines == 4)

  take(read + "a\nb\nc\ntide é")
  #expect(state.newLines == 4)

  take("another run\n" + read)
  #expect(state.newLines == 0)
}
