import InlineSnapshotTesting
@_spi(Kinds) import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

private func tagged(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}

/// An application whose root is a table built afresh from `make` for every body, with the
/// program's state of it applied, and what it was told.
@MainActor
private final class TableApp: @MainActor Application {
  let make: @MainActor () -> TableControl
  var selected: String??
  var picked: [String] = []
  var hasPicked = false
  var sort: TableControlSort??
  var log: [String] = []
  /// Whether the next row the table selects puts a new row at the top.
  var insertsOnSelect = false
  /// Whether a new row sits at the top.
  var hasNewRow = false
  let looks: KindLooks
  var words = Wording()

  var body: some View {
    wired(applied(make())).environment(\.kindLooks, looks).wording(words)
  }

  init(_ make: @escaping @MainActor () -> TableControl, looks: KindLooks = KindLooks()) {
    self.make = make
    self.looks = looks
  }

  func apply(_ event: InputEvent) {}

  /// `table` with the program's state in place of what it was built with.
  private func applied(_ table: TableControl) -> TableControl {
    var table = table
    if hasNewRow {
      table.rows.insert(TableControlRow("new", cells: ["name": "new"]), at: 0)
    }
    if let selected {
      table = table.selected(selected)
    }
    if hasPicked {
      table = table.picked(picked)
    }
    if let sort {
      table = table.sort(sort)
    }
    return table
  }

  /// `table` with the program's handlers.
  private func wired(_ table: TableControl) -> TableControl {
    table
      .onSelect { id in
        self.log.append("select \(id)")
        self.selected = id
        if self.insertsOnSelect {
          self.insertsOnSelect = false
          self.hasNewRow = true
        }
      }
      .onActivate { id in
        self.log.append("activate \(id)")
      }
      .onChange { ids in
        self.log.append("change \(ids.joined(separator: ","))")
        self.picked = ids
        self.hasPicked = true
      }
      .onAction { action, rows in
        self.log.append("action \(action.name) \(rows.joined(separator: ","))")
      }
      .onSort { sort in
        self.log.append("sort \(sort.column) \(sort.direction)")
        self.sort = sort
      }
  }
}

/// A table no handler reads, and the keys that reach the program instead.
@MainActor
private final class UnreadTableApp: @MainActor Application {
  let table: TableControl
  private(set) var applied: [InputEvent] = []

  var body: some View { table }

  init(_ table: TableControl) {
    self.table = table
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// The styled grid of the table `make` builds drawn at `columns` by `rows`, focused where
/// it takes focus, after `keys`.
@MainActor
private func grid(
  _ make: @escaping @MainActor () -> TableControl, keys: [InputEvent] = [], columns: Int,
  rows: Int, profile: TerminalProfile = probe, looks: KindLooks = KindLooks()
) async throws -> String {
  var registry = ApplicationRegistry()
  registry.register("table", viewports: [.desktop]) { TableApp(make, looks: looks) }
  let box = Box()
  try await registry.withHeadlessHost(
    "table", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: profile
  ) { host in
    try await host.send(tab, queued: [])
    for event in keys {
      try await host.send(event, queued: [])
    }
    box.text = try host.screen.styledGridText()
  }
  return box.text
}

private final class Box {
  var text = ""
}

private let tab = InputEvent.key(Key(code: .tab))

private func key(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

private func click(column: Int, row: Int, modifiers: Modifiers = []) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .press(.left), position: TerminalPosition(column: column, row: row),
      modifiers: modifiers))
}

private func press(
  _ column: Int, _ row: Int, count: Int = 1, in size: TerminalSize,
  charset: Charset = .unicode
) -> PointerEvent {
  PointerEvent(
    kind: .press(.left), position: TerminalPosition(column: column, row: row), size: size,
    clickCount: count, charset: charset)
}

@MainActor
private func makeGraph(
  for app: TableApp, columns: Int = 80, rows: Int = 10, charset: Charset = .unicode
) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body.environment(\.charset, charset) },
    size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

/// The table's node of `graph`.
@MainActor
private func tableNode(_ graph: ViewGraph) throws -> NodeDiagnostics {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "table" })
}

/// What a table's node reports after a step: its frame's `selected` and `picked` props,
/// its own state, and what the program holds of the selection.
private struct Seen: Equatable {
  var selected: DescriptionValue?
  var picked: DescriptionValue?
  var state: [String: DescriptionValue]
  var program: DescriptionValue?
}

@MainActor
private func seen(_ graph: ViewGraph, _ app: TableApp) throws -> Seen {
  let node = try tableNode(graph)
  let props = node.viewDescription?.props ?? [:]
  return Seen(
    selected: props["selected"], picked: props["picked"], state: node.viewState,
    program: app.selected.flatMap(\.self).map(DescriptionValue.string))
}

/// Runs `inputs` on one app and `events` on another, and returns what each node showed after
/// each step, with the apps.
@MainActor
private func drive(
  _ make: @escaping @MainActor () -> TableControl, inputs: [InputEvent],
  events: [TableEvent]
) throws -> (keyed: [Seen], delivered: [Seen], byInput: TableApp, byEvent: TableApp) {
  let byInput = TableApp(make)
  let inputGraph = makeGraph(for: byInput)
  let byEvent = TableApp(make)
  let eventGraph = makeGraph(for: byEvent)
  var keyed: [Seen] = []
  var delivered: [Seen] = []
  for input in inputs {
    Step.run(byInput, graph: inputGraph, event: input, isolation: MainActor.shared)
    keyed.append(try seen(inputGraph, byInput))
  }
  let node = try tableNode(eventGraph)
  for event in events {
    try Step.deliver(
      event.described, to: node.identity, graph: eventGraph, isolation: MainActor.shared
    )
    delivered.append(try seen(eventGraph, byEvent))
  }
  return (keyed, delivered, byInput, byEvent)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TableKindTests {

  @Test
  func `the pods state draws as its wireframes at 80 and 40 columns`() async throws {
    let wide = try await grid(podsFixture, columns: 80, rows: 5)
    let narrow = try await grid(podsFixture, columns: 40, rows: 5)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
      Pod                                          ↑ CPU  Memory
      ────────────────────────────────────────────────────────────────────────────────
      api-6c8e7b5d4-p3nrv                           120m  ━━━━━━━━━━━━────────────────
      worker-4b7c6e8a3-h5wqz                        860m  ━━━━━━━━━━━━━━━━━━━━────── ⚠
      scheduler-5a8b3c7e6-kk4tm                      35m  ━━━━━━━━━━━━━━━━━━━━━━━━── ✘
      ── style ──
      AAA..........................................B.CCC..AAAAAA
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      EEEEEEEEEEEEEEEEEEE...........................EEEE..BBBBBBBBBBBBDDDDDDDDDDDDDDDD
      EEEEEEEEEEEEEEEEEEEEEE........................EEEE..FFFFFFFFFFFFFFFFFFFFDDDDDD.F
      EEEEEEEEEEEEEEEEEEEEEEEEE......................EEE..GGGGGGGGGGGGGGGGGGGGGGGGDD.G
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=accent
      C  fg=accent bold
      D  fg=border
      E  fg=primary
      F  fg=warning
      G  fg=error

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
      Pod                         Memory
      ────────────────────────────────────────
      api-6c8e7b5d4-p3nrv         ━━━━━───────
      worker-4b7c6e8a3-h5wqz      ━━━━━━━━── ⚠
      scheduler-5a8b3c7e6-kk4tm   ━━━━━━━━━─ ✘
      ── style ──
      AAA.........................AAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      CCCCCCCCCCCCCCCCCCC.........DDDDDBBBBBBB
      CCCCCCCCCCCCCCCCCCCCCC......EEEEEEEEBB.E
      CCCCCCCCCCCCCCCCCCCCCCCCC...FFFFFFFFFB.F
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=primary
      D  fg=accent
      E  fg=warning
      F  fg=error

      """
    }
  }

  @Test
  func `the text state draws as its wireframes at 80 and 40 columns`() async throws {
    let wide = try await grid(textFixture, columns: 80, rows: 5)
    let narrow = try await grid(textFixture, columns: 40, rows: 5)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
      Service                             State             Action  Latency   Usage
      ────────────────────────────────────────────────────────────────────────────────
      ● api                               ▐live▌    ▐↻ Restart  r▌  ▄▅▃▅▄     ━━━━▒▒──
      ▣ worker                          ▐degraded▌         Promote  █▃▆▁▃     ━━━━━━──
      scheduler                           ▐down▌          ▐Delete▌  flat      ╌╌╌╌╌╌╌╌
      ── style ──
      AAAAAAA.............................AAAAA.............AAAAAA..AAAAAAA...AAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      C.DDD...............................CEEEEC....FGGGGGGGGGGGGF..CCCCC.....CCCCHHBB
      I.IIIIII..........................IIIIIIIIII.........IIIIIII..IIIII.....IIIIIIII
      JJJJJJJJJ...........................HKKKKH..........LMMMMMML..DDDD......BBBBBBBB
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=success
      D  fg=primary
      E  fg=contrast bg=success bold
      F  fg=accent
      G  fg=contrast bg=accent bold
      H  fg=error
      I  fg=disabled
      J  fg=primary bold
      K  fg=contrast bg=error bold
      L  fg=faint(destructive)
      M  fg=destructive bg=faint(destructive)

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
      Service         State             Action
      ────────────────────────────────────────
      ● api           ▐live▌    ▐↻ Restart  r▌
      ▣ worker      ▐degraded▌         Promote
      scheduler       ▐down▌          ▐Delete▌
      ── style ──
      AAAAAAA.........AAAAA.............AAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      C.DDD...........CEEEEC....FGGGGGGGGGGGGF
      H.HHHHHH......HHHHHHHHHH.........HHHHHHH
      IIIIIIIII.......JKKKKJ..........LMMMMMML
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=success
      D  fg=primary
      E  fg=contrast bg=success bold
      F  fg=accent
      G  fg=contrast bg=accent bold
      H  fg=disabled
      I  fg=primary bold
      J  fg=error
      K  fg=contrast bg=error bold
      L  fg=faint(destructive)
      M  fg=destructive bg=faint(destructive)

      """
    }
  }

  @Test
  func `the pick state draws as its wireframes at 80 and 40 columns`() async throws {
    let wide = try await grid(pickFixture, columns: 80, rows: 6)
    let narrow = try await grid(pickFixture, columns: 40, rows: 6)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
        Service                     State      Version     p95  Latency
      ────────────────────────────────────────────────────────────────────────────────
        ● booking-api               ▐live▌     1.4.2    182 ms  ▅▇▇█▇
      ▌ ● billing                   ▐waiting▌  2.0.0     96 ms  ▁▁▅▁█     ▐Promote  p▌
        ● ☐ legacy                  ▐waiting▌  0.9.8    340 ms  ▅▅▅▅▅        ▐Promote▌
        ● worker                    ▐down▌     1.4.2         -  ▁▁▁▁▁
      ── style ──
      ..AAAAAAA.....................AAAAA......AAAAAAA.....AAA..AAAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..C.DDDDDDDDDDD...............CEEEEC.....DDDDD....DDDDDD..FFFFF
      FGHGIIIIIIIGGGGGGGGGGGGGGGGGGGHJJJJJJJHGGIIIIIGGGGGIIIIIGGHHHHHGGGGGKLLLLLLLLLLK
      ..A.F.DDDDDD..................MJJJJJJJM..DDDDD....DDDDDD..AAAAA........NOOOOOOON
      ..P.PPPPPP....................PPPPPP.....PPPPP.........P..PPPPP
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=success
      D  fg=primary
      E  fg=contrast bg=success bold
      F  fg=accent
      G  bg=selection.fill
      H  fg=pending bg=selection.fill
      I  fg=primary bg=selection.fill
      J  fg=contrast bg=pending bold
      K  fg=accent bg=selection.fill
      L  fg=contrast bg=accent bold
      M  fg=pending
      N  fg=faint(accent)
      O  fg=accent bg=faint(accent)
      P  fg=disabled

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
        Service              p95
      ────────────────────────────────────────
        ● booking-api     182 ms
      ▌ ● billing          96 ms  ▐Promote  p▌
        ● ☐ legacy        340 ms     ▐Promote▌
        ● worker               -
      ── style ──
      ..AAAAAAA..............AAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..C.DDDDDDDDDDD.....DDDDDD
      EFGFHHHHHHHFFFFFFFFFFHHHHHFFIJJJJJJJJJJI
      ..A.E.DDDDDD........DDDDDD.....KLLLLLLLK
      ..M.MMMMMM...............M
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=success
      D  fg=primary
      E  fg=accent
      F  bg=selection.fill
      G  fg=pending bg=selection.fill
      H  fg=primary bg=selection.fill
      I  fg=accent bg=selection.fill
      J  fg=contrast bg=accent bold
      K  fg=faint(accent)
      L  fg=accent bg=faint(accent)
      M  fg=disabled

      """
    }
  }

  @Test
  func `the empty state draws as its wireframes at 80 and 40 columns`() async throws {
    let wide = try await grid(emptyFixture, columns: 80, rows: 3)
    let narrow = try await grid(emptyFixture, columns: 40, rows: 3)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
      Service
      ────────────────────────────────────────────────────────────────────────────────
                               No services match that search
      ── style ──
      AAAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      .........................AAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
      Service
      ────────────────────────────────────────
           No services match that search
      ── style ──
      AAAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      .....AAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border

      """
    }
  }

  @Test
  func `the bulk state draws as its wireframes at 80 and 40 columns`() async throws {
    let wide = try await grid(bulkFixture, columns: 80, rows: 8)
    let narrow = try await grid(bulkFixture, columns: 40, rows: 9)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
         Service ↓                                               Status        Updated
      ────────────────────────────────────────────────────────────────────────────────
      ▌● billing                                                 ● live         4m 12s
       ● web                                                     ● degraded        18m
         api                                                     ● live          1h 2m
         worker                                                  ● down             3d
      ────────────────────────────────────────────────────────────────────────────────
      2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
      ── style ──
      ...AAAAAAA.B...............................................CCCCCC........CCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      BEFGGGGGGGFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFHFGGGGFFFFFFFFFGGGGGG
      .EFGGGFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFIFGGGGGGGGFFFFFFFFGGG
      ...JJJ.....................................................K.JJJJ..........JJJJJ
      ...LLLLLL..................................................L.LLLL.............LL
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      M.MMMMMMMM.C.NNNNNNN.CCCCCC.NNNN.CCC..OPPPPPPPPPO..QRRRRRRQ..LLLL....JJJJJ.NNNNN
      ── legend ──
      .  default
      A  fg=accent bold
      B  fg=accent
      C  fg=secondary
      D  fg=border
      E  fg=accent bg=selection.fill
      F  bg=selection.fill
      G  fg=primary bg=selection.fill
      H  fg=success bg=selection.fill
      I  fg=warning bg=selection.fill
      J  fg=primary
      K  fg=success
      L  fg=disabled
      M  fg=primary bold
      N  fg=primary bg=surface
      O  fg=faint(accent)
      P  fg=accent bg=faint(accent)
      Q  fg=faint(destructive)
      R  fg=destructive bg=faint(destructive)

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
         Service ↓       Status        Updated
      ────────────────────────────────────────
      ▌● billing         ● live         4m 12s
       ● web             ● degraded        18m
         api             ● live          1h 2m
         worker          ● down             3d
      ────────────────────────────────────────
      2 selected ·  space  picks,  ⌘A  all
      ▐↻ Restart▌  ▐Delete▌  Hold  Clear  esc
      ── style ──
      ...AAAAAAA.B.......CCCCCC........CCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      BEFGGGGGGGFFFFFFFFFHFGGGGFFFFFFFFFGGGGGG
      .EFGGGFFFFFFFFFFFFFIFGGGGGGGGFFFFFFFFGGG
      ...JJJ.............K.JJJJ..........JJJJJ
      ...LLLLLL..........L.LLLL.............LL
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      M.MMMMMMMM.C.NNNNNNN.CCCCCC.NNNN.CCC
      OPPPPPPPPPO..QRRRRRRQ..LLLL..JJJJJ.NNNNN
      ── legend ──
      .  default
      A  fg=accent bold
      B  fg=accent
      C  fg=secondary
      D  fg=border
      E  fg=accent bg=selection.fill
      F  bg=selection.fill
      G  fg=primary bg=selection.fill
      H  fg=success bg=selection.fill
      I  fg=warning bg=selection.fill
      J  fg=primary
      K  fg=success
      L  fg=disabled
      M  fg=primary bold
      N  fg=primary bg=surface
      O  fg=faint(accent)
      P  fg=accent bg=faint(accent)
      Q  fg=faint(destructive)
      R  fg=destructive bg=faint(destructive)

      """
    }
  }

  @Test
  func `the bar state draws as its wireframes at 80 and 40 columns`() async throws {
    let wide = try await grid(barFixture, columns: 80, rows: 9)
    let narrow = try await grid(barFixture, columns: 40, rows: 10)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
         Branch                                                 Status       ↓ Updated
      ────────────────────────────────────────────────────────────────────────────────
         main                                                   ⚿ protected         2d
         feature/photo-resize-for-large-galleries               ● ahead 3          12m
         fix/price-rounding                                     ● merged            1h
      ▌● chore/bump-deps                                        ● behind 1          3h
      ────────────────────────────────────────────────────────────────────────────────
      1 selected ·  ⏎  opens the chosen row
      ▐⑂ Merge▌  ▐Delete  ⌦▌  Rebase                                       Clear  esc
      ── style ──
      ...AAAAAA.................................................AAAAAA.......B.CCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      ...EEEE...................................................E.EEEEEEEEE.........EE
      ...FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF...............G.FFFFFFF..........FFF
      ...FFFFFFFFFFFFFFFFFF.....................................H.FFFFFF............FF
      BIJKKKKKKKKKKKKKKKJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJLJKKKKKKKKJJJJJJJJJJKK
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      M.MMMMMMMM.A.NNN.AAAAA.AAA.AAAAAA.AAA
      OPPPPPPPO..QRRRRRRRRRQ..EEEEEE.......................................FFFFF.NNNNN
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=accent
      C  fg=accent bold
      D  fg=border
      E  fg=disabled
      F  fg=primary
      G  fg=info
      H  fg=success
      I  fg=accent bg=selection.fill
      J  bg=selection.fill
      K  fg=primary bg=selection.fill
      L  fg=warning bg=selection.fill
      M  fg=primary bold
      N  fg=primary bg=surface
      O  fg=faint(accent)
      P  fg=accent bg=faint(accent)
      Q  fg=faint(destructive)
      R  fg=destructive bg=faint(destructive)

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
         Branch                      ↓ Updated
      ────────────────────────────────────────
         main                               2d
         …esize-for-large-galleries        12m
         fix/price-rounding                 1h
      ▌● chore/bump-deps                    3h
      ────────────────────────────────────────
      1 selected ·  ⏎  opens the chosen row
      ▐⑂ Merge▌  ▐Delete  ⌦▌  Rebase
                                   Clear  esc
      ── style ──
      ...AAAAAA......................B.CCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      ...EEEE...............................EE
      ...FFFFFFFFFFFFFFFFFFFFFFFFFF........FFF
      ...FFFFFFFFFFFFFFFFFF.................FF
      BGHIIIIIIIIIIIIIIIHHHHHHHHHHHHHHHHHHHHII
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      J.JJJJJJJJ.A.KKK.AAAAA.AAA.AAAAAA.AAA
      LMMMMMMML..NOOOOOOOOON..EEEEEE
      .............................FFFFF.KKKKK
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=accent
      C  fg=accent bold
      D  fg=border
      E  fg=disabled
      F  fg=primary
      G  fg=accent bg=selection.fill
      H  bg=selection.fill
      I  fg=primary bg=selection.fill
      J  fg=primary bold
      K  fg=primary bg=surface
      L  fg=faint(accent)
      M  fg=accent bg=faint(accent)
      N  fg=faint(destructive)
      O  fg=destructive bg=faint(destructive)

      """
    }
  }

  @Test
  func `the previewSelectable state draws as its wireframes at 80 and 40 columns`()
    async throws
  {
    let wide = try await grid(previewSelectableFixture, columns: 80, rows: 5)
    let narrow = try await grid(previewSelectableFixture, columns: 40, rows: 5)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
        Service                              State         p95  Latency
      ────────────────────────────────────────────────────────────────────────────────
        ● booking-api                        ▐live▌     182 ms  ▃▆▁█▃
      ▌ ● billing                            ▐waiting▌   96 ms  ▁▂▄█      ▐Promote  p▌
        ● worker                             ▐down▌
      ── style ──
      ..AAAAAAA..............................AAAAA.........AAA..AAAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..C.DDDDDDDDDDD........................CEEEEC.....DDDDDD..CCCCC
      FGHGIIIIIIIGGGGGGGGGGGGGGGGGGGGGGGGGGGGHJJJJJJJHGGGIIIIIGGKKKKGGGGGGLMMMMMMMMMML
      ..N.NNNNNN.............................NNNNNN
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=success
      D  fg=primary
      E  fg=contrast bg=success bold
      F  fg=accent
      G  bg=selection.fill
      H  fg=pending bg=selection.fill
      I  fg=primary bg=selection.fill
      J  fg=contrast bg=pending bold
      K  fg=accent bg=selection.fill
      L  fg=faint(accent) bg=selection.fill
      M  fg=accent bg=faint(accent)
      N  fg=disabled

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
        Service              p95
      ────────────────────────────────────────
        ● booking-api     182 ms
      ▌ ● billing          96 ms  ▐Promote  p▌
        ● worker
      ── style ──
      ..AAAAAAA..............AAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..C.DDDDDDDDDDD.....DDDDDD
      EFGFHHHHHHHFFFFFFFFFFHHHHHFFIJJJJJJJJJJI
      ..K.KKKKKK
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=success
      D  fg=primary
      E  fg=accent
      F  bg=selection.fill
      G  fg=pending bg=selection.fill
      H  fg=primary bg=selection.fill
      I  fg=faint(accent) bg=selection.fill
      J  fg=accent bg=faint(accent)
      K  fg=disabled

      """
    }
  }

  @Test
  func `the previewMulti state draws as its wireframes at 80 and 40 columns`()
    async throws
  {
    let wide = try await grid(previewMultiFixture, columns: 80, rows: 7)
    let narrow = try await grid(previewMultiFixture, columns: 40, rows: 8)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
         Service ↓                                               Status        Updated
      ────────────────────────────────────────────────────────────────────────────────
      ▌● web                                                     ● degraded        18m
       ● billing                                                 ● live             4m
         api                                                     ● live             1h
      ────────────────────────────────────────────────────────────────────────────────
      2 selected ·  space  picks  ▐↻ Restart▌  ▐Delete▌                    Clear  esc
      ── style ──
      ...AAAAAAA.B...............................................CCCCCC........CCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      BEFGGGFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFHFGGGGGGGGFFFFFFFFGGG
      .EFGGGGGGGFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFIFGGGGFFFFFFFFFFFFFGG
      ...JJJ.....................................................K.JJJJ.............JJ
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      L.LLLLLLLL.C.MMMMMMM.CCCCC..NOOOOOOOOON..PQQQQQQP....................JJJJJ.MMMMM
      ── legend ──
      .  default
      A  fg=accent bold
      B  fg=accent
      C  fg=secondary
      D  fg=border
      E  fg=accent bg=selection.fill
      F  bg=selection.fill
      G  fg=primary bg=selection.fill
      H  fg=warning bg=selection.fill
      I  fg=success bg=selection.fill
      J  fg=primary
      K  fg=success
      L  fg=primary bold
      M  fg=primary bg=surface
      N  fg=faint(accent)
      O  fg=accent bg=faint(accent)
      P  fg=faint(destructive)
      Q  fg=destructive bg=faint(destructive)

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
         Service ↓       Status        Updated
      ────────────────────────────────────────
      ▌● web             ● degraded        18m
       ● billing         ● live             4m
         api             ● live             1h
      ────────────────────────────────────────
      2 selected ·  space  picks
      ▐↻ Restart▌  ▐Delete▌        Clear  esc
      ── style ──
      ...AAAAAAA.B.......CCCCCC........CCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      BEFGGGFFFFFFFFFFFFFHFGGGGGGGGFFFFFFFFGGG
      .EFGGGGGGGFFFFFFFFFIFGGGGFFFFFFFFFFFFFGG
      ...JJJ.............K.JJJJ.............JJ
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      L.LLLLLLLL.C.MMMMMMM.CCCCC
      NOOOOOOOOON..PQQQQQQP........JJJJJ.MMMMM
      ── legend ──
      .  default
      A  fg=accent bold
      B  fg=accent
      C  fg=secondary
      D  fg=border
      E  fg=accent bg=selection.fill
      F  bg=selection.fill
      G  fg=primary bg=selection.fill
      H  fg=warning bg=selection.fill
      I  fg=success bg=selection.fill
      J  fg=primary
      K  fg=success
      L  fg=primary bold
      M  fg=primary bg=surface
      N  fg=faint(accent)
      O  fg=accent bg=faint(accent)
      P  fg=faint(destructive)
      Q  fg=destructive bg=faint(destructive)

      """
    }
  }

  @Test
  func `the previewHotkeys state draws as its wireframes at 80 and 40 columns`()
    async throws
  {
    let wide = try await grid(previewHotkeysFixture, columns: 80, rows: 4)
    let narrow = try await grid(previewHotkeysFixture, columns: 40, rows: 4)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
      Key        Action
      ────────────────────────────────────────────────────────────────────────────────
       ⌥←   ⌥→   Move by word
       ⏎         Send message
      ── style ──
      AAA........AAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      CCCCDCCCC..EEEEEEEEEEEE
      CCC........EEEEEEEEEEEE
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=primary bg=surface
      D  fg=disabled
      E  fg=primary

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
      Key        Action
      ────────────────────────────────────────
       ⌥←   ⌥→   Move by word
       ⏎         Send message
      ── style ──
      AAA........AAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      CCCCDCCCC..EEEEEEEEEEEE
      CCC........EEEEEEEEEEEE
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=primary bg=surface
      D  fg=disabled
      E  fg=primary

      """
    }
  }

  @Test
  func `the bulk state after two moves down draws as its wireframes`() async throws {
    let down = [key(.down), key(.down)]
    let wide = try await grid(bulkFixture, keys: down, columns: 80, rows: 8)
    let narrow = try await grid(bulkFixture, keys: down, columns: 40, rows: 9)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
         Service ↓                                               Status        Updated
      ────────────────────────────────────────────────────────────────────────────────
       ● billing                                                 ● live         4m 12s
       ● web                                                     ● degraded        18m
      ▌  api                                                     ● live          1h 2m
         worker                                                  ● down             3d
      ────────────────────────────────────────────────────────────────────────────────
      2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
      ── style ──
      ...AAAAAAA.B...............................................CCCCCC........CCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      .EFGGGGGGGFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFHFGGGGFFFFFFFFFGGGGGG
      .EFGGGFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFIFGGGGGGGGFFFFFFFFGGG
      BFFGGGFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFHFGGGGFFFFFFFFFFGGGGG
      ...JJJJJJ..................................................J.JJJJ.............JJ
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      K.KKKKKKKK.C.LLLLLLL.CCCCCC.LLLL.CCC..MNNNNNNNNNM..OPPPPPPO..JJJJ....QQQQQ.LLLLL
      ── legend ──
      .  default
      A  fg=accent bold
      B  fg=accent
      C  fg=secondary
      D  fg=border
      E  fg=accent bg=selection.fill
      F  bg=selection.fill
      G  fg=primary bg=selection.fill
      H  fg=success bg=selection.fill
      I  fg=warning bg=selection.fill
      J  fg=disabled
      K  fg=primary bold
      L  fg=primary bg=surface
      M  fg=faint(accent)
      N  fg=accent bg=faint(accent)
      O  fg=faint(destructive)
      P  fg=destructive bg=faint(destructive)
      Q  fg=primary

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
         Service ↓       Status        Updated
      ────────────────────────────────────────
       ● billing         ● live         4m 12s
       ● web             ● degraded        18m
      ▌  api             ● live          1h 2m
         worker          ● down             3d
      ────────────────────────────────────────
      2 selected ·  space  picks,  ⌘A  all
      ▐↻ Restart▌  ▐Delete▌  Hold  Clear  esc
      ── style ──
      ...AAAAAAA.B.......CCCCCC........CCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      .EFGGGGGGGFFFFFFFFFHFGGGGFFFFFFFFFGGGGGG
      .EFGGGFFFFFFFFFFFFFIFGGGGGGGGFFFFFFFFGGG
      BFFGGGFFFFFFFFFFFFFHFGGGGFFFFFFFFFFGGGGG
      ...JJJJJJ..........J.JJJJ.............JJ
      DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      K.KKKKKKKK.C.LLLLLLL.CCCCCC.LLLL.CCC
      MNNNNNNNNNM..OPPPPPPO..JJJJ..QQQQQ.LLLLL
      ── legend ──
      .  default
      A  fg=accent bold
      B  fg=accent
      C  fg=secondary
      D  fg=border
      E  fg=accent bg=selection.fill
      F  bg=selection.fill
      G  fg=primary bg=selection.fill
      H  fg=success bg=selection.fill
      I  fg=warning bg=selection.fill
      J  fg=disabled
      K  fg=primary bold
      L  fg=primary bg=surface
      M  fg=faint(accent)
      N  fg=accent bg=faint(accent)
      O  fg=faint(destructive)
      P  fg=destructive bg=faint(destructive)
      Q  fg=primary

      """
    }
  }

  @Test
  func `the pick and bulk states in ASCII draw as their wireframes at 40 columns`()
    async throws
  {
    let pick = try await grid(pickFixture, columns: 40, rows: 6, profile: ascii)
    let bulk = try await grid(bulkFixture, columns: 40, rows: 9, profile: ascii)
    assertInlineSnapshot(of: pick, as: .lines) {
      """
      ── chars ──
        Service              p95
      ----------------------------------------
        * booking-api     182 ms
      > * billing          96 ms  [Promote  p]
        * legacy          340 ms     [Promote]
        * worker               -
      ── style ──
      ..AAAAAAA..............AAA
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA

      BCCCCCCCCCCCCCCCCCCCCCCCCCCCDDDDDDDDDDDD
      ..A............................BBBBBBBBB
      ..A.AAAAAA...............A
      ── legend ──
      .  default
      A  dim
      B  bold
      C  reverse
      D  bold reverse

      """
    }
    assertInlineSnapshot(of: bulk, as: .lines) {
      """
      ── chars ──
         Service v       Status        Updated
      ----------------------------------------
      >* billing         * live         4m 12s
       * web             * degraded        18m
         api             * live          1h 2m
         worker          * down             3d
      ----------------------------------------
      2 selected | space picks, cmd-a all
      [Restart]  [Delete]  Hold     Clear  esc
      ── style ──
      ...AAAAAAA.A.......BBBBBB........BBBBBBB
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ACDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      .CDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD

      ...BBBBBB..........B.BBBB.............BB
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      A.AAAAAAAA.B.......BBBBBB.......BBB
      AAAAAAAAA............BBBB
      ── legend ──
      .  default
      A  bold
      B  dim
      C  bold reverse
      D  reverse

      """
    }
  }

  // MARK: State and events

  @Test
  func `keys and described events end a selectable table with equal models`() throws {
    let run = try drive(
      pickFixture,
      inputs: [tab, key(.down), key(.up), key(.home), key(.enter)],
      events: [
        .select("legacy"), .select("billing"), .select("booking-api"),
        .activate("booking-api"),
      ])

    #expect(Array(run.keyed.dropFirst()) == run.delivered)
    #expect(
      run.byInput.log == [
        "select legacy", "select billing", "select booking-api", "activate booking-api",
      ])
    #expect(run.byEvent.log == run.byInput.log)
    // The selection the app holds is the one the frame shows after every step.
    for step in run.keyed.dropFirst() {
      #expect(step.selected == step.program)
    }
  }

  @Test
  func `keys and described events end a table to pick from with equal models`() throws {
    let all = ["billing", "web", "api"]
    let run = try drive(
      bulkFixture,
      inputs: [tab, key(.down), key(.down), key(.character(" "))],
      events: [.cursor("web"), .cursor("api"), .change(all, row: "api")])

    #expect(Array(run.keyed.dropFirst()) == run.delivered)
    #expect(run.byInput.log == ["change billing,web,api"])
    #expect(run.byEvent.log == run.byInput.log)
    #expect(run.byInput.picked == all)
    #expect(run.keyed.last?.state["cursor"] == .string("api"))
    #expect(run.keyed.last?.picked == .list(all.map(DescriptionValue.string)))
  }

  @Test
  func `a click on a row and the key that selects it end equal`() throws {
    let size = TerminalSize(columns: 80, rows: 10)
    var table = pickFixture()
    table.viewState = table.viewState.reconciled(with: table)
    #expect(
      table.describedEvent(for: press(12, 4, in: size))
        == TableEvent.select("legacy").described)

    let run = try drive(
      pickFixture, inputs: [tab, click(column: 12, row: 4)],
      events: [.select("legacy")])
    let viaKey = try drive(
      pickFixture, inputs: [tab, key(.down)], events: [.select("legacy")])

    #expect(run.keyed.last == run.delivered.last)
    #expect(run.keyed.last == viaKey.keyed.last)
    #expect(run.byInput.log == ["select legacy"])
  }

  @Test
  func `a click on a row of a table to pick from picks it as space does`() throws {
    let size = TerminalSize(columns: 80, rows: 10)
    var table = bulkFixture()
    table.viewState = table.viewState.reconciled(with: table)
    let all = ["billing", "web", "api"]
    #expect(
      table.describedEvent(for: press(12, 4, in: size))
        == TableEvent.change(all, row: "api").described)

    let byClick = try drive(
      bulkFixture, inputs: [tab, click(column: 12, row: 4)],
      events: [.change(all, row: "api")])
    let byKeys = try drive(
      bulkFixture, inputs: [tab, key(.down), key(.down), key(.character(" "))],
      events: [])

    #expect(byClick.keyed.last == byClick.delivered.last)
    #expect(byClick.keyed.last == byKeys.keyed.last)
  }

  @Test
  func `a click on a sortable head asks for the sort and turns its arrow`() throws {
    let run = try drive(
      bulkFixture, inputs: [click(column: 5, row: 0)],
      events: [.sort(TableControlSort("name", .ascending))])

    #expect(run.keyed == run.delivered)
    #expect(run.byInput.log == ["sort name ascending"])
    #expect(run.keyed.last?.state["sort"] == .string("name ascending"))
  }

  @Test
  func `a click on a head leaves the arrow alone when the program does not sort`() throws
  {
    let app = UnreadTableApp(bulkFixture().sort(TableControlSort("name", .descending)))
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()
    #expect(try tableNode(graph).viewState["sort"] == .string("name descending"))

    Step.run(
      app, graph: graph, event: click(column: 5, row: 0), isolation: MainActor.shared)

    #expect(try tableNode(graph).viewState["sort"] == .string("name descending"))
  }

  @Test
  func `in ASCII a click on the first cells of a bar button presses that button`() throws
  {
    let app = TableApp(bulkFixture)
    let graph = makeGraph(for: app, columns: 40, rows: 9, charset: .ascii)
    let keys = TableApp(bulkFixture)
    let keyGraph = makeGraph(for: keys, columns: 40, rows: 9, charset: .ascii)

    // `[Restart]  [Delete]  Hold` : the bracket and the `D` of Delete sit at 11 and 12.
    for event in tap(column: 12, row: 8) {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    let node = try tableNode(keyGraph)
    _ = try Step.deliver(
      TableEvent.barAction(ActionName("delete"), picks: ["billing", "web"]).described,
      to: node.identity, graph: keyGraph,
      isolation: MainActor.shared)

    #expect(app.log.contains { $0.hasPrefix("action delete") })
    #expect(app.log == keys.log)
  }

  @Test
  func `a disabled row takes neither a click nor a selection`() throws {
    let app = TableApp(pickFixture)
    let graph = makeGraph(for: app)
    let before = try seen(graph, app)
    let node = try tableNode(graph)

    Step.run(
      app, graph: graph, event: click(column: 12, row: 5), isolation: MainActor.shared)
    let delivered = try Step.deliver(
      TableEvent.select("worker").described, to: node.identity, graph: graph,
      isolation: MainActor.shared)

    #expect(delivered == .ignored)
    #expect(app.log.isEmpty)
    #expect(try seen(graph, app) == before)
  }

  @Test
  func `a cursor whose row left the table stays at the nearest row that takes events`() {
    var state = TableState()
    state.cursor = "web"
    var table = bulkFixture()
    state = state.reconciled(with: table)
    #expect(state.cursor == "web")

    // `billing`, `web`, `api` and `worker`, which is disabled: the row that was after it
    // takes the cursor, and the one before it where none after it takes events.
    table.rows.removeAll { $0.id == "web" }
    state = state.reconciled(with: table)
    #expect(state.cursor == "api")
    table.rows.removeAll { $0.id == "api" }
    state = state.reconciled(with: table)
    #expect(state.cursor == "billing")
    table.rows.removeAll { $0.id != "worker" }
    #expect(state.reconciled(with: table).cursor == nil)
  }

  @Test
  func `a move goes on from where the selected row was when that row left the table`() {
    var table = pagedFixture()
    let ids = table.rows.map(\.id)
    table = table.selected(ids[5])
    let state = TableState().reconciled(with: table)

    table.rows.remove(at: 5)
    let left = state.reconciled(with: table)
    #expect(left.cursor == nil)
    #expect(table.start(of: .next, from: left) == ids[6])
    #expect(table.start(of: .previous, from: left) == ids[4])
  }
}

// MARK: - Pointer, buttons and routing

/// The table the test last made, for a test that changes what the program builds.
@MainActor
private final class Holder {
  var table: TableControl

  init(_ table: TableControl) {
    self.table = table
  }
}

/// A table to pick from above a selectable one, and what the upper one was told.
@MainActor
private final class TwoTablesApp: @MainActor Application {
  var log: [String] = []

  var body: some View {
    VStack {
      table(named: "upper")
      table(named: "lower")
    }
  }

  func apply(_ event: InputEvent) {}

  private func table(named name: String) -> TableControl {
    let table = TableControl(
      columns: [TableControlColumn("name", head: name, grow: 1)],
      rows: [
        TableControlRow("x", cells: ["name": "x"]),
        TableControlRow("y", cells: ["name": "y"]),
      ]
    )
    if name == "lower" {
      return table.selectable()
    }
    return table.multi().onChange { ids in
      self.log.append("\(name) change \(ids.joined(separator: ","))")
    }
  }
}

extension TableKindTests {
  @Test
  func `a shift-click picks the rows from the one picked last to the one clicked`() {
    let app = TableApp(bulkFixture)
    let graph = makeGraph(for: app)
    // `billing`, `web`, `api` and `worker`, which is disabled, sit on rows 2 to 5.
    Step.run(
      app, graph: graph, event: click(column: 12, row: 2), isolation: MainActor.shared)
    Step.run(
      app, graph: graph, event: click(column: 12, row: 4, modifiers: .shift),
      isolation: MainActor.shared)

    #expect(app.log == ["change web", "change billing,web,api"])
  }

  @Test
  func `a shift-click does not start from a row that left and came back`() throws {
    let holder = Holder(bulkFixture())
    let app = TableApp { holder.table }
    let graph = makeGraph(for: app)
    Step.run(
      app, graph: graph, event: click(column: 12, row: 2), isolation: MainActor.shared)
    let node = try tableNode(graph)

    holder.table.rows.removeFirst()
    _ = try Step.deliver(
      TableEvent.stay.described, to: node.identity, graph: graph,
      isolation: MainActor.shared)
    holder.table = bulkFixture()
    _ = try Step.deliver(
      TableEvent.stay.described, to: node.identity, graph: graph,
      isolation: MainActor.shared)
    Step.run(
      app, graph: graph, event: click(column: 12, row: 4, modifiers: .shift),
      isolation: MainActor.shared)

    #expect(app.log == ["change web", "change web,api"])
  }

  @Test
  func `a double click activates the row as enter does`() throws {
    let byClick = TableApp(pickFixture)
    let clickGraph = makeGraph(for: byClick)
    let byKey = TableApp(pickFixture)
    let keyGraph = makeGraph(for: byKey)

    Step.run(
      byClick, graph: clickGraph, event: click(column: 12, row: 4),
      time: .zero, isolation: MainActor.shared)
    Step.run(
      byClick, graph: clickGraph, event: click(column: 12, row: 4),
      time: .zero, isolation: MainActor.shared)
    for event in [tab, key(.down), key(.enter)] {
      Step.run(byKey, graph: keyGraph, event: event, isolation: MainActor.shared)
    }

    #expect(byClick.log == ["select legacy", "activate legacy"])
    #expect(byKey.log == ["select legacy", "activate legacy"])
  }

  @Test
  func `a click on a button in a row and its key press that row's button`() {
    let byClick = TableApp(pickFixture)
    let clickGraph = makeGraph(for: byClick)
    let byKey = TableApp(pickFixture)
    let keyGraph = makeGraph(for: byKey)

    // `▐Promote  p▌` fills columns 68 to 79 of the `billing` row, the cursor row.
    for event in tap(column: 72, row: 3) {
      Step.run(byClick, graph: clickGraph, event: event, isolation: MainActor.shared)
    }
    for event in [tab, key(.character("p"))] {
      Step.run(byKey, graph: keyGraph, event: event, isolation: MainActor.shared)
    }

    #expect(byClick.log == ["action promote billing"])
    #expect(byKey.log == byClick.log)
  }

  @Test
  func `a button key reaches only the button of the cursor row`() {
    let app = TableApp(pickFixture)
    let graph = makeGraph(for: app)
    // `legacy`, whose button has no key, then back to `billing`.
    for event in [tab, key(.down), key(.character("p"))] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    #expect(app.log == ["select legacy"])
  }

  @Test
  func `a click on a bar button presses it for the picked rows`() {
    let app = TableApp(bulkFixture)
    let graph = makeGraph(for: app, rows: 8)
    // `▐↻ Restart▌  ▐Delete▌  Hold` start at columns 39, 52 and 61 of the bar's row.
    for event in [42, 54, 63].flatMap({ tap(column: $0, row: 7) }) {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    #expect(app.log == ["action restart billing,web", "action delete billing,web"])
  }

  @Test
  func `clear drops every pick`() throws {
    let byClick = TableApp(bulkFixture)
    let clickGraph = makeGraph(for: byClick, rows: 8)
    let byEvent = TableApp(bulkFixture)
    let eventGraph = makeGraph(for: byEvent, rows: 8)

    // `Clear` starts at column 69 of the bar's row.
    for event in tap(column: 71, row: 7) {
      Step.run(byClick, graph: clickGraph, event: event, isolation: MainActor.shared)
    }
    _ = try Step.deliver(
      TableEvent.change([], row: nil).described, to: try tableNode(eventGraph).identity,
      graph: eventGraph, isolation: MainActor.shared)

    #expect(byClick.log == ["change "])
    #expect(byClick.picked.isEmpty)
    #expect(try seen(clickGraph, byClick) == seen(eventGraph, byEvent))
  }

  @Test
  func `clear is where it is drawn, however long its word`() {
    let app = TableApp(bulkFixture)
    app.words.table.clear = "Take none of these"
    let graph = makeGraph(for: app, rows: 8)
    // The word starts at column 56 of the bar's row, and `Clear` would start at 69.
    for event in tap(column: 58, row: 7) {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    #expect(app.log == ["change "])
  }

  @Test
  func `a button whose act is sort fires as a button`() throws {
    let app = TableApp {
      var table = bulkFixture()
      table.bar = [TableControlButton("Sort", action: "sort")]
      return table
    }
    let graph = makeGraph(for: app, rows: 8)
    let event = TableEvent.barAction(ActionName("sort"), picks: ["billing", "web"])

    #expect(TableEvent(event.described) == event)
    _ = try Step.deliver(
      event.described, to: try tableNode(graph).identity, graph: graph,
      isolation: MainActor.shared)

    #expect(app.log == ["action sort billing,web"])
  }

  @Test
  func `a header sort is decoded only with its column`() {
    let sort = TableEvent.sort(TableControlSort("name", .descending))

    #expect(TableEvent(sort.described) == sort)
    #expect(
      TableEvent(
        DescribedEvent(
          name: "action",
          value: .record(["act": .name("sort"), "direction": .name("ascending")])
        )) == nil)
  }

  @Test
  func `a key the focused table passes on does not reach a table beside it`() {
    let app = TwoTablesApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    let tables = graph.diagnostics.nodes
      .filter { $0.viewDescription?.role == "table" }
      .sorted { $0.frame.origin.row < $1.frame.origin.row }
    #expect(tables.count == 2)
    #expect(graph.focusedIdentity == tables.last?.identity)

    Step.run(app, graph: graph, event: key(.character(" ")), isolation: MainActor.shared)

    // The lower table is selectable and ignores Space; the upper one is not focused.
    #expect(app.log.isEmpty)
  }

  @Test
  func `the bulk state without colour draws its selection without hue`() async throws {
    let none = TerminalProfile(colors: .none)
    let grid = try await grid(bulkFixture, columns: 80, rows: 8, profile: none)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
         Service ↓                                               Status        Updated
      ────────────────────────────────────────────────────────────────────────────────
      ▌● billing                                                 ● live         4m 12s
       ● web                                                     ● degraded        18m
         api                                                     ● live          1h 2m
         worker                                                  ● down             3d
      ────────────────────────────────────────────────────────────────────────────────
      2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
      ── style ──
      ...AAAAAAA.A...............................................BBBBBB........BBBBBBB
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ACDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      .CDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD

      ...BBBBBB..................................................B.BBBB.............BB
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      A.AAAAAAAA.B.........BBBBBB......BBB...DDDDDDDDD....DDDDDD...BBBB
      ── legend ──
      .  default
      A  bold
      B  dim
      C  bold reverse
      D  reverse

      """
    }
  }
}

// MARK: - Paging and hidden columns

private let pageDown = key(.pageDown)
private let pageUp = key(.pageUp)

/// The step of the table's key `code` and what the program was told afterwards.
@MainActor
private func press(_ code: KeyCode, on app: TableApp, in graph: ViewGraph)
  -> EventDisposition
{
  Step.run(app, graph: graph, event: key(code), isolation: MainActor.shared)
}

/// The row the program last selected.
@MainActor
private func lastSelected(_ app: TableApp) -> String? {
  app.selected.flatMap(\.self)
}

/// The labels the keys declared on `graph` carry, in the order the legend reads them.
@MainActor
private func legendLabels(_ graph: ViewGraph) -> [String] {
  KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label)
}

extension TableKindTests {
  @Test
  func `k and j move the cursor as the arrows do, and g and G go where Home and End do`()
  {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    var trail: [String?] = []
    for character: Character in ["j", "j", "k", "G", "j", "g", "k"] {
      Step.run(
        app, graph: graph, event: key(.character(character)), isolation: MainActor.shared)
      trail.append(lastSelected(app))
    }

    // A move past either end selects nothing new, and tells the program nothing.
    #expect(trail == ["r02", "r03", "r02", "r30", "r30", "r01", "r01"])
    #expect(
      app.log == ["select r02", "select r03", "select r02", "select r30", "select r01"])
  }

  @Test
  func `G with Shift held goes to the last row`() {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    Step.run(
      app, graph: graph, event: key(.character("G"), .shift), isolation: MainActor.shared)

    #expect(lastSelected(app) == "r30")
  }

  @Test
  func `the legend lists the arrows of a table and not the letters that stand for them`()
  {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    let declared = graph.keyDeclarations().map(\.declaration.key)
    let listed = KeyLegendEntry.entries(from: graph.keyDeclarations()).flatMap(\.keys)

    for letter: Character in ["j", "k", "g", "G"] {
      #expect(declared.contains(KeyPattern(.character(letter))))
      #expect(!listed.contains(KeyPattern(.character(letter))))
    }
    #expect(listed.contains(KeyPattern(.up)))
    #expect(listed.contains(KeyPattern(.down)))
    #expect(!listed.contains(KeyPattern(.home)))
    #expect(!listed.contains(KeyPattern(.end)))
  }

  @Test
  func `a button key of j in a row goes to the table's move and the button does not run`()
  {
    let app = TableApp {
      TableControl(
        columns: [
          TableControlColumn("name", head: "Name", priority: 9, grow: 1),
          TableControlColumn("act", priority: 1),
        ],
        rows: ["r01", "r02", "r03"].map { id in
          TableControlRow(
            id,
            cells: [
              "name": .text(id),
              "act": .button(
                TableControlButton("Go", action: "go").keyboardShortcut("j")),
            ])
        }
      )
      .selectable()
      .selected("r01")
    }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    Step.run(
      app, graph: graph, event: key(.character("j")), isolation: MainActor.shared)

    #expect(app.log == ["select r02"])
  }

  @Test
  func `page keys move the cursor by the rows that show, at two heights`() {
    // A header and its rule take two lines of the screen; `r09` is disabled, so the page of
    // eight rows from `r01` lands on the enabled row after it.
    for (screen, down, up) in [(10, "r10", "r02"), (6, "r05", "r01")] {
      let app = TableApp { pagedFixture() }
      let graph = makeGraph(for: app, rows: screen)
      Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

      #expect(press(.pageDown, on: app, in: graph) == .handled)
      #expect(lastSelected(app) == down)
      #expect(press(.pageUp, on: app, in: graph) == .handled)
      #expect(lastSelected(app) == up)
    }
  }

  @Test
  func `a page is the height the table was last laid out at`() {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app, rows: 10)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    _ = press(.pageDown, on: app, in: graph)
    #expect(lastSelected(app) == "r10")

    Step.run(
      app, graph: graph, event: .resize(TerminalSize(columns: 80, rows: 6)),
      isolation: MainActor.shared)
    _ = press(.pageDown, on: app, in: graph)
    #expect(lastSelected(app) == "r14")

    Step.run(
      app, graph: graph, event: .resize(TerminalSize(columns: 80, rows: 4)),
      isolation: MainActor.shared)
    _ = press(.pageUp, on: app, in: graph)
    #expect(lastSelected(app) == "r12")
  }

  @Test
  func `in a scroll view a page is the part of the table that shows`() throws {
    var offset = TerminalPosition(column: 0, row: 0)
    let app = TableApp { pagedFixture() }
    let graph = ViewGraph(
      root: {
        ScrollView(offset: Binding(get: { offset }, set: { offset = $0 })) {
          app.body
        }
      }, size: TerminalSize(columns: 80, rows: 6))
    graph.layoutIfNeeded()
    let table = try tableNode(graph)
    #expect(table.frame.size.rows == 32)
    var tabs = 0
    while graph.focusedIdentity != table.identity, tabs < 3 {
      Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
      tabs += 1
    }
    #expect(graph.focusedIdentity == table.identity)

    // The screen starts at the table's top: four rows show under the header.
    _ = press(.pageDown, on: app, in: graph)
    #expect(lastSelected(app) == "r05")

    // Scrolled four lines down, the screen shows the rows from the third to the eighth: six.
    offset = TerminalPosition(column: 0, row: 4)
    graph.update()
    graph.layoutIfNeeded()
    _ = press(.pageDown, on: app, in: graph)
    #expect(lastSelected(app) == "r11")
  }

  @Test
  func `a table's arrows move its cursor inside a scroll view and pass on at its ends`()
    throws
  {
    var offset = TerminalPosition(column: 0, row: 0)
    let app = TableApp { pagedFixture() }
    let graph = ViewGraph(
      root: {
        ScrollView(offset: Binding(get: { offset }, set: { offset = $0 })) {
          app.body
        }
      }, size: TerminalSize(columns: 80, rows: 6))
    graph.layoutIfNeeded()
    let table = try tableNode(graph)
    var tabs = 0
    while graph.focusedIdentity != table.identity, tabs < 3 {
      Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
      tabs += 1
    }
    func step(_ code: KeyCode) -> (row: String?, offset: Int) {
      _ = press(code, on: app, in: graph)
      graph.layoutIfNeeded()
      return (lastSelected(app), offset.row)
    }

    let toLastRow = step(.end)
    let belowIt = step(.down)
    let legendAtEnd = legendLabels(graph)
    let belowItAgain = step(.down)
    let backUp = step(.up)
    let atFirstRow = step(.home)
    let aboveIt = step(.up)

    // The table shows every row, so each move of the cursor brings its row into sight:
    // End scrolls the page to its end, and Down there has nowhere further to go.
    #expect(toLastRow.row == "r30" && toLastRow.offset == 26)
    #expect(belowIt.row == "r30" && belowIt.offset == 26)
    #expect(legendAtEnd.contains("move"))
    #expect(belowItAgain.row == "r30" && belowItAgain.offset == 26)
    #expect(backUp.row == "r29" && backUp.offset == 26)
    #expect(atFirstRow.row == "r01" && atFirstRow.offset == 2)
    #expect(aboveIt.row == "r01" && aboveIt.offset == 1)
  }

  @Test
  func `a page stops at the last enabled row and the key then goes on to the program`() {
    let app = TableApp { pagedFixture(count: 12) }
    let graph = makeGraph(for: app, rows: 10)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    let first = graph.keyDeclarations().map(\.declaration.key)
    #expect(first.contains(KeyPattern(.pageDown)))

    _ = press(.pageDown, on: app, in: graph)
    #expect(lastSelected(app) == "r10")
    _ = press(.pageDown, on: app, in: graph)
    #expect(lastSelected(app) == "r12")

    let declared = graph.keyDeclarations().map(\.declaration.key)
    #expect(!declared.contains(KeyPattern(.pageDown)))
    #expect(declared.contains(KeyPattern(.pageUp)))
    #expect(press(.pageDown, on: app, in: graph) == .ignored)
    #expect(app.log == ["select r10", "select r12"])
  }

  @Test
  func `a table not yet laid out declares no page key`() {
    var table = pagedFixture().onSelect { _ in }
    func pageKeys() -> [KeyPattern] {
      table.keyBindings.map(\.key)
        .filter { $0 == KeyPattern(.pageDown) || $0 == KeyPattern(.pageUp) }
    }
    #expect(pageKeys().isEmpty)

    table.laidOut = LaidOutGeometry(
      size: TerminalSize(columns: 80, rows: 32),
      visible: Rect(column: 0, row: 0, columns: 80, rows: 10),
      charset: .unicode)
    // With no cursor a page goes down to the first view's end and up nowhere.
    #expect(pageKeys() == [KeyPattern(.pageDown)])

    table.viewState.cursor = "r05"
    #expect(pageKeys() == [KeyPattern(.pageUp), KeyPattern(.pageDown)])
  }

  @Test
  func `the button-palette look draws a cell as a button and leaves the chip as it was`()
    async throws
  {
    func cells() -> TableControl {
      TableControl(
        columns: [
          TableControlColumn("name", head: "Name", grow: 1), TableControlColumn("act"),
        ],
        rows: [
          TableControlRow(
            "a",
            cells: [
              "name": "a", "act": .button(TableControlButton("Open", action: "open")),
            ]),
          TableControlRow(
            "b",
            cells: [
              "name": "b",
              "act": .button(
                TableControlButton("Drop", action: "drop", style: .plain).disabled()),
            ]),
        ])
    }
    var palette = KindLooks()
    palette.tableButton = .palette
    let chip = try await grid(cells, columns: 30, rows: 4)
    let button = try await grid(cells, columns: 30, rows: 4, looks: palette)
    #expect(try await grid(cells, columns: 30, rows: 4, looks: KindLooks()) == chip)
    #expect(chip != button)
    // A disabled quiet button is bare in both looks, as wide as the enabled one.
    #expect(button.contains("Drop"))
    #expect(!button.contains("▐Drop▌"))
    #expect(!chip.contains("▐Drop▌"))
  }

  @Test
  func `a disabled button, or an enabled one in a disabled row, draws as one chip`()
    async throws
  {
    func cells() -> TableControl {
      TableControl(
        columns: [
          TableControlColumn("name", head: "Name", grow: 1), TableControlColumn("act"),
        ],
        rows: [
          TableControlRow(
            "a",
            cells: [
              "name": "a",
              "act": .button(TableControlButton("Open", action: "open").disabled()),
            ]),
          TableControlRow(
            "b",
            cells: [
              "name": "b", "act": .button(TableControlButton("Drop", action: "drop")),
            ]
          ).disabled(),
        ])
    }
    var palette = KindLooks()
    palette.tableButton = .palette
    let chip = try await grid(cells, columns: 30, rows: 4)
    let button = try await grid(cells, columns: 30, rows: 4, looks: palette)
    #expect(chip == button)
    assertInlineSnapshot(of: chip, as: .lines) {
      """
      ── chars ──
      Name
      ──────────────────────────────
      a                       [Open]
      b                       [Drop]
      ── style ──
      AAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      C.......................DDDDDD
      D.......................DDDDDD
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=primary
      D  fg=disabled

      """
    }
  }

  @Test
  func `a page up from a row nearer the top than a page clamps to the first row`() {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app, rows: 10)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    for _ in 0..<2 {
      _ = press(.down, on: app, in: graph)
    }
    #expect(lastSelected(app) == "r03")

    // Eight rows show; the page up from the third row reaches past the first.
    #expect(press(.pageUp, on: app, in: graph) == .handled)
    #expect(lastSelected(app) == "r01")
    #expect(press(.pageUp, on: app, in: graph) == .ignored)
  }

  @Test
  func `a page is at least one row when only the head shows`() {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app, rows: 2)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    #expect(press(.pageDown, on: app, in: graph) == .handled)
    #expect(lastSelected(app) == "r02")
  }

  @Test
  func `a column counts as drawn when any of its cells is on screen`() {
    let table = wideFixture()
    let drawing = TableDrawing(table, state: TableState(), isFocused: true)
    let width = 40
    var names = 0
    var actions = 0
    for column in 0..<width {
      let shown = drawing.shownColumns(
        size: TerminalSize(columns: width, rows: 24), visible: column..<(column + 1),
        in: EnvironmentValues())
      #expect(shown.count <= 1)
      names += shown.contains("name") ? 1 : 0
      actions += shown.contains("act") ? 1 : 0
    }
    #expect(names > 1)
    #expect(actions > 1)
    #expect(names + actions < width)
  }

  @Test
  func `a button cell's key is bound only while its column scrolls into view`() {
    var offset = TerminalPosition(column: 0, row: 0)
    let app = TableApp { wideFixture() }
    let graph = ViewGraph(
      root: {
        ScrollView(.horizontal, offset: Binding(get: { offset }, set: { offset = $0 })) {
          app.body
        }
      }, size: TerminalSize(columns: 12, rows: 6))
    graph.layoutIfNeeded()
    let width = (try? tableNode(graph).frame.size.columns) ?? 0
    #expect(width > 30)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    func bound() -> Bool {
      graph.keyDeclarations().map(\.declaration.label).contains("Go")
    }
    var states: [Bool] = []
    for column in 0...(width - 12) {
      offset = TerminalPosition(column: column, row: 0)
      graph.update()
      graph.layoutIfNeeded()
      states.append(bound())
    }
    // Hidden at the left edge, bound from the offset that shows its first cell on, and
    // bound at the right edge; nothing flips twice.
    #expect(states.first == false)
    #expect(states.last == true)
    #expect(zip(states, states.dropFirst()).filter { $0 != $1 }.count == 1)
    #expect(press(.character("p"), on: app, in: graph) == .handled)

    offset = TerminalPosition(column: 0, row: 0)
    graph.update()
    graph.layoutIfNeeded()
    #expect(press(.character("p"), on: app, in: graph) == .ignored)
    #expect(app.log == ["action go r01"])
  }

  @Test
  func `page keys and their described events end a table with equal models`() throws {
    let run = try drive(
      { pagedFixture() },
      inputs: [tab, pageDown, pageDown, pageUp],
      events: [.page("r10", rows: 8), .page("r18", rows: 8), .page("r10", rows: -8)])

    #expect(Array(run.keyed.dropFirst()) == run.delivered)
    #expect(run.byInput.log == ["select r10", "select r18", "select r10"])
    #expect(run.byEvent.log == run.byInput.log)
    for step in run.keyed.dropFirst() {
      #expect(step.selected == step.program)
    }
  }

  @Test
  func `a table declares each key only for an event the program reads`() {
    func labels(_ table: TableControl) -> [String] {
      let app = UnreadTableApp(table)
      let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 80, rows: 10))
      graph.layoutIfNeeded()
      Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
      return graph.keyDeclarations().map(\.declaration.label)
    }
    let multi = pagedFixture().selectable(false).multi()
    let selectable = pagedFixture()

    let unread = labels(multi)
    #expect(!unread.contains("open"))
    #expect(!unread.contains("pick"))
    #expect(!unread.contains("Go"))
    #expect(unread.contains("move"))
    #expect(!labels(selectable).contains("move"))
    #expect(labels(selectable.onSelect { _ in }).contains("move"))
    #expect(labels(multi.onActivate { _ in }).contains("open"))
    #expect(labels(multi.onChange { _ in }).contains("pick"))
    #expect(labels(multi.onAction { _, _ in }).contains("Go"))
  }

  @Test
  func `Enter and a button's key on a table the program does not read go to the program`()
  {
    let app = UnreadTableApp(pagedFixture())
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    let enter = Step.run(
      app, graph: graph, event: key(.enter), isolation: MainActor.shared)
    let button = Step.run(
      app, graph: graph, event: key(.character("p")), isolation: MainActor.shared)

    #expect(enter == .ignored)
    #expect(button == .ignored)
    #expect(app.applied == [key(.enter), key(.character("p"))])
  }

  @Test
  func `a button cell's key is bound only while its column shows`()
    throws
  {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app, columns: 80, rows: 10)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    #expect(graph.keyDeclarations().map(\.declaration.label).contains("Go"))

    graph.resize(to: TerminalSize(columns: 8, rows: 10))
    #expect(!graph.keyDeclarations().map(\.declaration.label).contains("Go"))
    #expect(!legendLabels(graph).contains("Go"))
    #expect(press(.character("p"), on: app, in: graph) == .ignored)
    #expect(app.log.isEmpty)

    graph.resize(to: TerminalSize(columns: 80, rows: 10))
    #expect(graph.keyDeclarations().map(\.declaration.label).contains("Go"))
    #expect(press(.character("p"), on: app, in: graph) == .handled)
    #expect(app.log == ["action go r01"])
  }

  @Test
  func `a button cell's key follows the drawing at every width in both charsets`()
    async throws
  {
    // The key's binding is read from the graph at every width, which takes no drawing. The
    // drawing, a headless host per case, is compared at the widest and narrowest width and
    // on both sides of each width where the binding turns on or off: the cases that can
    // disagree.
    let widths = Array(stride(from: 80, through: 8, by: -1))
    var differing = 0
    for (charset, profile) in [(Charset.unicode, probe), (Charset.ascii, ascii)] {
      let bound = widths.map { width in
        let app = TableApp { keyedFixture() }
        let graph = makeGraph(for: app, columns: width, rows: 6, charset: charset)
        Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
        return graph.keyDeclarations().map(\.declaration.label).contains("Go")
      }
      var checked = Set([0, widths.count - 1])
      for index in 1..<widths.count where bound[index] != bound[index - 1] {
        checked.formUnion([index - 1, index])
      }
      #expect(checked.count > 2, "\(charset) never turns the key on or off")
      for index in checked.sorted() {
        let drawn = try await grid(
          { keyedFixture() }, columns: widths[index], rows: 6, profile: profile
        ).contains("Go")
        #expect(bound[index] == drawn, "\(charset) at \(widths[index])")
      }
      if charset == .ascii {
        differing = zip(widths, bound).filter { $0.1 != unicodeBound($0.0) }.count
      }
    }
    #expect(differing > 0)
  }
}

// MARK: - Scrolling

/// The number of rows a fixture is built with, which a test changes between updates.
@MainActor
private final class RowCount {
  var rows = 30
}

/// A turn of the wheel over the table's rows.
private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
  .mouse(
    MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 3, row: 4)))
}

/// How far the table of `graph` has scrolled its rows.
@MainActor
private func scrolled(_ graph: ViewGraph) throws -> DescriptionValue? {
  try tableNode(graph).viewState["scroll"]
}

/// The `selected` prop of the table of `graph`.
@MainActor
private func selection(_ graph: ViewGraph) throws -> DescriptionValue? {
  try tableNode(graph).viewDescription?.props["selected"]
}

/// The characters of a styled grid, without its styles.
private func chars(_ grid: String) -> String {
  grid.components(separatedBy: "── style ──")[0]
    .replacingOccurrences(of: "── chars ──\n", with: "")
}

extension TableKindTests {
  @Test
  func `rows that overflow the frame scroll under the fixed heads beside a scroll mark`()
    async throws
  {
    let top = try await grid({ pagedFixture() }, columns: 40, rows: 6)
    let wheeled = try await grid(
      { pagedFixture() }, keys: [wheel(.down)], columns: 40, rows: 6)

    let end = try await grid({ pagedFixture() }, keys: [key(.end)], columns: 40, rows: 6)

    assertInlineSnapshot(of: chars(top) + chars(wheeled) + chars(end), as: .lines) {
      """
        Name
      ────────────────────────────────────────
      ▌ r01                          ▐Go  p▌ █
        r02                          ▐Go  p▌ │
        r03                          ▐Go  p▌ │
        r04                          ▐Go  p▌ │
        Name
      ────────────────────────────────────────
        r04                          ▐Go  p▌ █
        r05                          ▐Go  p▌ │
        r06                          ▐Go  p▌ │
        r07                          ▐Go  p▌ │
        Name
      ────────────────────────────────────────
        r27                          ▐Go  p▌ │
        r28                          ▐Go  p▌ │
        r29                          ▐Go  p▌ │
      ▌ r30                          ▐Go  p▌ █

      """
    }
  }

  @Test
  func `the wheel scrolls the rows and leaves the selection where it is`() throws {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    #expect(
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
        == .handled)
    #expect(try scrolled(graph) == .integer(3))
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    #expect(try scrolled(graph) == .integer(9))
    Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)
    #expect(try scrolled(graph) == .integer(6))
    #expect(try selection(graph) == .string("r01"))
    #expect(app.log.isEmpty)
  }

  @Test
  func `the wheel stops at the first and the last row and ignores a turn past them`()
    throws
  {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)

    #expect(
      Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)
        == .ignored)
    #expect(try scrolled(graph) == .integer(0))
    for _ in 0..<10 {
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    }
    #expect(
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
        == .ignored)
    #expect(try scrolled(graph) == .integer(22))
  }

  @Test
  func `a key after the wheel scrolls the rows back to the selection`() throws {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    for _ in 0..<3 {
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    }

    #expect(press(.down, on: app, in: graph) == .handled)
    #expect(lastSelected(app) == "r02")
    #expect(try scrolled(graph) == .integer(1))

    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    #expect(press(.enter, on: app, in: graph) == .handled)
    #expect(app.log.last == "activate r02")
    #expect(try scrolled(graph) == .integer(1))
  }

  @Test
  func `a click on a scrolled row selects that row and leaves the rows where they are`()
    throws
  {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)

    Step.run(
      app, graph: graph, event: click(column: 10, row: 2), isolation: MainActor.shared)

    #expect(lastSelected(app) == "r04")
    #expect(try scrolled(graph) == .integer(3))
  }

  @Test
  func `a press on a scrolled table lands on the row drawn under it`() {
    var fixture = pagedFixture()
    fixture.viewState.scroll = ListScroll(offset: 6)
    fixture.viewState.shown = "r01"
    fixture.viewState.wheeled = true
    let table = fixture
    let size = TerminalSize(columns: 80, rows: 10)
    func events(onLine line: Int) -> [DescribedEvent] {
      (0..<80).compactMap { table.describedEvent(for: press($0, line, in: size)) }
    }

    let first = events(onLine: 2)
    #expect(first.contains(TableEvent.select("r07").described))
    let button = DescribedEvent(
      name: "press",
      value: .record([
        "act": .name("go"), "column": .string("act"), "item": .string("r07"),
      ])
    )
    #expect(first.contains(button))
    #expect(events(onLine: 4).isEmpty)
    #expect(events(onLine: 5).contains(TableEvent.select("r10").described))
  }

  @Test
  func
    `a page key moves the selection and the rows a view, so the selection keeps its line`()
    throws
  {
    let app = TableApp { pagedFixture().selected("r03") }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    #expect(press(.pageDown, on: app, in: graph) == .handled)
    #expect(lastSelected(app) == "r11")
    #expect(try scrolled(graph) == .integer(8))
    #expect(press(.pageUp, on: app, in: graph) == .handled)
    #expect(lastSelected(app) == "r03")
    #expect(try scrolled(graph) == .integer(0))
  }

  @Test
  func `End selects the last row and scrolls it into view`() throws {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    #expect(press(.end, on: app, in: graph) == .handled)
    #expect(lastSelected(app) == "r30")
    #expect(try scrolled(graph) == .integer(22))
  }

  @Test
  func `the rows scroll to show a selection the program moves`() throws {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)

    app.selected = "r20"
    graph.update()
    graph.layoutIfNeeded()

    #expect(try scrolled(graph) == .integer(12))
  }

  @Test
  func `a table takes the height it is offered and leaves the rest to what follows`()
    throws
  {
    let app = TableApp { pagedFixture() }
    let graph = ViewGraph(
      root: {
        VStack {
          app.body
          Text("below")
        }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    #expect(try tableNode(graph).frame.size.rows == 9)
  }

  @Test
  func `a table counts as many lines as it draws`() {
    let columns = [TableControlColumn("name", head: "name", grow: 1)]
    let rows = ["a", "b", "c"].map { TableControlRow($0, cells: ["name": .text($0)]) }
    let tables: [(String, TableControl)] = [
      ("headed", TableControl(columns: columns, rows: rows)),
      (
        "headless",
        TableControl(columns: [TableControlColumn("name", grow: 1)], rows: rows)
      ),
      ("empty", TableControl(columns: columns, rows: [])),
      ("empty line", TableControl(columns: columns, rows: []).empty("Nothing here")),
      (
        "selection bar",
        TableControl(columns: columns, rows: rows).multi().picked(["a", "b"]).hint(
          "x deletes"
        )
        .bar([TableControlButton("Delete", action: "delete")])
      ),
    ]

    for (name, table) in tables {
      let drawing = TableDrawing(table, state: TableState(), isFocused: true)
      for width in [0, 1, 12, 60] {
        let environment = EnvironmentValues()
        let heights = drawing.heights(width: width, in: environment)

        #expect(
          drawing.frame(width: width, in: environment).lines.count == heights.natural,
          "\(name) at \(width)")
        // The fewest lines keep what stands around the rows, and one row of them.
        let spare = max(table.rows.count - 1, 0)
        #expect(heights.minimum == heights.natural - spare, "\(name) at \(width)")
        let shortest = drawing.frame(
          width: width, height: heights.minimum, in: environment)
        #expect(shortest.lines.count == heights.minimum, "\(name) at \(width)")
        #expect(
          shortest.rowLines.count == min(table.rows.count, 1), "\(name) at \(width)")
      }
    }
  }

  @Test
  func `a table too narrow for the scroll mark draws its rows without it`() {
    let drawing = TableDrawing(pagedFixture(), state: TableState(), isFocused: true)

    for width in 0...3 {
      let frame = drawing.frame(width: width, height: 6, in: EnvironmentValues())
      #expect(frame.lines.count == 6, "width \(width)")
      #expect(frame.lines.allSatisfy { $0.width <= width }, "width \(width)")
    }
  }

  @Test
  func `the selection fill runs through the row's last cell up to the scroll mark`()
    async throws
  {
    let styles = try await grid({ pagedFixture() }, columns: 40, rows: 6)
      .components(separatedBy: "── style ──")[1]
      .split(separator: "\n").map(Array.init)
    // The header, its rule, then the selected first row, whose second cell is the fill.
    let selected = styles[2]

    #expect(selected[38] == selected[1])
    #expect(selected[39] != selected[1])
  }

  @Test
  func `a selection bar that appears under the cursor's row scrolls the row into view`()
    async throws
  {
    let picked = try await grid(
      {
        pagedFixture().selectable(false).selected(nil).multi()
          .bar([TableControlButton("Clear", action: "clear")])
      },
      keys: Array(repeating: key(.down), count: 7) + [key(.character(" "))],
      columns: 40, rows: 10)

    #expect(chars(picked).contains("r08"))
  }

  @Test
  func `a frame that shrinks scrolls the selection into view unless the wheel moved it`()
    async throws
  {
    let shrunk = try await grid(
      { pagedFixture().selected("r07") },
      keys: [.resize(TerminalSize(columns: 40, rows: 6))], columns: 40, rows: 10)
    let wheeled = try await grid(
      { pagedFixture() },
      keys: [wheel(.down), .resize(TerminalSize(columns: 40, rows: 6))], columns: 40,
      rows: 10)

    #expect(chars(shrunk).contains("r07"))
    #expect(!chars(wheeled).contains("r01"))
    #expect(chars(wheeled).contains("r04"))
  }

  @Test
  func `the scroll state reads the offset the rows show at after the first layout`()
    throws
  {
    let app = TableApp { pagedFixture().selected("r20") }
    let graph = makeGraph(for: app)

    #expect(try scrolled(graph) == .integer(12))
  }

  @Test
  func `rows that shrink while wheeled to the end keep the last rows in view`() throws {
    let count = RowCount()
    let app = TableApp { pagedFixture(count: count.rows) }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    for _ in 0..<10 {
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    }
    #expect(try scrolled(graph) == .integer(22))

    count.rows = 12
    graph.update()
    graph.layoutIfNeeded()

    #expect(try scrolled(graph) == .integer(4))
  }

  @Test
  func `a page key at the last or first row shows a selection the wheel scrolled away`()
    throws
  {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    _ = press(.end, on: app, in: graph)
    Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)

    #expect(press(.pageDown, on: app, in: graph) == .handled)
    #expect(try scrolled(graph) == .integer(22))
    #expect(press(.pageDown, on: app, in: graph) == .ignored)

    _ = press(.home, on: app, in: graph)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    #expect(press(.pageUp, on: app, in: graph) == .handled)
    #expect(try scrolled(graph) == .integer(0))
    #expect(press(.pageUp, on: app, in: graph) == .ignored)
  }

  @Test
  func `a wheel turn that leaves the selection in view lets a shrink reveal it`() throws {
    let app = TableApp { pagedFixture() }
    app.selected = "r08"
    let graph = makeGraph(for: app, columns: 40, rows: 10)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)

    graph.resize(to: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()

    #expect(try scrolled(graph) == .integer(4))
  }

  @Test
  func `a key after the wheel lets a shrink reveal the selection it moved`() throws {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app, columns: 40, rows: 10)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    for _ in 0..<7 {
      _ = press(.down, on: app, in: graph)
    }

    graph.resize(to: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()

    #expect(try scrolled(graph) == .integer(4))
  }

  @Test
  func `the program's selection after the wheel lets a shrink reveal it`() throws {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app, columns: 40, rows: 10)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)

    app.selected = "r12"
    graph.update()
    graph.layoutIfNeeded()
    graph.resize(to: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()

    #expect(try scrolled(graph) == .integer(8))
  }

  @Test
  func `the state shows the content, the viewport, the selected row, and the wheel`()
    throws
  {
    let app = TableApp { pagedFixture() }
    let graph = makeGraph(for: app, columns: 40, rows: 10)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    let before = try tableNode(graph).viewState

    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    let wheeled = try tableNode(graph).viewState

    Step.run(app, graph: graph, event: key(.down), isolation: MainActor.shared)
    let moved = try tableNode(graph).viewState

    #expect(before["content"] == .integer(30))
    #expect(before["selectedRow"] == .integer(0))
    #expect(before["scroll"] == .integer(0))
    #expect(before["wheeled"] == .bool(false))
    #expect(wheeled["selectedRow"] == .integer(0))
    #expect(wheeled["wheeled"] == .bool(true))
    #expect(wheeled["scroll"] != before["scroll"])
    #expect(moved["selectedRow"] == .integer(1))
    #expect(moved["wheeled"] == .bool(false))
    #expect(before["viewport"] == .integer(8))
    #expect(before["viewportLine"] == .integer(2))
  }

  @Test
  func `a table with no head draws its first visible row on the first line of its frame`()
    throws
  {
    let table = TableControl(
      columns: [TableControlColumn("name", grow: 1)],
      rows: (1...30).map { TableControlRow("r\($0)", cells: ["name": .text("r\($0)")]) }
    )
    .selectable()
    let app = TableApp { table }
    let graph = makeGraph(for: app, columns: 40, rows: 10)

    let state = try tableNode(graph).viewState

    #expect(state["viewport"] == .integer(10))
    #expect(state["viewportLine"] == .integer(0))
  }

  @Test
  func `a scroll sent to a table whose rows fit is not taken`() throws {
    let app = TableApp { pagedFixture(count: 8) }
    let graph = makeGraph(for: app)
    let node = try tableNode(graph)

    let disposition = try Step.deliver(
      TableEvent.scroll(ListScroll.wheelRows).described, to: node.identity, graph: graph,
      isolation: MainActor.shared)

    #expect(disposition == .ignored)
  }

  @Test
  func `a table that fits its frame leaves the wheel to what is behind it`() {
    let turn = PointerEvent(
      kind: .scroll(.down), position: TerminalPosition(column: 3, row: 3),
      size: TerminalSize(columns: 80, rows: 10), charset: .unicode)

    #expect(pagedFixture(count: 8).describedEvent(for: turn) == nil)
    #expect(pagedFixture(count: 9).describedEvent(for: turn) != nil)
  }
}

// MARK: - Fixtures

private let usageThresholds = Thresholds(warn: 0.7, bad: 0.9)

/// A selectable table of `count` rows named `r01` on, whose ninth is disabled, with a
/// button in every row that a column the width drops first holds.
private func pagedFixture(count: Int = 30) -> TableControl {
  TableControl(
    columns: [
      TableControlColumn("name", head: "Name", priority: 9, grow: 1),
      TableControlColumn("act", priority: 1),
    ],
    rows: (1...count).map { number in
      let id = number < 10 ? "r0\(number)" : "r\(number)"
      let row = TableControlRow(
        id,
        cells: [
          "name": .text(id),
          "act": .button(TableControlButton("Go", action: "go").keyboardShortcut("p")),
        ])
      return number == 9 ? row.disabled(reason: "Busy") : row
    }
  )
  .selectable()
  .selected("r01")
}

/// A selectable table whose only button, `Go`, has a key whose keycap is wider in ASCII.
private func keyedFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn("name", head: "Name", priority: 9, grow: 1),
      TableControlColumn("act", priority: 1),
    ],
    rows: [
      TableControlRow(
        "r01",
        cells: [
          "name": .text("r01"),
          "act": .button(
            TableControlButton("Go", action: "go").keyboardShortcut("enter")),
        ])
    ]
  )
  .selectable()
  .selected("r01")
}

/// Whether `Go`'s key is bound at `width` with Unicode glyphs.
@MainActor
private func unicodeBound(_ width: Int) -> Bool {
  let app = TableApp { keyedFixture() }
  let graph = makeGraph(for: app, columns: width, rows: 6)
  Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
  return graph.keyDeclarations().map(\.declaration.label).contains("Go")
}

/// A selectable table 35 cells wide or so whose button column lies past the first twelve.
private func wideFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn("name", head: "Name", priority: 9, grow: 1),
      TableControlColumn("act", priority: 1),
    ],
    rows: [
      TableControlRow(
        "r01",
        cells: [
          "name": .text("service-with-a-long-name"),
          "act": .button(TableControlButton("Go", action: "go").keyboardShortcut("p")),
        ])
    ]
  )
  .selectable()
  .selected("r01")
}

private func podsFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn("name", head: "Pod", truncation: .middle, priority: 3, grow: 1),
      TableControlColumn(
        "cpu", head: "CPU", alignment: .trailing, priority: 1, monospaced: true,
        sortable: true
      ),
      TableControlColumn("mem", head: "Memory", priority: 2, grow: 1),
    ],
    rows: [
      TableControlRow(
        "api-6c8e7b5d4-p3nrv",
        cells: [
          "name": "api-6c8e7b5d4-p3nrv",
          "cpu": "120m",
          "mem": .meter(0.42, thresholds: usageThresholds, help: "42% of 2Gi"),
        ]
      ),
      TableControlRow(
        "worker-4b7c6e8a3-h5wqz",
        cells: [
          "name": "worker-4b7c6e8a3-h5wqz",
          "cpu": "860m",
          "mem": .meter(0.76, thresholds: usageThresholds),
        ],
        help: "The worker pod"
      ),
      TableControlRow(
        "scheduler-5a8b3c7e6-kk4tm",
        cells: [
          "name": "scheduler-5a8b3c7e6-kk4tm",
          "cpu": "35m",
          "mem": .meter(0.93, thresholds: usageThresholds),
        ]
      ),
    ]
  )
  .sort(TableControlSort("cpu", .ascending))
}

private func textFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn(
        "name", head: "Service", truncation: .head, priority: 9, grow: 1),
      TableControlColumn("state", head: "State", alignment: .center, priority: 6),
      TableControlColumn("act", head: "Action", alignment: .trailing, priority: 8),
      TableControlColumn("trend", head: "Latency", priority: 1),
      TableControlColumn("usage", head: "Usage", priority: 2),
    ],
    rows: [
      TableControlRow(
        "api",
        cells: [
          "name": .text("api", dot: .success, help: "Live"),
          "state": .badge("live", tone: .success, help: "Serving traffic"),
          "act": .button(
            TableControlButton(
              "Restart", action: "restart", icon: .repeat, role: .primary
            )
            .keyboardShortcut("r")
          ),
          "trend": .spark(
            [4, 5, 3, 6, 4], tone: .success, min: 0, max: 10, help: "last hour"
          ),
          "usage": .meter(
            parts: [
              GaugePart(0.5, token: .inserted, label: "used"),
              GaugePart(0.2, token: .error, label: "cache", hatch: true),
            ],
            tone: .info,
            thresholds: usageThresholds,
            help: "used 50% and cache 20%"
          ),
        ]
      ),
      TableControlRow(
        "worker",
        cells: [
          "name": .text("worker", icon: .cpu, tone: .warning),
          "state": .badge("degraded", tone: .warning),
          "act": .button(
            TableControlButton("Promote", action: "promote", style: .plain).disabled()
          ),
          "trend": .spark([9, 7, 8, 6, 7]),
          "usage": .meter(0.8, tone: .warning),
        ]
      )
      .disabled(),
      TableControlRow(
        "scheduler",
        cells: [
          "name": [tagged("scheduler", .strong)],
          "state": .badge("down", tone: .error),
          "act": .button(
            TableControlButton("Delete", action: "delete", role: .destructive)),
          "trend": "flat",
          "usage": .meter(),
        ],
        menu: ["logs", "restart"]
      ),
    ]
  )
}

private func pickFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn(
        "name", head: "Service", truncation: .middle, priority: 9, grow: 1),
      TableControlColumn("state", head: "State", priority: 6),
      TableControlColumn("version", head: "Version", priority: 2, monospaced: true),
      TableControlColumn(
        "p95", head: "p95", alignment: .trailing, priority: 7, monospaced: true),
      TableControlColumn("trend", head: "Latency", priority: 1),
      TableControlColumn("act", alignment: .trailing, priority: 8),
    ],
    rows: [
      TableControlRow(
        "booking-api",
        cells: [
          "name": .text("booking-api", dot: .success),
          "state": .badge("live", tone: .success),
          "version": "1.4.2",
          "p95": "182 ms",
          "trend": .spark([3, 4, 4, 5, 4], min: 0),
          "act": "",
        ],
        menu: ["logs", "restart"]
      ),
      TableControlRow(
        "billing",
        cells: [
          "name": .text("billing", dot: .pending),
          "state": .badge("waiting", tone: .pending),
          "version": "2.0.0",
          "p95": "96 ms",
          "trend": .spark([2, 2, 3, 2, 4], tone: .pending),
          "act": .button(
            TableControlButton("Promote", action: "promote", role: .primary)
              .keyboardShortcut(
                "p")
          ),
        ],
        help: "Owned by the billing team",
        menu: ["logs", "restart"]
      ),
      TableControlRow(
        "legacy",
        cells: [
          "name": .text("legacy", dot: .muted, icon: .box),
          "state": .badge("waiting", tone: .pending),
          "version": "0.9.8",
          "p95": "340 ms",
          "trend": .spark([5, 5, 5, 5, 5], tone: .muted, min: 0, max: 10),
          "act": .button(TableControlButton("Promote", action: "promote")),
        ],
        menu: ["logs"]
      ),
      TableControlRow(
        "worker",
        cells: [
          "name": .text("worker", dot: .error),
          "state": .badge("down", tone: .error),
          "version": "1.4.2",
          "p95": "-",
          "trend": .spark([0, 0, 0, 0, 0], tone: .error),
          "act": "",
        ]
      )
      .disabled(reason: "Restarting"),
    ]
  )
  .selectable()
  .selected("billing")
  .empty("No hosts yet")
}

private func emptyFixture() -> TableControl {
  TableControl(
    columns: [TableControlColumn("name", head: "Service", grow: 1)],
    rows: []
  )
  .empty("No services match that search")
}

private func bulkFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn(
        "name", head: "Service", priority: 9, grow: 1, monospaced: true, sortable: true
      ),
      TableControlColumn("status", head: "Status", priority: 5, sortable: true),
      TableControlColumn(
        "age", head: "Updated", alignment: .trailing, priority: 7, monospaced: true,
        sortable: true
      ),
    ],
    rows: [
      TableControlRow(
        "billing",
        cells: [
          "name": "billing",
          "status": .text("live", dot: .success),
          "age": "4m 12s",
        ]
      ),
      TableControlRow(
        "web",
        cells: [
          "name": "web",
          "status": .text("degraded", dot: .warning),
          "age": "18m",
        ]
      ),
      TableControlRow(
        "api",
        cells: [
          "name": "api",
          "status": .text("live", dot: .success),
          "age": "1h 2m",
        ]
      ),
      TableControlRow(
        "worker",
        cells: [
          "name": "worker",
          "status": .text("down", dot: .error),
          "age": "3d",
        ]
      )
      .disabled(reason: "locked by a rollout"),
    ]
  )
  .multi()
  .picked(["billing", "web"])
  .sort(TableControlSort("name", .descending))
  .bar([
    TableControlButton("Restart", action: "restart", icon: .repeat),
    TableControlButton("Delete", action: "delete", role: .destructive)
      .help("Delete the picked services"),
    TableControlButton("Hold", action: "hold", style: .plain).disabled(),
  ])
  .hint([
    tagged("Space", .key), TextSpan(" picks, "), tagged("cmd+a", .key), TextSpan(" all"),
  ])
}

private func barFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn(
        "branch", head: "Branch", truncation: .head, priority: 9, grow: 1,
        monospaced: true
      ),
      TableControlColumn("status", head: "Status", priority: 5),
      TableControlColumn(
        "age", head: "Updated", alignment: .trailing, priority: 7, monospaced: true,
        sortable: true
      ),
    ],
    rows: [
      TableControlRow(
        "main",
        cells: [
          "branch": "main",
          "status": .text("protected", icon: .lock, tone: .muted),
          "age": "2d",
        ]
      )
      .disabled(),
      TableControlRow(
        "feature-photo-resize-for-large-galleries",
        cells: [
          "branch": "feature/photo-resize-for-large-galleries",
          "status": .text("ahead 3", dot: .info),
          "age": "12m",
        ]
      ),
      TableControlRow(
        "fix-price-rounding",
        cells: [
          "branch": "fix/price-rounding",
          "status": .text("merged", dot: .success),
          "age": "1h",
        ]
      ),
      TableControlRow(
        "chore-bump-deps",
        cells: [
          "branch": "chore/bump-deps",
          "status": .text("behind 1", dot: .warning),
          "age": "3h",
        ]
      ),
    ]
  )
  .multi()
  .picked(["chore-bump-deps"])
  .sort(TableControlSort("age", .descending))
  .hint([tagged("Enter", .key), TextSpan(" opens the chosen row")])
  .bar([
    TableControlButton("Merge", action: "merge", icon: .merge),
    TableControlButton("Delete", action: "delete", role: .destructive).keyboardShortcut(
      "delete"),
    TableControlButton("Rebase", action: "rebase", style: .plain).disabled()
      .help("Nothing to rebase"),
  ])
}

private func previewSelectableFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn(
        "name", head: "Service", truncation: .middle, priority: 9, grow: 1),
      TableControlColumn("state", head: "State", priority: 6),
      TableControlColumn(
        "p95", head: "p95", alignment: .trailing, priority: 7, monospaced: true),
      TableControlColumn("trend", head: "Latency", priority: 1),
      TableControlColumn("act", alignment: .trailing, priority: 8),
    ],
    rows: [
      TableControlRow(
        "booking-api",
        cells: [
          "name": .text("booking-api", dot: .success),
          "state": .badge("live", tone: .success),
          "p95": "182 ms",
          "trend": .spark([4, 5, 3, 6, 4], tone: .success),
        ],
        menu: ["logs", "restart"]
      ),
      TableControlRow(
        "billing",
        cells: [
          "name": .text("billing", dot: .pending),
          "state": .badge("waiting", tone: .pending),
          "p95": "96 ms",
          "trend": .spark([2, 3, 4, 7]),
          "act": .button(
            TableControlButton("Promote", action: "promote").keyboardShortcut("p")),
        ]
      ),
      TableControlRow(
        "worker",
        cells: [
          "name": .text("worker", dot: .error),
          "state": .badge("down", tone: .error),
        ]
      )
      .disabled(reason: "Restarting"),
    ]
  )
  .selectable()
  .selected("billing")
  .empty("No hosts yet")
}

private func previewMultiFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn(
        "name", head: "Service", grow: 1, monospaced: true, sortable: true),
      TableControlColumn("status", head: "Status", sortable: true),
      TableControlColumn(
        "age", head: "Updated", alignment: .trailing, monospaced: true, sortable: true
      ),
    ],
    rows: [
      TableControlRow(
        "web",
        cells: [
          "name": "web", "status": .text("degraded", dot: .warning), "age": "18m",
        ]
      ),
      TableControlRow(
        "billing",
        cells: ["name": "billing", "status": .text("live", dot: .success), "age": "4m"]
      ),
      TableControlRow(
        "api",
        cells: ["name": "api", "status": .text("live", dot: .success), "age": "1h"]
      ),
    ]
  )
  .multi()
  .picked(["billing", "web"])
  .sort(TableControlSort("name", .descending))
  .bar([
    TableControlButton("Restart", action: "restart", icon: .repeat),
    TableControlButton("Delete", action: "delete", role: .destructive),
  ])
  .hint([tagged("Space", .key), TextSpan(" picks")])
}

private func previewHotkeysFixture() -> TableControl {
  TableControl(
    columns: [
      TableControlColumn("keys", head: "Key"),
      TableControlColumn("action", head: "Action", grow: 1),
    ],
    rows: [
      TableControlRow(
        "0",
        cells: [
          "keys": [
            tagged("alt+left", .key), tagged(" ", .dim), tagged("alt+right", .key),
          ],
          "action": "Move by word",
        ]
      ),
      TableControlRow(
        "1",
        cells: [
          "keys": [tagged("enter", .key)],
          "action": "Send message",
        ]
      ),
    ]
  )

}

/// A press of the left button at a cell, and its release.
private func tap(column: Int, row: Int) -> [InputEvent] {
  let position = TerminalPosition(column: column, row: row)
  return [
    .mouse(MouseEvent(kind: .press(.left), position: position)),
    .mouse(MouseEvent(kind: .release(.left), position: position)),
  ]
}

/// A press of the left button at a cell.
private func pressing(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .press(.left), position: TerminalPosition(column: column, row: row)))
}

/// A release of the left button at a cell.
private func releasing(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .release(.left), position: TerminalPosition(column: column, row: row)))
}

/// What the program heard from the table `make` builds under `activation`, after each
/// group of `steps`. Every event of a group comes at the same moment, so presses on one
/// cell in a group make one click; groups are too far apart to continue one.
@MainActor
private func heard(
  _ make: @escaping @MainActor () -> TableControl, under activation: RowActivation,
  rows: Int = 10, insertsOnSelect: Bool = false, _ steps: [InputEvent]...
) -> [[String]] {
  let app = TableApp(make)
  app.insertsOnSelect = insertsOnSelect
  let graph = ViewGraph(
    root: { app.body.rowActivates(on: activation).environment(\.charset, .unicode) },
    size: TerminalSize(columns: 80, rows: rows))
  graph.layoutIfNeeded()
  var heard: [[String]] = []
  for (index, step) in steps.enumerated() {
    let before = app.log.count
    for event in step {
      Step.run(
        app, graph: graph, event: event, time: .seconds(index * 10),
        isolation: MainActor.shared)
    }
    heard.append(Array(app.log[before...]))
  }
  return heard
}

/// `pickFixture` with `legacy`'s `Promote` button disabled.
private func disabledButtonFixture() -> TableControl {
  var table = pickFixture()
  table.rows[2] = TableControlRow(
    "legacy",
    cells: [
      "name": "legacy",
      "act": .button(TableControlButton("Promote", action: "promote").disabled()),
    ])
  return table
}

extension TableKindTests {
  // `▐Promote  p▌` of `billing` is on row 3 and `▐Promote▌` of `legacy` on row 4, both over
  // column 74; the bar's `▐↻ Restart▌`, `▐Delete▌` and `Clear` hold columns 42, 54 and 71 of
  // the row 7 in a frame of 8.

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func
    `a button in a row acts on its release alone, and its row is neither chosen nor activated`(
      activation: RowActivation
    )
  {
    let log = heard(
      pickFixture, under: activation, [pressing(column: 74, row: 4)],
      [releasing(column: 74, row: 4)])

    #expect(log == [[], ["action promote legacy"]])
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func `a press on a button in a row let go elsewhere in the table does nothing`(
    activation: RowActivation
  ) {
    let log = heard(
      pickFixture, under: activation,
      // On the same act of another row, on the button's own row, and on the header.
      [pressing(column: 74, row: 4), releasing(column: 74, row: 3)],
      [pressing(column: 74, row: 4), releasing(column: 12, row: 4)],
      [pressing(column: 74, row: 4), releasing(column: 12, row: 0)])

    #expect(log == [[], [], []])
  }

  @Test
  func `a press on a row let go on its button chooses the row and runs no button`() {
    let log = heard(
      pickFixture, under: .firstPress,
      [pressing(column: 12, row: 4), releasing(column: 74, row: 4)])

    #expect(log == [["select legacy"]])
  }

  @Test
  func
    `a button in a row that is disabled or does something else by the release runs nothing`()
  {
    for button in [
      TableControlButton("Promote", action: "promote").disabled(),
      TableControlButton("Promote", action: "delete"),
    ] {
      var table = pickFixture()
      let app = TableApp { table }
      let graph = makeGraph(for: app)

      Step.run(
        app, graph: graph, event: pressing(column: 74, row: 4),
        isolation: MainActor.shared)
      table.rows[2] = TableControlRow(
        "legacy", cells: ["name": "legacy", "act": .button(button)])
      graph.update()
      Step.run(
        app, graph: graph, event: releasing(column: 74, row: 4),
        isolation: MainActor.shared)

      #expect(app.log.isEmpty)
    }
  }

  @Test
  func `the bar's buttons and Clear act on their release and not on another's`() {
    let log = heard(
      bulkFixture, under: .secondPress, rows: 8, [pressing(column: 54, row: 7)],
      [releasing(column: 54, row: 7)],
      [pressing(column: 54, row: 7), releasing(column: 42, row: 7)],
      [pressing(column: 54, row: 7), releasing(column: 71, row: 7)],
      [pressing(column: 71, row: 7), releasing(column: 54, row: 7)],
      [pressing(column: 71, row: 7)], [releasing(column: 71, row: 7)])

    #expect(log == [[], ["action delete billing,web"], [], [], [], [], ["change "]])
  }

  // `pickFixture` selects `billing`; `booking-api`, `billing`, `legacy` and the disabled
  // `worker` sit on rows 2 to 5 of a table 80 columns wide.

  @Test
  func `a press on a row of a selectable table reports select only when the row changes`()
  {
    let log = heard(
      pickFixture, under: .secondPress, tap(column: 12, row: 3), tap(column: 12, row: 4),
      tap(column: 12, row: 4))

    #expect(log == [[], ["select legacy"], []])
  }

  @Test
  func
    `under firstPress a press chooses a row and its release activates it, select before activate`()
  {
    let log = heard(
      pickFixture, under: .firstPress, [pressing(column: 12, row: 4)],
      [releasing(column: 12, row: 4)])

    #expect(log == [["select legacy"], ["activate legacy"]])
  }

  @Test
  func
    `under firstPress a double press on a row that shows a card over it opens it once`()
  {
    let app = TableApp(pickFixture)
    let probe = PressProbe()
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          app.body.rowActivates(on: .firstPress).environment(\.charset, .unicode)
          probe.view(from: 4, when: app.log.contains("activate legacy"))
        }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    doublePress(app, in: graph, column: 12, row: 4)

    #expect(app.log == ["select legacy", "activate legacy"])
    #expect(probe.heard == 0)
  }

  @Test
  func
    `under firstPress a release on another row activates nothing and leaves the pressed row chosen`()
  {
    let app = TableApp(pickFixture)
    let graph = ViewGraph(
      root: { app.body.rowActivates(on: .firstPress).environment(\.charset, .unicode) },
      size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()
    for event in [pressing(column: 12, row: 4), releasing(column: 12, row: 2)] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    #expect(app.log == ["select legacy"])
    #expect(app.selected == "legacy")
  }

  @Test
  func `under firstPress a double press activates once`() {
    let log = heard(
      pickFixture, under: .firstPress, tap(column: 12, row: 4) + tap(column: 12, row: 4))

    #expect(log == [["select legacy", "activate legacy"]])
  }

  @Test
  func `under secondPress a press on the chosen row activates nothing`() {
    let log = heard(pickFixture, under: .secondPress, tap(column: 12, row: 3))

    #expect(log == [[]])
  }

  @Test
  func `under secondPress a triple press activates once`() {
    let log = heard(
      pickFixture, under: .secondPress,
      tap(column: 12, row: 4) + tap(column: 12, row: 4) + tap(column: 12, row: 4))

    #expect(log == [["select legacy", "activate legacy"]])
  }

  @Test
  func
    `under firstPress a release after the wheel brought another row under it activates nothing`()
  {
    // `pagedFixture` overflows ten rows; `r03` sits on row 4.
    let log = heard(
      { pagedFixture() }, under: .firstPress,
      [
        pressing(column: 12, row: 4),
        .mouse(
          MouseEvent(kind: .scroll(.down), position: TerminalPosition(column: 12, row: 4))
        ),
        releasing(column: 12, row: 4),
      ])

    #expect(log == [["select r03"]])
  }

  @Test
  func
    `under firstPress a release after the press's onSelect added a row above activates nothing`()
  {
    let log = heard(
      pickFixture, under: .firstPress, insertsOnSelect: true,
      [pressing(column: 12, row: 4), releasing(column: 12, row: 4)])

    #expect(log == [["select legacy"]])
  }

  @Test
  func
    `under firstPress a table both selectable and multi picks the row and activates nothing`()
  {
    // `bulkFixture` picks `billing` and `web`; `api` sits on row 4.
    let log = heard(
      { bulkFixture().selectable() }, under: .firstPress, tap(column: 12, row: 4))

    #expect(log == [["change billing,web,api", "select api"]])
  }

  @Test
  func `a described activate on a row not selected selects it, then activates it`() throws
  {
    let app = TableApp(pickFixture)
    let graph = ViewGraph(
      root: { app.body.environment(\.charset, .unicode) },
      size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    try Step.deliver(
      TableEvent.activate("legacy").described, to: tableNode(graph).identity,
      graph: graph, isolation: MainActor.shared)

    #expect(app.log == ["select legacy", "activate legacy"])
  }

  @Test
  func `under firstPress a press on a multi table picks the row and activates nothing`() {
    // `bulkFixture` picks `billing` and `web`; `api` sits on row 4.
    let log = heard(bulkFixture, under: .firstPress, tap(column: 12, row: 4))

    #expect(log == [["change billing,web,api"]])
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func
    `a press on a button cell, a bar button, Clear or a head never activates under either value`(
      activation: RowActivation
    )
  {
    // Each target pressed twice as one click: `billing`'s `Promote` button, the head,
    // `legacy`'s disabled `Promote`.
    let picked = heard(
      pickFixture, under: activation, tap(column: 72, row: 3) + tap(column: 72, row: 3),
      tap(column: 12, row: 0) + tap(column: 12, row: 0))
    let disabled = heard(
      disabledButtonFixture, under: activation,
      tap(column: 72, row: 4) + tap(column: 72, row: 4))
    // `Restart` and `Clear` on the bar's row, which `Clear` takes away, and the sortable
    // `Service` head.
    let bulk = heard(
      bulkFixture, under: activation, rows: 8,
      tap(column: 42, row: 7) + tap(column: 42, row: 7),
      tap(column: 71, row: 7) + tap(column: 71, row: 7),
      tap(column: 12, row: 0) + tap(column: 12, row: 0))

    #expect(
      picked == [["action promote billing", "action promote billing"], []])
    #expect(disabled == [[]])
    #expect(
      bulk == [
        ["action restart billing,web", "action restart billing,web"],
        ["change "],
        ["sort name ascending", "sort name descending"],
      ])
  }

  @Test
  func `a press on a disabled button is the table's and reaches no view around it`()
    throws
  {
    let app = UnreadTableApp(disabledButtonFixture())
    let graph = ViewGraph(
      root: { app.body.environment(\.charset, .unicode) },
      size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    // `legacy`'s disabled `Promote` sits at column 72 of row 4.
    let pressed = Step.run(
      app, graph: graph, event: pressing(column: 72, row: 4), isolation: MainActor.shared)
    let table = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "table" })
    let event = graph.pressEvent(
      at: TerminalPosition(column: 72, row: 4), to: table.identity)

    #expect(pressed == .handled)
    #expect(app.applied.isEmpty)
    // The name the presses-have-keys check passes over, as it does a menu's own press.
    #expect(event?.name == "consume")
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func
    `a press on a disabled row or the scroll mark's column activates nothing under either value`(
      activation: RowActivation
    )
  {
    let worker = heard(
      pickFixture, under: activation, tap(column: 12, row: 5) + tap(column: 12, row: 5))
    // `pagedFixture` overflows ten rows, so column 79 holds its scroll mark; `r03` sits on
    // row 4.
    let mark = heard(
      { pagedFixture() }, under: activation,
      tap(column: 79, row: 4) + tap(column: 79, row: 4))

    #expect(worker == [[]])
    #expect(mark == [[]])
  }
}

@MainActor
@Test(arguments: ["\n", "\u{2028}"])
func `a badge in a row draws a line end as a blank`(end: String) {
  let drawn = drawnText(
    TableControl(
      columns: [TableControlColumn("state", head: "State", grow: 1)],
      rows: [
        TableControlRow("api", cells: ["state": .badge("Gull\(end)Quay", tone: .success)])
      ]),
    columns: 24, rows: 4)

  #expect(drawn.contains("Gull Quay"))
}
