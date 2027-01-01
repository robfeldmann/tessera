import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The status page's `default` state: a line of text, then the strip the reference builds.
@MainActor
private func defaultState() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    TextRows("Deployments: booking-api, billing, search")
    Status {
      StatusItem("main", icon: .branch).layoutPriority(3)
      StatusItem(TextSpan("src/server.lua", tokens: [.path]))
        .frame(minWidth: .characters(12))
        .layoutPriority(5)
      StatusItem("ready")
        .tone(.success)
        .frame(minWidth: .fraction(0.3))
        .layoutPriority(2)
      Spacer()
      StatusItem("2", icon: .warning)
        .tone(.error)
        .layoutPriority(4)
      StatusItem("menu")
      StatusItem("12:00").layoutPriority(1)
    }
  }
}

/// The status page's `transparent` state: two segments, one in each group.
@MainActor
private func transparentState() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    TextRows("The strip shows the view behind it.")
    Status {
      StatusItem("main", icon: .branch).layoutPriority(3)
      Spacer()
      StatusItem("2", icon: .warning)
        .tone(.error)
        .layoutPriority(4)
    }
    .transparent()
  }
}

/// A strip of four segments at priority 0, `a` and `b` in the left group, `c` and `d` in
/// the right group, each 3 cells wide.
@MainActor
private func letters() -> some View {
  Status {
    StatusItem("a")
    StatusItem("b")
    Spacer()
    StatusItem("c")
    StatusItem("d")
  }
}

/// The segment row of `view` drawn in `columns` columns: the strip's second row.
@MainActor
private func row(
  of view: some View, columns: Int, profile: PictureProfile = .unicode
) async throws -> String {
  let picture = try await drawnPicture(view, columns: columns, rows: 2, profile: profile)
  return picture.rows[1]
}

/// Stands for the keys a program binds: it declares `keys` and draws a cell.
private struct DeclaredKeys: InteractiveKind {
  static var role: String { "declared-keys" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  let keys: [KeyDeclaration]

  var keyBindings: [KeyDeclaration] { keys }
  var takesFocus: Bool { false }

  var body: some View {
    Spacer().frame(width: 1, height: 1)
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// The strip's segment row for `root` at `columns`.
@MainActor
private func strip(
  columns: Int, _ root: @escaping @MainActor () -> some View
) async throws -> String {
  var registry = ApplicationRegistry()
  registry.register("strip", viewports: [.desktop]) { ListViewApp(root) }
  var row = ""
  try await registry.withHeadlessHost(
    "strip", at: .custom(TerminalSize(columns: columns, rows: 3))
  ) { host in
    row = host.screenRows[2]
  }
  return row
}

@MainActor
@Suite
struct `Status kind` {
  // MARK: Drawing

  @Test
  func `draws a rule over the segment row, the groups at the edges, the gap between`()
    async throws
  {
    let picture = try await drawnPicture(defaultState(), columns: 80, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Deployments: booking-api, billing, search
      ────────────────────────────────────────────────────────────────────────────────
       ⎇ main  src/server.lua  ready                                 ⚠ 2  menu  12:00
      ── style ──

      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .B.BBBB..BBBBBBBBBBBBBB..CCCCC.................................D.E..BBBB..BBBBB
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=success
      D  fg=error
      E  fg=primary

      """
    }
  }

  @Test
  func
    `drops the two lowest priorities at 40 columns and opens the gap before the errors`()
    async throws
  {
    let picture = try await drawnPicture(defaultState(), columns: 40, rows: 4)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Deployments: booking-api, billing,
      search
      ────────────────────────────────────────
       ⎇ main  src/server.lua  ready      ⚠ 2
      ── style ──


      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .B.BBBB..BBBBBBBBBBBBBB..CCCCC......D.E
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=success
      D  fg=error
      E  fg=primary

      """
    }
  }

  @Test
  func `loses its hue under NO_COLOR at 80 and at 40 columns`() async throws {
    let wide = try await drawnPicture(
      defaultState(), columns: 80, rows: 3, profile: .noColor)
    let narrow = try await drawnPicture(
      defaultState(), columns: 40, rows: 4, profile: .noColor)
    assertInlineSnapshot(of: wide.styles + "\n\n" + narrow.styles, as: .lines) {
      """
      ── chars ──
      Deployments: booking-api, billing, search
      ────────────────────────────────────────────────────────────────────────────────
       ⎇ main  src/server.lua  ready                                 ⚠ 2  menu  12:00
      ── style ──

      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .A.AAAA..AAAAAAAAAAAAAA.............................................AAAA..AAAAA
      ── legend ──
      .  default
      A  dim


      ── chars ──
      Deployments: booking-api, billing,
      search
      ────────────────────────────────────────
       ⎇ main  src/server.lua  ready      ⚠ 2
      ── style ──


      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .A.AAAA..AAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  dim

      """
    }
  }

  @Test
  func `draws ASCII glyphs and fits to their widths at 80 and at 40 columns`()
    async throws
  {
    let wide = try await drawnPicture(
      defaultState(), columns: 80, rows: 3, profile: .ascii)
    let narrow = try await drawnPicture(
      defaultState(), columns: 40, rows: 4, profile: .ascii)
    assertInlineSnapshot(of: wide.styles + "\n\n" + narrow.styles, as: .lines) {
      """
      ── chars ──
      Deployments: booking-api, billing, search
      --------------------------------------------------------------------------------
       git: main  src/server.lua  ready                            [!] 2  menu  12:00
      ── style ──

      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .BBBB.BBBB..BBBBBBBBBBBBBB..CCCCC............................DDD.E..BBBB..BBBBB
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=success
      D  fg=error
      E  fg=primary


      ── chars ──
      Deployments: booking-api, billing,
      search
      ----------------------------------------
       git: main  src/server.l~  ready  [!] 2
      ── style ──


      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .BBBB.BBBB..BBBBBBBBBBBBB..CCCCC..DDD.E
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=success
      D  fg=error
      E  fg=primary

      """
    }
  }

  @Test
  func `draws the transparent state as it draws the default over a plain page`()
    async throws
  {
    let wide = try await drawnPicture(transparentState(), columns: 80, rows: 3)
    let narrow = try await drawnPicture(transparentState(), columns: 40, rows: 3)
    assertInlineSnapshot(of: wide.styles + "\n\n" + narrow.styles, as: .lines) {
      """
      ── chars ──
      The strip shows the view behind it.
      ────────────────────────────────────────────────────────────────────────────────
       ⎇ main                                                                     ⚠ 2
      ── style ──

      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .B.BBBB.....................................................................C.D
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=error
      D  fg=primary


      ── chars ──
      The strip shows the view behind it.
      ────────────────────────────────────────
       ⎇ main                             ⚠ 2
      ── style ──

      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .B.BBBB.............................C.D
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=error
      D  fg=primary

      """
    }
  }

  @Test
  func `draws the transparent state with its colours removed and in ASCII`()
    async throws
  {
    let plain = try await drawnPicture(
      transparentState(), columns: 80, rows: 3, profile: .noColor)
    let ascii = try await drawnPicture(
      transparentState(), columns: 40, rows: 3, profile: .ascii)
    assertInlineSnapshot(of: plain.styles + "\n\n" + ascii.styles, as: .lines) {
      """
      ── chars ──
      The strip shows the view behind it.
      ────────────────────────────────────────────────────────────────────────────────
       ⎇ main                                                                     ⚠ 2
      ── style ──

      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .A.AAAA
      ── legend ──
      .  default
      A  dim


      ── chars ──
      The strip shows the view behind it.
      ----------------------------------------
       git: main                        [!] 2
      ── style ──

      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .BBBB.BBBB........................CCC.D
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=error
      D  fg=primary

      """
    }
  }

  @Test
  func `an ASCII strip drops a segment the Unicode strip keeps`() async throws {
    let strip = Status {
      StatusItem("main", icon: .branch).layoutPriority(1)
      Spacer()
      StatusItem("ok").layoutPriority(2)
    }
    #expect(try await row(of: strip, columns: 12) == " ⎇ main  ok")
    #expect(try await row(of: strip, columns: 12, profile: .ascii) == "         ok")
  }

  // MARK: Fitting

  @Test
  func `a spacer splits the segments into a group at each end`() async throws {
    let split = Status {
      StatusItem("a")
      StatusItem("b")
      Spacer()
      StatusItem("c")
    }
    let whole = Status {
      StatusItem("a")
      StatusItem("b")
      StatusItem("c")
    }

    #expect(try await row(of: split, columns: 16) == " a  b         c")
    #expect(try await row(of: whole, columns: 16) == " a  b  c")
  }

  @Test
  func `drops by layout priority across both groups as the row narrows`() async throws {
    let strip = Status {
      StatusItem("aa").layoutPriority(3)
      StatusItem("bb")
      Spacer()
      StatusItem("cc").layoutPriority(1)
      StatusItem("dd").layoutPriority(2)
    }

    #expect(try await row(of: strip, columns: 16) == " aa  bb  cc  dd")
    #expect(try await row(of: strip, columns: 15) == " aa     cc  dd")
    #expect(try await row(of: strip, columns: 11) == " aa     dd")
    #expect(try await row(of: strip, columns: 7) == " aa")
  }

  @Test
  func `a strip with nothing to show keeps its rows`() async throws {
    let page = VStack(alignment: .leading, spacing: 0) {
      TextRows("above")
      Status {
        ForEach([String](), id: \.self) { StatusItem($0) }
      }
      Status { Spacer() }
      TextRows("below")
    }

    let picture = try await drawnPicture(page, columns: 12, rows: 6)

    #expect(
      picture.rows == ["above", "────────────", "", "────────────", "", "below"])
  }

  @Test
  func `drops the segment of the lowest priority first`() async throws {
    let strip = Status {
      StatusItem("aa").layoutPriority(2)
      StatusItem("bb")
      StatusItem("cc").layoutPriority(1)
    }
    #expect(try await row(of: strip, columns: 12) == " aa  bb  cc")
    #expect(try await row(of: strip, columns: 11) == " aa  cc")
    #expect(try await row(of: strip, columns: 8) == " aa  cc")
    #expect(try await row(of: strip, columns: 7) == " aa")
  }

  @Test
  func `counts a segment with a minimum at the minimum when it picks what drops`()
    async throws
  {
    let strip = Status {
      StatusItem("aaaaaaaaaa")
        .frame(minWidth: .characters(3))
        .layoutPriority(1)
      StatusItem("bb")
    }
    // Counted 5 + 4 = 9 fits, so `bb` stays and the first truncates to its minimum.
    #expect(try await row(of: strip, columns: 9) == " aa…  bb")
    // Counted 9 exceeds 8, so `bb`, the lower priority, drops, and the segment left
    // truncates to the row.
    #expect(try await row(of: strip, columns: 8) == " aaaaa…")
  }

  @Test
  func `breaks a tie by dropping the later of the groups interleaved from their edges`()
    async throws
  {
    // Every segment has priority 0: the order of dropping is right 2nd, left 2nd, right
    // 1st, left 1st.
    let strip = letters()
    #expect(try await row(of: strip, columns: 12) == " a  b  c  d")
    #expect(try await row(of: strip, columns: 11) == " a  b    d")
    #expect(try await row(of: strip, columns: 8) == " a    d")
    #expect(try await row(of: strip, columns: 5) == " a")
    #expect(try await row(of: strip, columns: 2) == " a")
  }

  @Test
  func `truncates the segments with a minimum down to it with an ellipsis`() async throws
  {
    let strip = Status {
      StatusItem("main", icon: .branch).layoutPriority(1)
      StatusItem("src/server.lua")
        .frame(minWidth: .characters(6))
        .layoutPriority(2)
      Spacer()
      StatusItem("ready").layoutPriority(3)
    }
    // Natural 8 + 16 + 7 = 31, and the path counts 6 + 2 cells while it can truncate.
    #expect(try await row(of: strip, columns: 31) == " ⎇ main  src/server.lua  ready")
    #expect(try await row(of: strip, columns: 30) == " ⎇ main  src/server.l…  ready")
    #expect(try await row(of: strip, columns: 23) == " ⎇ main  src/s…  ready")
  }

  @Test
  func `cuts only what the row needs from a segment with a minimum`() async throws {
    // The default state at 35 columns is one cell over: the path gives up one cell, and no
    // blank cell opens beside the ellipsis.
    let rows = try await drawnPicture(defaultState(), columns: 35, rows: 4).rows
    #expect(rows[2] == String(repeating: "─", count: 35))
    #expect(rows[3] == " ⎇ main  src/server.l…  ready  ⚠ 2")
  }

  @Test
  func `gives way from the lowest priority when several segments have a minimum`()
    async throws
  {
    let strip = Status {
      StatusItem("aaaaaaaa")
        .frame(minWidth: .characters(3))
        .layoutPriority(2)
      StatusItem("bbbbbbbb")
        .frame(minWidth: .characters(3))
        .layoutPriority(1)
    }
    // Natural 10 + 10 = 20, and each counts 5. The lower priority gives up the overflow,
    // down to 5 at most, before the other gives up any.
    #expect(try await row(of: strip, columns: 17) == " aaaaaaaa  bbbb…")
    #expect(try await row(of: strip, columns: 12) == " aaaa…  bb…")
  }

  @Test
  func `truncates a segment with an icon to the minimum of its text`() async throws {
    let strip = Status {
      StatusItem("src/server.lua", icon: .branch)
        .frame(minWidth: .characters(6))
        .layoutPriority(2)
      Spacer()
      StatusItem("ready").layoutPriority(3)
    }
    // Natural 18 + 7 = 25. The segment counts 10 cells: the padding, the icon and its gap
    // stay and the text is 6 cells.
    #expect(try await row(of: strip, columns: 17) == " ⎇ src/s…  ready")
  }

  @Test
  func `truncates a minimum given as a share of the row`() async throws {
    let strip = Status {
      StatusItem("main").layoutPriority(1)
      StatusItem("abcdefghijklmnopqrstuvwxyz")
        .frame(minWidth: .fraction(0.5))
        .layoutPriority(2)
    }
    // Half of 20 is 10 cells of text at least, and the overflow of 14 takes the segment
    // from 28 to 14 cells.
    #expect(try await row(of: strip, columns: 20) == " main  abcdefghijk…")
  }

  @Test
  func `gives the leftover to the gap so the right group ends at the last column`()
    async throws
  {
    let strip = Status {
      StatusItem("a")
      Spacer()
      StatusItem("b")
    }
    #expect(try await row(of: strip, columns: 20) == " a                b")
    #expect(try await row(of: strip, columns: 7) == " a   b")
  }

  @Test
  func `truncates the last segment standing to the row it is in`() async throws {
    let strip = Status {
      StatusItem("filename.lua").layoutPriority(1)
    }
    #expect(try await row(of: strip, columns: 16) == " filename.lua")
    #expect(try await row(of: strip, columns: 10) == " filenam…")
    #expect(try await row(of: strip, columns: 4) == " f…")
  }

  @Test
  func `draws a strip of one segment in a row of 0, 1, or 2 cells`() async throws {
    var pictures: [String] = []
    for columns in 0...2 {
      let strip = Status { StatusItem("ab") }.frame(width: columns)
      let picture = try await drawnPicture(strip, columns: 6, rows: 2)
      pictures.append(picture.styles)
    }
    assertInlineSnapshot(of: pictures.joined(separator: "\n\n"), as: .lines) {
      """
      ── chars ──
      ── style ──
      ── legend ──
      .  default


      ── chars ──
      ─
      ── style ──
      A
      ── legend ──
      .  default
      A  fg=border


      ── chars ──
      ──
       …
      ── style ──
      AA
      .B
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary

      """
    }
  }

  @Test
  func `never drops or shrinks a child that is not a segment`() async throws {
    let strip = Status {
      TextRows("note")
      StatusItem("aa")
      Spacer()
      StatusItem("bb").layoutPriority(1)
    }
    #expect(try await row(of: strip, columns: 20) == "note aa          bb")
    #expect(try await row(of: strip, columns: 11) == "note    bb")
    #expect(try await row(of: strip, columns: 5) == "note")
  }

  @Test
  func `keeps a segment beside a key legend that is wider than the row`() async throws {
    let keys = ["alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf"]
    let declared = keys.enumerated().map { index, name in
      KeyDeclaration(
        KeyPattern(.character(Character("\(index)"))), label: name,
        event: DescribedEvent(name: name),
        priority: KeyLegendPriority(rawValue: Double(500 + 10 * (keys.count - index))))
    }

    // The legend is counted at the row, not at the 50 cells all its entries take, so the
    // segment is not dropped to make room for it.
    for columns in [24, 26, 34] {
      let row = try await strip(columns: columns) {
        VStack(alignment: .leading, spacing: 0) {
          DeclaredKeys(keys: declared)
          Status {
            StatusItem("main").layoutPriority(9)
            KeyLegend()
          }
        }
      }
      #expect(row.hasPrefix(" m"), "\(columns) columns: \(row)")
      #expect(row.contains("0 alpha"), "\(columns) columns: \(row)")
    }
  }

  @Test
  func `clips a text longer than the row to one row and keeps the strip two rows`()
    async throws
  {
    let strip = Status {
      TextRows("Deploying checkout-api to production now")
      Spacer()
      StatusItem("12:00")
    }
    for (columns, text) in [(20, "Deploying checkout-a"), (12, "Deploying ch")] {
      let picture = try await drawnPicture(strip, columns: columns, rows: 5)

      #expect(picture.rows == [String(repeating: "─", count: columns), text, "", "", ""])
    }
  }

  // MARK: Fill

  @Test
  func `draws the default strip over text as the over text wireframe`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/status.md", "over-text-80")
    try await expectDrawing(overText(transparent: false), is: wireframe)
  }

  @Test
  func `draws the transparent strip over text as its wireframe`() async throws {
    let wireframe = try Wireframe.fence(
      "docs/design/kinds/status.md", "over-text-transparent-80")
    try await expectDrawing(overText(transparent: true), is: wireframe)
  }

  @Test
  func `hides the view behind it with its fill`() async throws {
    let picture = try await drawnPicture(
      overText(transparent: false), columns: 80, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Deployments: booking-api, billing, search
      ────────────────────────────────────────────────────────────────────────────────
       ⎇ main                                                                     ⚠ 2
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      .C.CCCC.....................................................................D.A
      ── legend ──
      .  default
      A  fg=primary
      B  fg=border
      C  fg=secondary
      D  fg=error

      """
    }
  }

  @Test
  func `lets the view behind it show through its blank cells when it is transparent`()
    async throws
  {
    let picture = try await drawnPicture(
      overText(transparent: true), columns: 80, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Deployments: booking-api, billing, search
      ────────────────────────────────────────────────────────────────────────────────
       ⎇ main  billing: 3 jobs queued, cache warm, search indexed                 ⚠ 2
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      .C.CCCC.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.................D.A
      ── legend ──
      .  default
      A  fg=primary
      B  fg=border
      C  fg=secondary
      D  fg=error

      """
    }
  }

  @Test(arguments: [2, 4])
  func `a strip measures its segment row at its natural height whatever it is offered`(
    height: Int
  ) {
    let strip = Status {
      StatusItem("left")
      StatusItem {
        HStack(spacing: 1) {
          TextRows("a")
          Divider()
          TextRows("b")
        }
      }
    }

    let size = measuredSize(strip, ProposedSize(width: 40, height: height))

    #expect(size == TerminalSize(columns: 40, rows: 2))
  }

  @Test
  func `a wrapping segment is cut with its ellipsis in a strip offered two rows`()
    async throws
  {
    let strip = Status {
      StatusItem { Text("alpha beta gamma delta").wrap(.word) }
      Spacer()
      StatusItem("right")
    }

    let size = measuredSize(strip, ProposedSize(width: 14, height: 2))
    let picture = try await drawnPicture(strip, columns: 14, rows: 2)

    #expect(size == TerminalSize(columns: 14, rows: 2))
    #expect(picture.rows[1].hasPrefix(" alpha beta…"))
  }

  @Test
  func `a strip in a horizontal stack draws as it does alone`() async throws {
    let strip = Status {
      StatusItem("left")
      Divider()
      Spacer()
      StatusItem("right")
    }

    let alone = try await drawnPicture(strip, columns: 40, rows: 4)
    let inRow = try await drawnPicture(
      HStack(alignment: .top, spacing: 0) { strip }, columns: 40, rows: 4)

    #expect(inRow.rows == alone.rows)
    #expect(
      measuredSize(
        HStack(alignment: .top, spacing: 0) { strip }, ProposedSize(width: 40, height: 4)
      ).rows
        == 2)
  }
}

/// The strip of the status page's over-text drawing, in a `ZStack` over three lines of text:
/// the first above the strip, the third behind its segment row.
@MainActor
private func overText(transparent: Bool) -> some View {
  ZStack(alignment: .bottomLeading) {
    EnvironmentReader { environment in
      VStack(alignment: .leading, spacing: 0) {
        TextRows("Deployments: booking-api, billing, search")
        TextRows(" ")
        TextRows("         billing: 3 jobs queued, cache warm, search indexed")
      }
      .style(environment.styleRoles[.primary])
    }
    Status {
      StatusItem("main", icon: .branch).layoutPriority(3)
      Spacer()
      StatusItem("2", icon: .warning)
        .tone(.error)
        .layoutPriority(4)
    }
    .transparent(transparent)
  }
}

/// Expects `content` at 80 columns to draw `wireframe`, characters and styles, on a terminal
/// that tells every role apart.
@MainActor
private func expectDrawing(
  _ content: some View, is wireframe: Wireframe,
  sourceLocation: SourceLocation = #_sourceLocation
) async throws {
  let screen = try await screen(
    of: { content }, columns: 80, rows: wireframe.rowCount,
    profile: TerminalProfile(colors: .truecolor, theme: .probe))
  let difference = wireframe.difference(
    from: screen, column: 0, row: 0, isWholeScreen: true)
  #expect(
    difference == nil, "\(difference.map { "\($0)" } ?? "")",
    sourceLocation: sourceLocation)
}

// MARK: - Keys

/// What holds the button inside the second segment of the confirm strip.
enum ConfirmHolder: CaseIterable {
  case bare, buttons, card, column, foldedCard, previewedCard, row, stack

  /// The holders whose button is shown or pressable: a folded card with no preview
  /// shows no body.
  static let pressable = allCases.filter { $0 != .foldedCard }

  /// The rows the graph gives the strip: a card takes three at the least, as its head, a
  /// body row and its bottom edge, and is clipped to fewer.
  var rows: Int {
    switch self {
    case .card, .foldedCard, .previewedCard: 6
    default: 2
    }
  }
}

/// An app with a strip of a long question and a `StatusItem` holding an `OK` button (key `y`),
/// which share one priority, so the second is the one that drops when the row is short.
@MainActor
private final class ConfirmApp: @MainActor Application {
  var confirms = 0
  private(set) var applied: [InputEvent] = []
  let holder: ConfirmHolder

  var body: some View {
    Status {
      StatusItem("Deploy the whole fleet to production now?").layoutPriority(9)
      StatusItem {
        switch holder {
        case .bare: ok
        case .buttons: Buttons { ok }
        case .card: Card("Confirm") { ok }
        case .column: VStack { ok }
        case .foldedCard: Card("Confirm") { ok }.collapsible().collapsed()
        case .previewedCard:
          Card("Confirm") { ok }.collapsible().collapsed().preview(.lines(1))
        case .row: HStack { ok }
        case .stack: HStack { ok }
        }
      }
      .layoutPriority(9)
    }
  }

  private var ok: some View {
    Button("OK") { self.confirms += 1 }.keyboardShortcut("y")
  }

  init(holder: ConfirmHolder = .bare) {
    self.holder = holder
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

@MainActor
private func makeGraph(for app: ConfirmApp, columns: Int) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: app.holder.rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func press(_ character: Character, on app: ConfirmApp, in graph: ViewGraph)
  -> EventDisposition
{
  Step.run(
    app, graph: graph, event: .key(Key(code: .character(character))),
    isolation: MainActor.shared)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Status keys` {
  @Test
  func `a segment the strip dropped keeps the key of its button and the legend lists it`()
    async throws
  {
    let app = ConfirmApp()
    let graph = makeGraph(for: app, columns: 44)
    let picture = try await drawnPicture(app.body, columns: 44, rows: 2)

    let sent = press("y", on: app, in: graph)
    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())

    #expect(!picture.rows[1].contains("OK"))
    #expect(sent == .handled)
    #expect(app.confirms == 1)
    #expect(app.applied.isEmpty)
    #expect(entries.map(\.label) == ["ok"])
  }

  @Test
  func `a button the strip draws is pressed once and its key is not listed`() async throws
  {
    let app = ConfirmApp()
    let graph = makeGraph(for: app, columns: 80)
    let picture = try await drawnPicture(app.body, columns: 80, rows: 2)

    let sent = press("y", on: app, in: graph)
    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())

    #expect(picture.rows[1].contains("OK"))
    #expect(sent == .handled)
    #expect(app.confirms == 1)
    #expect(entries.isEmpty)
  }

  @Test(arguments: ConfirmHolder.pressable)
  func `a holder in a dropped segment is pressed once and its keys listed once`(
    holder: ConfirmHolder
  ) {
    let app = ConfirmApp(holder: holder)
    let graph = makeGraph(for: app, columns: 44)

    let sent = press("y", on: app, in: graph)
    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())

    #expect(sent == .handled, "\(holder)")
    #expect(app.confirms == 1, "\(holder)")
    #expect(entries.map(\.label) == ["ok"], "\(holder)")
  }

  @Test
  func `a folded card with no preview in a segment declares no key for its body`() {
    let app = ConfirmApp(holder: .foldedCard)
    let graph = makeGraph(for: app, columns: 44)

    let sent = press("y", on: app, in: graph)
    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())

    #expect(sent == .ignored)
    #expect(app.confirms == 0)
    #expect(entries.isEmpty)
  }

  @Test(arguments: ConfirmHolder.pressable)
  func `a holder the strip draws is pressed once and its keys are not listed`(
    holder: ConfirmHolder
  ) {
    let app = ConfirmApp(holder: holder)
    let graph = makeGraph(for: app, columns: 80)

    let sent = press("y", on: app, in: graph)
    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())

    #expect(sent == .handled, "\(holder)")
    #expect(app.confirms == 1, "\(holder)")
    #expect(entries.isEmpty, "\(holder)")
  }

  @Test
  func `a disabled button in a dropped segment declares no key`() {
    let app = ConfirmApp()
    let graph = ViewGraph(
      root: {
        Status {
          StatusItem("Deploy the whole fleet to production now?").layoutPriority(9)
          StatusItem {
            Button("OK") { app.confirms += 1 }.keyboardShortcut("y").disabled()
          }
          .layoutPriority(9)
        }
      }, size: TerminalSize(columns: 44, rows: 2))
    graph.layoutIfNeeded()

    let sent = press("y", on: app, in: graph)

    #expect(sent == .ignored)
    #expect(app.confirms == 0)
    #expect(graph.keyDeclarations().isEmpty)
  }
  @Test
  func `a toast is on the row above a strip, and above a confirmation`() {
    func toastFrame(@ViewBuilder over strip: @escaping () -> some View) -> Rect? {
      let graph = ViewGraph(
        root: { Toasting(strip: strip) }, size: TerminalSize(columns: 40, rows: 8))
      graph.layoutIfNeeded()
      return graph.openLayers.last?.frame
    }

    #expect(
      toastFrame { Status { StatusItem("main") } }
        == Rect(column: 17, row: 5, columns: 5, rows: 1))
    #expect(
      toastFrame { Confirm("Deploy?", action: "Deploy") {} }?.origin.row == 5)
    #expect(toastFrame { TextRows("main") }?.origin.row == 7)
  }
}

/// The owner of a passive layer on the bottom edge, over a page that ends with `strip`.
private struct Toasting<Strip: View>: DescribedView {
  @ViewBuilder let strip: () -> Strip

  var viewDescription: ViewDescription {
    ViewDescription(role: "toasting")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Spacer()
      strip()
    }
    .layer(
      isOpen: true, policy: .passive, placement: .screen(.bottom),
      margin: EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0), clearsDock: true,
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: { TextRows("Saved") })
  }
}
