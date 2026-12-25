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
        stripMenubar(open: "view", active: "zoom-out")
      },
      KindState("menubar", "strip-step-1", rows: 8, contentCharacters: "…") {
        stripMenubar(open: "file", active: "open")
      },
      KindState("menubar", "pill") { pillMenubar(open: nil, active: nil) },
      KindState("menubar", "pill-step-1", rows: 10, contentCharacters: "…") {
        pillMenubar(open: "services", active: "degraded")
      },
      KindState("menubar", "dock", rows: 8, contentCharacters: "…") { dockMenubar() },
      KindState("menubar", "preview") { menubarPreview() },

      KindState("tabs", "default") { underlineTabs(selection: "files") },
      KindState("tabs", "default-step-1") { underlineTabs(selection: "commits") },
      KindState("tabs", "segmented") { segmentedTabs() },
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

      KindState("pager", "range") { rangePagers() },
      KindState("pager", "pages") { pagePagers() },
      KindState("pager", "more") { morePagers() },
      KindState("pager", "more-ascii") { moreASCIIPagers() },
      KindState("pager", "more-load") { loadingPager(page: 1, loading: false) },
      KindState("pager", "more-load-step-1") { loadingPager(page: 2, loading: true) },
      KindState("pager", "more-load-step-2") { loadingPager(page: 2, loading: false) },
      KindState("pager", "preview") { pagerPreview() },

      KindState("picker", "models", rows: 18, coversScreen: true) {
        modelsPicker(updated: false)
      },
      KindState("picker", "models-step-1", rows: 18, coversScreen: true) {
        modelsPicker(updated: true)
      },
      KindState(
        "picker", "sessions", rows: 24, coversScreen: true, contentCharacters: "…·"
      ) {
        sessionsPicker(focus: .scopes)
      },
      KindState(
        "picker", "sessions-step-1", rows: 24, coversScreen: true, contentCharacters: "…·"
      ) {
        sessionsPicker(focus: .preview)
      },
      KindState("picker", "screen", rows: 24, coversScreen: true) {
        providersPicker()
      },
      KindState(
        "picker", "timeline", rows: 20, coversScreen: true, contentCharacters: "…"
      ) {
        turnsPicker()
      },
      KindState("picker", "tree", rows: 20, coversScreen: true) {
        filesPicker()
      },
      KindState("picker", "states", rows: 16, coversScreen: true) {
        servicesPicker(.loading)
      },
      KindState("picker", "states-step-1", rows: 12, coversScreen: true) {
        servicesPicker(.failed)
      },
      KindState("picker", "states-step-2", rows: 12, coversScreen: true) {
        servicesPicker(.empty)
      },
      KindState("picker", "columns", rows: 20, coversScreen: true, contentCharacters: "…")
      {
        fleetPicker()
      },
      KindState("picker", "actions", rows: 20, coversScreen: true) {
        jobsPicker()
      },
      KindState(
        "picker", "preview-cards", rows: 24, coversScreen: true, contentCharacters: "…"
      ) {
        cardsPickerPreview()
      },
      KindState("picker", "preview-rows-with-a-preview", rows: 24, coversScreen: true) {
        rowsPickerPreview()
      },
      KindState(
        "picker", "preview-crowded-chips", rows: 22, coversScreen: true,
        contentCharacters: "…·"
      ) {
        crowdedChipsPickerPreview()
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
    Col(spacing: .sm) {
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
    .virtual()
    .max(.fraction(0.5))
    .filter("fail")
  }

  /// The section `item tones`: a row in every tone, a row of styled spans, and three rows
  /// outside a list. An item takes no focus and no key; a click on an enabled item outside
  /// a list reports `select` to its `onSelect`, and a click on a disabled one reaches no one.
  @ViewBuilder
  private static func itemTones() -> some View {
    Col(spacing: .sm) {
      List {
        Item("neutral").icon(.file).tone(.neutral)
        Item("accent").icon(.file).tone(.accent)
        Item("info").icon(.file).tone(.info)
        Item("success").icon(.file).tone(.success)
        Item("warning").icon(.file).tone(.warning)
        Item("error").icon(.file).tone(.error)
        Item("pending").icon(.file).tone(.pending)
        Item("muted").icon(.file).tone(.muted)
        Item("user").icon(.file).tone(.user)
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
      MenuItem("logs", label: "Open logs", icon: .list).keyboardShortcut("cmd", "l"),
      MenuItem("follow", label: "Tail output", icon: .history).checked(),
      "-",
      MenuItem("copy", label: "Copy URL", icon: .file)
        .keyboardShortcut("cmd", "shift", "C"),
      MenuItem("share", label: "Send preview", icon: .download)
        .detail("Expires in 7 days"),
      MenuItem("pin", label: "Bookmark service").disabled(reason: "Needs a sidebar"),
      MenuItem("export", label: "Export", icon: .download)
        .submenu([
          MenuItem("json", label: "JSON"),
          MenuItem("csv", label: "CSV").detail("Spreadsheet"),
          "logs-text",
        ]),
      "-",
      MenuItem("mute", label: "Mute alerts").disabled(),
      MenuItem("delete", label: "Delete…", icon: .trash).danger(),
      "open-file",
    ]
  }

  /// The section `menu more`: a closed menu, then the same menu open on its submenu row.
  @ViewBuilder
  private static func moreMenu(open: Bool) -> some View {
    Menu("More", icon: .list, items: moreMenuItems)
      .variant(.default)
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
        MenuItem("name", label: "Name").radio("sort").checked(),
        MenuItem("deploy", label: "Last run").radio("sort").keyboardShortcut("d"),
        MenuItem("size", label: "Size").radio("sort"),
        "-",
        .header("Show"),
        MenuItem("hidden", label: "Hidden hosts").checked().keyboardShortcut(
          "shift", "H"),
        MenuItem("archived", label: "Archived").checked(false),
      ]
    )
    .variant(.dense)
    .align(.end)
    .open()
    .active("size")
  }

  /// The section `menu triggers`: a labeled trigger with a caret, a primary one, a quiet
  /// icon-only one, and two disabled ones.
  @ViewBuilder
  private static func menuTriggers() -> some View {
    Menu(
      "Release", icon: .rocket,
      items: [
        MenuItem("promote", label: "Promote", icon: .rocket)
          .detail("Promote the staging build"),
        MenuItem("rollback", label: "Roll back", icon: .undo)
          .detail("Go back one release"),
        MenuItem("pause", label: "Pause canary", icon: .eye)
          .detail("Hold after 25% of hosts"),
      ]
    )
    .controlSize(.md)
    .caret()
    .trigger(.default)
    .align(.start)
    Menu(
      "Run",
      items: [
        MenuItem("run-now", label: "Run now", icon: .bolt)
          .detail("On this laptop")
          .keyboardShortcut("cmd", "enter"),
        MenuItem("schedule", label: "Schedule", icon: .history)
          .detail("Weekdays at 06:15"),
        "-",
        MenuItem("cancel", label: "Clear queue", icon: .trash)
          .detail("3 jobs waiting")
          .danger(),
      ]
    )
    .trigger(.primary)
    .controlSize(.sm)
    .variant(.dense)
    Menu(
      icon: .list,
      items: [
        MenuItem("compact", label: "Compact rows").checked(false),
        MenuItem("wrap", label: "Wrap labels").checked(),
      ]
    )
    .trigger(.quiet)
    .help("View options")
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
        MenuItem("promote", label: "Promote", icon: .rocket)
          .detail("Promote the staging build"),
        MenuItem("rollback", label: "Roll back", icon: .undo)
          .detail("Go back one release"),
      ]
    )
    .caret()
    Menu(
      "Run",
      items: [
        MenuItem("run-now", label: "Run now").keyboardShortcut("cmd", "enter"),
        "-",
        MenuItem("cancel", label: "Clear queue").danger(),
      ]
    )
    .trigger(.primary)
    .variant(.dense)
    Menu(
      icon: .list,
      items: [
        MenuItem("compact", label: "Compact rows").checked(false),
        MenuItem("wrap", label: "Wrap labels").checked(),
      ]
    )
    .trigger(.quiet)
    .help("View options")
    Menu("Pin", icon: .eye, items: [])
      .disabled(reason: "Read-only view")
  }
}

// MARK: - Menubar

extension ListsPage {
  /// The menus of the preview: File, View, and Help.
  private static var previewMenus: [MenubarMenu] {
    [
      MenubarMenu(
        "File", id: "file",
        items: [
          MenuItem("new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem("open", label: "Open…").keyboardShortcut("cmd", "o"),
          "-",
          MenuItem("close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenubarMenu(
        "View", id: "view",
        items: [
          MenuItem("zoom-in", label: "Zoom in").keyboardShortcut("cmd", "+"),
          MenuItem("zoom-out", label: "Zoom out").keyboardShortcut("cmd", "-"),
          "-",
          MenuItem("sidebar", label: "Sidebar").checked(),
        ]),
      MenubarMenu(
        "Help", id: "help",
        items: [MenuItem("docs", label: "Documentation")]),
    ]
  }

  /// The menus of the strip and the dock: File, Edit, View, Go, and Help.
  private static var stripMenus: [MenubarMenu] {
    [
      MenubarMenu(
        "File", id: "file",
        items: [
          MenuItem("new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem("open", label: "Open…").keyboardShortcut("cmd", "o"),
          "-",
          MenuItem("close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenubarMenu(
        "Edit", id: "edit",
        items: [
          MenuItem("undo", label: "Undo").keyboardShortcut("cmd", "z"),
          "-",
          "copy",
          MenuItem("paste", label: "Paste").disabled(reason: "Clipboard is empty"),
        ]),
      MenubarMenu(
        "View", id: "view",
        items: [
          MenuItem("zoom-in", label: "Zoom in").keyboardShortcut("cmd", "+"),
          MenuItem("zoom-out", label: "Zoom out").keyboardShortcut("cmd", "-"),
          MenuItem("actual", label: "Reset zoom").keyboardShortcut("cmd", "0"),
          "-",
          MenuItem("sidebar", label: "Sidebar").checked(),
          MenuItem("statusbar", label: "Footer").checked(),
        ]),
      MenubarMenu(
        "Go", id: "go",
        items: [
          .header("Go to"),
          MenuItem("deploys", label: "Deploys", icon: .rocket)
            .detail("Production and previews"),
          MenuItem("logs", label: "Logs", icon: .list),
          "-",
          MenuItem("quit", label: "Quit").danger(),
        ]),
      MenubarMenu(
        "Help", id: "help",
        items: [MenuItem("docs", label: "Documentation", icon: .file)]),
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
  private static func stripMenubar(open: String, active: String) -> some View {
    Menubar(stripMenus)
      .variant(.strip)
      .open(open)
      .active(active)
      .inert()
  }

  /// The section `menubar pill`: the floating pill, closed and then with a menu open.
  ///
  /// A picture, like the strip. The keys and described events are those of the strip; a
  /// click on a title is `toggle`, a click on a row is `select`, and a pointer over a row
  /// is `point`.
  @ViewBuilder
  private static func pillMenubar(open: String?, active: String?) -> some View {
    Menubar([
      MenubarMenu(
        "Deploys", id: "deploys",
        items: [
          MenuItem("deploy-prod", label: "Deploy to production", icon: .rocket)
            .keyboardShortcut("cmd", "d"),
          MenuItem("deploy-staging", label: "Deploy to staging", icon: .rocket),
          "-",
          MenuItem("rollback", label: "Roll back", icon: .undo)
            .disabled(reason: "No previous release"),
        ]),
      MenubarMenu(
        "Services", id: "services",
        items: [
          MenuItem("all", label: "Every service", icon: .list),
          MenuItem("degraded", label: "Degraded", icon: .warn),
          MenuItem("paused", label: "Paused", icon: .history),
          "-",
          MenuItem("new", label: "New host…").keyboardShortcut("n"),
        ]),
      MenubarMenu(
        "Logs", id: "logs",
        items: [MenuItem("tail", label: "Tail logs", icon: .list)]),
      MenubarMenu(
        "Settings", id: "settings",
        items: [MenuItem("prefs", label: "Preferences").keyboardShortcut("cmd", ",")]),
    ])
    .variant(.pill)
    .icon(.bolt)
    .open(open)
    .active(active)
    .inert()
  }

  /// The section `menubar dock`: a strip with two menus, the first open, as the reference
  /// docks it, on the last rows of the screen, so its menu opens above it.
  @ViewBuilder
  private static func dockMenubar() -> some View {
    Spacer()
    Menubar([
      MenubarMenu(
        "File", id: "file",
        items: [
          MenuItem("new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem("open", label: "Open…").keyboardShortcut("cmd", "o"),
          "-",
          MenuItem("close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenubarMenu(
        "Help", id: "help",
        items: [MenuItem("docs", label: "Documentation", icon: .file)]),
    ])
    .docked()
    .open("file")
    .active("open")
    .inert()
  }

  /// The preview `menubar`: a quiet strip and a floating pill with the app's mark.
  @ViewBuilder
  private static func menubarPreview() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Menubar(previewMenus)
        .inert()
      Menubar(previewMenus)
        .variant(.pill)
        .icon(.bolt)
        .inert()
    }
  }
}

// MARK: - Tabs

extension ListsPage {
  /// The items of the underlined strip: two plain tabs and one with a muted count.
  private static var underlineTabItems: [TabsItem] {
    [
      TabsItem("Files", id: "files"),
      TabsItem([span("Commits "), span("12", .muted)], id: "commits"),
      TabsItem("Checks", id: "checks"),
    ]
  }

  /// The section `tabs`: underlined tabs with a muted count, one active.
  ///
  /// The program owns the active tab, so each frame is the strip after the program has set
  /// `selection` to what a key or a click sent. From `files`, `]` sends `select` for
  /// `commits` (the `default-step-1` frame), another `]` sends `checks`, and one more wraps
  /// to `files`; `[` goes the other way. A strip takes no focus, so the keys reach it
  /// whatever is focused. A click on a tab sends the same `select` with that tab's id, the
  /// active tab included; a click on the hairline sends nothing.
  @ViewBuilder
  private static func underlineTabs(
    selection: String, onSelect: ((String) -> Void)? = nil
  ) -> some View {
    let tabs = Tabs(underlineTabItems, selection: selection).variant(.underline)
    if let onSelect {
      tabs.onSelect(onSelect)
    } else {
      tabs
    }
  }

  /// The section `tabs segmented`: a segmented filter. It declares no key; a click on a
  /// segment sends `select` with its id.
  @ViewBuilder
  private static func segmentedTabs() -> some View {
    Tabs(
      [
        TabsItem("All", id: "all"),
        TabsItem("Failed", id: "failed"),
        TabsItem("Running", id: "running"),
      ],
      selection: "failed"
    )
    .variant(.segmented)
  }

  /// The preview `tabs`: an underlined strip with a muted count, and a segmented filter.
  @ViewBuilder
  private static func tabsPreview() -> some View {
    Col(spacing: .sm) {
      Tabs(underlineTabItems, selection: "files")
      segmentedTabs()
    }
  }
}

// MARK: - Nav

extension ListsPage {
  /// The sections of the preview: a group of two sub-items, a count, and an icon.
  private static var previewNavItems: [NavItem] {
    [
      NavItem("Overview", id: "overview").icon(.eye),
      NavItem("Deploys", id: "deploys")
        .items([
          NavSubitem("Production", id: "production")
            .detail("Live in each region")
            .icon(.rocket),
          NavSubitem("History", id: "history")
            .detail("Full history, undos")
            .icon(.history),
        ]),
      NavItem("Usage", id: "usage").count("new"),
      NavItem("Issues", id: "issues").count(3),
    ]
  }

  /// The sections of the preview with the icon the links form shows on `Issues`.
  private static var previewLinkItems: [NavItem] {
    previewNavItems.map { item in
      item.id == "issues" ? NavItem("Issues", id: "issues").icon(.warn).count(3) : item
    }
  }

  /// The deploys group of the nav sections, with its four sub-items.
  private static var deploysItem: NavItem {
    NavItem("Deploys", id: "deploys")
      .items([
        NavSubitem("Production", id: "production")
          .detail("Live in each region")
          .icon(.rocket),
        NavSubitem("History", id: "history")
          .detail("Full history, undos")
          .icon(.history),
        NavSubitem("Previews", id: "previews")
          .detail(12)
          .icon(.eye),
        NavSubitem("Hooks", id: "hooks")
          .detail("Smoke tests before a push")
          .icon(.bolt),
      ])
  }

  /// The items of `nav pills`.
  fileprivate static var pillsNavItems: [NavItem] {
    [
      NavItem("Overview", id: "overview").icon(.eye),
      deploysItem,
      NavItem("Usage", id: "usage").count("new"),
      NavItem("Issues", id: "issues").count(3),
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
    Nav(pillsNavItems, active: active)
      .variant(.pills)
      .open(open)
      .inert()
  }

  /// The section `nav links`: text links over a hairline, with a group open.
  ///
  /// A picture, like `nav pills`. The keys and described events are those of `nav pills`.
  @ViewBuilder
  private static func linksNav() -> some View {
    Nav(
      [
        NavItem("Overview", id: "overview").icon(.eye),
        deploysItem,
        NavItem("Usage", id: "usage"),
        NavItem("Issues", id: "issues").icon(.warn).count(3),
        NavItem("Settings", id: "settings").icon(.run),
      ],
      active: "production"
    )
    .variant(.links)
    .open("deploys")
    .inert()
  }

  /// The preview `nav`: pills and links.
  @ViewBuilder
  private static func navPreview() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Nav(previewNavItems, active: "usage")
      Nav(previewLinkItems, active: "production")
        .variant(.links)
    }
  }
}

// MARK: - Breadcrumb

extension ListsPage {
  /// The five crumbs of the `chevron` and `fold` sections, with folder icons on the first
  /// three.
  private static func clusterCrumbs(icons: Bool) -> [BreadcrumbItem] {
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
      .variant(.chevron)
      .active("clusters")
      Breadcrumb([
        BreadcrumbItem("work", id: "work"),
        BreadcrumbItem("src", id: "src"),
        BreadcrumbItem("main.ts", id: 2),
      ])
      .variant(.path)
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
        .variant(.path)
        .max(2)
        .active("k8s")
      Breadcrumb(clusterCrumbs(icons: true))
        .variant(.chevron)
        .max(3)
        .open()
        .active("infra")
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
  }

  /// The preview `breadcrumb`: the chevron trail, the mono path, and a trail folded by
  /// `max`.
  @ViewBuilder
  private static func breadcrumbPreview() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Breadcrumb(clusterCrumbs(icons: true))
        .active("clusters")
      Breadcrumb([
        BreadcrumbItem("work", id: "work"),
        BreadcrumbItem("src", id: "src"),
        BreadcrumbItem("main.ts", id: "main"),
      ])
      .variant(.path)
      Breadcrumb(clusterCrumbs(icons: true))
        .max(3)
    }
  }
}

// MARK: - Pager

extension ListsPage {
  /// The section `pager range`: a table's foot at its first, middle and last page, with a
  /// short list, a huge one, a count of pages alone, a loading one, and an empty one.
  ///
  /// A pager takes no focus and declares no key, so the program binds the keys that page.
  /// The program owns `page`, so each pager is what it draws once the program has set `page`
  /// to what a click sent. A click on `‹` sends `change` with the page before and a click on
  /// `›` the page after; an arrow at a bound sends nothing.
  @ViewBuilder
  private static func rangePagers() -> some View {
    Pager(page: 2, total: 312, size: 12, label: "rows")
    Pager(page: 1, total: 312, size: 12, label: "rows")
      .help("Deploys, first page")
    Pager(page: 26, total: 312, size: 12, label: "rows")
    Pager(page: 1, total: 3, size: 25, label: "deployments")
    Pager(page: 9_000, total: 1_048_576, size: 50, label: "rows")
    Pager(page: 3, pages: 26)
      .accessibilityLabel("Deploy pages")
    Pager(page: 4, total: 312, size: 12, label: "rows")
      .loading()
    Pager(total: 0, size: 25, label: "rows")
  }

  /// The section `pager pages`: page pills at the ends and the middle, a short run, a
  /// single page, a huge count, and a busy one.
  ///
  /// A click on a page that is not the current one sends `change` with its number, and a
  /// click on an arrow the page before or after; the current page and the gaps send nothing.
  @ViewBuilder
  private static func pagePagers() -> some View {
    Pager(page: 1, pages: 26).variant(.pages)
    Pager(page: 3, pages: 26).variant(.pages)
    Pager(page: 13, pages: 26).variant(.pages)
    Pager(page: 26, pages: 26).variant(.pages)
    Pager(page: 2, pages: 3).variant(.pages)
    Pager(page: 1, pages: 1).variant(.pages)
    Pager(page: 263, total: 1_048_576, size: 2_000).variant(.pages)
    Pager(page: 13, pages: 26).variant(.pages).loading()
  }

  /// The section `pager more`: the row that asks for the next page, at the first page, the
  /// last, and past it, counted by pages, with no count, and with a huge one, a row apart.
  ///
  /// A click on a chip sends `action` with `more`; the line that follows the last page has
  /// no chip and sends nothing.
  private static func morePagers() -> some View {
    Col(spacing: .sm) {
      Pager(page: 1, total: 312, size: 50, label: "commits").variant(.more)
      Pager(page: 6, total: 312, size: 50, label: "commits").variant(.more)
      Pager(page: 7, total: 312, size: 50, label: "commits").variant(.more)
      Pager(page: 2, pages: 5).variant(.more)
      Pager(size: 100, label: "events").variant(.more)
      Pager(page: 9_000, total: 1_048_576, size: 50, label: "rows").variant(.more)
    }
  }

  /// The section `pager more ascii`: the first page and the line after the last, the
  /// rows the page draws in ASCII at 40 columns.
  private static func moreASCIIPagers() -> some View {
    Col(spacing: .sm) {
      Pager(page: 1, total: 312, size: 50, label: "commits").variant(.more)
      Pager(page: 7, total: 312, size: 50, label: "commits").variant(.more)
    }
  }

  /// The section `pager more load`: the row, then asking for the next page, then having
  /// it.
  ///
  /// A click on the chip sends `action` with `more`, and the program sets `loading` and
  /// asks for page 2 (`more-load-step-1`); while it loads, a click sends nothing. When page
  /// 2 has come the program sets `page` to 2 and clears `loading` (`more-load-step-2`).
  @ViewBuilder
  private static func loadingPager(page: Int, loading: Bool) -> some View {
    Pager(page: page, total: 312, size: 50, label: "commits")
      .variant(.more)
      .loading(loading)
  }

  /// The preview `pager`: its three looks.
  private static func pagerPreview() -> some View {
    Col(spacing: .sm) {
      Pager(page: 2, total: 312, size: 12, label: "rows")
      Pager(page: 3, total: 312, size: 12).variant(.pages)
      Pager(page: 1, total: 312, size: 50, label: "commits").variant(.more)
    }
  }
}

// MARK: - Picker types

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
      "claude-opus-5-5": [
        ("default", "success", false), ("slow", nil, false), ("plan", "warning", false),
        ("advisor", nil, false), ("large", nil, false),
      ],
      "claude-haiku-5-5": [
        ("smol", nil, false), ("commit", "muted", true), ("vision", "accent", false),
        ("task", nil, false), ("designer", nil, false), ("explore", "success", false),
        ("review", "muted", true), ("research", nil, false), ("title", "accent", false),
        ("summarize", nil, false),
      ],
      "claude-sonnet-5-5": [("medium", nil, false)],
      "claude-fable-5-2": [("x-large", nil, false)],
    ]
  }

  /// The models of the `crowded-chips` preview, in the order the picker shows them.
  private static var crowdedModels: [CrowdedModel] {
    [
      CrowdedModel(
        id: "claude-opus-5-5", intelligence: "59", speed: "53", context: 1_000_000,
        price: "$4·20"),
      CrowdedModel(
        id: "claude-haiku-5-5", intelligence: "37", speed: "194", context: 1_000_000,
        price: "$0.1·0.5"),
      CrowdedModel(
        id: "claude-sonnet-5-5", intelligence: "55", speed: "75", context: 1_000_000,
        price: "$2·10"),
      CrowdedModel(
        id: "claude-fable-5-2", intelligence: "65", speed: "88", context: 1_000_000,
        price: "$8·40"),
      CrowdedModel(
        id: "claude-fable-5-1", intelligence: "49", speed: "71", context: 1_000_000,
        price: "$10·50"),
      CrowdedModel(
        id: "claude-opus-5", intelligence: "44", speed: "63", context: 1_000_000,
        price: "$5·25"),
      CrowdedModel(
        id: "claude-sonnet-5", intelligence: nil, speed: "87", context: 1_000_000,
        price: "$2·10"),
      CrowdedModel(
        id: "claude-haiku-4-5", intelligence: nil, speed: "51", context: 200_000,
        price: "$1·5"),
      CrowdedModel(
        id: "claude-sonnet-4-5", intelligence: "41", speed: "69", context: 200_000,
        price: "$3·15"),
      CrowdedModel(
        id: "claude-opus-4-1", intelligence: "38", speed: "30", context: 200_000,
        price: "$15·75"),
      CrowdedModel(
        id: "claude-opus-4", intelligence: "36", speed: "28", context: 200_000,
        price: "$15·75"),
      CrowdedModel(
        id: "claude-sonnet-4", intelligence: "35", speed: "65", context: 200_000,
        price: "$3·15"),
      CrowdedModel(
        id: "claude-3-7-sonnet", intelligence: "33", speed: "60", context: 200_000,
        price: "$3·15"),
      CrowdedModel(
        id: "claude-3-5-haiku", intelligence: nil, speed: "110", context: 200_000,
        price: "$0.8·4"),
      CrowdedModel(
        id: "claude-3-5-sonnet", intelligence: "32", speed: "58", context: 200_000,
        price: "$3·15"),
      CrowdedModel(
        id: "claude-3-opus", intelligence: "28", speed: "25", context: 200_000,
        price: "$15·75"),
      CrowdedModel(
        id: "claude-3-haiku", intelligence: nil, speed: "140", context: 200_000,
        price: "$0.25·1.2"),
      CrowdedModel(
        id: "claude-instant-1-2", intelligence: nil, speed: "150", context: 100_000,
        price: "free"),
      CrowdedModel(
        id: "@default", intelligence: nil, speed: nil, context: 0, price: "$4·20"),
      CrowdedModel(
        id: "@smol", intelligence: nil, speed: nil, context: 0, price: "$0.1·0.5"),
    ]
  }
}

// MARK: - Picker

extension ListsPage {
  /// A preview longer than its pane at every width, so that it takes focus and scrolls.
  private static let sessionLog = """
    fix-login: 6 turns, last one ran the tests.
    1  read the login handler
    2  found the expired token path
    3  wrote a failing test
    4  refreshed the token before it expires
    5  updated the session store
    6  ran the tests

    Files
       Sources/Auth/LoginHandler.swift
       Sources/Auth/TokenStore.swift
       Tests/AuthTests/LoginTests.swift

    Tests
       passed  refreshes an expiring token
       passed  rejects a revoked token
       passed  keeps the session after a refresh
       passed  signs out on a second failure

    Next: review the refresh window with the api team.
    """

  /// The columns of the `models` picker: a compact context and a price.
  private static var modelColumns: [PickerColumn] {
    [
      PickerColumn(id: "ctx", head: "Context", format: .num),
      PickerColumn(id: "price", head: "$/M", format: .price, priority: 50, min: 6),
    ]
  }

  /// The action bar of the `models` picker.
  private static var modelActions: [PickerAction] {
    [
      PickerAction("Cancel", id: "close").keyboardShortcut("esc"),
      PickerAction("Use", id: "use").keyboardShortcut("enter").primary(),
    ]
  }

  /// The section `picker models`: a palette of models in two groups, filtered by `cl`, with
  /// a mark, facts, a badge, a current row, a disabled row, and an action bar. Its second
  /// frame has the catalog add a model and drop one: that frame's `itemsAdd`, `itemsDel`,
  /// `order`, `total`, and selection come over the first frame's picker.
  @ViewBuilder
  private static func modelsPicker(updated: Bool) -> some View {
    let picker = Picker(
      items: [
        PickerItem("anthropic/claude-sonnet", id: "sonnet")
          .mono()
          .mark(PickerMark("Anthropic", seed: "anthropic", icon: .provider("anthropic")))
          .detail("balanced")
          .facts(["ctx": 200_000, "price": "$3"])
          .badges([Chip("new", tone: .accent, help: "Released this month")]),
        PickerItem("anthropic/claude-opus", id: "opus")
          .mono()
          .icon(.sparkle)
          .help("Most capable")
          .facts(["ctx": 200_000, "price": "$15"])
          .chips([PickerChip("current").on().dot("success")]),
        PickerItem("anthropic/claude-haiku", id: "haiku")
          .mono()
          .icon(.sparkle)
          .facts(["ctx": 200_000, "price": "$1"])
          .dot(.warning)
          .disabled(reason: "Not on this plan"),
        PickerItem("ollama/llama3", id: "local-llama")
          .mono()
          .role("model")
          .facts(["ctx": 8_192, "price": "free"])
          .dot(.muted)
          .tone(.muted)
          .disabled(reason: "ollama is not running"),
      ],
      selection: updated ? "gpt-4o" : "sonnet"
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
    .current(["opus"])
    .hits(["sonnet": [PickerHit(10, 12)], "opus": [PickerHit(10, 12)]])
    .columns(modelColumns)
    .actions(modelActions)
    if updated {
      picker
        .total(141)
        .itemsAdd([
          PickerItem("openai/gpt-4o", id: "gpt-4o")
            .mono()
            .mark(PickerMark("OpenAI", seed: "openai"))
            .facts(["ctx": 128_000, "price": "$5"])
        ])
        .itemsDel(["local-llama"])
        .order([
          .group("anthropic", label: "Anthropic", count: 3),
          "sonnet", "opus", "haiku",
          .group("openai", label: "OpenAI", count: 1),
          "gpt-4o",
        ])
    } else {
      picker
        .total(140)
        .order([
          .group("anthropic", label: "Anthropic", count: 3),
          "sonnet", "opus", "haiku",
          .group("local", label: "Local", count: 1),
          "local-llama",
        ])
    }
  }

  /// The section `picker sessions`: a large sheet of rows with scopes, tabs, a strip, fact
  /// columns, badges, chips, and a preview beside the rows, with `focus` driven.
  @ViewBuilder
  private static func sessionsPicker(focus: PickerFocus) -> some View {
    Picker(
      items: [
        PickerItem("Release review", id: "s-1")
          .detail("acme-api · 14 turns")
          .icon(.run)
          .facts(["turns": 14, "age": 754_000]),
        PickerItem("fix-login", id: "s-2")
          .detail("acme-web")
          .icon(.branch)
          .hits([PickerHit(0, 3)])
          .facts(["turns": 6, "age": 320_000]),
        PickerItem("retry-queue", id: "s-3")
          .detail("acme-worker")
          .icon(.list)
          .tone(.warning)
          .facts(["turns": 31, "age": 5_400_000])
          .badges([
            Chip("slow", tone: .warning),
            Chip("error", tone: .error, help: "Errors in the last hour"),
            Chip("beta", tone: .info),
            Chip("eu", tone: .muted, help: "Region eu-west-1"),
          ]),
        PickerItem("docs/preview", id: "s-4")
          .mono()
          .detail("acme-docs")
          .disabled(reason: "Preview is still building")
          .facts(["turns": 2, "age": 90_000]),
        PickerItem("scratch", id: "s-5")
          .detail("no repo")
          .role("session")
          .help("Local only")
          .chips([PickerChip("local").on(), PickerChip("auto").auto().dot("accent")]),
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
      PickerScope("Today", id: "today").group("Time").count(4),
      PickerScope("This week", id: "week").group("Time").count(12).dot(.accent),
      PickerScope("Mine", id: "mine").group("Owner").mark(PickerMark("Ada", seed: "Ada")),
      PickerScope("Team", id: "team").group("Owner").icon(.folder)
        .disabled(reason: "Needs a team plan"),
      PickerScope("Archived", id: "archive").icon(.history),
    ])
    .scope("week")
    .tabs([
      PickerTab("Recent", id: "recent", count: 12),
      PickerTab("Starred", id: "starred"),
      PickerTab("Failed", id: "failed", count: 2),
      PickerTab("All", id: "all", count: 140),
      PickerTab("Archive", id: "archive"),
    ])
    .tab("recent")
    .strip(
      PickerStrip(
        label: "Filters",
        items: [
          PickerStripItem("Errors", id: "errors").on().dot(.error),
          PickerStripItem("Slow", id: "slow").dot(.warning),
        ],
        selection: "slow")
    )
    .columns([
      PickerColumn(id: "turns", head: "Turns", format: .num, priority: 90),
      PickerColumn(id: "age", head: "Age", format: .elapsed, priority: 40),
    ])
  }

  /// The section `picker screen`: a sheet filling the surface, in cards, with the preview
  /// below.
  @ViewBuilder
  private static func providersPicker() -> some View {
    Picker(
      items: [
        PickerItem("Anthropic", id: "anthropic")
          .detail("API key set, 3 models")
          .mark(PickerMark("Anthropic", icon: .provider("anthropic")))
          .dot(.success),
        PickerItem("OpenAI", id: "openai")
          .detail("No key yet")
          .mark(PickerMark("OpenAI", seed: "openai"))
          .dot(.warning),
        PickerItem("Ollama", id: "ollama")
          .detail("localhost:11434, not running")
          .mark(PickerMark("Ollama"))
          .dot(.muted)
          .disabled(reason: "ollama is not running"),
      ],
      selection: "anthropic"
    ) {
      Text("Anthropic: 3 models, key kept in the keychain.")
    }
    .size(.screen)
    .layout(.cards)
    .preview(.below)
    .title("Providers")
    .subtitle("Logins and keys")
    .icon(.sparkle)
    .query("o")
    .placeholder("Search providers…")
    .noun("providers")
    .focus(.list)
    .state(.ready)
    .total(6)
    .hits(["openai": [PickerHit(0, 1)]])
    .actions([PickerAction("Close", id: "close").keyboardShortcut("esc")])
  }

  /// The section `picker timeline`: a node a row, drawn by each item's node style.
  @ViewBuilder
  private static func turnsPicker() -> some View {
    Picker(
      items: [
        PickerItem("Fix the login redirect", id: "t1").node(.user).detail("09:12"),
        PickerItem("bash: run tests", id: "t2")
          .node(.tool)
          .icon(.bolt)
          .detail("3 failed")
          .tone(.error),
        PickerItem("Patched the redirect", id: "t3").node(.assistant).detail("09:14"),
        PickerItem("bash: run tests again", id: "t4")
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
  private static func filesPicker() -> some View {
    Picker(
      items: [
        PickerItem("src", id: "src").depth(0).open().icon(.folder),
        PickerItem("lib", id: "lib").depth(1).open().icon(.folder).dot(.accent),
        PickerItem("main.rs", id: "main")
          .mono()
          .depth(2)
          .dot(.accent)
          .hits([PickerHit(0, 4)]),
        PickerItem("util.rs", id: "util").mono().depth(2),
        PickerItem("docs", id: "docs").depth(0).open(false).icon(.folder),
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
    .tabs([PickerTab("Changed", id: "changed", count: 2), PickerTab("All", id: "all")])
    .tab("all")
  }

  /// The section `picker states`: a picker with no rows, loading, failed, and empty.
  @ViewBuilder
  private static func servicesPicker(_ state: ServicesState) -> some View {
    switch state {
    case .loading:
      Picker(items: [], selection: nil)
        .size(.md)
        .title("Services")
        .noun("services")
        .state(.loading)
    case .failed:
      Picker(items: [], selection: nil)
        .size(.md)
        .title("Services")
        .noun("services")
        .state(.error)
        .message([span("Could not load services: "), span("timeout", .error)])
        .actions([
          PickerAction("Retry", id: "retry").keyboardShortcut("enter").primary(),
          PickerAction("Close", id: "close").keyboardShortcut("esc"),
        ])
    case .empty:
      Picker(items: [], selection: nil)
        .size(.md)
        .title("Services")
        .noun("services")
        .state(.ready)
        .query("")
        .empty("No services yet")
        .total(0)
        .actions([
          PickerAction("New host", id: "new").keyboardShortcut("tab"),
          PickerAction("Close", id: "close").keyboardShortcut("esc"),
        ])
    }
  }

  /// The section `picker columns`: every column format, in priority order, with groups and
  /// a preview beside the rows.
  @ViewBuilder
  private static func fleetPicker() -> some View {
    Picker(
      items: [
        PickerItem("api", id: "api")
          .detail("acme-api")
          .facts([
            "owner": "Ada", "runs": 272_000, "cost": "$12", "health": 0.82,
            "seen": "09:14", "uptime": 7_560_000, "share": "46%",
          ]),
        PickerItem("web", id: "web")
          .detail("acme-web")
          .tone(.warning)
          .facts([
            "owner": "Grace", "runs": 14_500, "cost": "$3", "health": 0.4,
            "seen": "09:02", "uptime": 120_000, "share": "24%",
          ]),
        PickerItem("cron", id: "cron")
          .detail("acme-jobs")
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
      PickerColumn(id: "owner", head: "Owner", format: .text, priority: 80, min: 12),
      PickerColumn(id: "runs", head: "Runs", format: .num, priority: 100),
      PickerColumn(id: "cost", head: "$/day", format: .price, priority: 50),
      PickerColumn(id: "health", head: "Health", format: .bar, priority: 90),
      PickerColumn(id: "seen", head: "Seen", format: .time, priority: 60),
      PickerColumn(id: "uptime", head: "Uptime", format: .elapsed, priority: 70),
      PickerColumn(id: "share", head: "Share", format: .dim, priority: 30),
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
  private static func jobsPicker() -> some View {
    Picker(
      items: [
        PickerItem("build", id: "job-1").detail("12s").icon(.run).tone(.success),
        PickerItem("deploy", id: "job-2")
          .detail("staging")
          .icon(.rocket)
          .tone(.error)
          .badges([Chip("failed", tone: .error)]),
        PickerItem("migrate", id: "job-3").detail("locked").icon(.run).disabled(),
      ],
      selection: "job-2"
    )
    .size(.lg)
    .layout(.rows)
    .preview(.none)
    .title("Jobs")
    .subtitle("acme-api")
    .icon(.run)
    .query("job")
    .cursor(3)
    .placeholder("Search jobs…")
    .noun("jobs")
    .focus(.strip)
    .total(14)
    .confirm(PickerConfirm("Delete 2 jobs?", act: "delete", label: "Remove"))
    .strip(
      PickerStrip(
        label: "Show",
        items: [
          PickerStripItem("All", id: "all").on(),
          PickerStripItem("Failed", id: "failed").dot(.error),
        ],
        selection: "failed")
    )
    .actions([
      PickerAction("Close", id: "close").keyboardShortcut("esc"),
      PickerAction("Pause", id: "pause").keyboardShortcut("P").on(),
      PickerAction("Retry", id: "retry").disabled(reason: "Nothing failed"),
      PickerAction("Delete", id: "delete").danger().end(),
      PickerAction("Run", id: "run").keyboardShortcut("enter").primary(),
    ])
  }

  /// The preview `cards`: providers as cards with avatars and status dots, as omp's
  /// sign-in sheet draws them.
  @ViewBuilder
  private static func cardsPickerPreview() -> some View {
    Picker(
      items: [
        PickerItem("ChatGPT Plus/Pro", id: "openai")
          .detail("Not configured")
          .mark(PickerMark("CP", seed: "openai"))
          .dot(.muted),
        PickerItem("Anthropic (Claude Pro/Max)", id: "anthropic")
          .detail("Signed in")
          .mark(PickerMark("AC", seed: "anthropic"))
          .dot(.success),
        PickerItem("Z.AI (GLM Coding Plan)", id: "zai")
          .detail("Not configured")
          .mark(PickerMark("ZA", seed: "zai"))
          .dot(.muted),
      ],
      selection: "anthropic"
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
    .actions([PickerAction("Sign in", id: "confirm").primary()])
  }

  /// The preview `rows-with-a-preview`: sessions in a group, with columns, a current row,
  /// and a preview beside the rows.
  @ViewBuilder
  private static func rowsPickerPreview() -> some View {
    Picker(
      items: [
        PickerItem("Add a greet function", id: "a")
          .icon(.history)
          .facts(["when": "now", "size": "2.0KB"]),
        PickerItem("Fix the flaky upload test", id: "b")
          .icon(.history)
          .facts(["when": "1d", "size": "4.0KB"])
          .hits([PickerHit(0, 3)]),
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
      PickerColumn(id: "when", head: "When", format: .time),
      PickerColumn(id: "size", head: "Size", format: .dim),
    ])
    .order([.group("earlier", label: "Earlier", count: 2), "a", "b"])
    .current(["a"])
    .actions([
      PickerAction("Resume", id: "resume").primary(),
      PickerAction("Close", id: "close").keyboardShortcut("esc").end(),
    ])
  }

  /// The items of the `crowded-chips` preview: a mono label, a mark, four facts, a chip for
  /// every role a model holds, and three badges on one.
  private static func crowdedItems() -> [PickerItem] {
    crowdedModels.map { model in
      var facts: [String: PickerFact] = [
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
      var item = PickerItem(Spans(stringLiteral: model.id), id: model.id)
        .mono()
        .mark(PickerMark("An", seed: "anthropic"))
        .facts(facts)
      if let roles = crowdedRoles[model.id] {
        item = item.chips(
          roles.map { role in
            var chip = PickerChip(role.0).on(!role.2).auto(role.2)
            if let dot = role.1 {
              chip = chip.dot(dot)
            }
            return chip
          })
      }
      if model.id.hasPrefix("@") {
        item = item.detail("anthropic/claude-opus-5-5")
      }
      if model.id == "claude-sonnet-5" {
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
  private static func crowdedChipsPickerPreview() -> some View {
    Picker(items: crowdedItems(), selection: "claude-opus-5-5")
      .layout(.rows)
      .preview(.none)
      .title("Select model")
      .icon(.cpu)
      .noun("models")
      .query("")
      .placeholder("Search, @ for roles…")
      .total(21)
      .columns([
        PickerColumn(id: "int", head: "Int", format: .num, priority: 4),
        PickerColumn(id: "speed", head: "t/s", format: .num, priority: 3),
        PickerColumn(id: "ctx", head: "Ctx", format: .num, priority: 1),
        PickerColumn(id: "price", head: "$/M", format: .price, priority: 2),
      ])
      .order([
        .group("recent", label: "Recent", count: 12),
        "claude-opus-5-5", "claude-haiku-5-5", "claude-sonnet-5-5", "claude-fable-5-2",
        "claude-fable-5-1", "claude-opus-5", "claude-sonnet-5", "claude-haiku-4-5",
        "claude-sonnet-4-5", "claude-opus-4-1", "claude-opus-4", "claude-sonnet-4",
        .group("all", label: "All", count: 8),
        "claude-3-7-sonnet", "claude-3-5-haiku", "claude-3-5-sonnet", "claude-3-opus",
        "claude-3-haiku", "claude-instant-1-2", "@default", "@smol",
      ])
      .current(["claude-opus-5-5"])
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
      ListsPage.underlineTabs(
        selection: selection
      ) { self.selection = $0 }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// The `pager pages` and `pager more` looks with the program owning the page: a press on
  /// an arrow or a page slot of the first pager moves it to that page, and the line under
  /// it tells the page, and a press on the chip of the second pager shows the next fifty
  /// commits and tells how many it shows.
  @MainActor
  package final class DrivenPager: Application {
    private var page = 3
    private var commits = 50

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Pager(page: page, pages: 26)
          .variant(.pages)
          .onChange { self.page = $0 }
        Text("page: \(page)")
        Pager(page: commits / 50, total: 312, size: 50, label: "commits")
          .variant(.more)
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
      Nav(ListsPage.pillsNavItems, active: active)
        .variant(.pills)
        .open(open)
        .onSelect { id in
          self.active = id
          self.open = nil
        }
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
            MenuItem("follow", label: "Tail output").checked(follows),
            MenuItem("open", label: "Open logs", icon: .list),
            "-",
            MenuItem("export", label: "Export", icon: .download).submenu([
              MenuItem("json", label: "JSON"),
              MenuItem("csv", label: "CSV"),
            ]),
          ]
        )
        .keyboardShortcut("m")
        .open(isOpen)
        .onToggle { self.isOpen = $0 }
        .onAction { id, checked in
          self.chosen = checked.map { "\(id) \($0 ? "on" : "off")" } ?? id
          if let checked {
            self.follows = checked
          }
        }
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

  /// The `strip` menubar with the program owning the open menu, and a line under it that
  /// tells the row last chosen: `F10` opens the first menu, `down` moves to the next row,
  /// `enter` chooses it and closes the menu. While a menu is open the menubar takes every
  /// key, so `tab` and a letter change nothing, and `escape` closes the menu. A line under
  /// that tells the last character key the app itself received, which a menu open over it
  /// never changes, since the menubar keeps every key from the app.
  @MainActor
  package final class DrivenMenubar: Application {
    private var open: String?
    private var chosen = "nothing"
    private var lastKey = "none"

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Menubar(ListsPage.stripMenus)
          .variant(.strip)
          .open(open)
          .onToggle { id, isOpen in self.open = isOpen ? id : nil }
          .onAction { id in
            self.chosen = id
            self.open = nil
          }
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
