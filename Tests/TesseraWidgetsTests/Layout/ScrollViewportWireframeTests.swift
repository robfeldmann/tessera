import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

@MainActor
private final class ViewportApp<Root: View>: @MainActor Application {
  private let root: @MainActor () -> Root

  var body: some View { root() }

  init(_ root: @escaping @MainActor () -> Root) {
    self.root = root
  }

  func apply(_ event: InputEvent) {}
}

/// The quote the page's wireframes scroll.
private let quote = """
  Here's to the crazy ones. The misfits. The rebels. The troublemakers. The round pegs in \
  the square holes. The ones who see things differently. They're not fond of rules. And \
  they have no respect for the status quo. You can quote them, disagree with them, glorify \
  or vilify them. About the only thing you can't do is ignore them. Because they change \
  things. They push the human race forward. And while some may see them as the crazy ones, \
  we see genius. Because the people who are crazy enough to think they can change the \
  world, are the ones who do.
  """

/// The twelve steps of a build, of which six rows show the fourth to the ninth.
private let steps = [
  "01 resolve", "02 compile core", "03 compile layout", "04 compile tui",
  "05 compile cli", "06 link binaries", "07 run unit tests", "08 run doc tests",
  "09 run lints", "10 sign", "11 upload", "12 announce",
]

@MainActor
private func scrolled<Content: View>(
  _ axes: Axis.Set = .vertical, column: Int = 0, row: Int = 0,
  @ViewBuilder content: () -> Content
) -> some View {
  ScrollView(
    axes, offset: .constant(TerminalPosition(column: column, row: row)),
    content: content)
}

/// The wireframes of the viewport under the scroll kind.
@MainActor
@Suite
struct ScrollViewportWireframeTests {
  /// The four presets that draw another thumb on a border, two to a row.
  private static let rings: [[(name: String, style: ScrollIndicatorStyle)]] = [
    [("standard", .standard), ("thin", .thin)], [("outer", .outer), ("inner", .inner)],
  ]

  /// Holds `root` to `fence`, a wireframe of the page, at its size, on a terminal with `glyphs`.
  private func expect<Root: View>(
    _ fence: Wireframe, glyphs: TerminalGlyphs = .unicode,
    colors: TerminalColors = .truecolor,
    hasStyles: Bool = true,
    sourceLocation: SourceLocation = #_sourceLocation,
    @ViewBuilder _ root: @escaping @MainActor () -> Root
  ) async throws {
    var wireframe = fence
    if !hasStyles {
      wireframe.styled = nil
    }
    let screen = try await listScreen(
      of: { ViewportApp(root) }, columns: wireframe.columns, rows: wireframe.rows.count,
      profile: TerminalProfile(colors: colors, glyphs: glyphs, theme: .probe))
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(
      difference == nil, "\(difference.map { "\($0)" } ?? "")",
      sourceLocation: sourceLocation)
  }

  @Test
  func `a view of both axes has a mark on each edge and a blank corner`() async throws {
    let shown = [
      "pile  TesseraShowcase        ok     0.69s  cache hi",
      "k     tessera-showcase       ok     0.21s  cache hi",
      "t     TesseraCoreTests       ok     4.12s  cache hi",
      "t     TesseraLayoutTests     ok     5.63s  cache hi",
      "t     TesseraWidgetsTests    ok     9.40s  cache hi",
      "t     TesseraSnapshotTests   ok     2.97s  cache hi",
      "t     swift-format           ok     8.20s  cache hi",
      "t     check-wireframes       ok     7.84s  cache hi",
      "s     Tessera.docc           ok     0.61s  cache hi",
      "s     catalog index          ok     2.28s  cache hi",
      "ch    layout passes          ok     5.33s  cache hi",
    ]
    // Twelve columns of each line are left of the view and one is right of it.
    let log =
      Array(repeating: "", count: 8) + shown.map { "target: 0123\($0)t" }
      + Array(repeating: "", count: 5)
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "axes-52"), glyphs: .nerdFont
    ) {
      scrolled([.horizontal, .vertical], column: 12, row: 8) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(log.enumerated()), id: \.offset) { Text($0.element) }
        }
      }
    }
  }

  @Test
  func `items cut by either edge show the rows that are in sight`() async throws {
    let notes = [
      "A long row in a scroll view shows the\nrows that are in sight and scrolls on,\n"
        + "instead of being cut off.",
      "ScrollView offsets are counted in rows.",
      "Lists and Picker menus draw rows of\ndifferent heights, and a partially\nvisible one.",
      "The mark counts rows\nand not items.",
    ]
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "rows-40")
    ) {
      scrolled(row: 2) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(notes.enumerated()), id: \.offset) { index, note in
            if index > 0 {
              Divider()
            }
            Text(note)
          }
        }
      }
    }
  }

  @Test
  func `the standard mark is a block on a line`() async throws {
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "standard-40")
    ) {
      scrolled(row: 3) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(steps, id: \.self) { Text("step \($0)") }
        }
      }
    }
  }

  @Test
  func `the thumb of four presets rides the edge of the box around the view`()
    async throws
  {
    // The page's titles are `secondary`, and those of a `Box` are not.
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "ring-40"), hasStyles: false
    ) {
      VStack(spacing: 0) {
        ForEach([0, 1], id: \.self) { row in
          HStack(spacing: 0) {
            ForEach(Self.rings[row], id: \.name) { ring in
              Box(title: ring.name, border: .single) {
                scrolled(row: 3) {
                  VStack(alignment: .leading, spacing: 0) {
                    ForEach(steps, id: \.self) {
                      Text($0).lineLimit(1).truncationMode(.clip)
                    }
                  }
                }
              }
              .scrollIndicatorStyle(ring.style)
              .scrollIndicatorPlacement(.border)
              .frame(width: 20, height: 8)
            }
          }
        }
      }
    }
  }

  @Test
  func `prose at the last row of a phone ends the mark at the last row`() async throws {
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "mobile-40")
    ) {
      scrolled(row: 3) { Text("Think different\n\n\(quote)\n\n— Apple, 1997") }
    }
  }

  @Test
  func `the smallest view keeps a thumb of one cell`() async throws {
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "minimum-12")
    ) { scrolled { Text(quote) } }
  }

  @Test
  func `a view of columns has its mark in the last row`() async throws {
    let lines = [
      "Here's to the crazy ones. The misfits. The rebels. The troublemakers. The round",
      "pegs in the square holes. The ones who see things differently. They're not fond",
      "of rules. And they have no respect for the status quo. You can quote them,",
      "disagree with them, glorify or vilify them. About the only thing you can't do is",
      "ignore them. Because they change things. They push the human race forward. And",
    ]
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "columns-52"), glyphs: .nerdFont
    ) {
      scrolled(.horizontal, column: 18) { Text(lines.joined(separator: "\n")) }
    }
  }

  @Test
  func `content that fits has no mark`() async throws {
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "fits-52")
    ) {
      scrolled {
        Text("Nothing to scroll").frame(width: 24, height: 2, alignment: .topLeading)
      }
    }
  }

  @Test
  func `the mark in ASCII and without colour is a hash on a bar`() async throws {
    try await expect(
      Wireframe.fence("docs/design/kinds/scroll.md", "degraded-40"), glyphs: .ascii,
      colors: .none
    ) {
      scrolled { Text(quote) }
    }
  }
}
