import Tessera
@_spi(Looks) import TesseraWidgets

// MARK: - The page

extension DashboardDemo {
  /// The menu bar strip on the content's first two rows, and the dock under both. The strip
  /// comes after the content in a `ZStack` so that the footer lists the page's keys before
  /// the menu bar's: the legend lists keys in the order their views come. An open menu is a
  /// layer over the page and asks for no order.
  var body: some View {
    VStack(spacing: .none) {
      ZStack(alignment: .topLeading) {
        content
        menuBar
      }
      .grow()
      dock
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    .keyBinding(
      "q", label: "quit", priority: 540, isEnabled: !editorShows
    ) {
      self.quit()
    }
    .keyBinding(
      "esc", label: "cancel", priority: 540, isEnabled: editorShows
    ) { self.cancel() }
  }

  /// The head row, the tab strip and the view of the tab, under the two rows of the strip.
  private var content: some View {
    VStack(spacing: .none) {
      head
      tabs.padding(
        EdgeInsets(top: fit.isAiry ? 1 : 0, leading: 0, bottom: 0, trailing: 0))
      tabView.padding(
        EdgeInsets(
          top: fit.isAiry ? 1 : 0, leading: 0, bottom: fit.isAiry ? 1 : 0, trailing: 0)
      )
      .grow()
    }
    .frame(minHeight: .fraction(1))
    .padding(EdgeInsets(top: 2, leading: 0, bottom: 0, trailing: 0))
  }

  private var menuBar: some View {
    MenuBar([
      MenuBarMenu(
        "Service",
        items: [
          MenuItem("Switch service...") {
            self.say("Switching service is not part of this demo")
          },
          MenuItem("Open in browser") {
            self.say("Opening the browser is not part of this demo")
          },
        ]),
      MenuBarMenu(
        "Deploy",
        items: [
          deployItem(MenuItem("Promote", icon: .rocket) { self.askPromote() }, "promote")
            .keyboardShortcut("p")
            .disabled(!canPromote(selected)),
          deployItem(
            MenuItem("Roll back", icon: .revert) { self.askRollBack() }, "roll back"
          )
          .keyboardShortcut("R")
          .disabled(!canRollBack(selected)),
          deployItem(
            MenuItem(logs == nil ? "Logs" : "Checks") { self.showLogs() }, "logs"
          )
          .keyboardShortcut("o"),
          .separator,
          MenuItem("Refresh", icon: .repeat) { self.refresh() }.keyboardShortcut("r"),
        ]),
      MenuBarMenu(
        "View",
        items: [
          tabItem("Deploys", tab: "deploys"),
          tabItem("Pods", tab: "pods"),
          tabItem("Activity", tab: "activity"),
          tabItem("Config", tab: "config"),
          .separator,
          MenuItem("Scroll card down") { self.page(down: true) }.keyboardShortcut("J")
            .keyLegend("scroll", priority: 520)
            .disabled(!isCut),
          MenuItem("Scroll card up") { self.page(down: false) }.keyboardShortcut("K")
            .keyLegend("scroll", priority: 520)
            .disabled(!isCut),
        ]),
      MenuBarMenu(
        "Help",
        items: [
          MenuItem("Keys") {
            self.say(
              self.fit.showsLegend
                ? "The legend in the dock shows the keys in force"
                : "Each menu lists its keys: F10")
          },
          MenuItem("About") { self.say("Deploy dashboard, a Tessera demo") },
        ]),
    ])
    .open(Binding(get: { self.openMenu }, set: { self.setMenu($0) }))
    .menuBarStyle(.strip)
  }

  /// `item`, whose key the legend lists as `label` where the narrow page shows the deploys
  /// without the card that has a button for it.
  private func deployItem(_ item: MenuItem, _ label: String) -> MenuItem {
    tab == "deploys" && showsPageAlone ? item.keyLegend(label, priority: 510) : item
  }

  private func tabItem(_ title: String, tab id: String) -> MenuItem {
    MenuItem(title) { self.chooseTab(id) }.radio().checked(tab == id)
  }

  /// The tab `id`'s scroll view, `viewport(of:)` rows tall, at the offset the program
  /// asks for. The program reads how far it scrolls, for Shift-J and Shift-K. Given
  /// `marksBorder`, the view draws its thumb on the right edge of the box around it while
  /// its rows overflow; otherwise it draws no indicator.
  private func scrolled(
    _ id: String, marksBorder: Bool = false, @ViewBuilder _ content: () -> some View
  ) -> some View {
    ScrollView(
      offset: Binding(
        get: { TerminalPosition(column: 0, row: self.scrolls[id, default: 0]) },
        set: { self.scrolls[id] = $0.row })
    ) {
      content()
    }
    .scrollIndicators(marksBorder ? .automatic : .hidden)
    .scrollIndicatorPlacement(.border)
    .onScrollGeometryChange(for: Int.self) {
      $0.maximumOffset.row
    } action: { _, rows in
      self.cardMaximum = rows
    }
    .frame(minHeight: viewport(of: id), maxHeight: viewport(of: id))
  }
}

// MARK: - The head and the tabs

/// A crumb of the head's trail.
enum DashboardCrumb: String {
  case environment
  case service
  case vale
}

extension DashboardDemo {
  /// The breadcrumb and the region, then the rollout's badge and Refresh; at 40 columns the
  /// two halves are rows of their own.
  @ViewBuilder
  private var head: some View {
    if isCompact {
      VStack(spacing: .none) {
        crumbs
        HStack(alignment: .center, spacing: .sm) {
          rolloutBadge
          refreshButton
        }
        .justify(.between)
      }
    } else {
      HStack(alignment: .center, spacing: .sm) {
        HStack(alignment: .center, spacing: .sm) {
          crumbs
          regionText
        }
        HStack(alignment: .center, spacing: .sm) {
          rolloutBadge
          refreshButton
        }
      }
      .justify(.between)
    }
  }

  private var crumbs: some View {
    Breadcrumb([
      BreadcrumbItem("vale", value: DashboardCrumb.vale),
      BreadcrumbItem("checkout-api", value: .service),
      BreadcrumbItem("production", value: .environment),
    ])
    .onSelect { crumb in self.chooseCrumb(crumb) }
  }

  private var regionText: some View {
    Text([span("eu-west-1", .muted)])
  }

  /// The rollout of the newest deploy, as the badge says it.
  private var rolloutBadge: some View {
    let newest = deploys[0]
    return switch newest.state {
    case .canary:
      Badge(canaryStep == 25 ? "canary running" : "canary at \(canaryStep)%").tone(
        .accent)
    case .live: Badge("\(newest.version) live").tone(.success)
    case .reverted: Badge("rolled back").tone(.error)
    case .replaced: Badge("replaced").tone(.muted)
    }
  }

  private var refreshButton: some View {
    Button("Refresh", icon: .repeat) { self.refresh() }
      .keyboardShortcut("r")
      .busy(refreshing)
  }

  private var tabs: some View {
    TabBar(
      selection: tab,
      items: [
        TabBarItem("Deploys", value: "deploys").count(deploys.count),
        TabBarItem("Pods", value: "pods").count(12),
        TabBarItem("Activity", value: "activity"),
        TabBarItem("Config", value: "config"),
      ]
    )
    .onSelect { id in self.chooseTab(id) }
    .tabBarStyle(.underlined)
  }

  @ViewBuilder
  private var tabView: some View {
    switch tab {
    case "pods": podsView
    case "activity": activityView
    case "config": configView
    default: deploysView
    }
  }
}

/// A view of the dashboard the program gives focus to by name.
enum DashboardFocus: Hashable {
  case checks, rows
}

// MARK: - The card beside its page, or over it

/// The one screen over a tab's table or tree: the card of the row under the cursor, the
/// same screen whichever the row, so what the card holds stays as the cursor moves.
private enum DashboardScreen: Hashable {
  case card
}

extension DashboardDemo {
  private var cardPath: Binding<[DashboardScreen]> {
    Binding(
      get: { self.showsCardScreen ? [.card] : [] },
      set: { $0.isEmpty ? self.back() : self.showCard() })
  }

  /// A tab's table or tree with its row's card: beside it on the wide page, and on the
  /// narrow one a screen over it, there while it is asked for. The stack holds the table
  /// or tree at every width, so a resize keeps it.
  private func withCard(
    @ViewBuilder page: () -> some View, @ViewBuilder card: () -> some View
  ) -> some View {
    let page = page()
    let card = card()
    return DashboardAside(asideWidth: cardWidth) {
      NavigationStack(path: cardPath) {
        page
      } destination: { _ in
        card
      }
      if !isCompact {
        card
      }
    }
  }
}

/// A main view and an aside: with `asideWidth`, side by side, the aside that many columns
/// wide, as tall as its content and held to the page; without, the main view alone.
private struct DashboardAside: Layout {
  var asideWidth: Int?

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let width = proposal.width ?? 80
    func rows(_ index: Int, _ width: Int) -> Int {
      subviews[index].sizeThatFits(ProposedSize(width: width, height: nil)).rows
    }
    var natural: Int {
      guard let asideWidth else {
        return rows(0, width)
      }
      return max(rows(0, max(width - asideWidth - 2, 0)), rows(1, asideWidth))
    }
    return TerminalSize(columns: width, rows: proposal.height ?? natural)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let height = bounds.size.rows
    let mainWidth = asideWidth.map { max(bounds.size.columns - $0 - 2, 0) }
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: mainWidth ?? bounds.size.columns, height: height))
    guard let asideWidth, let mainWidth else {
      return
    }
    let card = subviews[1]
    let rows = card.sizeThatFits(ProposedSize(width: asideWidth, height: nil)).rows
    card.place(
      at: TerminalPosition(
        column: bounds.origin.column + mainWidth + 2, row: bounds.origin.row),
      proposal: ProposedSize(width: asideWidth, height: min(rows, height)))
  }
}

// MARK: - Deploys

extension DashboardDemo {
  private var deploysView: some View {
    withCard {
      deployTable
    } card: {
      deployCard
    }
  }

  /// The cells the Change column gets: the table drops a whole column before it shortens
  /// one that grows, so the program cuts the text to what the other columns leave, each
  /// as wide as its widest cell, and the table's scroll mark. Beside the card that is all
  /// four columns; alone on the narrow page, Version, Change and State, and the table drops
  /// When.
  private var changeWidth: Int {
    let rows = deploys
    let version = max(7, rows.map(\.version.count).max() ?? 0)
    let state = max(5, (rows.map(\.state.words.count).max() ?? 0) + 2)
    let when = max(4, rows.map(\.when.count).max() ?? 0)
    let others = isCompact ? [version, state] : [version, state, when]
    let table = size.columns - (cardWidth.map { $0 + 2 } ?? 0)
    // The gutter's two cells, the gap of two cells before each other column, and, while
    // the rows overflow the table's lines under its heads, the scroll mark's column and
    // the blank before it.
    let mark = rows.count > fit.tabRows - 2 ? 2 : 0
    return max(table - 2 - others.reduce(0, +) - 2 * others.count - mark, 10)
  }

  private var deployTable: some View {
    let width = changeWidth
    let table = Table(deploys, id: \.version, selection: selected) {
      TableColumn("Version", value: \.version).priority(4)
      TableColumn("Change") { TableCell(cut($0.change, to: width)) }.priority(3).grow()
      TableColumn("State") { .text($0.state.words, dot: $0.state.tone) }.priority(2)
      TableColumn("When", value: \.when).trailing().priority(1)
    }
    .onSelect { id in self.chooseDeploy(id) }
    // Enter and a press show the card only where it is a screen of its own: beside the
    // table it is in sight, and Enter is not on offer. There one tap on a row shows it; the
    // value is set on the table alone, so the card's checks keep the double press.
    return (isCompact ? table.onActivate { _ in self.showCard() } : table)
      .rowActivates(on: rowActivation)
      .prefersDefaultFocus()
      .focused(focusBinding, equals: .rows)
      .frame(maxHeight: .lines(fit.tabRows))
  }

  /// The binding that says which of the named views has focus.
  private var focusBinding: Binding<DashboardFocus?> {
    Binding(get: { self.focus }, set: { self.focus = $0 })
  }

  /// Which press on a deploy or a pod shows its card: one tap on the narrow page, where
  /// the card is a screen of its own; the double press beside it.
  private var rowActivation: RowActivation {
    isCompact ? .firstPress : .secondPress
  }

  private var deployCard: some View {
    let current = deploy
    return card(current.version, scrolling: "deploys") {
      VStack(spacing: .none) {
        Text(current.change)
        KeyValueView(facts(of: current))
        checksView(of: current).padding(
          EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
        actions(of: current).padding(
          EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
      }
    } end: {
      Button("Promote", icon: .rocket, role: .primary) { self.askPromote() }
        .keyboardShortcut("p")
        .disabled(!canPromote(current.version))
    }
  }

  /// The facts the deploy card lists.
  func facts(of deploy: DashboardDeploy) -> [KeyValueItem] {
    var items = [
      KeyValueItem("commit", [span(deploy.commit)]),
      KeyValueItem("author", deploy.author),
    ]
    switch deploy.state {
    case .canary:
      let pods = canaryStep * 12 / 100
      items.append(KeyValueItem("pods", "\(pods) of 12 at \(canaryStep)%"))
      items.append(
        KeyValueItem("next", canaryStep == 25 ? "50% at 14:32" : "100% at 15:02"))
    case .live:
      items.append(KeyValueItem("pods", "12 of 12"))
      items.append(KeyValueItem("since", deploy.when))
    case .replaced:
      items.append(KeyValueItem("pods", "0 of 12"))
      items.append(KeyValueItem("ended", deploy.when))
    case .reverted:
      items.append(KeyValueItem("pods", "0 of 12"))
      items.append(KeyValueItem("reason", "error rate over SLO"))
    }
    return items
  }

  /// The four checks, or, after Logs, the lines of the log in the same four rows.
  @ViewBuilder
  private func checksView(of deploy: DashboardDeploy) -> some View {
    if let logs {
      VStack(spacing: .none) {
        ForEach(Array(logLines(of: deploy, for: logs).enumerated()), id: \.offset) {
          Text([span($0.element, .muted)])
        }
      }
    } else {
      List(selection: checkSelection) {
        ForEach(Array(deploy.checks.enumerated()), id: \.offset) { index, check in
          Item(check.name)
            .icon(check.result.icon)
            .value(check.result.words)
            .tone(check.result.tone)
            .id("check\(index)")
        }
      }
      .onSelect { id in self.chooseCheck(id) }
      .onActivate { id in
        if let index = Int(id.dropFirst(5)) {
          self.openLogs(of: deploy.checks[index].name)
        }
      }
      // Where the card is a screen of its own, its checks have focus, not the head.
      .prefersDefaultFocus()
      .focused(focusBinding, equals: .checks)
    }
  }

  private func logLines(of deploy: DashboardDeploy, for scope: String) -> [String] {
    if scope != "deploy" {
      return [
        "\(scope): started \(deploy.when)", "pulled \(deploy.commit)",
        "ran against 12 pods",
        "ended \(deploy.checks.first { $0.name == scope }?.result.words ?? "")",
      ]
    }
    return [
      "\(deploy.when) rollout of \(deploy.version)",
      "\(deploy.when) commit \(deploy.commit)",
      "\(deploy.checks.filter { $0.result == .passed }.count) of 4 checks passed",
      "now \(deploy.state.words)",
    ]
  }

  private func actions(of deploy: DashboardDeploy) -> some View {
    Buttons {
      Button("Roll back", icon: .revert, role: .destructive) { self.askRollBack() }
        .keyboardShortcut("R")
        .disabled(!canRollBack(deploy.version))
      Button(logs == nil ? "Logs" : "Checks") { self.openLogs() }
        .keyboardShortcut("o")
    }
    .buttonsStyle(.joined)
  }
}

/// One row of the pod tree: a zone, a node or a pod. A pod alone has no `children`.
private struct PodBranch {
  let id: String
  let title: String
  // A public `Tree` reads a `nil` as a leaf and an empty list as an empty branch.
  // swiftlint:disable:next discouraged_optional_collection
  var children: [Self]?
}

// MARK: - Pods

extension DashboardDemo {
  private var podsView: some View {
    withCard {
      podTree
    } card: {
      podCard
    }
    .keyBinding("S", label: "restart", priority: 510, isEnabled: podKeysOnPage) {
      self.askRestart()
    }
  }

  /// Whether the narrow page's tree holds the pod card's keys, while the card is not in
  /// sight and the cursor is on a pod.
  private var podKeysOnPage: Bool {
    showsPageAlone && cursorPod != nil
  }

  /// The zones, their nodes and each node's pods, as the tree reads them.
  private var podBranches: [PodBranch] {
    Pods.zones.map { zone in
      PodBranch(
        id: zone.id, title: zone.name,
        children: zone.nodes.map { node in
          PodBranch(
            id: node.id, title: node.id,
            children: (pods[node.id] ?? []).map { PodBranch(id: $0, title: $0) })
        })
    }
  }

  private var podTree: some View {
    let tree = Tree(
      podBranches, id: \.id, children: \.children,
      selection: Binding(get: { self.podCursor }, set: { self.moveCursor(to: $0) })
    ) { branch in
      // A branch without children is a pod.
      let item = TreeItem(branch.title)
      return branch.children == nil ? item.icon(.enabled).tone(.success) : item
    }
    .expanded(
      Binding(
        get: { self.folds },
        set: { expanded in
          for id in expanded.symmetricDifference(self.folds) {
            self.toggle(fold: id, collapsed: !expanded.contains(id))
          }
        }))
    // Every item without children is a pod. Its card shows as a screen of its own only on
    // the narrow page; beside the tree it is in sight, and a card left set there would show
    // later, when the window narrows.
    return (isCompact ? tree.onActivate { _ in self.showCard() } : tree)
      .rowActivates(on: rowActivation)
      .prefersDefaultFocus()
      .focused(focusBinding, equals: .rows)
      .frame(maxHeight: .lines(fit.tabRows))
  }

  /// The card of the row the cursor is on: the pod's facts and Restart, or, on a group
  /// row, the group's name over a hint and a Restart that waits for a pod. Both are one
  /// card, so one scroll view, whose reader reports the group's shorter rows too.
  private var podCard: some View {
    let pod = cursorPod
    return card(pod ?? Pods.title(ofGroup: podCursor) ?? podCursor, scrolling: "pods") {
      VStack(spacing: .none) {
        if let pod {
          KeyValueView(podFactItems(of: pod))
        } else {
          Text([span("Move to a pod to read it.", .muted)])
        }
        restartButton
      }
    }
  }

  private var restartButton: some View {
    Button("Restart", icon: .repeat) { self.askRestart() }
      .keyboardShortcut("S")
      .disabled(cursorPod == nil)
      .padding(EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
  }
}

// MARK: - Activity

extension DashboardDemo {
  /// Every event in one list, as tall as the tab: the list scrolls its rows under the
  /// wheel and its selection under the arrows and the page keys.
  private var activityView: some View {
    let selected = selectedEvent
    return List(selection: selected) {
      ForEach(feedEvents, id: \.id) { entry in
        Item(entry.event.title)
          .icon(entry.event.icon)
          .detail(entry.event.detail)
          .value(entry.event.time)
          .hint(entry.id == selected && entry.event.deploy != nil ? ["⏎"] : [])
          .tone(entry.event.tone)
          .id(entry.id)
      }
    }
    .onSelect { id in self.selectEvent(id) }
    .onActivate { id in self.openDeploy(of: id) }
    .max(lines: fit.tabRows)
    .prefersDefaultFocus()
    .focused(focusBinding, equals: .rows)
  }
}

// MARK: - Config

extension DashboardDemo {
  /// The nav on the page's first row, which the page leaves free. The nav comes after the
  /// page in a `ZStack`, so Tab and the legend reach the page's views before it. Edit sits
  /// under the facts while the tab holds them all; on a shorter tab it shares the
  /// section's title row, where scrolling the facts cannot take it away.
  private var configView: some View {
    let section = ConfigSection.section(configSection)
    let gap = configPadded ? 1 : 0
    let edit = Button(editing ? "Done" : "Edit", icon: .pen) { self.toggleEditing() }
      .keyboardShortcut("e")
    return ZStack(alignment: .topLeading) {
      VStack(spacing: .none) {
        HStack(alignment: .center, spacing: .sm) {
          HStack(alignment: .center, spacing: .sm) {
            Text([span(section.title, .title)])
            if editing {
              Badge("editing").tone(.warning)
            }
          }
          if !configEditBelow {
            edit
          }
        }
        .justify(.between)
        .padding(EdgeInsets(top: gap, leading: 0, bottom: gap, trailing: 0))
        scrolled("config") {
          KeyValueView(section.facts.map { KeyValueItem($0.key, $0.value) })
            .padding(EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 0))
        }
        if configEditBelow {
          edit.padding(EdgeInsets(top: 1, leading: 2, bottom: 0, trailing: 0))
        }
      }
      .padding(EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
      TabBar(
        selection: section.id,
        items: [
          TabBarItem("General", value: "general").icon(.eye),
          TabBarItem("Environments", value: "environments")
            .menu(
              (ConfigSection.groups["environments"] ?? []).map {
                TabBarMenuItem(ConfigSection.section($0).title, value: $0)
              }),
          TabBarItem("Hooks", value: "hooks"),
          TabBarItem("Secrets", value: "secrets").count(2),
          TabBarItem("Access", value: "access"),
        ]
      )
      .keys(.digits)
      .onSelect { id in self.chooseSection(ConfigSection.section(forItem: id).id) }
      .tabBarStyle(.filled)
    }
  }
}

// MARK: - The dock

extension DashboardDemo {
  /// The strip at the bottom: the last notice and the keys in force, an open menu's
  /// included. While a change waits for the owner's yes, a confirm lies over it and takes
  /// the keys until it is answered. Rolling back destroys the live version, so it asks as a
  /// destructive change.
  @ViewBuilder private var dock: some View {
    // A confirm covers the strip's rows, which keeps the page above it in sight.
    if confirm != nil || notice != nil || fit.showsLegend {
      Status {
        if let notice {
          StatusItem(notice, icon: .info).layoutPriority(9)
        }
        // Where the legend has given way, the notice takes the row alone and reads whole.
        if fit.showsLegend {
          legend
        }
      }
    }
    if let confirm {
      let isRollBack = if case .rollBack = confirm { true } else { false }
      TesseraWidgets.Confirm(
        confirmWords(confirm), action: confirmTitle(confirm),
        role: isRollBack ? .destructive : nil
      ) { self.accept() }
      .onCancel { self.cancel() }
    }
  }

  private var legend: some View {
    KeyLegend().keyLegendStyle(.keycaps)
  }

  private func confirmWords(_ confirm: PendingChange) -> String {
    switch confirm {
    case .promote(let version): "Promote \(version) to \(canaryStep == 25 ? 50 : 100)%?"
    case .rollBack(let version): "Roll back \(version)?"
    case .restart(let pod): "Restart \(pod)?"
    }
  }

  private func confirmTitle(_ confirm: PendingChange) -> String {
    switch confirm {
    case .promote: "Promote"
    case .rollBack: "Roll back"
    case .restart: "Restart"
    }
  }
}

// MARK: - The card's screen

extension DashboardDemo {
  /// A card headed `title`, with `end` at its head's right end, whose rows scroll in the
  /// tab `id`'s scroll view under a head that stays in sight. On the narrow page, where the
  /// card is a screen of its own, Back comes before the title. Both widths build the same
  /// views, so the card's checks keep their focus and their state across a resize.
  fileprivate func card<Content: View, End: View>(
    _ title: String, scrolling id: String,
    @ViewBuilder content: () -> Content, @ViewBuilder end: () -> End
  ) -> some View {
    Card {
      scrolled(id, marksBorder: true, content)
    } header: {
      HStack(alignment: .center, spacing: .sm) {
        if isCompact {
          Button("Back", icon: .back) { self.back() }
        }
        Text(title)
      }
    } end: {
      end()
    }
  }

  fileprivate func card<Content: View>(
    _ title: String, scrolling id: String, @ViewBuilder content: () -> Content
  ) -> some View {
    card(title, scrolling: id, content: content) {}
  }
}

/// `text`, cut to `width` cells when it is longer. The cut carries no mark: the mark that
/// follows the charset belongs to the table, and a program cannot tell the charset.
private func cut(_ text: String, to width: Int) -> String {
  String(text.prefix(width))
}

/// A run of `text` in the span style `tokens`.
private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}
