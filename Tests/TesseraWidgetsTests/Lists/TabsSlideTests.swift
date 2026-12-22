import TesseraCore
import TesseraHarness
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The deploy dashboard's tabs, 12, 9, 10 and 8 cells with their blanks: 39 in all.
private let dashboardTabs = [
  TabsItem(
    Spans([TextSpan("Deploys "), TextSpan("48", tokens: [.muted])]), id: "deploys"),
  TabsItem(Spans([TextSpan("Pods "), TextSpan("12", tokens: [.muted])]), id: "pods"),
  TabsItem("Activity", id: "activity"),
  TabsItem("Config", id: "config"),
]

/// How a strip looks: its variant, its mark, and the characters it is drawn with.
private struct StripLook: CustomTestStringConvertible, Sendable {
  static let all = [
    Self(name: "underline", variant: .underline),
    Self(name: "underline ASCII", variant: .underline, isASCII: true),
    Self(name: "chip", variant: .underline, mark: .solidChip),
    Self(name: "segmented", variant: .segmented, caps: ("▐", "▌")),
    Self(name: "segmented ASCII", variant: .segmented, isASCII: true, caps: ("[", "]")),
  ]

  var name: String
  var variant: TabsVariant
  var mark = TabsMarkLook.hairline
  var isASCII = false
  /// The cells at the two ends of the active tab.
  var caps: (Character, Character) = (" ", " ")

  var testDescription: String { name }
  var charset: Charset { isASCII ? .ascii : .unicode }
  var chevrons: (String, String) { isASCII ? ("< ", " >") : ("‹ ", " ›") }
  var cutMark: Character { isASCII ? "~" : "…" }
}

/// A cell of a strip's first row: what it shows, and the tab a press on it picks.
private struct StripCell: Equatable {
  var character: Character
  var picks: Int?
}

/// The first row of a strip of one-cell-a-character `labels`, worked out from the rule
/// alone: every run of neighbours is tried, not only the ones a strip would grow.
private func expectedCells(
  _ labels: [String], active: Int?, columns: Int, look: StripLook
) -> [StripCell] {
  let count = labels.count
  let held = active ?? 0
  func cost(_ run: ClosedRange<Int>) -> Int {
    run.reduce(0) { $0 + labels[$1].count + 2 }
      + (run.lowerBound > 0 ? 2 : 0) + (run.upperBound < count - 1 ? 2 : 0)
  }
  let fitting = (0..<count).flatMap { first in (first..<count).map { first...$0 } }
    .filter { $0.contains(held) && cost($0) <= columns }
  let run =
    fitting.filter { $0.lowerBound == 0 }.max { $0.upperBound < $1.upperBound }
    ?? fitting.filter { $0.upperBound == held }.min { $0.lowerBound < $1.lowerBound }
    ?? held...held

  let isCutBefore = run.lowerBound > 0
  let isCutAfter = run.upperBound < count - 1
  let room = max(columns - (isCutBefore ? 2 : 0) - (isCutAfter ? 2 : 0), 0)
  var cells: [StripCell] = []
  if isCutBefore {
    cells += look.chevrons.0.map { StripCell(character: $0, picks: run.lowerBound - 1) }
  }
  for index in run {
    let width = min(labels[index].count + 2, room)
    var label = labels[index]
    if label.count > width - 2 {
      label =
        width > 2
        ? String(label.prefix(width - 3)) + String(look.cutMark) : ""
    }
    let ends: (Character, Character) = index == active ? look.caps : (" ", " ")
    let drawn = String(ends.0) + label + String(ends.1)
    cells += drawn.prefix(width).map { StripCell(character: $0, picks: index) }
  }
  if isCutAfter {
    cells += look.chevrons.1.map { StripCell(character: $0, picks: run.upperBound + 1) }
  }
  let blank = StripCell(character: " ", picks: nil)
  return Array(
    (cells + Array(repeating: blank, count: max(columns - cells.count, 0)))
      .prefix(columns))
}

/// The strips the fit is checked over: one to six tabs, each strip with the counts on other
/// tabs than the one before.
private let generatedLabels: [[String]] = {
  let names = ["Deploys", "Pods", "Activity", "C", "Environment", "Logs"]
  let badges = ["", " 4", " 1024"]
  return (1...names.count).map { count in
    (0..<count).map { names[$0] + badges[($0 + count) % badges.count] }
  }
}()

/// `label` as a tab's label, the count after its blank muted.
private func item(_ label: String) -> TabsItem {
  let words = label.split(separator: " ", maxSplits: 1).map(String.init)
  guard words.count == 2 else {
    return TabsItem(Spans([TextSpan(label)]), id: label)
  }
  return TabsItem(
    Spans([TextSpan(words[0] + " "), TextSpan(words[1], tokens: [.muted])]), id: label)
}

/// A strip the program drives: it owns the tabs and the active one.
@MainActor
private final class StripApp: @MainActor Application {
  var items: [TabsItem]
  var selection: String?
  var picked: [String] = []
  let look: StripLook

  var body: some View {
    var looks = KindLooks()
    looks.tabsMark = look.mark
    return Tabs(items, selection: selection)
      .variant(look.variant)
      .onSelect { [self] id in
        picked.append(id)
        selection = id
      }
      .environment(\.kindLooks, looks)
      .environment(\.charset, look.charset)
  }

  init(
    _ items: [TabsItem] = dashboardTabs, selection: String? = "deploys",
    look: StripLook = StripLook.all[0]
  ) {
    self.items = items
    self.selection = selection
    self.look = look
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func makeGraph(for app: StripApp, columns: Int) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: 4))
  graph.layoutIfNeeded()
  return graph
}

/// The rows `graph` draws, `columns` wide, one character a cell.
@MainActor
private func rows(of graph: ViewGraph, columns: Int) -> [[Character]] {
  let size = TerminalSize(columns: columns, rows: 4)
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    (0..<columns).map { column in
      if case .grapheme(let text) = buffer[row, column].content {
        return text.first ?? " "
      }
      return " "
    }
  }
}

/// The strip's first row, `columns` wide, without the blanks at its end.
@MainActor
private func strip(_ graph: ViewGraph, columns: Int) -> String {
  let row = rows(of: graph, columns: columns)[0]
  return String(row.reversed().drop { $0 == " " }.reversed())
}

@MainActor
private func send(_ event: InputEvent, to app: StripApp, in graph: ViewGraph) {
  Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
}

@MainActor
@Suite
struct `Tabs that slide` {
  // MARK: The fit

  @Test(arguments: StripLook.all)
  private func `at every width a strip shows and names as parts what the rule says`(
    look: StripLook
  ) {
    for labels in generatedLabels {
      let items = labels.map(item)
      for active in [nil] + labels.indices.map(Optional.some) {
        let selection = active.map { labels[$0] }
        let app = StripApp(items, selection: selection, look: look)
        let tabs = Tabs(items, selection: selection).variant(look.variant)
        let graph = makeGraph(for: app, columns: 80)
        for columns in 1...80 {
          graph.resize(to: TerminalSize(columns: columns, rows: 4))
          graph.layoutIfNeeded()
          let expected = expectedCells(
            labels, active: active, columns: columns, look: look)
          let drawn = rows(of: graph, columns: columns)[0]
          var picks = [Int?](repeating: nil, count: columns)
          for part in tabs.describedParts(
            in: TerminalSize(columns: columns, rows: 2), charset: look.charset)
          {
            guard case .string(let id)? = part.props["id"] else {
              continue
            }
            let first = part.rect.origin.column
            for column in first..<first + part.rect.size.columns {
              picks[column] = labels.firstIndex(of: id)
            }
          }
          guard drawn == expected.map(\.character), picks == expected.map(\.picks) else {
            Issue.record(
              """
              \(labels), active \(active.map(String.init) ?? "none"), \(columns) columns
              expected "\(String(expected.map(\.character)))" \(expected.map(\.picks))
              actual   "\(String(drawn))" \(picks)
              """)
            return
          }
        }
      }
    }
  }

  @Test
  func `a press on any cell of the strip picks the tab the rule gives the cell`() {
    let labels = generatedLabels[3]
    let items = labels.map(item)
    let look = StripLook.all[0]
    for active in [nil] + labels.indices.map(Optional.some) {
      let tabs = Tabs(items, selection: active.map { labels[$0] })
      for columns in 1...45 {
        let picks = (0..<columns).map { column -> Int? in
          let press = PointerEvent(
            kind: .press(.left), position: TerminalPosition(column: column, row: 0),
            size: TerminalSize(columns: columns, rows: 2), charset: look.charset)
          guard case .string(let id)? = tabs.describedEvent(for: press)?.value else {
            return nil
          }
          return labels.firstIndex(of: id)
        }
        let expected = expectedCells(labels, active: active, columns: columns, look: look)
        #expect(picks == expected.map(\.picks), "\(columns) columns")
      }
    }
  }

  @Test
  func `a part covers the cells its tab or chevron draws and names the tab it picks`() {
    let tabs = Tabs(dashboardTabs, selection: "activity")
    let parts = tabs.describedParts(
      in: TerminalSize(columns: 26, rows: 2), charset: .unicode)

    #expect(parts.map(\.role) == ["tabArrow", "tab", "tab", "tabArrow"])
    #expect(parts.map(\.label) == ["previous", "Pods 12", "Activity", "next"])
    #expect(parts.map(\.rect.origin.column) == [0, 2, 11, 21])
    #expect(parts.map(\.rect.size.columns) == [2, 9, 10, 2])
    #expect(
      parts.map { $0.props["id"] } == [
        .string("deploys"), .string("pods"), .string("activity"), .string("config"),
      ])
  }

  @Test
  func `a strip never measures wider than its offer`() async throws {
    for look in StripLook.all {
      for columns in [1, 3, 4, 5, 14, 34] {
        var registry = ApplicationRegistry()
        registry.register("strip", viewports: [.desktop]) {
          StripApp(selection: "pods", look: look)
        }
        try await registry.withHeadlessHost(
          "strip", at: .custom(TerminalSize(columns: columns, rows: 2))
        ) { host in
          let found = Checker.run(
            [.frameInsideClip, .measuredWithinProposal], on: host.projection)
          #expect(found.isEmpty, "\(look.name) \(columns): \(found.map(\.text))")
        }
      }
    }
  }

  @Test
  func `a wide character that does not fit whole before the cut mark is left out`() {
    let app = StripApp(
      [TabsItem("日本語", id: "a"), TabsItem("Logs", id: "b")], selection: "a")
    let graph = makeGraph(for: app, columns: 8)

    // Four cells for the label: a character of two, a cell the next does not fit, the mark.
    #expect(strip(graph, columns: 8).filter { $0 != " " } == "日…›")
    #expect(rows(of: graph, columns: 8)[0][7] == "›")
  }

  // MARK: The page's wireframes

  /// Checks that `tabs` draws `wireframe` cell for cell.
  private func pin(
    _ wireframe: Wireframe, columns: Int, profile: TerminalProfile = listProbe,
    _ tabs: @escaping @MainActor () -> Tabs
  ) async throws {
    let screen = try await listScreen(
      of: { ListViewApp(tabs) }, columns: columns, rows: wireframe.rowCount,
      profile: profile)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `a narrow strip at its start is the page's wireframe`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/tabs.md", "narrow-34"), columns: 34
    ) { Tabs(dashboardTabs, selection: "deploys") }
  }

  @Test
  func `a narrow strip at its end is the page's wireframe`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/tabs.md", "narrow-step-3-34"), columns: 34
    ) { Tabs(dashboardTabs, selection: "config") }
  }

  @Test
  func `a narrow strip cut on both sides is the page's wireframe`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/tabs.md", "narrow-26"), columns: 26
    ) { Tabs(dashboardTabs, selection: "activity") }
  }

  @Test
  func `a strip too narrow for its active tab is the page's wireframe`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/tabs.md", "narrow-12"), columns: 12
    ) { Tabs(dashboardTabs, selection: "activity") }
  }

  @Test
  func `a narrow segmented strip is the page's wireframe`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/tabs.md", "narrow-segmented-26"), columns: 26
    ) { Tabs(dashboardTabs, selection: "activity").variant(.segmented) }
  }

  @Test
  func `a narrow strip in ASCII is the page's wireframe`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/tabs.md", "narrow-ascii-26"), columns: 26,
      profile: listProbeASCII
    ) { Tabs(dashboardTabs, selection: "activity") }
  }

  // MARK: The chevrons

  @Test
  func `without colour the chevrons stand beside a tab that keeps its mark`()
    async throws
  {
    let underline = try await listScreen(
      of: { StripApp(selection: "activity") }, columns: 26, rows: 2,
      profile: listNoColour)
    let segmented = try await listScreen(
      of: { StripApp(selection: "activity", look: StripLook.all[3]) }, columns: 26,
      rows: 1, profile: listNoColour)

    #expect(underline.textRows[0].hasPrefix("‹  Pods 12  Activity  ›"))
    #expect(underline.textRows[1].contains("━━━━━━━━━━"))
    #expect(segmented.textRows[0].hasPrefix("‹  Pods 12 ▐Activity▌ ›"))
  }

  // MARK: Pointer and keys

  @Test
  func `a press on a chevron picks the nearest tab cut on its side`() {
    let app = StripApp(selection: "deploys")
    let graph = makeGraph(for: app, columns: 34)
    #expect(strip(graph, columns: 34) == " Deploys 48  Pods 12  Activity  ›")

    send(listClick(column: 32, row: 0), to: app, in: graph)
    #expect(app.picked == ["config"])
    #expect(strip(graph, columns: 34) == "‹  Pods 12  Activity  Config")

    send(listClick(column: 0, row: 0), to: app, in: graph)
    #expect(app.picked == ["config", "deploys"])
    #expect(strip(graph, columns: 34) == " Deploys 48  Pods 12  Activity  ›")
  }

  @Test
  func `the next key steps from the first tab to the last and round, and back`() {
    let app = StripApp(selection: "deploys")
    let graph = makeGraph(for: app, columns: 20)
    var shown = [strip(graph, columns: 20)]
    for _ in 0..<4 {
      send(listKey("]"), to: app, in: graph)
      shown.append(strip(graph, columns: 20))
    }
    send(listKey("["), to: app, in: graph)

    #expect(app.picked == ["pods", "activity", "config", "deploys", "config"])
    #expect(
      shown == [
        " Deploys 48  ›", "‹  Pods 12  ›", "‹  Activity  ›", "‹  Activity  Config",
        " Deploys 48  ›",
      ])
  }

  @Test
  func `a chevron of a segmented strip, which has no keys, reaches every tab`() {
    let app = StripApp(selection: "deploys", look: StripLook.all[3])
    let graph = makeGraph(for: app, columns: 14)
    for _ in 0..<3 {
      let row = rows(of: graph, columns: 14)[0]
      let chevron = row.lastIndex(of: "›") ?? 0
      send(listClick(column: chevron, row: 0), to: app, in: graph)
    }

    #expect(app.picked == ["pods", "activity", "config"])
  }

  // MARK: Changes under a strip

  @Test
  func `a resize fits the strip again and brings nothing back from the last width`() {
    let app = StripApp(selection: "activity")
    let graph = makeGraph(for: app, columns: 40)
    let shown = [40, 34, 26, 34, 40].map { columns in
      graph.resize(to: TerminalSize(columns: columns, rows: 4))
      graph.layoutIfNeeded()
      return strip(graph, columns: columns)
    }

    #expect(
      shown == [
        " Deploys 48  Pods 12  Activity  Config", " Deploys 48  Pods 12  Activity  ›",
        "‹  Pods 12  Activity  ›", " Deploys 48  Pods 12  Activity  ›",
        " Deploys 48  Pods 12  Activity  Config",
      ])
  }

  @Test
  func `tabs the program adds and removes come and go beside the active one`() {
    let app = StripApp(Array(dashboardTabs.prefix(3)), selection: "activity")
    let graph = makeGraph(for: app, columns: 31)
    var shown = [strip(graph, columns: 31)]
    func change(_ items: [TabsItem]) {
      app.items = items
      graph.update()
      graph.layoutIfNeeded()
      shown.append(strip(graph, columns: 31))
    }
    change(dashboardTabs)
    change(Array(dashboardTabs.dropFirst()))
    app.selection = nil
    change(dashboardTabs)

    #expect(
      shown == [
        " Deploys 48  Pods 12  Activity", "‹  Pods 12  Activity  ›",
        " Pods 12  Activity  Config", " Deploys 48  Pods 12  ›",
      ])
  }
}
