import TesseraCore
import TesseraHarness
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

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
    let tree = Tree([TreeNode(podLabel, id: "pod"), TreeNode(podLabelBare, id: "bare")])
    #expect(
      partNames(of: tree) == [
        "treeRow checkout-7d9f-8mzp", "treeRow checkout-7d9f-8mzp",
      ])
  }

  @Test
  func `a parent tree row led by an icon span names its fold by its text alone`() {
    let tree = Tree([
      TreeNode(podLabel, id: "pod", children: [TreeNode("container", id: "c")])
    ])
    #expect(
      partNames(of: tree) == [
        "treeRow checkout-7d9f-8mzp", "treeFold checkout-7d9f-8mzp",
      ])
  }

  @Test
  func `a tab led by an icon span is named by its text alone`() {
    let tabs = Tabs(
      [TabsItem(podLabel, id: "pod"), TabsItem("Logs", id: "logs")], selection: "pod")
    #expect(partNames(of: tabs) == ["tab checkout-7d9f-8mzp", "tab Logs"])
  }

  @Test
  func `a table head led by an icon span is named by its text alone`() {
    let table = Table(
      columns: [TableColumn("pod", head: podLabel, grow: 1)],
      rows: [TableRow("a", cells: ["pod": "a"])])
    let names = partNames(of: table)
    #expect(names.contains("headerCell checkout-7d9f-8mzp"))
    #expect(names.contains("tableRow a"))
  }

  @Test
  func `a table row is named by its id whatever its cells hold`() {
    let table = Table(
      columns: [TableColumn("pod", head: "Pod", grow: 1)],
      rows: [TableRow("a", cells: ["pod": TableCell(podLabel)])])
    #expect(partNames(of: table).contains("tableRow a"))
  }

  @Test
  func `a list row led by an icon span is named by its text alone`() {
    #expect(Item(podLabel).viewDescription.label == "checkout-7d9f-8mzp")
    #expect(Item(podLabelBare).viewDescription.label == "checkout-7d9f-8mzp")
  }

  @Test
  func `a card titled by an icon span is named by its text alone`() {
    #expect(Card(podLabel) {}.viewDescription.label == "checkout-7d9f-8mzp")
  }

  @Test
  func `a crumb, a nav pill and a menu row keep their label beside their icon`() {
    let crumbs = Breadcrumb([
      BreadcrumbItem("checkout", id: "c", icon: .check), BreadcrumbItem("pods", id: "p"),
    ])
    #expect(partNames(of: crumbs).first == "crumb checkout")
    let nav = Nav([NavItem("Pods", id: "pods").icon(.check)], active: "pods")
    #expect(partNames(of: nav).first == "navPill Pods")
    let menus = Menubar([
      MenubarMenu(
        "File", id: "file", items: [MenuItem("save", label: "Save", icon: .save)])
    ])
    .open("file")
    #expect(partNames(of: menus) == ["menuTitle File", "menuRow Save"])
  }

  @Test
  func `text that holds no icon span keeps every run and its spaces`() {
    let spans = Spans([
      TextSpan("pod "), TextSpan("7d9f", tokens: [.strong]), TextSpan(" ready"),
    ])
    #expect(Item(spans).viewDescription.label == "pod 7d9f ready")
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

/// What `scalar` draws before a label in `charset`, as the icon pages say: the glyph of the
/// listed icon whose codepoint it is; any other codepoint as written under a Nerd Font and
/// nothing in the other charsets.
private func expected(_ scalar: Unicode.Scalar, in charset: Charset) -> String {
  if let name = IconName.listed.first(where: { codepoint(of: $0) == scalar }) {
    return name.glyph(in: charset).beforeLabel
  }
  return charset == .nerdFont ? String(scalar) + " " : ""
}

private let namedIcons: [(IconName, Unicode.Scalar)] =
  (IconName.listed + IconName.unlisted)
  .compactMap { name in codepoint(of: name).map { (name, $0) } }

private func iconSpans(_ scalar: Unicode.Scalar, tone: SpanToken? = .success) -> Spans {
  Spans([
    TextSpan(String(scalar), tokens: tone.map { [$0, .icon] } ?? [.icon]), TextSpan("x"),
  ])
}

@MainActor
@Suite
struct IconSpanDrawingTests {
  @Test(arguments: TerminalGlyphs.allCases)
  func `an icon span draws the same in text, a tree row, a list row and a table cell`(
    glyphs: TerminalGlyphs
  ) async throws {
    let charset = charset(of: glyphs)
    let rows = namedIcons.count
    let surfaces: [(String, [String])] = [
      (
        "text",
        try await drawnRows(
          {
            Col(spacing: .none) {
              ForEach(namedIcons, id: \.0) { TesseraWidgets.Text(iconSpans($0.1)) }
            }
          },
          glyphs: glyphs, columns: 30, rows: rows)
      ),
      (
        "tree",
        try await drawnRows(
          {
            Tree(
              namedIcons.map { TreeNode(iconSpans($0.1), id: String(describing: $0.0)) })
          },
          glyphs: glyphs, columns: 30, rows: rows)
      ),
      (
        "list",
        try await drawnRows(
          {
            Col(spacing: .none) { ForEach(namedIcons, id: \.0) { Item(iconSpans($0.1)) } }
          },
          glyphs: glyphs, columns: 30, rows: rows)
      ),
      (
        "table",
        try await drawnRows(
          {
            Table(
              columns: [TableColumn("a", head: "A", grow: 1)],
              rows: namedIcons.map {
                TableRow(
                  String(describing: $0.0), cells: ["a": TableCell(iconSpans($0.1))])
              })
          },
          glyphs: glyphs, columns: 30, rows: rows + 3)
      ),
    ]
    for (surface, drawn) in surfaces {
      let body = surface == "table" ? Array(drawn.dropFirst(2)) : drawn
      for (index, (name, scalar)) in namedIcons.enumerated() {
        let row = body[index]
        let want = expected(scalar, in: charset) + "x"
        #expect(
          row.contains(want),
          "\(surface) \(glyphs) \(name): \(want.debugDescription) in \(row.debugDescription)"
        )
      }
    }
  }
}
