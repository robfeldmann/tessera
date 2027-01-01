import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The Nerd Font codepoint of the check icon, a listed icon an `icon` span can name.
private let checkIcon = "\u{F00C}"

/// A pod's name led by a toned check icon span, then a space, as a program writes a status
/// before a name.
private let podLabel = Spans([
  TextSpan(checkIcon, tokens: [.success, .icon]), TextSpan(" checkout-7d9f-8mzp"),
])

/// The same label with the icon span and the gap blank apart.
private let podLabelBare = Spans([
  TextSpan(checkIcon, tokens: [.success, .icon]), TextSpan("checkout-7d9f-8mzp"),
])

/// A label that is only an icon.
private let iconOnly = Spans([TextSpan(checkIcon, tokens: [.success, .icon])])

private let size = TerminalSize(columns: 60, rows: 6)

/// The `role label` of each part of `view`.
private func partNames<View: DescribedView>(of view: View) -> [String] {
  view.describedParts(in: size, charset: .unicode).map { "\($0.role) \($0.label)" }
}

@MainActor
@Suite
struct IconSpanLabelTests {
  @Test
  func `a tree row led by an icon span is named by its text alone`() {
    let tree = TreeControl([
      TreeNode(podLabel, id: "pod"), TreeNode(podLabelBare, id: "bare"),
    ])
    #expect(
      partNames(of: tree) == [
        "treeRow checkout-7d9f-8mzp", "treeRow checkout-7d9f-8mzp",
      ])
  }

  @Test
  func `a parent tree row led by an icon span names its fold by its text alone`() {
    let tree = TreeControl([
      TreeNode(podLabel, id: "pod", children: [TreeNode("container", id: "c")])
    ])
    #expect(
      partNames(of: tree) == [
        "treeRow checkout-7d9f-8mzp", "treeFold checkout-7d9f-8mzp",
      ])
  }

  @Test
  func `a tab led by an icon span is named by its text alone`() {
    let tabs = tabBarControl(
      [TabBarItem(podLabel, value: "pod"), TabBarItem("Logs", value: "logs")],
      selection: "pod")
    #expect(partNames(of: tabs) == ["tab checkout-7d9f-8mzp", "tab Logs"])
  }

  @Test
  func `tabs that hold only an icon are named by their ids`() {
    let tabs = tabBarControl(
      [TabBarItem(iconOnly, value: "ok"), TabBarItem(iconOnly, value: "bad")],
      selection: "ok")
    #expect(partNames(of: tabs) == ["tab ok", "tab bad"])
  }

  @Test
  func `a table head led by an icon span is named by its text alone`() {
    let table = TableControl(
      columns: [TableControlColumn("pod", head: podLabel, grow: 1)],
      rows: [TableControlRow("a", cells: ["pod": "a"])])
    #expect(partNames(of: table).contains("headerCell checkout-7d9f-8mzp"))
  }

  @Test
  func `a table head that holds only an icon is named by its column id`() {
    let table = TableControl(
      columns: [TableControlColumn("status", head: iconOnly, grow: 1)],
      rows: [TableControlRow("a", cells: ["status": "a"])])
    #expect(partNames(of: table).contains("headerCell status"))
  }

  @Test
  func `a tree row that holds only an icon is named by its id`() {
    let tree = TreeControl([TreeNode(iconOnly, id: "pod")])
    #expect(partNames(of: tree) == ["treeRow pod"])
  }

  @Test
  func `a list row led by an icon span is named by its text alone`() {
    #expect(Item(podLabel).viewDescription.label == "checkout-7d9f-8mzp")
    #expect(Item(podLabelBare).viewDescription.label == "checkout-7d9f-8mzp")
  }

  @Test
  func `a row or a card that holds only an icon has no name`() {
    #expect(Item(iconOnly).viewDescription.label == nil)
    #expect(Card(iconOnly) {}.viewDescription.label == nil)
  }

  @Test
  func `a card titled by an icon span is named by its text alone`() {
    #expect(Card(podLabel) {}.viewDescription.label == "checkout-7d9f-8mzp")
  }

  @Test(
    arguments: [
      (["checkout ", "#"], "checkout"),
      (["#", " checkout"], "checkout"),
      (["a ", "#", " b"], "a b"),
      (["a", "#", "b"], "ab"),
      (["a  ", "#", "  b"], "a b"),
      (["a ", "#", "b"], "a b"),
      (["a", "#", "#", "b"], "ab"),
      (["a", "#", " ", "b"], "a b"),
      (["a", "#", " b"], "a b"),
      (["a", "#", " ", " ", "b"], "a b"),
      (["#", " ", "b"], "b"),
      (["a", " ", "#"], "a"),
      ([" x  y ", "#"], "x  y"),
      (["#"], nil),
      (["#", "  "], nil),
    ] as [([String], String?)])
  func `the blanks around a left-out icon become one and the name is trimmed`(
    runs: [String], name: String?
  ) {
    let spans = runs.map {
      $0 == "#" ? TextSpan(checkIcon, tokens: [.icon]) : TextSpan($0)
    }
    #expect(Spans(spans).labelText == name)
  }

  @Test
  func `text that holds no icon span keeps every run and its spaces`() {
    let spans = Spans([
      TextSpan("pod "), TextSpan("7d9f", tokens: [.strong]), TextSpan(" ready"),
    ])
    #expect(Item(spans).viewDescription.label == "pod 7d9f ready")
    #expect(spans.labelText == "pod 7d9f ready")
  }
}

@MainActor
@Suite
struct MarkSpanTests {
  @Test
  func `a mark draws its ASCII form in an ASCII terminal and its content elsewhere`()
    async throws
  {
    let unicode = try await drawnRows(
      { MarkedList() }, glyphs: .unicode, columns: 14, rows: 2)
    let ascii = try await drawnRows(
      { MarkedList() }, glyphs: .ascii, columns: 14, rows: 2)
    #expect(unicode == ["  ✘ billing", "  ● search"])
    #expect(ascii == ["  x billing", "  * search"])
  }

  @Test(arguments: [Charset.ascii, .unicode, .nerdFont])
  func `a mark is no part of the name of a row, a tab or a table head`(charset: Charset) {
    let label = Spans([TextSpan("●", ascii: "*"), TextSpan(" booking-api")])
    let alone = Spans([TextSpan("●", ascii: "*")])
    #expect(Item(label).viewDescription.label == "booking-api")
    let tabs = tabBarControl(
      [TabBarItem(label, value: "api"), TabBarItem(alone, value: "up")], selection: "api")
    let table = TableControl(
      columns: [TableControlColumn("state", head: label, grow: 1)],
      rows: [TableControlRow("a", cells: ["state": "a"])])
    #expect(
      tabs.describedParts(in: size, charset: charset).map(\.label)
        == ["booking-api", "up"])
    #expect(
      table.describedParts(in: size, charset: charset).map(\.label).contains(
        "booking-api"))
    #expect(Item(alone).viewDescription.label == nil)
  }

  @Test
  func `a picker names a row without its mark, and by its id when it is all mark`()
    async throws
  {
    var registry = ApplicationRegistry()
    registry.register("show", viewports: [.desktop]) {
      ShowApp(
        SearchPanelControl(items: [
          SearchPanelRow(
            Spans([TextSpan("●", ascii: "*"), TextSpan(" booking-api")]), id: "api"),
          SearchPanelRow(Spans([TextSpan("●", ascii: "*")]), id: "worker"),
        ]))
    }
    let captured = Captured()
    try await registry.withHeadlessHost(
      "show", at: .custom(TerminalSize(columns: 80, rows: 20))
    ) { host in
      captured.rows = host.projection.parts.filter { $0.role == "pickerRow" }
        .compactMap(\.label)
    }
    #expect(captured.rows == ["booking-api", "worker"])
  }
}

/// Two rows of a list led by marks with an ASCII form.
private struct MarkedList: View {
  var body: some View {
    List {
      Item([TextSpan("✘", ascii: "x", tokens: [.error]), TextSpan(" billing")])
        .id("billing")
      Item([TextSpan("●", ascii: "*"), TextSpan(" search")])
        .id("search")
    }
  }
}

/// An application whose root is `content`.
@MainActor
private final class ShowApp<Content: View>: @MainActor Application {
  let content: Content

  var body: some View { content }

  init(_ content: Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

private final class Captured {
  var rows: [String] = []
  var styles: [String] = []
  var grid: [[(Character, String)]] = []
}

/// The text rows `content` draws at `columns` by `rows` in the glyph family `glyphs`.
@MainActor
private func drawnRows<Content: View>(
  _ content: @escaping @MainActor () -> Content, glyphs: TerminalGlyphs, columns: Int,
  rows: Int
) async throws -> [String] {
  var registry = ApplicationRegistry()
  registry.register("show", viewports: [.desktop]) { ShowApp(content()) }
  let captured = Captured()
  try await registry.withHeadlessHost(
    "show", at: .custom(TerminalSize(columns: columns, rows: rows)),
    terminal: TerminalProfile(colors: .none, glyphs: glyphs)
  ) { host in
    let grid = try host.screen.styledGridText()
    captured.rows =
      grid.split(separator: "\n", omittingEmptySubsequences: false)
      .drop { !$0.hasPrefix("── chars") }.dropFirst()
      .prefix { !$0.hasPrefix("── style") }.map(String.init)
  }
  return captured.rows
}

/// The chars and the style row of each row `content` draws at `columns` by `rows` in 16
/// colours, in the glyph family `glyphs`.
@MainActor
private func drawnGrid<Content: View>(
  _ content: @escaping @MainActor () -> Content, glyphs: TerminalGlyphs, columns: Int,
  rows: Int
) async throws -> (rows: [String], styles: [String]) {
  var registry = ApplicationRegistry()
  registry.register("show", viewports: [.desktop]) { ShowApp(content()) }
  let captured = Captured()
  try await registry.withHeadlessHost(
    "show", at: .custom(TerminalSize(columns: columns, rows: rows)),
    terminal: TerminalProfile(colors: .ansi16, glyphs: glyphs)
  ) { host in
    let grid = try host.screen.styledGridText()
    let lines = grid.split(separator: "\n", omittingEmptySubsequences: false)
    captured.rows =
      lines.drop { !$0.hasPrefix("── chars") }.dropFirst()
      .prefix { !$0.hasPrefix("── style") }.map(String.init)
    captured.styles =
      lines.drop { !$0.hasPrefix("── style") }.dropFirst()
      .prefix { !$0.hasPrefix("── legend") }.map(String.init)
  }
  return (captured.rows, captured.styles)
}

private func charset(of glyphs: TerminalGlyphs) -> Charset {
  switch glyphs {
  case .ascii: .ascii
  case .nerdFont: .nerdFont
  case .unicode: .unicode
  }
}

/// The codepoint that names `icon` in an `icon` span: its Nerd Font glyph's.
private func codepoint(of icon: IconName) -> Unicode.Scalar? {
  icon.glyph(in: .nerdFont).text.unicodeScalars.first {
    (0xE000...0xF8FF).contains($0.value)
  }
}

/// What an icon span of `scalar` draws in `charset`, without its gap, as the icon pages
/// say: the glyph of the listed icon whose codepoint it is; any other codepoint as written
/// under a Nerd Font and nothing in the other charsets.
private func drawnGlyph(_ scalar: Unicode.Scalar, in charset: Charset) -> String {
  if let name = IconName.listed.first(where: { codepoint(of: $0) == scalar }) {
    let glyph = name.glyph(in: charset)
    return glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text
  }
  return charset == .nerdFont ? String(scalar) : ""
}

private let namedIcons: [(IconName, Unicode.Scalar)] =
  (IconName.listed + IconName.unlisted)
  .compactMap { name in codepoint(of: name).map { (name, $0) } }

/// The surfaces that draw spans, as the rows each draws for the spans of one row each.
@MainActor
private func surfaces(
  of spans: [Spans], glyphs: TerminalGlyphs
) async throws -> [(name: String, rows: [String])] {
  let items = Array(spans.enumerated())
  let rows = spans.count
  return [
    (
      "text",
      try await drawnRows(
        {
          VStack(spacing: .none) {
            ForEach(items, id: \.offset) { Text(words: $0.element) }
          }
        }, glyphs: glyphs, columns: 40, rows: rows)
    ),
    (
      "tree",
      try await drawnRows(
        { TreeControl(items.map { TreeNode($0.element, id: String($0.offset)) }) },
        glyphs: glyphs, columns: 40, rows: rows)
    ),
    (
      "list",
      try await drawnRows(
        {
          VStack(spacing: .none) { ForEach(items, id: \.offset) { Item($0.element) } }
        }, glyphs: glyphs, columns: 40, rows: rows)
    ),
    (
      "table",
      Array(
        try await drawnRows(
          {
            TableControl(
              columns: [TableControlColumn("a", head: "A", grow: 1)],
              rows: items.map {
                TableControlRow(String($0.offset), cells: ["a": TableCell($0.element)])
              })
          }, glyphs: glyphs, columns: 40, rows: rows + 3
        ).dropFirst(2)
      )
    ),
  ]
}

@MainActor
@Suite
struct IconSpanDrawingTests {
  /// A toned icon span, then `next`, as a program writes a status before a name.
  private func iconThen(_ scalar: Unicode.Scalar, _ next: String) -> Spans {
    Spans([TextSpan(String(scalar), tokens: [.success, .icon]), TextSpan(next)])
  }

  @Test(arguments: TerminalGlyphs.allCases, ["x", " x"])
  func `an icon span draws the same in text, a tree row, a list row and a table cell`(
    glyphs: TerminalGlyphs, next: String
  ) async throws {
    let charset = charset(of: glyphs)
    let drawn = try await surfaces(
      of: namedIcons.map { iconThen($0.1, next) }, glyphs: glyphs)
    for (surface, rows) in drawn {
      for (index, (name, scalar)) in namedIcons.enumerated() {
        let glyph = drawnGlyph(scalar, in: charset)
        // One blank follows a glyph, the span's own when it starts with one.
        let want = glyph.isEmpty ? next : glyph + " x"
        #expect(
          rows[index].contains(want),
          "\(surface) \(glyphs) \(name): \(want.debugDescription) in \(rows[index].debugDescription)"
        )
        if !glyph.isEmpty {
          #expect(
            !rows[index].contains(glyph + "  x"),
            "\(surface) \(glyphs) \(name): two blanks in \(rows[index].debugDescription)")
        }
      }
    }
  }

  @Test(arguments: TerminalGlyphs.allCases)
  func `a plain span, a key span and a path span draw the same on every surface`(
    glyphs: TerminalGlyphs
  ) async throws {
    let charset = charset(of: glyphs)
    // A text spells a key as its page does, a row as its page does; the rest is shared.
    let cases: [(Spans, rows: String, text: String)] = [
      (
        Spans([TextSpan("\u{F121}"), TextSpan(" build")]),
        charset == .nerdFont ? "\u{F121} build" : " build",
        charset == .nerdFont ? "\u{F121} build" : " build"
      ),
      (
        Spans([TextSpan("ctrl+r", tokens: [.key])]),
        charset == .ascii ? "ctrl-r" : " ⌃R", charset == .ascii ? " ctrl+R" : " ⌃R"
      ),
      (
        Spans([TextSpan("src/app/main.swift", tokens: [.path])]), "src/app/main.swift",
        "src/app/main.swift"
      ),
      (
        Spans([TextSpan("src/\u{F121}app/main.swift", tokens: [.path])]),
        charset == .nerdFont ? "src/\u{F121}app/main.swift" : "src/app/main.swift",
        charset == .nerdFont ? "src/\u{F121}app/main.swift" : "src/app/main.swift"
      ),
    ]
    let drawn = try await surfaces(of: cases.map(\.0), glyphs: glyphs)
    for (surface, rows) in drawn {
      for (index, expected) in cases.enumerated() {
        let want = surface == "text" ? expected.text : expected.rows
        #expect(
          rows[index].contains(want),
          "\(surface) \(glyphs) case \(index): \(want.debugDescription) in \(rows[index].debugDescription)"
        )
        if charset != .nerdFont {
          #expect(
            !rows[index].contains("\u{F121}"),
            "\(surface) \(glyphs) case \(index): a private-use character in \(rows[index].debugDescription)"
          )
        }
      }
    }
  }
}

/// A list of two rows, each led by an icon span, filtered by `query`.
@MainActor
private final class FilterApp: @MainActor Application {
  let query: String

  var body: some View {
    List(selection: "a") {
      Item(Spans([TextSpan(checkIcon, tokens: [.icon]), TextSpan(" lookup")])).id("a")
      Item(Spans([TextSpan(checkIcon, tokens: [.icon]), TextSpan(" checkout")])).id("b")
    }
    .filter(query)
  }

  init(query: String) {
    self.query = query
  }

  func apply(_ event: InputEvent) {}
}

/// The characters and the style descriptions of each cell of the screen `FilterApp` draws.
@MainActor
private func filterGrid(_ query: String, glyphs: TerminalGlyphs) async throws -> [[(
  Character, String
)]] {
  var registry = ApplicationRegistry()
  registry.register("filter", viewports: [.desktop]) { FilterApp(query: query) }
  let captured = Captured()
  try await registry.withHeadlessHost(
    "filter", at: .custom(TerminalSize(columns: 30, rows: 2)),
    terminal: TerminalProfile(colors: .ansi16, glyphs: glyphs)
  ) { host in
    let lines = try host.screen.styledGridText().split(
      separator: "\n", omittingEmptySubsequences: false
    ).map(String.init)
    let chars = lines.drop { !$0.hasPrefix("── chars") }.dropFirst()
      .prefix { !$0.hasPrefix("── style") }
    let styles = lines.drop { !$0.hasPrefix("── style") }.dropFirst()
      .prefix { !$0.hasPrefix("── legend") }
    var legend: [Character: String] = [:]
    for line in lines.drop(while: { !$0.hasPrefix("── legend") }).dropFirst() {
      if let key = line.first {
        legend[key] = String(line.dropFirst(3))
      }
    }
    captured.grid = zip(chars, styles).map { chars, styles in
      Array(zip(chars, styles.map { legend[$0] ?? "default" }))
    }
  }
  return captured.grid
}

@MainActor
@Suite
struct IconSpanFilterTests {
  @Test(arguments: TerminalGlyphs.allCases)
  func `a list's filter marks the match in the text and never in an icon's glyph`(
    glyphs: TerminalGlyphs
  ) async throws {
    for query in ["ok", "o", "k"] {
      let plain = try await filterGrid("zzz", glyphs: glyphs)
      let marked = try await filterGrid(query, glyphs: glyphs)
      for row in plain.indices {
        let changed = marked[row].indices.filter {
          marked[row][$0].1 != plain[row][$0].1 && $0 < plain[row].count
        }
        let text = String(marked[row].map(\.0))
        let label = row == 0 ? "lookup" : "checkout"
        let labelStart =
          text.range(of: label).map {
            text.distance(from: text.startIndex, to: $0.lowerBound)
          }
          ?? text.count
        // The icon's own cells lie before the label; no marked cell is among them.
        #expect(
          changed.allSatisfy { $0 >= labelStart },
          "\(glyphs) \(query) row \(row): marked \(changed) before the label at \(labelStart)"
        )
        let wanted = label.contains(query) ? query.count : 0
        #expect(changed.count == wanted, "\(glyphs) \(query) row \(row): \(changed)")
      }
    }
  }
}

// MARK: - The kinds that draw spans

/// Each kind that draws a run of spans, built around `spans` as the one run it shows.
@MainActor
private let spanKinds: [(name: String, make: @MainActor (Spans) -> AnyView)] = [
  ("tabs", { AnyView(TabBar(selection: "a", items: [TabBarItem($0, value: "a")])) }),
  ("card title", { AnyView(Card($0) { Text("body") }) }),
  ("card meta", { AnyView(Card("t", meta: $0) { Text("body") }) }),
  ("kv key", { AnyView(KeyValueView([KeyValueItem($0, "v")])) }),
  ("kv value", { AnyView(KeyValueView([KeyValueItem("k", $0)])) }),
  (
    "kv inline",
    { AnyView(KeyValueView([KeyValueItem("k", $0)]).keyValueViewStyle(.inline)) }
  ),
  ("section", { AnyView(Section($0) { Text("body") }) }),
  ("rule", { AnyView(Rule($0)) }),
  ("rule note", { AnyView(Rule($0).kind(.note)) }),
  ("rule pin", { AnyView(Rule($0).kind(.pin)) }),
  ("seg", { spans in AnyView(Status { StatusItem(spans) }) }),
  ("stats label", { AnyView(Stats([StatsItem($0, value: "1")])) }),
  ("stats value", { AnyView(Stats([StatsItem("l", value: $0)])) }),
  ("stats sub", { AnyView(Stats([StatsItem("l", value: "1", sub: $0)])) }),
  ("empty title", { AnyView(Empty($0)) }),
  ("empty text", { AnyView(Empty("t", text: $0)) }),
  ("empty inline", { AnyView(Empty($0).emptyStyle(.inline)) }),
  ("gauge label", { AnyView(Gauge(value: 0.5).currentValueLabel($0)) }),
  ("gauge total", { AnyView(Gauge(value: 0.5).total($0)) }),
  ("progress", { AnyView(ProgressView($0, value: 0.5)) }),
  ("list empty", { AnyView(List {}.empty($0)) }),
]

/// The runs a kind may be handed: an icon span with and without a blank after it, a plain
/// span and a path span holding a private-use character, and a key span.
private let spanForms: [[TextSpan]] = [
  [TextSpan(checkIcon, tokens: [.icon]), TextSpan("x")],
  [TextSpan(checkIcon, tokens: [.icon]), TextSpan(" x")],
  [TextSpan("\u{F121} build")],
  [TextSpan("src/\u{F121}app/main.swift", tokens: [.path])],
  [TextSpan("ctrl+r", tokens: [.key]), TextSpan(" run")],
]

/// The rows `content` draws, in the cells of `glyphs`, at 60 columns.
@MainActor
private func kindRows(
  _ content: @escaping @MainActor () -> some View, glyphs: TerminalGlyphs
) async throws -> [String] {
  try await drawnRows(content, glyphs: glyphs, columns: 60, rows: 10)
}

@MainActor @Suite struct IconSpanKindTests {
  @Test(arguments: TerminalGlyphs.allCases)
  func `every kind that draws spans draws them as a text does`(
    glyphs: TerminalGlyphs
  ) async throws {
    for form in spanForms {
      let spans = Spans(form)
      let text = try await kindRows({ Text(words: spans) }, glyphs: glyphs)
      let want =
        text.first { !$0.allSatisfy { $0 == " " } }?
        .reversed().drop { $0 == " " }.reversed().map(String.init).joined() ?? ""
      for (name, make) in spanKinds {
        // A list's line spells a keycap as a row of a list does.
        if name == "list empty", form.contains(where: { $0.form == .keycap }) {
          continue
        }
        let rows = try await kindRows({ make(spans) }, glyphs: glyphs)
        let joined = rows.joined(separator: "\n")
        #expect(
          joined.contains(want),
          "\(glyphs) \(name): \(want.debugDescription) in \(rows.debugDescription)")
        if charset(of: glyphs) != .nerdFont {
          #expect(
            !joined.contains("\u{F00C}") && !joined.contains("\u{F121}"),
            "\(glyphs) \(name): a private-use character in \(rows.debugDescription)")
        }
      }
    }
  }

  @Test(arguments: TerminalGlyphs.allCases)
  func `a list's empty line draws its spans as a row of the list does`(
    glyphs: TerminalGlyphs
  ) async throws {
    for form in spanForms {
      let spans = Spans(form)
      let row = try await kindRows(
        { List { Item(spans) } }, glyphs: glyphs)
      let empty = try await kindRows(
        { List {}.empty(spans) }, glyphs: glyphs)
      #expect(
        empty[0].contains(
          row[0].drop { $0 == " " }.reversed().drop { $0 == " " }.reversed()
            .map(String.init).joined()),
        "\(glyphs): \(empty.debugDescription) against \(row.debugDescription)")
    }
  }

  @Test(arguments: TerminalGlyphs.allCases, [10, 12])
  func `a surface that wraps keeps a keycap whole on one row`(
    glyphs: TerminalGlyphs, columns: Int
  ) async throws {
    let spans = Spans([
      TextSpan("ab "), TextSpan("ctrl+r", tokens: [.key]), TextSpan(" xy"),
    ])
    // A bar takes its track and a blank first; the label wraps in the columns after them.
    let surfaces: [(String, Int, @MainActor @Sendable () -> AnyView)] = [
      ("kv value", 0, { AnyView(KeyValueView([KeyValueItem("k", spans)])) }),
      (
        "kv inline", 0,
        { AnyView(KeyValueView([KeyValueItem("k", spans)]).keyValueViewStyle(.inline)) }
      ),
      ("kv key", 0, { AnyView(KeyValueView([KeyValueItem(spans, "v")])) }),
      ("empty title", 0, { AnyView(Empty(spans)) }),
      ("empty text", 0, { AnyView(Empty("t", text: spans)) }),
      ("empty inline", 0, { AnyView(Empty(spans).emptyStyle(.inline)) }),
      ("gauge", 9, { AnyView(Gauge(value: 0.5).currentValueLabel(spans)) }),
      ("progress", 5, { AnyView(ProgressView(spans, value: 0.5)) }),
    ]
    let cap = glyphs == .ascii ? "ctrl+R" : "\u{2303}R"
    for (name, track, make) in surfaces {
      let grid = try await drawnGrid(
        make, glyphs: glyphs, columns: columns + track, rows: 8)
      let found = grid.rows.indices.first { grid.rows[$0].contains(cap) }
      guard let row = found, let range = grid.rows[row].range(of: cap) else {
        Issue.record("\(glyphs) \(columns) \(name): no \(cap) in \(grid.rows)")
        continue
      }
      // The cap is its text and one filled blank on each side, all in the one style.
      let start = grid.rows[row].distance(
        from: grid.rows[row].startIndex, to: range.lowerBound)
      let styles = Array(grid.styles[row])
      let want = cap.count + 2
      let from = max(start - 1, 0)
      let cells = styles.dropFirst(from).prefix(want)
      #expect(
        cells.count == want && Set(cells).count == 1 && cells.first != ".",
        "\(glyphs) \(columns) \(name): cap cells \(String(cells)) in \(grid.rows), \(grid.styles)"
      )
    }
  }

  @Test(arguments: TerminalGlyphs.allCases, [6, 7, 8, 9, 12, 13, 14, 16])
  func `a surface that wraps keeps an icon span with the word after it when they fit`(
    glyphs: TerminalGlyphs, columns: Int
  ) async throws {
    let drawn = drawnGlyph("\u{F00C}", in: charset(of: glyphs))
    let withGap = Spans([TextSpan(checkIcon, tokens: [.icon]), TextSpan(" passing")])
    let bare = Spans([TextSpan(checkIcon, tokens: [.icon]), TextSpan("passing")])
    // The cells a surface has for the value: a key and its two blanks come first in a kv.
    let surfaces: [(String, Int, @MainActor @Sendable () -> AnyView)] = [
      ("text", 0, { AnyView(Text(withGap)) }),
      ("text bare", 0, { AnyView(Text(bare)) }),
      ("kv value", 3, { AnyView(KeyValueView([KeyValueItem("k", bare)])) }),
    ]
    for (name, track, make) in surfaces {
      let grid = try await drawnGrid(make, glyphs: glyphs, columns: columns, rows: 8)
      let fits = drawn.count + 1 + "passing".count <= columns - track
      for row in grid.rows where !drawn.isEmpty && fits {
        let line = row.reversed().drop { $0 == " " }.reversed().map(String.init).joined()
        #expect(
          !(line.hasSuffix(drawn) && line.contains(drawn)),
          "\(glyphs) \(columns) \(name): a row ends in the icon in \(grid.rows)")
      }
    }
  }

  /// The cells a label of an icon span and `text` takes, as it draws in `glyphs`.
  private func labelWidth(_ text: String, glyphs: TerminalGlyphs) -> Int {
    let glyph = drawnGlyph("\u{F00C}", in: charset(of: glyphs))
    return glyph.count + (glyph.isEmpty || text.hasPrefix(" ") ? 0 : 1) + text.count
  }

  @Test(arguments: TerminalGlyphs.allCases)
  func `a tab bar places its tabs by the width of the drawn labels`(
    glyphs: TerminalGlyphs
  ) async throws {
    let first = Spans([TextSpan(checkIcon, tokens: [.icon]), TextSpan("ok")])
    let tabs: @MainActor @Sendable () -> TabBar<String> = {
      TabBar(
        selection: "a",
        items: [
          TabBarItem(first, value: "a"), TabBarItem("Logs", value: "b"),
          TabBarItem("Changelog", value: "c"),
        ])
    }
    // The two tabs and ` More 1 ˅ `, ten cells.
    let both = labelWidth("ok", glyphs: glyphs) + 2 + 6 + 10
    let fits = try await drawnRows(tabs, glyphs: glyphs, columns: both, rows: 2)
    let short = try await drawnRows(tabs, glyphs: glyphs, columns: both - 1, rows: 2)
    #expect(fits[0].contains("Logs"), "\(glyphs): \(fits.debugDescription)")
    #expect(!short[0].contains("Logs"), "\(glyphs): \(short.debugDescription)")
    #expect(short[0].contains("ok"), "\(glyphs): \(short.debugDescription)")
  }

  @Test(arguments: TerminalGlyphs.allCases)
  func `a press on a tab part lands on that tab in every charset`(
    glyphs: TerminalGlyphs
  ) throws {
    let charset = charset(of: glyphs)
    let tabs = tabBarControl(
      [
        TabBarItem(
          Spans([TextSpan(checkIcon, tokens: [.icon]), TextSpan(" pod")]), value: "pod"),
        TabBarItem(Spans([TextSpan("ctrl+r", tokens: [.key])]), value: "key"),
        TabBarItem(
          Spans([TextSpan("\u{F121}", tokens: [.icon]), TextSpan(" nf")]), value: "nf"),
        TabBarItem("Logs", value: "logs"),
      ], selection: "pod")
    let size = TerminalSize(columns: 40, rows: 1)
    let parts = tabs.describedParts(in: size, charset: charset)
    #expect(parts.count == 4, "\(glyphs): \(parts.count) parts")
    for part in parts {
      let id = part.props["id"]
      let columns =
        part.rect.origin.column..<(part.rect.origin.column + part.rect.size.columns)
      let cells = [part.pressCell?.column, columns.first, columns.last]
      for column in cells.compactMap(\.self) {
        let event = tabs.describedEvent(
          for: PointerEvent(
            kind: .press(.left), position: TerminalPosition(column: column, row: 0),
            size: size, charset: charset))
        #expect(
          event?.value == id,
          "\(glyphs) \(part.label) column \(column): \(String(describing: event))")
      }
    }
  }

  @Test(arguments: TerminalGlyphs.allCases)
  func `a status drops a segment at the width of its drawn text`(
    glyphs: TerminalGlyphs
  ) async throws {
    let lead = Spans([TextSpan(checkIcon, tokens: [.icon]), TextSpan("ok")])
    let strip:
      @MainActor @Sendable () -> Status<
        TupleView<StatusItem<EmptyView>, StatusItem<EmptyView>>
      > = {
        Status {
          StatusItem(lead, priority: 2)
          StatusItem("tail", priority: 1)
        }
      }
    let wide = try await drawnRows(strip, glyphs: glyphs, columns: 40, rows: 2)
    let row = wide.first { $0.contains("tail") } ?? ""
    // The strip pads each end by one blank cell.
    let natural = row.reversed().drop { $0 == " " }.count + 1
    let fits = try await drawnRows(strip, glyphs: glyphs, columns: natural, rows: 2)
    let short = try await drawnRows(strip, glyphs: glyphs, columns: natural - 1, rows: 2)
    #expect(fits.contains { $0.contains("tail") }, "\(glyphs): \(fits.debugDescription)")
    #expect(
      !short.contains { $0.contains("tail") }, "\(glyphs): \(short.debugDescription)")
    #expect(short.contains { $0.contains("ok") }, "\(glyphs): \(short.debugDescription)")
  }

  @Test(arguments: TerminalGlyphs.allCases)
  func `a key value grid wraps a value at the width of its drawn text`(
    glyphs: TerminalGlyphs
  ) async throws {
    let value = Spans([TextSpan(checkIcon, tokens: [.icon]), TextSpan("abcdefg")])
    let grid: @MainActor @Sendable () -> KeyValueView = {
      KeyValueView([KeyValueItem("k", value)])
    }
    let natural = 1 + 2 + labelWidth("abcdefg", glyphs: glyphs)
    let fits = try await drawnRows(grid, glyphs: glyphs, columns: natural, rows: 4)
    let short = try await drawnRows(grid, glyphs: glyphs, columns: natural - 1, rows: 4)
    let glyph = drawnGlyph("\u{F00C}", in: charset(of: glyphs))
    let whole = (glyph.isEmpty ? "" : glyph + " ") + "abcdefg"
    #expect(fits[0].contains(whole), "\(glyphs): \(fits.debugDescription)")
    #expect(!short[0].contains(whole), "\(glyphs): \(short.debugDescription)")
  }
}
