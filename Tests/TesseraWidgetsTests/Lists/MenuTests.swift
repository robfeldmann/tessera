import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The menus of the design page.
private enum MenuFixtures {
  static var moreItems: [MenuItem] {
    [
      .header("Deployment"),
      MenuItem(act: "logs", label: "Open logs", icon: .list).keyboardShortcut("cmd", "l"),
      MenuItem(act: "follow", label: "Tail output", icon: .history).checked(),
      .separator,
      MenuItem(act: "copy", label: "Copy URL", icon: .file)
        .keyboardShortcut("cmd", "shift", "C"),
      MenuItem(act: "share", label: "Send preview", icon: .download)
        .detail("Expires in 7 days"),
      MenuItem(act: "pin", label: "Bookmark service").disabled(reason: "Needs a sidebar"),
      MenuItem(act: "export", label: "Export", icon: .download)
        .submenu([
          MenuItem(act: "json", label: "JSON"),
          MenuItem(act: "csv", label: "CSV").detail("Spreadsheet"),
          MenuItem(act: "logs-text"),
        ]),
      .separator,
      MenuItem(act: "mute", label: "Mute alerts").disabled(),
      MenuItem(act: "delete", label: "Delete...", icon: .trash).destructive(),
      MenuItem(act: "open-file"),
    ]
  }

  static var more: Menu {
    Menu("More", icon: .list, items: moreItems).align(.end)
  }

  static var sort: Menu {
    Menu(
      "Sort", icon: .list,
      items: [
        .header("Sort by"),
        MenuItem(act: "name", label: "Name").radio("sort").checked(),
        MenuItem(act: "deploy", label: "Last run").radio("sort").keyboardShortcut("d"),
        MenuItem(act: "size", label: "Size").radio("sort"),
        .separator,
        .header("Show"),
        MenuItem(act: "hidden", label: "Hidden hosts").checked()
          .keyboardShortcut("shift", "H"),
        MenuItem(act: "archived", label: "Archived").checked(false),
      ]
    )
    .align(.end)
  }

  static var release: Menu {
    Menu(
      "Release", icon: .rocket,
      items: [
        MenuItem(act: "promote", label: "Promote", icon: .rocket)
          .detail("Promote the staging build"),
        MenuItem(act: "rollback", label: "Roll back", icon: .undo)
          .detail("Go back one release"),
        MenuItem(act: "pause", label: "Pause canary", icon: .eye)
          .detail("Hold after 25% of hosts"),
      ]
    )
    .caret()
  }

  static var run: Menu {
    Menu(
      "Run",
      items: [
        MenuItem(act: "run-now", label: "Run now", icon: .bolt)
          .detail("On this laptop")
          .keyboardShortcut("cmd", "enter"),
        MenuItem(act: "schedule", label: "Schedule", icon: .history)
          .detail("Weekdays at 06:15"),
        .separator,
        MenuItem(act: "cancel", label: "Clear queue", icon: .trash)
          .detail("3 jobs waiting").destructive(),
      ]
    )
    .role(.primary)
    .controlSize(.sm)
  }

  static var view: Menu {
    Menu(
      icon: .list,
      items: [
        MenuItem(act: "compact", label: "Compact rows").checked(false),
        MenuItem(act: "wrap", label: "Wrap labels").checked(),
      ]
    )
  }

  /// Four triggers in a row, with the view options open.
  @MainActor
  static var preview: some View {
    VStack(alignment: .leading) {
      HStack(spacing: 2) {
        release
        run.menuStyle(.dense)
        view.open().help("View options").buttonStyle(.plain)
        Menu("Pin", icon: .eye, items: []).disabled(reason: "Read-only view")
      }
      Spacer()
    }
  }

  /// The menu of a trigger on the bottom row.
  @MainActor
  static var above: some View {
    VStack(alignment: .leading) {
      Spacer()
      release.keyboardShortcut("r").open()
    }
  }

  private static var archive: Menu {
    Menu("Archive", items: []).disabled()
  }

  /// The five triggers of the section `menu triggers`, one of them open.
  @MainActor @ViewBuilder
  static func triggers(open: String? = nil, wraps: Bool = false) -> some View {
    VStack(alignment: .leading) {
      HStack(spacing: 2) {
        release.open(open == "release")
        run.open(open == "run").active(open == "run" ? "cancel" : nil).menuStyle(.dense)
        view.open(open == "view").help("View options").buttonStyle(.plain)
        Menu("Pin", icon: .eye, items: []).disabled(reason: "Read-only view")
        if !wraps {
          archive
        }
      }
      if wraps {
        archive
      }
      Spacer()
    }
  }
}

/// A menu at the top right of the screen, as the page draws it over its app.
@MainActor @ViewBuilder
private func topRight(_ menu: some View) -> some View {
  VStack(alignment: .leading) {
    HStack {
      Spacer()
      menu
    }
    Spacer()
  }
}

/// The cells of a wireframe a menu draws: the rest is the app under it, which is not the
/// menu's to draw.
private struct Cells {
  var columns: Range<Int>
  var rows: Range<Int>
}

/// The first cell of `cells` where what `root` shows after `keys` is not the wireframe `id`
/// of the menu's page, or `nil` when there is none.
@MainActor
private func difference<Root: View>(
  _ wireframe: Wireframe, _ cells: [Cells], rows: Int? = nil,
  profile: TerminalProfile = listProbe, keys: [InputEvent] = [],
  @ViewBuilder _ root: @escaping @MainActor () -> Root
) async throws -> String? {
  let id = wireframe.reference
  let columns = wireframe.columns
  let screen = try await listScreen(
    of: { ListViewApp(root) }, columns: columns, rows: rows ?? wireframe.rowCount,
    profile: profile, keys: keys)
  let monochrome = screen.drawsNoColor ? wireframe.monochrome : nil
  let styled = monochrome ?? wireframe.styled
  for rect in cells {
    for row in rect.rows {
      let expected = Wireframe.columnTexts(of: wireframe.rows[row])
      for column in rect.columns {
        let wanted = column < expected.count ? expected[column] : " "
        let cell = screen.rows[row][column]
        let got = cell.isContinuation ? "" : String(cell.cell.character)
        if wanted != got {
          return "\(id) row \(row) column \(column): \(wanted) is not \(got)\n"
            + screen.rows.map { $0.map { String($0.cell.character) }.joined() }
            .joined(separator: "\n")
        }
        guard let styled else {
          continue
        }
        let wantedStyle = styled.words(row: row, column: column)
        let gotStyle = Set(
          ScreenGrid.style(of: cell.cell, palette: screen.palette)
            .split(separator: " ").map(String.init))
        if CellStyleSpec.canonical(wantedStyle) != CellStyleSpec.canonical(gotStyle) {
          return "\(id) row \(row) column \(column) \(wanted): style "
            + "\(Wireframe.spell(wantedStyle)) is not \(Wireframe.spell(gotStyle))"
        }
      }
    }
  }
  return nil
}

@Suite
@MainActor
struct MenuWireframeTests {
  @Test
  func `a closed menu draws its trigger`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "more-80"),
      [Cells(columns: 72..<80, rows: 0..<1)]
    ) {
      topRight(MenuFixtures.more)
    }
    #expect(first == nil, "\(first ?? "")")
    let second = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "more-40"),
      [Cells(columns: 32..<40, rows: 0..<1)]
    ) {
      topRight(MenuFixtures.more)
    }
    #expect(second == nil, "\(second ?? "")")
  }

  @Test
  func `an open menu shows the submenu beside its row`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "more-open-80"),
      [
        Cells(columns: 72..<80, rows: 0..<1),
        Cells(columns: 56..<80, rows: 1..<18),
        Cells(columns: 39..<56, rows: 10..<17),
      ]
    ) {
      topRight(MenuFixtures.more.open().active("export"))
    }
    #expect(first == nil, "\(first ?? "")")
  }

  @Test
  func `at 40 columns the submenu lies over its menu`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "more-open-40"),
      [Cells(columns: 32..<40, rows: 0..<1), Cells(columns: 16..<40, rows: 1..<18)],
      keys: [.key(Key(code: .right))]
    ) {
      topRight(MenuFixtures.more.open().active("export"))
    }
    #expect(first == nil, "\(first ?? "")")
  }

  @Test
  func `at 34 columns the menu keeps its width`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "more-open-34"),
      [Cells(columns: 26..<34, rows: 0..<1), Cells(columns: 10..<34, rows: 1..<18)]
    ) {
      topRight(MenuFixtures.more.open())
    }
    #expect(first == nil, "\(first ?? "")")
  }

  @Test
  func `radio and check rows mark what is on`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "sort-80"),
      [
        Cells(columns: 72..<80, rows: 0..<1),
        Cells(columns: 57..<80, rows: 1..<11),
      ]
    ) {
      topRight(MenuFixtures.sort.open().active("size").menuStyle(.dense))
    }
    #expect(first == nil, "\(first ?? "")")
    let second = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "sort-40"),
      [
        Cells(columns: 32..<40, rows: 0..<1),
        Cells(columns: 17..<40, rows: 1..<11),
      ]
    ) {
      topRight(MenuFixtures.sort.open().active("size").menuStyle(.dense))
    }
    #expect(second == nil, "\(second ?? "")")
  }

  @Test
  func `the triggers draw in their looks`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "triggers-80"),
      [Cells(columns: 0..<80, rows: 0..<1)]
    ) {
      MenuFixtures.triggers()
    }
    #expect(first == nil, "\(first ?? "")")
    let second = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "triggers-40"),
      [Cells(columns: 0..<40, rows: 0..<2)]
    ) {
      MenuFixtures.triggers(wraps: true)
    }
    #expect(second == nil, "\(second ?? "")")
  }

  @Test
  func `a rich menu opens under its trigger`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "triggers-release-80"),
      [Cells(columns: 0..<80, rows: 0..<1), Cells(columns: 0..<32, rows: 1..<9)]
    ) {
      MenuFixtures.triggers(open: "release")
    }
    #expect(first == nil, "\(first ?? "")")
    let second = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "triggers-release-40"),
      [Cells(columns: 0..<34, rows: 0..<1), Cells(columns: 0..<32, rows: 1..<9)]
    ) {
      MenuFixtures.triggers(open: "release", wraps: true)
    }
    #expect(second == nil, "\(second ?? "")")
  }

  @Test
  func `a dense menu keeps a detail beside its label`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "triggers-run-80"),
      [Cells(columns: 0..<80, rows: 0..<1), Cells(columns: 16..<50, rows: 1..<6)]
    ) {
      MenuFixtures.triggers(open: "run")
    }
    #expect(first == nil, "\(first ?? "")")
    let second = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "triggers-run-40"),
      [Cells(columns: 0..<34, rows: 0..<1), Cells(columns: 6..<40, rows: 1..<7)]
    ) {
      MenuFixtures.triggers(open: "run", wraps: true)
    }
    #expect(second == nil, "\(second ?? "")")
  }

  @Test
  func `an open quiet trigger shows its caps`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "preview-80"),
      [
        Cells(columns: 0..<36, rows: 0..<1),
        Cells(columns: 23..<42, rows: 1..<5),
      ]
    ) {
      MenuFixtures.preview
    }
    #expect(first == nil, "\(first ?? "")")
    let second = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "preview-40"),
      [
        Cells(columns: 0..<36, rows: 0..<1),
        Cells(columns: 21..<40, rows: 1..<5),
      ]
    ) {
      MenuFixtures.preview
    }
    #expect(second == nil, "\(second ?? "")")
  }

  @Test
  func `a menu with no room below opens above`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "above-80"),
      [Cells(columns: 0..<32, rows: 6..<14), Cells(columns: 0..<18, rows: 14..<15)]
    ) {
      MenuFixtures.above
    }
    #expect(first == nil, "\(first ?? "")")
    let second = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "above-40"),
      [Cells(columns: 0..<32, rows: 6..<14), Cells(columns: 0..<18, rows: 14..<15)]
    ) {
      MenuFixtures.above
    }
    #expect(second == nil, "\(second ?? "")")
  }

  @Test
  func `a menu taller than its room scrolls to the cursor`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "scroll-80"),
      [
        Cells(columns: 72..<80, rows: 0..<1),
        Cells(columns: 56..<80, rows: 1..<11),
      ], rows: 11
    ) {
      topRight(MenuFixtures.more.open().active("export"))
    }
    #expect(first == nil, "\(first ?? "")")
    let second = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "scroll-40"),
      [
        Cells(columns: 32..<40, rows: 0..<1),
        Cells(columns: 16..<40, rows: 1..<11),
      ], rows: 11
    ) {
      topRight(MenuFixtures.more.open().active("export"))
    }
    #expect(second == nil, "\(second ?? "")")
  }

  @Test
  func `the menu draws in ASCII`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "ascii-80"),
      [Cells(columns: 72..<80, rows: 0..<1), Cells(columns: 35..<80, rows: 1..<18)],
      profile: listAscii
    ) {
      topRight(MenuFixtures.more.open().active("export"))
    }
    #expect(first == nil, "\(first ?? "")")
  }

  @Test
  func `the menu draws in ASCII at 40 columns`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "ascii-40"),
      [Cells(columns: 32..<40, rows: 0..<1), Cells(columns: 12..<40, rows: 1..<11)],
      profile: listAscii
    ) {
      topRight(MenuFixtures.sort.open().active("size").menuStyle(.dense))
    }
    #expect(first == nil, "\(first ?? "")")
  }

  // In Unicode a file has no glyph, and an image's is its name, too wide for the column.
  @Test(arguments: [IconName.file, .image])
  func `a menu whose only icon does not show keeps no room for it`(_ icon: IconName)
    async throws
  {
    let menu = Menu(
      "Open",
      items: [
        MenuItem(act: "copy", label: "Copy URL", icon: icon),
        MenuItem(act: "share", label: "Send preview"),
      ]
    ).open()
    let picture = try await drawnPicture(menu, columns: 24, rows: 6, profile: .unicode)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
      ▐Open▌
      ╭────────────────╮
      │▌ Copy URL      │
      │  Send preview  │
      ╰────────────────╯

      """
    }
  }

  @Test
  func `an icon wider than a cell leaves its row's mark column blank`() async throws {
    let menu = Menu(
      "Open",
      items: [
        MenuItem(act: "image", label: "Insert image", icon: .image).detail("From a file"),
        MenuItem(act: "promote", label: "Promote", icon: .rocket),
        MenuItem(act: "share", label: "Send preview"),
      ]
    ).open()
    let picture = try await drawnPicture(menu, columns: 24, rows: 7, profile: .unicode)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
      ▐Open▌
      ╭─────────────────╮
      │▌   Insert image │
      │▌   From a file  │
      │  ⇑ Promote      │
      │    Send preview │
      ╰─────────────────╯
      """
    }
  }

  @Test
  func `a Nerd Font glyph and its blank fill the mark column`() async throws {
    let menu = Menu(
      "Open",
      items: [
        MenuItem(act: "copy", label: "Copy URL", icon: .file),
        MenuItem(act: "share", label: "Send preview"),
      ]
    ).open()
    let picture = try await drawnPicture(menu, columns: 24, rows: 6, profile: .nerdFont)

    // The glyph, a private-use codepoint, reads as `@` here.
    let glyph = IconName.file.glyph(in: .nerdFont).text.prefix(1)
    let rows = picture.rows.joined(separator: "\n").replacing(glyph, with: "@")
    assertInlineSnapshot(of: rows, as: .lines) {
      """
      ▐Open▌
      ╭─────────────────╮
      │▌ @ Copy URL     │
      │    Send preview │
      ╰─────────────────╯

      """
    }
  }

  @Test
  func `the menu reads with no colour`() async throws {
    let first = try await difference(
      try Wireframe.fence("docs/design/kinds/menu.md", "mono-80"),
      [Cells(columns: 72..<80, rows: 0..<1), Cells(columns: 39..<80, rows: 1..<18)],
      profile: listNoColour
    ) {
      topRight(MenuFixtures.more.open().active("export"))
    }
    #expect(first == nil, "\(first ?? "")")
  }
}
