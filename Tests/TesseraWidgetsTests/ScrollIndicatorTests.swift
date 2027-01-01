import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalANSI
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A terminal with Nerd Font glyphs that tells every role apart.
private let nerdFontProbe = TerminalProfile(
  colors: .truecolor, glyphs: .nerdFont, theme: .probe)

/// Every preset under its name, in the order the pages' sheets draw them.
private let presets: [(name: String, style: ScrollIndicatorStyle)] = [
  ("standard", .standard), ("thin", .thin), ("inner", .inner), ("outer", .outer),
  ("dashed", .dashed), ("dotted", .dotted), ("heavy", .heavy), ("thumbOnly", .thumbOnly),
]

/// The name over a preset in the pages' sheets.
private struct SecondaryName: View {
  let name: String

  var body: some View {
    EnvironmentReader { environment in
      TextRows(name).style(environment.styleRoles[.secondary])
    }
  }
}

/// The eight jobs of the pages' sheets in a scroll view, of which five fit.
private struct PresetJobs: View {
  let style: ScrollIndicatorStyle

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(
          [
            "compile tui", "compile cli", "link binaries", "run tests", "run lints",
            "sign", "package", "upload",
          ], id: \.self
        ) { job in
          TextRows(job)
        }
      }
    }
    .scrollIndicatorStyle(style)
  }
}

/// The presets in two rows of four, `spacing` columns apart, with a blank row between.
private struct PresetSheet<Sample: View>: View {
  let spacing: Int
  let sample: (_ preset: (name: String, style: ScrollIndicatorStyle)) -> Sample

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      ForEach([0, 4], id: \.self) { first in
        HStack(spacing: spacing) {
          ForEach(presets[first..<first + 4], id: \.name) { preset in
            sample(preset)
          }
        }
      }
    }
  }

  init(
    spacing: Int,
    @ViewBuilder sample:
      @escaping (_ preset: (name: String, style: ScrollIndicatorStyle)) -> Sample
  ) {
    self.spacing = spacing
    self.sample = sample
  }
}

/// The screen of `root` on a screen of `columns` by `rows`.
@MainActor
private func screen<Root: View>(
  _ columns: Int, _ rows: Int, profile: TerminalProfile = listProbe,
  @ViewBuilder of root: @escaping @MainActor () -> Root
) async throws -> ScreenGrid {
  try await listScreen(
    of: { ListViewApp(root) }, columns: columns, rows: rows, profile: profile)
}

/// The three strips of `axis` over 48 cells of content seen through 12, at the first offset,
/// a middle one, and the last, one under the other for a horizontal axis and one beside
/// the other for a vertical axis.
@MainActor
private func strips(
  _ axis: Axis, profile: TerminalProfile
) async throws -> ScreenGrid {
  let offsets = [0, 18, 36]
  switch axis {
  case .horizontal:
    return try await screen(12, 3, profile: profile) {
      VStack(spacing: 0) {
        ForEach(offsets, id: \.self) { offset in
          ScrollIndicator(
            axis: .horizontal, contentExtent: 48, viewportExtent: 12,
            effectiveOffset: offset)
        }
      }
    }
  case .vertical:
    return try await screen(3, 12, profile: profile) {
      HStack(spacing: 0) {
        ForEach(offsets, id: \.self) { offset in
          ScrollIndicator(
            axis: .vertical, contentExtent: 48, viewportExtent: 12,
            effectiveOffset: offset)
        }
      }
    }
  }
}

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct ScrollIndicatorTests {
  @Test
  func
    `a vertical strip draws a thumb on a track at the first, a middle, and the last offset`()
    async throws
  {
    let strips = try await strips(.vertical, profile: listProbe).styledGridText()

    assertInlineSnapshot(of: strips, as: .lines) {
      """
      ── chars ──
      █││
      █││
      █││
      │││
      │█│
      │█│
      │█│
      │││
      │││
      ││█
      ││█
      ││█
      ── style ──
      ABB
      ABB
      ABB
      BBB
      BAB
      BAB
      BAB
      BBB
      BBB
      BBA
      BBA
      BBA
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border

      """
    }
  }

  @Test
  func `a vertical strip in ASCII draws a hash on a bar`() async throws {
    let strips = try await strips(.vertical, profile: listProbeASCII).styledGridText()

    assertInlineSnapshot(of: strips, as: .lines) {
      """
      ── chars ──
      #||
      #||
      #||
      |||
      |#|
      |#|
      |#|
      |||
      |||
      ||#
      ||#
      ||#
      ── style ──
      ABB
      ABB
      ABB
      BBB
      BAB
      BAB
      BAB
      BBB
      BBB
      BBA
      BBA
      BBA
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border

      """
    }
  }

  @Test
  func
    `a horizontal strip draws a bar on a rule at the first, a middle, and the last offset`()
    async throws
  {
    let strips = try await strips(.horizontal, profile: listProbe).styledGridText()

    assertInlineSnapshot(of: strips, as: .lines) {
      """
      ── chars ──
      ━━━─────────
      ────━━━─────
      ─────────━━━
      ── style ──
      AAABBBBBBBBB
      BBBBAAABBBBB
      BBBBBBBBBAAA
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border

      """
    }
  }

  @Test
  func `a horizontal strip in a Nerd Font draws the sextant thumb`() async throws {
    let strips = try await strips(.horizontal, profile: nerdFontProbe).styledGridText()

    assertInlineSnapshot(of: strips, as: .lines) {
      """
      ── chars ──
      🬋🬋🬋─────────
      ────🬋🬋🬋─────
      ─────────🬋🬋🬋
      ── style ──
      AAABBBBBBBBB
      BBBBAAABBBBB
      BBBBBBBBBAAA
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border

      """
    }
  }

  @Test
  func `a horizontal strip in ASCII draws a hash on a hyphen rule`() async throws {
    let strips = try await strips(.horizontal, profile: listProbeASCII).styledGridText()

    assertInlineSnapshot(of: strips, as: .lines) {
      """
      ── chars ──
      ###---------
      ----###-----
      ---------###
      ── style ──
      AAABBBBBBBBB
      BBBBAAABBBBB
      BBBBBBBBBAAA
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border

      """
    }
  }

  /// One named row for each preset: a strip of 15 cells whose thumb starts at its fifth.
  @MainActor
  private func presetRows(_ profile: TerminalProfile) async throws -> ScreenGrid {
    try await screen(25, 8, profile: profile) {
      VStack(spacing: 0) {
        ForEach(presets, id: \.name) { preset in
          HStack(spacing: 0) {
            TextRows(
              preset.name.padding(toLength: 10, withPad: " ", startingAt: 0))
            ScrollIndicator(
              axis: .horizontal, contentExtent: 75, viewportExtent: 15,
              effectiveOffset: 20
            ).scrollIndicatorStyle(preset.style)
          }
        }
      }
    }
  }

  /// One column for each preset, a blank between them: a strip of 7 cells whose thumb
  /// starts at its third.
  @MainActor
  private func presetColumns(_ profile: TerminalProfile) async throws -> ScreenGrid {
    try await screen(15, 7, profile: profile) {
      HStack(spacing: 1) {
        ForEach(presets, id: \.name) { preset in
          ScrollIndicator(
            axis: .vertical, contentExtent: 14, viewportExtent: 7, effectiveOffset: 4
          ).scrollIndicatorStyle(preset.style)
        }
      }
    }
  }

  /// The page's fence, each named with a literal id so conformance sees the pin.
  private func pageWireframe(_ id: String) throws -> Wireframe {
    switch id {
    case "natural-middle":
      return try Wireframe.fence(
        "docs/design/primitives/scroll-indicator.md", "natural-middle")
    case "mobile-vertical":
      return try Wireframe.fence(
        "docs/design/primitives/scroll-indicator.md", "mobile-vertical")
    case "mobile-horizontal":
      return try Wireframe.fence(
        "docs/design/primitives/scroll-indicator.md", "mobile-horizontal")
    case "declared-minimum":
      return try Wireframe.fence(
        "docs/design/primitives/scroll-indicator.md", "declared-minimum")
    case "mobile-horizontal-ascii":
      return try Wireframe.fence(
        "docs/design/primitives/scroll-indicator.md", "mobile-horizontal-ascii")
    default:
      preconditionFailure("no fence named \(id)")
    }
  }

  @Test(arguments: [
    ("natural-middle", 1, 10, Axis.vertical, 40, 10, 15, TerminalGlyphs.unicode),
    ("mobile-vertical", 1, 16, .vertical, 64, 16, 24, .unicode),
    ("mobile-horizontal", 40, 1, .horizontal, 120, 40, 40, .nerdFont),
    ("declared-minimum", 1, 1, .vertical, 100, 10, 90, .unicode),
    ("mobile-horizontal-ascii", 40, 1, .horizontal, 120, 40, 40, .ascii),
  ])
  func `the strip is the wireframe the page draws for its metrics`(
    id: String, columns: Int, rows: Int, axis: Axis, content: Int, viewport: Int,
    offset: Int, glyphs: TerminalGlyphs
  ) async throws {
    let wireframe = try pageWireframe(id)
    let profile = TerminalProfile(colors: .truecolor, glyphs: glyphs, theme: .probe)
    let screen = try await screen(columns, rows, profile: profile) {
      ScrollIndicator(
        axis: axis, contentExtent: content, viewportExtent: viewport,
        effectiveOffset: offset)
    }
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)

    #expect(difference == nil, "\(id): \(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `the three horizontal strips are the page's start middle and end wireframe`()
    async throws
  {
    let wireframe = try Wireframe.fence(
      "docs/design/primitives/scroll-indicator.md", "horizontal-ends")
    let screen = try await strips(.horizontal, profile: nerdFontProbe)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)

    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `each preset draws its own thumb and track along a row`() async throws {
    let screen = try await presetRows(nerdFontProbe)
    let wireframe = try Wireframe.fence(
      "docs/design/primitives/scroll-indicator.md", "preset-rows")
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      standard  ────🬋🬋🬋────────
      thin      ────━━━────────
      inner     ────🮂🮂🮂────────
      outer     ────▂▂▂────────
      dashed    ╌╌╌╌🬋🬋🬋╌╌╌╌╌╌╌╌
      dotted    ┈┈┈┈🬋🬋🬋┈┈┈┈┈┈┈┈
      heavy     ━━━━🬋🬋🬋━━━━━━━━
      thumbOnly     🬋🬋🬋
      ── style ──
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..............BBB
      ── legend ──
      .  default
      A  fg=border
      B  fg=accent

      """
    }
  }

  @Test
  func `each preset draws its own thumb and track down a column`() async throws {
    let columns = try await presetColumns(listProbe).styledGridText()
    assertInlineSnapshot(of: columns, as: .lines) {
      """
      ── chars ──
      │ │ │ │ ╎ ┊ ┃
      │ │ │ │ ╎ ┊ ┃
      █ ┃ ▌ ▐ █ █ █ █
      █ ┃ ▌ ▐ █ █ █ █
      █ ┃ ▌ ▐ █ █ █ █
      │ │ │ │ ╎ ┊ ┃
      │ │ │ │ ╎ ┊ ┃
      ── style ──
      A.A.A.A.A.A.A
      A.A.A.A.A.A.A
      B.B.B.B.B.B.B.B
      B.B.B.B.B.B.B.B
      B.B.B.B.B.B.B.B
      A.A.A.A.A.A.A
      A.A.A.A.A.A.A
      ── legend ──
      .  default
      A  fg=border
      B  fg=accent

      """
    }
  }

  @Test
  func `the vertical sheet of the presets is the page's wireframe`() async throws {
    let nameColumns = [11, 8, 9, 9, 9, 9, 7, 9]
    let screen = try await screen(75, 10, profile: nerdFontProbe) {
      Box(title: "Vertical presets", border: .single) {
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 0) {
            ForEach(Array(zip(presets, nameColumns)), id: \.0.name) { preset, columns in
              SecondaryName(name: preset.name).bold().frame(width: columns)
            }
          }
          HStack(spacing: 8) {
            ForEach(presets, id: \.name) { preset in
              ScrollIndicator(
                axis: .vertical, contentExtent: 14, viewportExtent: 7, effectiveOffset: 4
              ).scrollIndicatorStyle(preset.style)
            }
          }
          .padding(EdgeInsets(top: 0, leading: 3, bottom: 0, trailing: 0))
        }
      }
    }
    let wireframe = try Wireframe.fence(
      "docs/design/primitives/scroll-indicator.md", "preset-columns")
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `a scroll view in each preset is the page's wireframe`() async throws {
    let screen = try await screen(80, 13, profile: nerdFontProbe) {
      PresetSheet(spacing: 2) { preset in
        VStack(alignment: .leading, spacing: 0) {
          SecondaryName(name: preset.name)
          PresetJobs(style: preset.style).frame(width: 18, height: 5)
        }
      }
    }
    let wireframe = try Wireframe.fence("docs/design/kinds/scroll.md", "presets-80")
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `a thumb on a border in each preset is the page's wireframe`() async throws {
    let screen = try await screen(80, 15, profile: nerdFontProbe) {
      PresetSheet(spacing: 1) { preset in
        Box(title: preset.name) {
          PresetJobs(style: preset.style)
        }
        .scrollIndicatorPlacement(.border)
        .frame(width: 19, height: 7)
      }
    }
    var wireframe = try Wireframe.fence(
      "docs/design/kinds/scroll.md", "presets-border-80")
    // The page's box titles are `secondary`, and those of a `Box` are not.
    wireframe.styled = nil
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `the Unicode charset draws rows without Legacy Computing glyphs`() async throws {
    let rows = try await presetRows(listProbe).styledGridText()
    assertInlineSnapshot(of: rows, as: .lines) {
      """
      ── chars ──
      standard  ────━━━────────
      thin      ────━━━────────
      inner     ────▔▔▔────────
      outer     ────▂▂▂────────
      dashed    ╌╌╌╌━━━╌╌╌╌╌╌╌╌
      dotted    ┈┈┈┈━━━┈┈┈┈┈┈┈┈
      heavy     ────━━━────────
      thumbOnly     ━━━
      ── style ──
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..............BBB
      ── legend ──
      .  default
      A  fg=border
      B  fg=accent

      """
    }
  }

  @Test
  func `every preset collapses to the ASCII glyphs along a row`() async throws {
    let rows = try await presetRows(listProbeASCII).styledGridText()
    assertInlineSnapshot(of: rows, as: .lines) {
      """
      ── chars ──
      standard  ----###--------
      thin      ----###--------
      inner     ----###--------
      outer     ----###--------
      dashed    ----###--------
      dotted    ----###--------
      heavy     ----###--------
      thumbOnly     ###
      ── style ──
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..........AAAABBBAAAAAAAA
      ..............BBB
      ── legend ──
      .  default
      A  fg=border
      B  fg=accent

      """
    }
  }

  @Test
  func `every preset collapses to the ASCII glyphs down a column`() async throws {
    let columns = try await presetColumns(listProbeASCII).styledGridText()
    assertInlineSnapshot(of: columns, as: .lines) {
      """
      ── chars ──
      | | | | | | |
      | | | | | | |
      # # # # # # # #
      # # # # # # # #
      # # # # # # # #
      | | | | | | |
      | | | | | | |
      ── style ──
      A.A.A.A.A.A.A
      A.A.A.A.A.A.A
      B.B.B.B.B.B.B.B
      B.B.B.B.B.B.B.B
      B.B.B.B.B.B.B.B
      A.A.A.A.A.A.A
      A.A.A.A.A.A.A
      ── legend ──
      .  default
      A  fg=border
      B  fg=accent

      """
    }
  }

  @Test
  func `no preset pairs a thumb with a track of the same glyph`() {
    for preset in presets {
      for axis in [Axis.horizontal, .vertical] {
        for charset in Charset.allCases {
          let glyphs = preset.style.glyphs(along: axis, in: charset)
          #expect(glyphs.thumb != glyphs.track, "\(preset.name) \(axis) \(charset)")
        }
      }
    }
  }

  @Test
  func `a preset without a track paints nothing beside its thumb`() async throws {
    let column = try await screen(1, 6) {
      ZStack {
        TextRows("a\nb\nc\nd\ne\nf")
        ScrollIndicator(
          axis: .vertical, contentExtent: 12, viewportExtent: 6, effectiveOffset: 3
        ).scrollIndicatorStyle(.thumbOnly)
      }
    }
    let row = try await screen(6, 1) {
      ZStack {
        TextRows("abcdef")
        ScrollIndicator(
          axis: .horizontal, contentExtent: 12, viewportExtent: 6, effectiveOffset: 3
        ).scrollIndicatorStyle(.thumbOnly)
      }
    }
    assertInlineSnapshot(of: try column.styledGridText(), as: .lines) {
      """
      ── chars ──
      a
      █
      █
      █
      e
      f
      ── style ──

      A
      A
      A
      ── legend ──
      .  default
      A  fg=accent

      """
    }
    assertInlineSnapshot(of: try row.styledGridText(), as: .lines) {
      """
      ── chars ──
      a━━━ef
      ── style ──
      .AAA
      ── legend ──
      .  default
      A  fg=accent

      """
    }
  }

  @Test
  func `a tree draws its mark in the nearest preset above it`() async throws {
    let nodes = (1...6).map { TreeNode("n\($0)", id: "n\($0)") }
    let trees = try await screen(10, 6) {
      VStack(spacing: 0) {
        TreeControl(nodes).frame(height: 3).scrollIndicatorStyle(.thumbOnly)
        TreeControl(nodes).frame(height: 3)
      }
      .scrollIndicatorStyle(.thin)
    }
    assertInlineSnapshot(of: try trees.styledGridText(), as: .lines) {
      """
      ── chars ──
      ▌     n1 █
            n2
            n3
      ▌     n1 ┃
            n2 │
            n3 │
      ── style ──
      ABBBBBCCBA
      ......DD
      ......DD
      EFFFFFGGFA
      ......DD.H
      ......DD.H
      ── legend ──
      .  default
      A  fg=accent
      B  bg=selection.fill
      C  fg=primary bg=selection.fill
      D  fg=primary
      E  fg=secondary
      F  bg=selection.inactive
      G  fg=primary bg=selection.inactive
      H  fg=border

      """
    }
  }

  @Test
  func `a strip proposes the viewport's length when its length is not given`() {
    let strip = ScrollIndicator(
      axis: .vertical, contentExtent: 40, viewportExtent: 10, effectiveOffset: 0)
    let wide = ScrollIndicator(
      axis: .horizontal, contentExtent: 40, viewportExtent: 10, effectiveOffset: 0)
    var state: Void = ()
    let environment = EnvironmentValues()

    #expect(
      strip.sizeThatFits(
        ProposedSize(width: nil, height: nil), state: &state, environment: environment)
        == TerminalSize(columns: 1, rows: 10))
    #expect(
      wide.sizeThatFits(
        ProposedSize(width: nil, height: nil), state: &state, environment: environment)
        == TerminalSize(columns: 10, rows: 1))
  }

  @Test
  func `a strip takes one cell across and the length it is given along`() {
    let strip = ScrollIndicator(
      axis: .vertical, contentExtent: 40, viewportExtent: 10, effectiveOffset: 0)
    var state: Void = ()
    let environment = EnvironmentValues()

    #expect(
      strip.sizeThatFits(
        ProposedSize(width: 4, height: 16), state: &state, environment: environment)
        == TerminalSize(columns: 1, rows: 16))
    #expect(
      strip.sizeThatFits(
        ProposedSize(width: 0, height: 10), state: &state, environment: environment)
        == TerminalSize(columns: 0, rows: 10))
    #expect(
      strip.sizeThatFits(
        ProposedSize(width: 1, height: 0), state: &state, environment: environment)
        == TerminalSize(columns: 1, rows: 0))
  }

  @Test
  func `a strip over metrics that are out of range draws as the nearest valid ones do`()
    async throws
  {
    let valid = try await screen(1, 6) {
      ScrollIndicator(
        axis: .vertical, contentExtent: 12, viewportExtent: 12, effectiveOffset: 0)
    }
    let tooLarge = try await screen(1, 6) {
      ScrollIndicator(
        axis: .vertical, contentExtent: 12, viewportExtent: 40, effectiveOffset: 9)
    }
    let past = try await screen(1, 6) {
      ScrollIndicator(
        axis: .vertical, contentExtent: 40, viewportExtent: 10, effectiveOffset: 1_000)
    }
    let last = try await screen(1, 6) {
      ScrollIndicator(
        axis: .vertical, contentExtent: 40, viewportExtent: 10, effectiveOffset: 30)
    }
    let negative = try await screen(1, 6) {
      ScrollIndicator(
        axis: .vertical, contentExtent: -5, viewportExtent: -3, effectiveOffset: -2)
    }
    let empty = try await screen(1, 6) {
      ScrollIndicator(
        axis: .vertical, contentExtent: 1, viewportExtent: 0, effectiveOffset: 0)
    }

    #expect(try tooLarge.styledGridText() == valid.styledGridText())
    #expect(try past.styledGridText() == last.styledGridText())
    #expect(try negative.styledGridText() == empty.styledGridText())
  }

  @Test
  func `a strip over a content of the largest size keeps its geometry`() {
    let strip = ScrollIndicator(
      axis: .vertical, contentExtent: Int.max, viewportExtent: Int.max / 2,
      effectiveOffset: Int.max / 4)

    #expect(strip.thumb(track: 10) == ScrollThumb(start: 2, length: 4))
  }

  @Test
  func `the bar of a scroll view stands on the fill behind the view`() async throws {
    let grid = try await screen(8, 3) {
      ScrollView(.horizontal) {
        TextRows("a line that is long")
      }
      .background(.ansi(.blue))
    }
    .styledGridText()

    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      a line t
      ━━━─────
      ── style ──
      AAAAAAAA
      BBBCCCCC
      ── legend ──
      .  default
      A  bg=indexed(4)
      B  fg=accent bg=indexed(4)
      C  fg=border bg=indexed(4)

      """
    }
  }

  @Test
  func `a bar on the edge of a box stands on the fill behind the box`() async throws {
    let grid = try await screen(8, 4) {
      Box {
        ScrollView {
          ForEach(0..<9, id: \.self) { Text("\($0)") }
        }
      }
      .background(.ansi(.blue))
    }
    .styledGridText()

    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ╭──────╮
      │ 0    █
      │ 1    │
      ╰──────╯
      ── style ──
      AAAAAAAA
      ABCBBBBD
      ABCBBBBA
      AAAAAAAA
      ── legend ──
      .  default
      A  fg=border bg=indexed(4)
      B  bg=indexed(4)
      C  fg=primary bg=indexed(4)
      D  fg=accent bg=indexed(4)

      """
    }
  }

  @Test
  func `the bar of a run's output stands on the fill its rows stand on`() async throws {
    let grid = try await screen(8, 3) {
      ANSIText("one two\nthree\nfour\nfive\nsix\nseven")
        .background(.ansi(.blue))
    }
    .styledGridText()

    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      one two█
      three  ┃
      four   ┃
      ── style ──
      AAAAAAAB
      AAAAACCD
      AAAACCCD
      ── legend ──
      .  default
      A  fg=primary bg=indexed(4)
      B  fg=accent bg=indexed(4)
      C  bg=indexed(4)
      D  fg=focus bg=indexed(4) bold

      """
    }
  }

  @Test
  func `the bar of a JSON tree has no fill where its rows have none`() async throws {
    let grid = try await screen(12, 3) {
      JSON(["a": 1, "b": 2, "c": 3, "d": 4, "e": 5, "f": 6])
        .background(.ansi(.blue))
    }
    .styledGridText()

    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ▌   a  1   █
          b  2   │
          c  3   │
      ── style ──
      ABCBDBBEBBBA
      ..F.G..H...I
      ..F.G..H...I
      ── legend ──
      .  default
      A  fg=accent
      B  bg=selection.fill
      C  fg=secondary bg=selection.fill
      D  fg=primary bg=selection.fill
      E  fg=syntax.constant bg=selection.fill
      F  fg=secondary
      G  fg=primary
      H  fg=syntax.constant
      I  fg=border

      """
    }
  }

  @Test
  func `a bar takes the fill around it and leaves the underline to the text`()
    async throws
  {
    let grid = try await screen(8, 4) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.horizontal) {
          TextRows("a line that is long")
        }
        ANSIText("one two\nthree\nfour")
          .frame(height: 2)
      }
      .background(.ansi(.blue))
      .underline()
      .bold()
    }
    .styledGridText()

    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      a line t
      ━━━─────
      one two█
      three  ┃
      ── style ──
      AAAAAAAA
      BBBCCCCC
      DDDDDDDB
      DDDDDAAE
      ── legend ──
      .  default
      A  bg=indexed(4) bold underline
      B  fg=accent bg=indexed(4)
      C  fg=border bg=indexed(4)
      D  fg=primary bg=indexed(4) bold underline
      E  fg=focus bg=indexed(4) bold

      """
    }
  }
}
