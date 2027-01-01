import Tessera
@_spi(Kinds) import TesseraWidgets

// The Lists page's states, with the sample data of the reference's `lists` elements module
// and the previews of its kinds in the preview catalogue.

extension ListsPage {
  /// The states of the Lists page's kinds.
  public static var states: [KindState] {
    [
      KindState("list", "default", contentCharacters: "↑“”") {
        fileList(selection: "f2", empty: true)
      },
      KindState("list", "default-step-1", contentCharacters: "↑") {
        fileList(selection: "f5", empty: false)
      },
      KindState("list", "virtual", contentCharacters: "·") { buildLog(selection: "l3") },
      KindState("list", "virtual-step-1", contentCharacters: "·") {
        buildLog(selection: "l7")
      },
      KindState("list", "virtual-step-1-unfocused", contentCharacters: "·") {
        buildLog(selection: "l7").inert()
      },

      KindState("item", "tones", contentCharacters: "↓") { itemTones() },

      KindState("menu", "more") { moreMenu(open: false) },
      // A menu is a layer too, so its open states hold their rows the same way.
      KindState("menu", "more-step-1", rows: 17, contentCharacters: "…") {
        moreMenu(open: true)
      },
      KindState("menu", "sort", rows: 11) { sortMenu() },
      KindState("menu", "triggers") { menuTriggers() },
      KindState("menu", "preview") { menuPreview() },

      // A menu is a layer over the screen and adds nothing to its bar's height, so a state
      // with an open menu says how many rows hold both.
      KindState("menubar", "strip", rows: 10) {
        stripMenuBar(open: "view", active: "zoom-out")
      },
      KindState("menubar", "strip-step-1", rows: 8, contentCharacters: "…") {
        stripMenuBar(open: "file", active: "open")
      },
      KindState("menubar", "pill") { pillMenuBar(open: nil, active: nil) },
      KindState("menubar", "pill-step-1", rows: 10, contentCharacters: "…") {
        pillMenuBar(open: "services", active: "degraded")
      },
      KindState("menubar", "dock", rows: 8, contentCharacters: "…") { dockMenuBar() },
      KindState("menubar", "preview") { menuBarPreview() },

      KindState("tabs", "default") { underlinedBar(selection: "files") },
      KindState("tabs", "default-step-1") { underlinedBar(selection: "commits") },
      KindState("tabs", "segmented") { segmentedFilter() },
      KindState("tabs", "preview") { tabsPreview() },

      KindState("nav", "pills", rows: 7) {
        pillsNav(active: "production", open: "deploys")
      },
      KindState("nav", "pills-step-1") { pillsNav(active: "usage", open: nil) },
      KindState("nav", "links", rows: 8) { linksNav() },
      KindState("nav", "preview") { navPreview() },

      KindState("breadcrumb", "chevron") { chevronBreadcrumbs() },
      KindState("breadcrumb", "fold", rows: 7) { foldedBreadcrumbs() },
      KindState("breadcrumb", "long") { longBreadcrumb() },
      KindState("breadcrumb", "preview") { breadcrumbPreview() },

      KindState("pager", "range") { rangePaginations() },
      KindState("pager", "pages") { pagePaginations() },
      KindState("pager", "more") { morePaginations() },
      KindState("pager", "more-ascii") { moreASCIIPaginations() },
      KindState("pager", "more-load") { loadingPagination(page: 1, loading: false) },
      KindState("pager", "more-load-step-1") {
        loadingPagination(page: 2, loading: true)
      },
      KindState("pager", "more-load-step-2") {
        loadingPagination(page: 2, loading: false)
      },
      KindState("pager", "preview") { paginationPreview() },

      KindState("picker", "models", rows: 18, coversScreen: true) {
        modelsSheet(updated: false)
      },
      KindState("picker", "models-step-1", rows: 18, coversScreen: true) {
        modelsSheet(updated: true)
      },
      KindState(
        "picker", "sessions", rows: 24, coversScreen: true, contentCharacters: "…·"
      ) {
        sessionsSheet(focus: .scopes)
      },
      KindState(
        "picker", "sessions-step-1", rows: 24, coversScreen: true, contentCharacters: "…·"
      ) {
        sessionsSheet(focus: .preview)
      },
      KindState("picker", "screen", rows: 24, coversScreen: true) {
        providersSheet()
      },
      KindState(
        "picker", "timeline", rows: 20, coversScreen: true, contentCharacters: "…"
      ) {
        turnsSheet()
      },
      KindState("picker", "tree", rows: 20, coversScreen: true) {
        filesSheet()
      },
      KindState("picker", "states", rows: 16, coversScreen: true) {
        servicesSheet(.loading)
      },
      KindState("picker", "states-step-1", rows: 12, coversScreen: true) {
        servicesSheet(.failed)
      },
      KindState("picker", "states-step-2", rows: 12, coversScreen: true) {
        servicesSheet(.empty)
      },
      KindState("picker", "columns", rows: 20, coversScreen: true, contentCharacters: "…")
      {
        fleetSheet()
      },
      KindState("picker", "actions", rows: 20, coversScreen: true) {
        jobsSheet()
      },
      KindState(
        "picker", "preview-cards", rows: 24, coversScreen: true, contentCharacters: "…"
      ) {
        cardsSheetPreview()
      },
      KindState("picker", "preview-rows-with-a-preview", rows: 24, coversScreen: true) {
        rowsSheetPreview()
      },
      KindState(
        "picker", "preview-crowded-chips", rows: 22, coversScreen: true,
        contentCharacters: "…·"
      ) {
        crowdedChipsSheetPreview()
      },
    ]
  }

  /// The states the Lists page's kinds cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap(
        "picker", "preview-mention-palette",
        lacks: "the props `modal`, `search` and `anchor`"),
      KindGap(
        "picker", "preview-tiles",
        lacks: "the layout `tiles` and the props `modal`, `search` and `anchor`"),
      KindGap("picker", "preview-avatars", lacks: "the field `blob` of a mark"),
      KindGap(
        "picker", "preview-upward",
        lacks: "the props `modal`, `search`, `flow`, `anchor` and `completion`"),
      KindGap("picker", "preview-model-hub", lacks: "the preview placement `aside`"),
    ]
  }
}

// MARK: - List and item

extension ListsPage {
  /// The section `list`: files with a filter, a line cap, a disabled row, a hinted row, and
  /// an empty list that says why, which only the first frame holds.
  ///
  /// The program owns the selection, so each frame is the list after the program has set
  /// `selection` to what the keys or events below sent. From `f2`, `tab` focuses the list,
  /// then `down`, `down` send `select` for `f4` (the disabled `f3` is skipped) and `f5`:
  /// the `default-step-1` frame. Each key sends the event a click on the row sends:
  /// `down` and `j` (`select` next), `up` and `k` (`select` previous), `home` and `g`,
  /// `end` and `G` (`select` first and last), `pagedown` and `pageup` (`select` a view further), and
  /// `enter` (`activate` the selected row), with the value the row's id, as `select f4`.
  /// A double click on a row sends `activate`; a click on the disabled row sends nothing.
  @ViewBuilder
  private static func fileList(
    selection: String, empty: Bool, onSelect: ((String) -> Void)? = nil
  ) -> some View {
    VStack(spacing: .sm) {
      fileRows(selection: selection, onSelect: onSelect)
      if empty {
        List {}
          .empty([span("No results for “zzz”", .muted)])
      }
    }
  }

  @ViewBuilder
  private static func fileRows(
    selection: String, onSelect: ((String) -> Void)?
  ) -> some View {
    let list = List(selection: selection) {
      Item("session-log")
        .detail("logs/session.log")
        .value("2.1k")
        .icon(.file)
        .id("f1")
      Item("blog-feed")
        .detail("origin/blog-feed")
        .value("↑2")
        .icon(.branch)
        .tone(.warning)
        .id("f2")
      Item("catalog")
        .detail("no remote")
        .icon(.folder)
        .disabled()
        .id("f3")
      Item("release-log")
        .detail("tags/v2.3.1")
        .icon(.history)
        .hint("cmd", "enter")
        .id("f4")
      Item("deploy-notes")
        .detail("docs/deploy.md")
        .icon(.file)
        .id("f5")
    }
    .filter("log")
    .max(.lines(4))
    if let onSelect {
      list.onSelect(onSelect)
    } else {
      list
    }
  }

  /// The section `list virtual`: a log drawn only for the rows in view, capped at half the
  /// window.
  ///
  /// From `l3`, with the list focused, four `down` keys send `select` for `l4`, `l5`, `l6`
  /// and `l7`, the `virtual-step-1` frame; the same `select l7` events reach the same
  /// frame. All eight rows are in view, so nothing scrolls. `virtual-step-1-unfocused` is
  /// that frame inert, so the list never has focus.
  @ViewBuilder
  private static func buildLog(selection: String) -> some View {
    List(selection: selection) {
      Item("step 1 · checkout").id("l1")
      Item("step 2 · install").id("l2")
      Item("step 3 · tests failed").id("l3")
      Item("step 4 · retry tests").id("l4")
      Item("step 5 · lint").id("l5")
      Item("step 6 · package").id("l6")
      Item("step 7 · upload").id("l7")
      Item("step 8 · notify").id("l8")
    }
    .onSelect { _ in }
    .virtual()
    .max(.fraction(0.5))
    .filter("fail")
  }

  /// The section `item tones`: a row in every tone, a row of styled spans, and three rows
  /// outside a list. An item takes no focus and no key; a click on an enabled item outside
  /// a list reports `select` to its `onSelect`, and a click on a disabled one reaches no one.
  @ViewBuilder
  private static func itemTones() -> some View {
    VStack(spacing: .sm) {
      List {
        Item("neutral").tone(.neutral)
        Item("accent").tone(.accent)
        Item("info").tone(.info)
        Item("success").tone(.success)
        Item("warning").tone(.warning)
        Item("error").tone(.error)
        Item("pending").tone(.pending)
        Item("muted").tone(.muted)
        Item("user").tone(.user)
        Item([span("deploy "), span("staging", .strong)])
          .detail([span("3 hosts", .muted)])
          .value([span("↓5", .warning)])
      }
      Item("Deploy")
        .detail("production")
        .icon(.run)
        .hint("cmd", "enter")
        .tone(.accent)
      Item("Stop")
        .icon(.trash)
        .hint("cmd", ".")
        .disabled()
      Item("Roll back")
        .value([span("v2.2.0", .muted)])
        .hint("cmd", "shift", "R")
    }
  }
}

// MARK: - Menu

extension ListsPage {
  /// The rows of the `More` menu: a header, a checked row, a disabled row with a reason, a
  /// submenu, and a danger row.
  private static var moreMenuItems: [MenuItem] {
    [
      .header("Deployment"),
      MenuItem(act: "logs", label: "Open logs", icon: .list).keyboardShortcut("cmd", "l")
        .keyLegend("logs"),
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
      MenuItem(act: "delete", label: "Delete…", icon: .trash).destructive(),
      MenuItem(act: "open-file"),
    ]
  }

  /// The section `menu more`: a closed menu, then the same menu open on its submenu row.
  @ViewBuilder
  private static func moreMenu(open: Bool) -> some View {
    Menu("More", icon: .list, items: moreMenuItems)
      .align(.end)
      .open(open)
      .active(open ? "export" : nil)
      .help("Release actions")
  }

  /// The section `menu sort`: an open dense menu with radio rows and checked rows.
  @ViewBuilder
  private static func sortMenu() -> some View {
    Menu(
      "Sort", icon: .list,
      items: [
        .header("Sort by"),
        MenuItem(act: "name", label: "Name").radio("sort").checked(),
        MenuItem(act: "deploy", label: "Last run").radio("sort").keyboardShortcut("d"),
        MenuItem(act: "size", label: "Size").radio("sort"),
        .separator,
        .header("Show"),
        MenuItem(act: "hidden", label: "Hidden hosts").checked().keyboardShortcut(
          "shift", "H"),
        MenuItem(act: "archived", label: "Archived").checked(false),
      ]
    )
    .align(.end)
    .open()
    .active("size")
    .menuStyle(.dense)
  }

  /// The section `menu triggers`: a labeled trigger with a caret, a primary one, a quiet
  /// icon-only one, and two disabled ones.
  @ViewBuilder
  private static func menuTriggers() -> some View {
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
    .controlSize(.md)
    .caret()
    .align(.start)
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
    .menuStyle(.dense)
    Menu(
      icon: .list,
      items: [
        MenuItem(act: "compact", label: "Compact rows").checked(false),
        MenuItem(act: "wrap", label: "Wrap labels").checked(),
      ]
    )
    .help("View options")
    .buttonStyle(.plain)
    Menu("Pin", icon: .eye, items: [])
      .disabled(reason: "Read-only view")
    Menu("Archive", items: [])
      .disabled()
  }

  /// The preview `menu`: a labeled trigger with a caret, a primary one, a quiet icon-only
  /// one, and a disabled one, each with the rows of its page.
  @ViewBuilder
  private static func menuPreview() -> some View {
    Menu(
      "Release", icon: .rocket,
      items: [
        MenuItem(act: "promote", label: "Promote", icon: .rocket)
          .detail("Promote the staging build"),
        MenuItem(act: "rollback", label: "Roll back", icon: .undo)
          .detail("Go back one release"),
      ]
    )
    .caret()
    Menu(
      "Run",
      items: [
        MenuItem(act: "run-now", label: "Run now").keyboardShortcut("cmd", "enter"),
        .separator,
        MenuItem(act: "cancel", label: "Clear queue").destructive(),
      ]
    )
    .role(.primary)
    .menuStyle(.dense)
    Menu(
      icon: .list,
      items: [
        MenuItem(act: "compact", label: "Compact rows").checked(false),
        MenuItem(act: "wrap", label: "Wrap labels").checked(),
      ]
    )
    .help("View options")
    .buttonStyle(.plain)
    Menu("Pin", icon: .eye, items: [])
      .disabled(reason: "Read-only view")
  }
}

// MARK: - MenuBar

extension ListsPage {
  /// The menus of the preview: File, View, and Help.
  private static var previewMenus: [MenuBarMenu] {
    [
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem(act: "new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem(act: "open", label: "Open…").keyboardShortcut("cmd", "o"),
          .separator,
          MenuItem(act: "close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenuBarMenu(
        "View", id: "view",
        items: [
          MenuItem(act: "zoom-in", label: "Zoom in").keyboardShortcut("cmd", "+"),
          MenuItem(act: "zoom-out", label: "Zoom out").keyboardShortcut("cmd", "-"),
          .separator,
          MenuItem(act: "sidebar", label: "Sidebar").checked(),
        ]),
      MenuBarMenu(
        "Help", id: "help",
        items: [MenuItem(act: "docs", label: "Documentation")]),
    ]
  }

  /// The menus of the strip and the dock: File, Edit, View, Go, and Help.
  private static var stripMenus: [MenuBarMenu] {
    [
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem(act: "new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem(act: "open", label: "Open…").keyboardShortcut("cmd", "o"),
          .separator,
          MenuItem(act: "close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenuBarMenu(
        "Edit", id: "edit",
        items: [
          MenuItem(act: "undo", label: "Undo").keyboardShortcut("cmd", "z"),
          .separator,
          MenuItem(act: "copy"),
          MenuItem(act: "paste", label: "Paste").disabled(reason: "Clipboard is empty"),
        ]),
      MenuBarMenu(
        "View", id: "view",
        items: [
          MenuItem(act: "zoom-in", label: "Zoom in").keyboardShortcut("cmd", "+"),
          MenuItem(act: "zoom-out", label: "Zoom out").keyboardShortcut("cmd", "-"),
          MenuItem(act: "actual", label: "Reset zoom").keyboardShortcut("cmd", "0"),
          .separator,
          MenuItem(act: "sidebar", label: "Sidebar").checked(),
          MenuItem(act: "statusbar", label: "Footer").checked(),
        ]),
      MenuBarMenu(
        "Go", id: "go",
        items: [
          .header("Go to"),
          MenuItem(act: "deploys", label: "Deploys", icon: .rocket)
            .detail("Production and previews"),
          MenuItem(act: "logs", label: "Logs", icon: .list),
          .separator,
          MenuItem(act: "quit", label: "Quit").destructive(),
        ]),
      MenuBarMenu(
        "Help", id: "help",
        items: [MenuItem(act: "docs", label: "Documentation", icon: .file)]),
    ]
  }

  /// The section `menubar strip`: the strip with one menu open and a row highlighted.
  ///
  /// The strip is a picture and takes no input, so a menu drawn open does not hold the
  /// keys of the catalogue; `kinds/menubar/driven` takes them. Keys, from the closed strip
  /// to a chosen row: `F10` opens the first menu, `→` the next, `↓` the next row, `Enter`
  /// chooses it. The described events are `toggle {key: "file", open: true}`,
  /// `toggle {key: "edit", open: true}`, `move next`, and `select "<row>"`.
  @ViewBuilder
  private static func stripMenuBar(open: String, active: String) -> some View {
    MenuBar(stripMenus)
      .open(open)
      .active(active)
      .inert()
      .menuBarStyle(.strip)
  }

  /// The section `menubar pill`: the floating pill, closed and then with a menu open.
  ///
  /// A picture, like the strip. The keys and described events are those of the strip; a
  /// click on a title is `toggle`, a click on a row is `select`, and a pointer over a row
  /// is `point`.
  @ViewBuilder
  private static func pillMenuBar(open: String?, active: String?) -> some View {
    MenuBar([
      MenuBarMenu(
        "Deploys", id: "deploys",
        items: [
          MenuItem(act: "deploy-prod", label: "Deploy to production", icon: .rocket)
            .keyboardShortcut("cmd", "d"),
          MenuItem(act: "deploy-staging", label: "Deploy to staging", icon: .rocket),
          .separator,
          MenuItem(act: "rollback", label: "Roll back", icon: .undo)
            .disabled(reason: "No previous release"),
        ]),
      MenuBarMenu(
        "Services", id: "services",
        items: [
          MenuItem(act: "all", label: "Every service", icon: .list),
          MenuItem(act: "degraded", label: "Degraded", icon: .warning),
          MenuItem(act: "paused", label: "Paused", icon: .history),
          .separator,
          MenuItem(act: "new", label: "New host…").keyboardShortcut("n"),
        ]),
      MenuBarMenu(
        "Logs", id: "logs",
        items: [MenuItem(act: "tail", label: "Tail logs", icon: .list)]),
      MenuBarMenu(
        "Settings", id: "settings",
        items: [MenuItem(act: "prefs", label: "Preferences").keyboardShortcut("cmd", ",")]
      ),
    ])
    .icon(.bolt)
    .open(open)
    .active(active)
    .inert()
    .menuBarStyle(.pill)
  }

  /// The section `menubar dock`: a strip with two menus, the first open, as the reference
  /// docks it, on the last rows of the screen, so its menu opens above it.
  @ViewBuilder
  private static func dockMenuBar() -> some View {
    Spacer()
    MenuBar([
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem(act: "new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem(act: "open", label: "Open…").keyboardShortcut("cmd", "o"),
          .separator,
          MenuItem(act: "close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenuBarMenu(
        "Help", id: "help",
        items: [MenuItem(act: "docs", label: "Documentation", icon: .file)]),
    ])
    .docked()
    .open("file")
    .active("open")
    .inert()
  }

  /// The preview `menubar`: a quiet strip and a floating pill with the app's mark.
  @ViewBuilder
  private static func menuBarPreview() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      MenuBar(previewMenus)
        .inert()
      MenuBar(previewMenus)
        .icon(.bolt)
        .inert()
        .menuBarStyle(.pill)
    }
  }
}

// MARK: - Tab bar

extension ListsPage {
  /// The entries of the underlined bar: two plain ones and one with a muted number in its
  /// label.
  private static var underlinedItems: [TabBarItem<String>] {
    [
      TabBarItem("Files", value: "files"),
      TabBarItem([span("Commits "), span("12", .muted)], value: "commits"),
      TabBarItem("Checks", value: "checks"),
    ]
  }

  /// The states `tabs default`: an underlined bar whose program answers a choice in
  /// `onSelect`, or a picture of one.
  ///
  /// The program owns the selection, so each frame is the bar after the program has set
  /// `selection` to what a key or a click sent. From `files`, `]` sends `select` for
  /// `commits` (the `default-step-1` frame), another `]` sends `checks`, and one more wraps
  /// to `files`; `[` goes the other way. A bar takes no focus, so the keys reach it
  /// whatever is focused. A click on an entry sends the same `select` with its id, the
  /// current one included; a click on the line sends nothing.
  @ViewBuilder
  private static func underlinedBar(
    selection: String, onSelect: ((String) -> Void)? = nil
  ) -> some View {
    let bar = TabBar(selection: selection, items: underlinedItems)
    if let onSelect {
      bar.onSelect(onSelect).tabBarStyle(.underlined)
    } else {
      bar.tabBarStyle(.underlined)
    }
  }

  /// The state `tabs segmented`: a filter, which chooses a value rather than a place and so
  /// is a segmented picker.
  private static func segmentedFilter() -> some View {
    Picker(
      selection: "failed",
      options: ["all", "failed", "running"].map {
        PickerOption($0.capitalized, value: $0)
      }
    )
    .pickerStyle(.segmented)
  }

  /// The preview `tabs`: an underlined bar with a muted number, and a filter.
  @ViewBuilder
  private static func tabsPreview() -> some View {
    VStack(spacing: .sm) {
      TabBar(selection: "files", items: underlinedItems)
      segmentedFilter()
    }
  }
}

// MARK: - Tab bar with icons and menus

extension ListsPage {
  /// The sections of the preview: a group of two sub-items, a count, and an icon.
  private static var previewNavItems: [TabBarItem<String>] {
    [
      TabBarItem("Overview", value: "overview").icon(.eye),
      TabBarItem("Deploys", value: "deploys")
        .menu([
          TabBarMenuItem("Production", value: "production")
            .detail("Live in each region")
            .icon(.rocket),
          TabBarMenuItem("History", value: "history")
            .detail("Full history, undos")
            .icon(.history),
        ]),
      TabBarItem("Usage", value: "usage").count("new"),
      TabBarItem("Issues", value: "issues").count(3),
    ]
  }

  /// The sections of the preview with the icon the links form shows on `Issues`.
  private static var previewLinkItems: [TabBarItem<String>] {
    previewNavItems.dropLast()
      + [TabBarItem("Issues", value: "issues").icon(.warning).count(3)]
  }

  /// The deploys group of the nav sections, with its four sub-items.
  private static var deploysItem: TabBarItem<String> {
    TabBarItem("Deploys", value: "deploys")
      .menu([
        TabBarMenuItem("Production", value: "production")
          .detail("Live in each region")
          .icon(.rocket),
        TabBarMenuItem("History", value: "history")
          .detail("Full history, undos")
          .icon(.history),
        TabBarMenuItem("Previews", value: "previews")
          .detail(12)
          .icon(.eye),
        TabBarMenuItem("Hooks", value: "hooks")
          .detail("Smoke tests before a push")
          .icon(.bolt),
      ])
  }

  /// The items of `nav pills`.
  fileprivate static var pillsNavItems: [TabBarItem<String>] {
    [
      TabBarItem("Overview", value: "overview").icon(.eye),
      deploysItem,
      TabBarItem("Usage", value: "usage").count("new"),
      TabBarItem("Issues", value: "issues").count(3),
    ]
  }

  /// The section `nav pills`: items in a well, with a group open on its sub-items, then a
  /// different item active with the menu closed.
  ///
  /// The nav is a picture and takes no input, so a group drawn open does not hold the keys
  /// of the catalogue. The live nav, `kinds/nav/driven`, takes no focus. While no group is
  /// open it declares the digits of its first nine items: an item's digit sends
  /// `select "<id>"`, the active group's digit
  /// `toggle {key: "deploys", open: true}`, and the active item's, when it is no group,
  /// `consume`. While a group is open it takes every key: ↑ and ↓ send `move previous` and
  /// `move next`, Enter `select "<row>"`, and Esc and the group's digit
  /// `toggle {key: "deploys", open: false}`. A click on a group sends
  /// `toggle {key: "deploys", open: true}` and a second click or a click outside
  /// `toggle {key: "deploys", open: false}`; `point "<row>"` for a pointer over a row;
  /// `select "<id>"` for a click on an item or on a row of the open menu.
  @ViewBuilder
  private static func pillsNav(active: String, open: String?) -> some View {
    TabBar(selection: active, items: pillsNavItems)
      .keys(.digits)
      .open(open)
      .inert()
      .tabBarStyle(.filled)
  }

  /// The section `nav links`: text links over a hairline, with a group open.
  ///
  /// A picture, like `nav pills`. The keys and described events are those of `nav pills`.
  @ViewBuilder
  private static func linksNav() -> some View {
    TabBar(
      selection: "production",
      items: [
        TabBarItem("Overview", value: "overview").icon(.eye),
        deploysItem,
        TabBarItem("Usage", value: "usage"),
        TabBarItem("Issues", value: "issues").icon(.warning).count(3),
        TabBarItem("Settings", value: "settings").icon(.run),
      ]
    )
    .keys(.digits)
    .open("deploys")
    .inert()
    .tabBarStyle(.underlined)
  }

  /// The preview `nav`: pills and links.
  @ViewBuilder
  private static func navPreview() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      TabBar(selection: "usage", items: previewNavItems)
        .keys(.digits)
      TabBar(selection: "production", items: previewLinkItems)
        .keys(.digits)
        .tabBarStyle(.underlined)
    }
  }
}

// MARK: - Breadcrumb

extension ListsPage {
  /// The five crumbs of the `chevron` and `fold` sections, with folder icons on the first
  /// three.
  private static func clusterCrumbs(icons: Bool) -> [BreadcrumbItem<BreadcrumbID>] {
    [
      BreadcrumbItem("vale", id: "vale", icon: icons ? .folder : nil),
      BreadcrumbItem("infra", id: "infra", icon: icons ? .folder : nil),
      BreadcrumbItem("k8s", id: "k8s", icon: icons ? .folder : nil),
      BreadcrumbItem("clusters", id: "clusters"),
      BreadcrumbItem("prod-eu", id: "prod-eu"),
    ]
  }

  /// The section `breadcrumb chevron`: the chevron trail with icons and a link, and the
  /// mono path.
  @ViewBuilder
  private static func chevronBreadcrumbs() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Breadcrumb([
        BreadcrumbItem("vale", id: "vale", icon: .folder),
        BreadcrumbItem("infra", id: "infra", icon: .folder),
        BreadcrumbItem("k8s", id: "k8s", icon: .folder),
        BreadcrumbItem("clusters", id: "clusters"),
        BreadcrumbItem(
          "prod-eu", id: "prod-eu", href: "https://console.example.com/clusters/prod-eu"),
      ])
      .onSelect { _ in }
      .active("clusters")
      .breadcrumbStyle(.chevron)
      Breadcrumb([
        BreadcrumbItem("work", id: "work"),
        BreadcrumbItem("src", id: "src"),
        BreadcrumbItem("main.ts", id: 2),
      ])
      .onSelect { _ in }
      .breadcrumbStyle(.path)
    }
  }

  /// The section `breadcrumb fold`: a path folded to two crumbs, and a chevron trail folded
  /// to three with its menu open.
  ///
  /// The breadcrumb takes no focus and declares keys only while a fold is open: `↓` and `↑`
  /// move the cursor, `Esc` closes the fold, `Enter` chooses the crumb under the cursor. The
  /// described events are `toggle {open: true}` for a click on the chip and
  /// `toggle {open: false}` for a second click, a click outside and `Esc`; `move next` and
  /// `move previous` for the arrows; `point "<id>"` for a pointer over a row; `select "<id>"`
  /// for `Enter`, a click on a row of the menu and a click on a parent crumb. The fold of a
  /// path opens nothing.
  @ViewBuilder
  private static func foldedBreadcrumbs() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Breadcrumb(clusterCrumbs(icons: false))
        .onSelect { _ in }
        .max(2)
        .active("k8s")
        .breadcrumbStyle(.path)
      Breadcrumb(clusterCrumbs(icons: true))
        .onSelect { _ in }
        .max(3)
        .open()
        .active("infra")
        .breadcrumbStyle(.chevron)
    }
  }

  /// The section `breadcrumb long`: crumbs longer than the width.
  @ViewBuilder
  private static func longBreadcrumb() -> some View {
    Breadcrumb([
      BreadcrumbItem("observability-platform", id: "org"),
      BreadcrumbItem("ingest", id: "pipes"),
      BreadcrumbItem("observability-ingest-pipeline-eu-west", id: "leaf"),
    ])
    .onSelect { _ in }
  }

  /// The preview `breadcrumb`: the chevron trail, the mono path, and a trail folded by
  /// `max`.
  @ViewBuilder
  private static func breadcrumbPreview() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Breadcrumb(clusterCrumbs(icons: true))
        .onSelect { _ in }
        .active("clusters")
      Breadcrumb([
        BreadcrumbItem("work", id: "work"),
        BreadcrumbItem("src", id: "src"),
        BreadcrumbItem("main.ts", id: "main"),
      ])
      .onSelect { _ in }
      .breadcrumbStyle(.path)
      Breadcrumb(clusterCrumbs(icons: true))
        .onSelect { _ in }
        .max(3)
    }
  }
}

// MARK: - Pagination

extension ListsPage {
  /// The section `pager range`: a table's foot at its first, middle and last page, with a
  /// short list, a huge one, a count of pages alone, a loading one, and an empty one.
  ///
  /// The program hears what each pagination asks, so it takes focus and turns the page with
  /// the arrows. The program owns `page`, so each pagination is what it draws once the program has set `page`
  /// to what a click sent. A click on `‹` sends `change` with the page before and a click on
  /// `›` the page after; an arrow at a bound sends nothing.
  @ViewBuilder
  private static func rangePaginations() -> some View {
    Pagination(page: 2, total: 312, pageSize: 12, noun: "rows").heard()
    Pagination(page: 1, total: 312, pageSize: 12, noun: "rows").heard()
      .help("Deploys, first page")
    Pagination(page: 26, total: 312, pageSize: 12, noun: "rows").heard()
    Pagination(page: 1, total: 3, pageSize: 25, noun: "deployments").heard()
    Pagination(page: 9_000, total: 1_048_576, pageSize: 50, noun: "rows").heard()
    Pagination(page: 3, pages: 26)
      .heard()
      .accessibilityLabel("Deploy pages")
    Pagination(page: 4, total: 312, pageSize: 12, noun: "rows")
      .heard()
      .loading()
    Pagination(total: 0, pageSize: 25, noun: "rows").heard()
  }

  /// The section `pager pages`: page pills at the ends and the middle, a short run, a
  /// single page, a huge count, and a busy one.
  ///
  /// A click on a page that is not the current one sends `change` with its number, and a
  /// click on an arrow the page before or after; the current page and the gaps send nothing.
  @ViewBuilder
  private static func pagePaginations() -> some View {
    Pagination(page: 1, pages: 26).heard().paginationStyle(.pages)
    Pagination(page: 3, pages: 26).heard().paginationStyle(.pages)
    Pagination(page: 13, pages: 26).heard().paginationStyle(.pages)
    Pagination(page: 26, pages: 26).heard().paginationStyle(.pages)
    Pagination(page: 2, pages: 3).heard().paginationStyle(.pages)
    Pagination(page: 1, pages: 1).heard().paginationStyle(.pages)
    Pagination(page: 263, total: 1_048_576, pageSize: 2_000).heard().paginationStyle(
      .pages)
    Pagination(page: 13, pages: 26).loading().heard().paginationStyle(.pages)
  }

  /// The section `pager more`: the row that asks for the next page, at the first page, the
  /// last, and past it, counted by pages, with no count, and with a huge one, a row apart.
  ///
  /// A click on a chip sends `action` with `more`; the line that follows the last page has
  /// no chip and sends nothing.
  private static func morePaginations() -> some View {
    VStack(spacing: .sm) {
      Pagination(page: 1, total: 312, pageSize: 50, noun: "commits").more().heard()
      Pagination(page: 6, total: 312, pageSize: 50, noun: "commits").more().heard()
      Pagination(page: 7, total: 312, pageSize: 50, noun: "commits").more().heard()
      Pagination(page: 2, pages: 5).more().heard()
      Pagination(pageSize: 100, noun: "events").more().heard()
      Pagination(page: 9_000, total: 1_048_576, pageSize: 50, noun: "rows").more().heard()
    }
  }

  /// The section `pager more ascii`: the first page and the line after the last, the
  /// rows the page draws in ASCII at 40 columns.
  private static func moreASCIIPaginations() -> some View {
    VStack(spacing: .sm) {
      Pagination(page: 1, total: 312, pageSize: 50, noun: "commits").more().heard()
      Pagination(page: 7, total: 312, pageSize: 50, noun: "commits").more().heard()
    }
  }

  /// The section `pager more load`: the row, then asking for the next page, then having
  /// it.
  ///
  /// A click on the chip sends `action` with `more`, and the program sets `loading` and
  /// asks for page 2 (`more-load-step-1`); while it loads, a click sends nothing. When page
  /// 2 has come the program sets `page` to 2 and clears `loading` (`more-load-step-2`).
  @ViewBuilder
  private static func loadingPagination(page: Int, loading: Bool) -> some View {
    Pagination(page: page, total: 312, pageSize: 50, noun: "commits")
      .more()
      .loading(loading)
      .heard()
  }

  /// The preview `pager`: its three looks.
  private static func paginationPreview() -> some View {
    VStack(spacing: .sm) {
      Pagination(page: 2, total: 312, pageSize: 12, noun: "rows").heard()
      Pagination(page: 3, total: 312, pageSize: 12).heard().paginationStyle(.pages)
      Pagination(page: 1, total: 312, pageSize: 50, noun: "commits").more().heard()
    }
  }
}

extension Pagination {
  /// This pagination with a program that hears it, as the catalogue's views stand for.
  fileprivate func heard() -> Pagination {
    onChange { _ in }.onMore {}
  }
}

// MARK: - SearchPanel types

extension ListsPage {
  /// What the `picker states` section shows: skeleton rows, an alert card, or no rows.
  private enum ServicesState {
    case loading
    case failed
    case empty
  }

  /// One model of the `crowded-chips` preview: its id, its intelligence and speed facts,
  /// its context window, and its price.
  private struct CrowdedModel {
    var id: String
    var intelligence: String?
    var speed: String?
    var context: Int
    var price: String
  }

  /// The role chips of the `crowded-chips` preview by model: the role, its dot, and whether
  /// a quick role holds it by itself (`auto`).
  private static var crowdedRoles: [String: [(String, SpanToken?, Bool)]] {
    [
      "clover-peak-5-5": [
        ("default", "success", false), ("slow", nil, false), ("plan", "warning", false),
        ("advisor", nil, false), ("large", nil, false),
      ],
      "clover-brook-5-5": [
        ("smol", nil, false), ("commit", "muted", true), ("vision", "accent", false),
        ("task", nil, false), ("designer", nil, false), ("explore", "success", false),
        ("review", "muted", true), ("research", nil, false), ("title", "accent", false),
        ("summarize", nil, false),
      ],
      "clover-meadow-5-5": [("medium", nil, false)],
      "clover-ridge-5-2": [("x-large", nil, false)],
    ]
  }

  /// The models of the `crowded-chips` preview, in the order the picker shows them.
  private static var crowdedModels: [CrowdedModel] {
    [
      CrowdedModel(
        id: "clover-peak-5-5", intelligence: "59", speed: "53", context: 1_000_000,
        price: "$4·20"),
      CrowdedModel(
        id: "clover-brook-5-5", intelligence: "37", speed: "194", context: 1_000_000,
        price: "$0.1·0.5"),
      CrowdedModel(
        id: "clover-meadow-5-5", intelligence: "55", speed: "75", context: 1_000_000,
        price: "$2·10"),
      CrowdedModel(
        id: "clover-ridge-5-2", intelligence: "65", speed: "88", context: 1_000_000,
        price: "$8·40"),
      CrowdedModel(
        id: "clover-ridge-5-1", intelligence: "49", speed: "71", context: 1_000_000,
        price: "$10·50"),
      CrowdedModel(
        id: "clover-peak-5", intelligence: "44", speed: "63", context: 1_000_000,
        price: "$5·25"),
      CrowdedModel(
        id: "clover-meadow-5", intelligence: nil, speed: "87", context: 1_000_000,
        price: "$2·10"),
      CrowdedModel(
        id: "clover-brook-4-5", intelligence: nil, speed: "51", context: 200_000,
        price: "$1·5"),
      CrowdedModel(
        id: "clover-meadow-4-5", intelligence: "41", speed: "69", context: 200_000,
        price: "$3·15"),
      CrowdedModel(
        id: "clover-peak-4-1", intelligence: "38", speed: "30", context: 200_000,
        price: "$15·75"),
      CrowdedModel(
        id: "clover-peak-4", intelligence: "36", speed: "28", context: 200_000,
        price: "$15·75"),
      CrowdedModel(
        id: "clover-meadow-4", intelligence: "35", speed: "65", context: 200_000,
        price: "$3·15"),
      CrowdedModel(
        id: "clover-3-7-meadow", intelligence: "33", speed: "60", context: 200_000,
        price: "$3·15"),
      CrowdedModel(
        id: "clover-3-5-brook", intelligence: nil, speed: "110", context: 200_000,
        price: "$0.8·4"),
      CrowdedModel(
        id: "clover-3-5-meadow", intelligence: "32", speed: "58", context: 200_000,
        price: "$3·15"),
      CrowdedModel(
        id: "clover-3-peak", intelligence: "28", speed: "25", context: 200_000,
        price: "$15·75"),
      CrowdedModel(
        id: "clover-3-brook", intelligence: nil, speed: "140", context: 200_000,
        price: "$0.25·1.2"),
      CrowdedModel(
        id: "clover-instant-1-2", intelligence: nil, speed: "150", context: 100_000,
        price: "free"),
      CrowdedModel(
        id: "@default", intelligence: nil, speed: nil, context: 0, price: "$4·20"),
      CrowdedModel(
        id: "@smol", intelligence: nil, speed: nil, context: 0, price: "$0.1·0.5"),
    ]
  }
}

// MARK: - SearchPanel

extension ListsPage {
  /// A preview longer than its pane at every width, so that it takes focus and scrolls.
  private static let sessionLog = """
    blog-feed: 6 turns, last one ran the tests.
    1  read the feed renderer
    2  found the undated entry path
    3  wrote a failing test
    4  dated each entry by when it was saved
    5  updated the archive index
    6  ran the tests

    Files
       Sources/Feed/FeedRenderer.swift
       Sources/Feed/EntryStore.swift
       Tests/FeedTests/FeedsTests.swift

    Tests
       passed  publishes a backdated entry
       passed  rejects a missing title
       passed  keeps the entries after a rebuild
       passed  lists no draft on the preview

    Next: review the rebuild window with the web team.
    """

  /// The columns of the `models` picker: a compact context and a price.
  private static var modelColumns: [SearchPanelColumnRecord] {
    [
      SearchPanelColumnRecord(id: "ctx", head: "Context", format: .num),
      SearchPanelColumnRecord(
        id: "price", head: "$/M", format: .price, priority: 50, min: 6),
    ]
  }

  /// The action bar of the `models` picker.
  private static var modelActions: [SearchPanelButton] {
    [
      SearchPanelButton("Cancel", id: "close").keyboardShortcut("esc"),
      SearchPanelButton("Use", id: "use").keyboardShortcut("enter").primary(),
    ]
  }

  /// The section `picker models`: a palette of models in two groups, filtered by `cl`, with
  /// a mark, facts, a badge, a current row, a disabled row, and an action bar. Its second
  /// frame has the catalog add a model and drop one: that frame's `itemsAdd`, `itemsDel`,
  /// `order`, `total`, and selection come over the first frame's picker.
  @ViewBuilder
  private static func modelsSheet(updated: Bool) -> some View {
    let picker = SearchPanelControl(
      items: [
        SearchPanelRow("tidewater/clover-meadow", id: "meadow")
          .mono()
          .mark(
            SearchPanelMark("Tidewater", seed: "tidewater", icon: .provider("tidewater"))
          )
          .detail("balanced")
          .facts(["ctx": 200_000, "price": "$3"])
          .badges([Chip("new", tone: .accent, help: "Released this month")]),
        SearchPanelRow("tidewater/clover-peak", id: "peak")
          .mono()
          .icon(.sparkle)
          .help("Most capable")
          .facts(["ctx": 200_000, "price": "$15"])
          .chips([SearchPanelChip("current").on().dot("success")]),
        SearchPanelRow("tidewater/clover-brook", id: "brook")
          .mono()
          .icon(.sparkle)
          .facts(["ctx": 200_000, "price": "$1"])
          .dot(.warning)
          .disabled(reason: "Not on this plan"),
        SearchPanelRow("hearth/otter3", id: "local-otter")
          .mono()
          .role("model")
          .facts(["ctx": 8_192, "price": "free"])
          .dot(.muted)
          .tone(.muted)
          .disabled(reason: "hearth is not running"),
      ],
      selection: updated ? "lens-2" : "meadow"
    )
    .size(.md)
    .layout(.rows)
    .preview(.none)
    .title("Model")
    .subtitle("Used for this session")
    .icon(.sparkle)
    .query("cl")
    .cursor(2)
    .placeholder("Filter models…")
    .noun("models")
    .focus(.list)
    .state(.ready)
    .empty("No models yet")
    .current(["peak"])
    .hits(["meadow": [SearchPanelHit(10, 12)], "peak": [SearchPanelHit(10, 12)]])
    .columns(modelColumns)
    .actions(modelActions)
    if updated {
      picker
        .total(141)
        .itemsAdd([
          SearchPanelRow("quartz/lens-2", id: "lens-2")
            .mono()
            .mark(SearchPanelMark("Quartz", seed: "quartz"))
            .facts(["ctx": 128_000, "price": "$5"])
        ])
        .itemsDel(["local-otter"])
        .order([
          .group("tidewater", label: "Tidewater", count: 3),
          "meadow", "peak", "brook",
          .group("quartz", label: "Quartz", count: 1),
          "lens-2",
        ])
    } else {
      picker
        .total(140)
        .order([
          .group("tidewater", label: "Tidewater", count: 3),
          "meadow", "peak", "brook",
          .group("local", label: "Local", count: 1),
          "local-otter",
        ])
    }
  }

  /// The section `picker sessions`: a large sheet of rows with scopes, tabs, a strip, fact
  /// columns, badges, chips, and a preview beside the rows, with `focus` driven.
  @ViewBuilder
  private static func sessionsSheet(focus: SearchPanelFocus) -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("Release review", id: "s-1")
          .detail("vale-api · 14 turns")
          .icon(.run)
          .facts(["turns": 14, "age": 754_000]),
        SearchPanelRow("blog-feed", id: "s-2")
          .detail("vale-web")
          .icon(.branch)
          .hits([SearchPanelHit(0, 3)])
          .facts(["turns": 6, "age": 320_000]),
        SearchPanelRow("retry-queue", id: "s-3")
          .detail("vale-worker")
          .icon(.list)
          .tone(.warning)
          .facts(["turns": 31, "age": 5_400_000])
          .badges([
            Chip("slow", tone: .warning),
            Chip("error", tone: .error, help: "Errors in the last hour"),
            Chip("beta", tone: .info),
            Chip("eu", tone: .muted, help: "Region eu-west-1"),
          ]),
        SearchPanelRow("docs/preview", id: "s-4")
          .mono()
          .detail("vale-docs")
          .disabled(reason: "Preview is still building")
          .facts(["turns": 2, "age": 90_000]),
        SearchPanelRow("scratch", id: "s-5")
          .detail("no repo")
          .role("session")
          .help("Local only")
          .chips([
            SearchPanelChip("local").on(), SearchPanelChip("auto").auto().dot("accent"),
          ]),
      ],
      selection: "s-2"
    ) {
      Text(focus == .preview ? sessionLog : "Select a session to see its turns.")
    }
    .size(.lg)
    .layout(.rows)
    .preview(.side)
    .query("")
    .placeholder("Search sessions…")
    .noun("sessions")
    .focus(focus)
    .total(140)
    .scopes([
      SearchPanelScopeRecord("Today", id: "today").group("Time").count(4),
      SearchPanelScopeRecord("This week", id: "week").group("Time").count(12).dot(
        .accent),
      SearchPanelScopeRecord("Mine", id: "mine").group("Owner").mark(
        SearchPanelMark("Ada", seed: "Ada")),
      SearchPanelScopeRecord("Team", id: "team").group("Owner").icon(.folder)
        .disabled(reason: "Needs a team plan"),
      SearchPanelScopeRecord("Archived", id: "archive").icon(.history),
    ])
    .scope("week")
    .tabs([
      SearchPanelTabRecord("Recent", id: "recent", count: 12),
      SearchPanelTabRecord("Starred", id: "starred"),
      SearchPanelTabRecord("Failed", id: "failed", count: 2),
      SearchPanelTabRecord("All", id: "all", count: 140),
      SearchPanelTabRecord("Archive", id: "archive"),
    ])
    .tab("recent")
    .strip(
      SearchPanelStrip(
        label: "Filters",
        items: [
          SearchPanelStripItem("Errors", id: "errors").on().dot(.error),
          SearchPanelStripItem("Slow", id: "slow").dot(.warning),
        ],
        selection: "slow")
    )
    .columns([
      SearchPanelColumnRecord(id: "turns", head: "Turns", format: .num, priority: 90),
      SearchPanelColumnRecord(id: "age", head: "Age", format: .elapsed, priority: 40),
    ])
  }

  /// The section `picker screen`: a sheet filling the surface, in cards, with the preview
  /// below.
  @ViewBuilder
  private static func providersSheet() -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("Tidewater", id: "tidewater")
          .detail("API key set, 3 models")
          .mark(SearchPanelMark("Tidewater", icon: .provider("anthropic")))
          .dot(.success),
        SearchPanelRow("Quartz", id: "quartz")
          .detail("No key yet")
          .mark(SearchPanelMark("Quartz", seed: "quartz"))
          .dot(.warning),
        SearchPanelRow("Hearth", id: "hearth")
          .detail("localhost:11500, not running")
          .mark(SearchPanelMark("Hearth"))
          .dot(.muted)
          .disabled(reason: "hearth is not running"),
      ],
      selection: "tidewater"
    ) {
      Text("Tidewater: 3 models, key kept in the keychain.")
    }
    .size(.screen)
    .layout(.cards)
    .preview(.below)
    .title("Providers")
    .subtitle("Logins and keys")
    .icon(.sparkle)
    .query("q")
    .placeholder("Search providers…")
    .noun("providers")
    .focus(.list)
    .state(.ready)
    .total(6)
    .hits(["quartz": [SearchPanelHit(0, 1)]])
    .actions([SearchPanelButton("Close", id: "close").keyboardShortcut("esc")])
  }

  /// The section `picker timeline`: a node a row, drawn by each item's node style.
  @ViewBuilder
  private static func turnsSheet() -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("Stop the redirect loop", id: "t1").node(.user).detail("09:12"),
        SearchPanelRow("bash: run tests", id: "t2")
          .node(.tool)
          .icon(.bolt)
          .detail("3 failed")
          .tone(.error),
        SearchPanelRow("Patched the redirect", id: "t3").node(.assistant).detail(
          "09:14"),
        SearchPanelRow("bash: run tests again", id: "t4")
          .node(.tool)
          .icon(.bolt)
          .detail("all passed")
          .tone(.success),
      ],
      selection: "t2"
    )
    .size(.lg)
    .layout(.timeline)
    .preview(.none)
    .title("Turns")
    .query("")
    .placeholder("Search turns…")
    .noun("turns")
    .focus(.list)
    .total(9)
  }

  /// The section `picker tree`: depth guides and a disclosure chevron, with the tabs
  /// driven.
  @ViewBuilder
  private static func filesSheet() -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("src", id: "src").depth(0).open().icon(.folder),
        SearchPanelRow("lib", id: "lib").depth(1).open().icon(.folder).dot(.accent),
        SearchPanelRow("main.rs", id: "main")
          .mono()
          .depth(2)
          .dot(.accent)
          .hits([SearchPanelHit(0, 4)]),
        SearchPanelRow("util.rs", id: "util").mono().depth(2),
        SearchPanelRow("docs", id: "docs").depth(0).open(false).icon(.folder),
      ],
      selection: "main"
    )
    .size(.lg)
    .layout(.tree)
    .preview(.none)
    .title("Files")
    .query("main")
    .cursor(4)
    .placeholder("Search files…")
    .noun("files")
    .focus(.tabs)
    .tabs([
      SearchPanelTabRecord("Changed", id: "changed", count: 2),
      SearchPanelTabRecord("All", id: "all"),
    ])
    .tab("all")
  }

  /// The section `picker states`: a picker with no rows, loading, failed, and empty.
  @ViewBuilder
  private static func servicesSheet(_ state: ServicesState) -> some View {
    switch state {
    case .loading:
      SearchPanelControl(items: [], selection: nil)
        .size(.md)
        .title("Services")
        .noun("services")
        .state(.loading)
    case .failed:
      SearchPanelControl(items: [], selection: nil)
        .size(.md)
        .title("Services")
        .noun("services")
        .state(.failed)
        .message([span("Could not load services: "), span("timeout", .error)])
        .actions([
          SearchPanelButton("Retry", id: "retry").keyboardShortcut("enter").primary(),
          SearchPanelButton("Close", id: "close").keyboardShortcut("esc"),
        ])
    case .empty:
      SearchPanelControl(items: [], selection: nil)
        .size(.md)
        .title("Services")
        .noun("services")
        .state(.ready)
        .query("")
        .empty("No services yet")
        .total(0)
        .actions([
          SearchPanelButton("New host", id: "new").keyboardShortcut("tab"),
          SearchPanelButton("Close", id: "close").keyboardShortcut("esc"),
        ])
    }
  }

  /// The section `picker columns`: every column format, in priority order, with groups and
  /// a preview beside the rows.
  @ViewBuilder
  private static func fleetSheet() -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("api", id: "api")
          .detail("vale-api")
          .facts([
            "owner": "Ada", "runs": 272_000, "cost": "$12", "health": 0.82,
            "seen": "09:14", "uptime": 7_560_000, "share": "46%",
          ]),
        SearchPanelRow("web", id: "web")
          .detail("vale-web")
          .tone(.warning)
          .facts([
            "owner": "Grace", "runs": 14_500, "cost": "$3", "health": 0.4,
            "seen": "09:02", "uptime": 120_000, "share": "24%",
          ]),
        SearchPanelRow("cron", id: "cron")
          .detail("vale-jobs")
          .facts([
            "owner": "Ada", "runs": 3, "cost": "$0", "health": 1,
            "seen": "08:45", "uptime": 90_061_000, "share": "3%",
          ]),
      ],
      selection: "api"
    ) {
      Text("api: 272k runs today, health 82%.")
    }
    .size(.lg)
    .layout(.rows)
    .preview(.side)
    .title("Fleet")
    .query("")
    .placeholder("Search services…")
    .noun("services")
    .focus(.list)
    .columns([
      SearchPanelColumnRecord(
        id: "owner", head: "Owner", format: .text, priority: 80, min: 12),
      SearchPanelColumnRecord(id: "runs", head: "Runs", format: .num, priority: 100),
      SearchPanelColumnRecord(id: "cost", head: "$/day", format: .price, priority: 50),
      SearchPanelColumnRecord(id: "health", head: "Health", format: .bar, priority: 90),
      SearchPanelColumnRecord(id: "seen", head: "Seen", format: .time, priority: 60),
      SearchPanelColumnRecord(
        id: "uptime", head: "Uptime", format: .elapsed, priority: 70),
      SearchPanelColumnRecord(id: "share", head: "Share", format: .dim, priority: 30),
    ])
    .order([
      .group("running", label: "Running", count: 1_234),
      "api", "web",
      .group("stopped", label: "Stopped", count: 2),
      "cron",
    ])
  }

  /// The section `picker actions`: a confirm strip, a strip of chips with one driven, and
  /// an action bar with a primary, a danger, an on, and a disabled button.
  @ViewBuilder
  private static func jobsSheet() -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("build", id: "job-1").detail("12s").icon(.run).tone(.success),
        SearchPanelRow("deploy", id: "job-2")
          .detail("staging")
          .icon(.rocket)
          .tone(.error)
          .badges([Chip("failed", tone: .error)]),
        SearchPanelRow("migrate", id: "job-3").detail("locked").icon(.run).disabled(),
      ],
      selection: "job-2"
    )
    .size(.lg)
    .layout(.rows)
    .preview(.none)
    .title("Jobs")
    .subtitle("vale-api")
    .icon(.run)
    .query("job")
    .cursor(3)
    .placeholder("Search jobs…")
    .noun("jobs")
    .focus(.strip)
    .total(14)
    .confirm(SearchPanelConfirm("Delete 2 jobs?", action: "delete", label: "Remove"))
    .strip(
      SearchPanelStrip(
        label: "Show",
        items: [
          SearchPanelStripItem("All", id: "all").on(),
          SearchPanelStripItem("Failed", id: "failed").dot(.error),
        ],
        selection: "failed")
    )
    .actions([
      SearchPanelButton("Close", id: "close").keyboardShortcut("esc"),
      SearchPanelButton("Pause", id: "pause").keyboardShortcut("P").on(),
      SearchPanelButton("Retry", id: "retry").disabled(reason: "Nothing failed"),
      SearchPanelButton("Delete", id: "delete").danger().end(),
      SearchPanelButton("Run", id: "run").keyboardShortcut("enter").primary(),
    ])
  }

  /// The preview `cards`: providers as cards with avatars and status dots, as omp's
  /// sign-in sheet draws them.
  @ViewBuilder
  private static func cardsSheetPreview() -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("Quartz Plus/Pro", id: "quartz")
          .detail("Not configured")
          .mark(SearchPanelMark("QP", seed: "quartz"))
          .dot(.muted),
        SearchPanelRow("Tidewater (Clover Pro/Max)", id: "tidewater")
          .detail("Signed in")
          .mark(SearchPanelMark("TC", seed: "tidewater"))
          .dot(.success),
        SearchPanelRow("Larkspur (Coding Plan)", id: "larkspur")
          .detail("Not configured")
          .mark(SearchPanelMark("LA", seed: "larkspur"))
          .dot(.muted),
      ],
      selection: "tidewater"
    )
    .layout(.cards)
    .preview(.none)
    .title("Sign in to your providers")
    .subtitle("You can connect more than one.")
    .icon(.keyRound)
    .query("")
    .placeholder("Search providers…")
    .noun("providers")
    .total(96)
    .actions([SearchPanelButton("Sign in", id: "confirm").primary()])
  }

  /// The preview `rows-with-a-preview`: sessions in a group, with columns, a current row,
  /// and a preview beside the rows.
  @ViewBuilder
  private static func rowsSheetPreview() -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("Add a greet function", id: "a")
          .icon(.history)
          .facts(["when": "now", "size": "2.0KB"]),
        SearchPanelRow("Fix the flaky upload test", id: "b")
          .icon(.history)
          .facts(["when": "1d", "size": "4.0KB"])
          .hits([SearchPanelHit(0, 3)]),
      ],
      selection: "b"
    ) {
      Text("Fix the flaky upload test")
    }
    .layout(.rows)
    .preview(.side)
    .title("Sessions")
    .icon(.history)
    .query("fix")
    .cursor(3)
    .noun("sessions")
    .columns([
      SearchPanelColumnRecord(id: "when", head: "When", format: .time),
      SearchPanelColumnRecord(id: "size", head: "Size", format: .dim),
    ])
    .order([.group("earlier", label: "Earlier", count: 2), "a", "b"])
    .current(["a"])
    .actions([
      SearchPanelButton("Resume", id: "resume").primary(),
      SearchPanelButton("Close", id: "close").keyboardShortcut("esc").end(),
    ])
  }

  /// The items of the `crowded-chips` preview: a mono label, a mark, four facts, a chip for
  /// every role a model holds, and three badges on one.
  private static func crowdedItems() -> [SearchPanelRow] {
    crowdedModels.map { model in
      var facts: [String: SearchPanelFact] = [
        "price": .text(Spans(stringLiteral: model.price))
      ]
      if let intelligence = model.intelligence {
        facts["int"] = .text(Spans(stringLiteral: intelligence))
      }
      if let speed = model.speed {
        facts["speed"] = .text(Spans(stringLiteral: speed))
      }
      if model.context > 0 {
        facts["ctx"] = .number(Double(model.context))
      }
      var item = SearchPanelRow(Spans(stringLiteral: model.id), id: model.id)
        .mono()
        .mark(SearchPanelMark("Ti", seed: "tidewater"))
        .facts(facts)
      if let roles = crowdedRoles[model.id] {
        item = item.chips(
          roles.map { role in
            var chip = SearchPanelChip(role.0).on(!role.2).auto(role.2)
            if let dot = role.1 {
              chip = chip.dot(dot)
            }
            return chip
          })
      }
      if model.id.hasPrefix("@") {
        item = item.detail("tidewater/clover-peak-5-5")
      }
      if model.id == "clover-meadow-5" {
        item = item.badges([
          Chip("new", tone: .accent),
          Chip("beta", tone: .warning),
          Chip("ctx>200k", tone: .warning, help: "Picking it compacts first"),
        ])
      }
      return item
    }
  }

  /// The preview `crowded-chips`: 20 models with four fact columns, a mark each, mono
  /// labels, at most three badges, and a chip for every role a model holds.
  @ViewBuilder
  private static func crowdedChipsSheetPreview() -> some View {
    SearchPanelControl(items: crowdedItems(), selection: "clover-peak-5-5")
      .layout(.rows)
      .preview(.none)
      .title("Select model")
      .icon(.cpu)
      .noun("models")
      .query("")
      .placeholder("Search, @ for roles…")
      .total(21)
      .columns([
        SearchPanelColumnRecord(id: "int", head: "Int", format: .num, priority: 4),
        SearchPanelColumnRecord(id: "speed", head: "t/s", format: .num, priority: 3),
        SearchPanelColumnRecord(id: "ctx", head: "Ctx", format: .num, priority: 1),
        SearchPanelColumnRecord(id: "price", head: "$/M", format: .price, priority: 2),
      ])
      .order([
        .group("recent", label: "Recent", count: 12),
        "clover-peak-5-5", "clover-brook-5-5", "clover-meadow-5-5", "clover-ridge-5-2",
        "clover-ridge-5-1", "clover-peak-5", "clover-meadow-5", "clover-brook-4-5",
        "clover-meadow-4-5", "clover-peak-4-1", "clover-peak-4", "clover-meadow-4",
        .group("all", label: "All", count: 8),
        "clover-3-7-meadow", "clover-3-5-brook", "clover-3-5-meadow", "clover-3-peak",
        "clover-3-brook", "clover-instant-1-2", "@default", "@smol",
      ])
      .current(["clover-peak-5-5"])
  }
}

// MARK: - Driven by a program

extension ListsPage {
  /// The `default` state with the program owning the selection, which starts at `f2`: `tab`
  /// focuses the list, then `down`, `down` select `f4` and `f5`, and the frame is the
  /// `default-step-1` state's. The empty list under the rows draws only while the selection
  /// is where it started.
  @MainActor
  package final class DrivenFileList: Application {
    private var selection = "f2"

    package var body: some View {
      ListsPage.fileList(
        selection: selection, empty: selection == "f2"
      ) { self.selection = $0 }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// The `tabs default` state with the program owning the active tab, which starts at
  /// `files`: `]` sends `select` for `commits`, the `default-step-1` state's frame.
  @MainActor
  package final class DrivenTabs: Application {
    private var selection = "files"

    package var body: some View {
      ListsPage.underlinedBar(
        selection: selection
      ) { self.selection = $0 }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// The `pager pages` and `pager more` looks with the program owning the page: a press on
  /// an arrow or a page slot of the first pagination moves it to that page, and the line under
  /// it tells the page, and a press on the chip of the second pagination shows the next fifty
  /// commits and tells how many it shows.
  @MainActor
  package final class DrivenPagination: Application {
    private var page = 3
    private var commits = 50

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Pagination(page: page, pages: 26)
          .onChange { self.page = $0 }
          .paginationStyle(.pages)
        Text("page: \(page)")
        Pagination(page: commits / 50, total: 312, pageSize: 50, noun: "commits")
          .more()
          .onMore { self.commits += 50 }
        Text("commits: \(commits)")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// The `nav pills` state with the program owning the active item and the open group,
  /// which start at `production` with `deploys` open, the `pills` state's frame: Esc or a
  /// press outside closes the group, a digit or a click selects an item or a row, and a
  /// selection makes it active and closes the group.
  @MainActor
  package final class DrivenNav: Application {
    private var active = "production"
    private var open: String? = "deploys"

    package var body: some View {
      TabBar(selection: active, items: ListsPage.pillsNavItems)
        .keys(.digits)
        .open(open)
        .onSelect { id in
          self.active = id
          self.open = nil
        }
        .tabBarStyle(.filled)
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// A menu the program owns: it opens and closes it, turns its check row, and shows the
  /// row chosen last and the last character key that reached the app.
  package final class DrivenMenu: Application {
    private var isOpen = false
    private var follows = true
    private var chosen = "nothing"
    private var lastKey = "none"

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Menu(
          "View",
          items: [
            MenuItem("Tail output") {
              self.follows.toggle()
              self.chosen = "follow \(self.follows ? "on" : "off")"
            }
            .checked(follows),
            MenuItem("Open logs", icon: .list) { self.chosen = "open" },
            .separator,
            MenuItem("Export", icon: .download).submenu([
              MenuItem("JSON") { self.chosen = "json" },
              MenuItem("CSV") { self.chosen = "csv" },
            ]),
          ]
        )
        .keyboardShortcut("m")
        .open(Binding(get: { self.isOpen }, set: { self.isOpen = $0 }))
        Text("chosen: \(chosen)")
        Text("app key: \(lastKey)")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      if case .key(let key) = event, key.kind != .release,
        case .character(let character) = key.code
      {
        lastKey = String(character)
      }
    }
  }

  /// The `strip` menu bar with the program owning the open menu, and a line under it that
  /// tells the row last chosen: `F10` opens the first menu, `down` moves to the next row,
  /// `enter` chooses it and closes the menu. While a menu is open the menu bar takes every
  /// key, so `tab` and a letter change nothing, and `escape` closes the menu. A line under
  /// that tells the last character key the app itself received, which a menu open over it
  /// never changes, since the menu bar keeps every key from the app.
  @MainActor
  package final class DrivenMenuBar: Application {
    private var open: String?
    private var chosen = "nothing"
    private var lastKey = "none"

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        MenuBar(ListsPage.stripMenus)
          .open(Binding(get: { self.open }, set: { self.open = $0 }))
          .onAction { self.chosen = $0 }
          .menuBarStyle(.strip)
        Text("chosen: \(chosen)")
        Text("app key: \(lastKey)")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      if case .key(let key) = event, key.kind != .release,
        case .character(let character) = key.code
      {
        lastKey = String(character)
      }
    }
  }
}
