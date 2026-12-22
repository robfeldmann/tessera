import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

// MARK: - The page

extension DashboardDemo {
  /// The menubar strip on the content's first two rows, and the dock under both. The strip
  /// comes after the content in a `ZStack` so that the footer lists the page's keys before
  /// the menubar's: the legend lists keys in the order their views come. An open menu is a
  /// layer over the page and asks for no order.
  var body: some View {
    Col(alignment: .stretch, spacing: .none) {
      ZStack(alignment: .topLeading) {
        content
        menubar
      }
      .grow()
      dock
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    .keyBinding(
      "q", label: "quit", priority: 4, isEnabled: !editorShows
    ) {
      self.quit()
    }
    .keyBinding(
      "esc", label: "cancel", priority: 4, isEnabled: editorShows
    ) { self.cancel() }
    .keyBinding("J", label: "scroll", priority: 2, isEnabled: isCut) {
      self.page(down: true)
    }
    .keyBinding("K", label: "scroll", priority: 2, isEnabled: isCut) {
      self.page(down: false)
    }
  }

  /// The head row, the tab strip and the view of the tab, under the two rows of the strip.
  private var content: some View {
    Col(alignment: .stretch, spacing: .none) {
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
    // A finger on a phone often lands a row off, so there a button answers one row past
    // its own.
    .buttonPressArea(isCompact ? .adjacentRows : .drawn)
  }

  private var menubar: some View {
    Menubar([
      MenubarMenu(
        "Service", id: "service",
        items: [
          MenuItem("switch-service", label: "Switch service..."),
          MenuItem("open-browser", label: "Open in browser"),
        ]),
      MenubarMenu(
        "Deploy", id: "deploy",
        items: [
          MenuItem("promote", label: "Promote", icon: .rocket)
            .keyboardShortcut("p")
            .disabled(!canPromote(selected)),
          MenuItem("roll-back", label: "Roll back", icon: .history)
            .keyboardShortcut("R")
            .disabled(!canRollBack(selected)),
          MenuItem("logs", label: logs == nil ? "Logs" : "Checks").keyboardShortcut("l"),
          "-",
          MenuItem("refresh", label: "Refresh", icon: .repeat).keyboardShortcut("r"),
        ]),
      MenubarMenu(
        "View", id: "view",
        items: [
          MenuItem("view-deploys", label: "Deploys").radio("tab").checked(
            tab == "deploys"),
          MenuItem("view-pods", label: "Pods").radio("tab").checked(tab == "pods"),
          MenuItem("view-activity", label: "Activity").radio("tab")
            .checked(tab == "activity"),
          MenuItem("view-config", label: "Config").radio("tab").checked(tab == "config"),
          "-",
          MenuItem("scroll-down", label: "Scroll card down").keyboardShortcut("J")
            .disabled(!isCut),
          MenuItem("scroll-up", label: "Scroll card up").keyboardShortcut("K")
            .disabled(!isCut),
        ]),
      MenubarMenu(
        "Help", id: "help",
        items: [
          MenuItem("keys", label: "Keys"),
          MenuItem("about", label: "About"),
        ]),
    ])
    .variant(.strip)
    .open(openMenu)
    .onToggle { id, isOpen in self.setMenu(id, isOpen: isOpen) }
    .onAction { id in self.runMenuAction(id) }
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

extension DashboardDemo {
  /// The breadcrumb and the region, then the rollout's badge and Refresh; at 40 columns the
  /// two halves are rows of their own.
  @ViewBuilder
  private var head: some View {
    if isCompact {
      Col(alignment: .stretch, spacing: .none) {
        crumbs
        Row(alignment: .center, spacing: .sm) {
          rolloutBadge
          refreshButton
        }
        .justify(.between)
      }
    } else {
      Row(alignment: .center, spacing: .sm) {
        Row(alignment: .center, spacing: .sm) {
          crumbs
          regionText
        }
        Row(alignment: .center, spacing: .sm) {
          rolloutBadge
          refreshButton
        }
      }
      .justify(.between)
    }
  }

  private var crumbs: some View {
    Breadcrumb([
      BreadcrumbItem("acme", id: "acme"),
      BreadcrumbItem("checkout-api", id: "service"),
      BreadcrumbItem("production", id: "environment"),
    ])
    .onSelect { id in self.chooseCrumb(id) }
  }

  private var regionText: some View {
    TesseraWidgets.Text([span("eu-west-1", .muted)])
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
    Tabs(
      [
        TabsItem([span("Deploys"), span(" \(deploys.count)", .muted)], id: "deploys"),
        TabsItem([span("Pods"), span(" 12", .muted)], id: "pods"),
        TabsItem([span("Activity")], id: "activity"),
        TabsItem([span("Config")], id: "config"),
      ], selection: tab
    )
    .variant(.underline)
    .onSelect { id in self.chooseTab(id) }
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

// MARK: - Deploys

extension DashboardDemo {
  private var deploysView: some View {
    CardScreen(
      asideWidth: cardWidth, showsCard: showsCardScreen,
      back: { self.back() },
      page: { deployTable },
      card: { deployCard }
    )
    .keyBinding("p", label: "promote", priority: 1, isEnabled: cardKeysOnPage) {
      self.askPromote()
    }
    .keyBinding("R", label: "roll back", priority: 1, isEnabled: cardKeysOnPage) {
      self.askRollBack()
    }
    .keyBinding("l", label: "logs", priority: 1, isEnabled: showsPageAlone) {
      self.showLogs()
    }
  }

  /// Whether the narrow page's table holds the card's Promote and Roll back keys, while the
  /// card is not in sight.
  private var cardKeysOnPage: Bool {
    showsPageAlone && (canPromote(selected) || canRollBack(selected))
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
    let table = Table(
      columns: [
        TableColumn("version", head: "Version", priority: 4, monospaced: true),
        TableColumn("change", head: "Change", priority: 3, grow: 1),
        TableColumn("state", head: "State", priority: 2),
        TableColumn("when", head: "When", alignment: .end, priority: 1),
      ],
      rows: deploys.map { deploy in
        TableRow(
          deploy.version,
          cells: [
            "version": TableCell(deploy.version),
            "change": TableCell(cut(deploy.change, to: changeWidth)),
            "state": .text(deploy.state.words, dot: deploy.state.tone),
            "when": TableCell(deploy.when),
          ])
      }
    )
    .selectable()
    .selected(selected)
    .onSelect { id in self.chooseDeploy(id) }
    // Enter and a press show the card only where it is a screen of its own: beside the
    // table it is in sight, and Enter is not on offer. There one tap on a row shows it; the
    // value is set on the table alone, so the card's checks keep the double press.
    return (isCompact ? table.onActivate { _ in self.showCard() } : table)
      .rowActivates(on: rowActivation)
      .prefersDefaultFocus()
      .frame(maxHeight: .lines(fit.tabRows))
  }

  /// Which press on a deploy or a pod shows its card: one tap on the narrow page, where
  /// the card is a screen of its own; the double press beside it.
  private var rowActivation: RowActivation {
    isCompact ? .firstPress : .secondPress
  }

  private var deployCard: some View {
    let current = deploy
    return card(current.version, scrolling: "deploys") {
      Col(alignment: .stretch, spacing: .none) {
        TesseraWidgets.Text(current.change)
        KV(facts(of: current))
        checksView(of: current).padding(
          EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
        actions(of: current).padding(
          EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
      }
    } end: {
      Button("Promote", icon: .rocket) { self.askPromote() }
        .variant(.primary)
        .keyboardShortcut("p")
        .disabled(!canPromote(current.version))
    }
  }

  /// The facts the deploy card lists.
  func facts(of deploy: DashboardDeploy) -> [KVItem] {
    var items = [
      KVItem("commit", [span(deploy.commit, .mono)]),
      KVItem("author", deploy.author),
    ]
    switch deploy.state {
    case .canary:
      let pods = canaryStep * 12 / 100
      items.append(KVItem("pods", "\(pods) of 12 at \(canaryStep)%"))
      items.append(KVItem("next", canaryStep == 25 ? "50% at 14:32" : "100% at 15:02"))
    case .live:
      items.append(KVItem("pods", "12 of 12"))
      items.append(KVItem("since", deploy.when))
    case .replaced:
      items.append(KVItem("pods", "0 of 12"))
      items.append(KVItem("ended", deploy.when))
    case .reverted:
      items.append(KVItem("pods", "0 of 12"))
      items.append(KVItem("reason", "error rate over SLO"))
    }
    return items
  }

  /// The four checks, or, after Logs, the lines of the log in the same four rows.
  @ViewBuilder
  private func checksView(of deploy: DashboardDeploy) -> some View {
    if let logs {
      Col(alignment: .stretch, spacing: .none) {
        ForEach(Array(logLines(of: deploy, for: logs).enumerated()), id: \.offset) {
          TesseraWidgets.Text([span($0.element, .muted)])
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
      Button("Roll back", icon: .history) { self.askRollBack() }
        .variant(.danger)
        .keyboardShortcut("R")
        .disabled(!canRollBack(deploy.version))
      Button(logs == nil ? "Logs" : "Checks") { self.openLogs() }
        .keyboardShortcut("l")
    }
    .variant(.joined)
  }
}

// MARK: - Pods

extension DashboardDemo {
  private var podsView: some View {
    CardScreen(
      asideWidth: cardWidth, showsCard: showsCardScreen,
      back: { self.back() },
      page: { podTree },
      card: { podCard }
    )
    .keyBinding("S", label: "restart", priority: 1, isEnabled: podKeysOnPage) {
      self.askRestart()
    }
  }

  /// Whether the narrow page's tree holds the pod card's keys, while the card is not in
  /// sight and the cursor is on a pod.
  private var podKeysOnPage: Bool {
    showsPageAlone && cursorPod != nil
  }

  private var podTree: some View {
    let tree = Tree(
      Pods.zones.map { zone in
        TreeNode(
          zone.name, id: zone.id,
          children: zone.nodes.map { node in
            TreeNode(
              node.id, id: node.id,
              children: (pods[node.id] ?? []).map { pod in
                TreeNode(pod, id: pod, icon: .enabled, tone: .success)
              }
            )
            .open(folds.contains(node.id))
          }
        )
        .open(folds.contains(zone.id))
      }
    )
    .cursor(podCursor)
    .onCursor { id in self.moveCursor(to: id) }
    .onToggle { id, collapsed in self.toggle(fold: id, collapsed: collapsed) }
    // Every item without children is a pod. Its card shows as a screen of its own only on
    // the narrow page; beside the tree it is in sight, and a card left set there would show
    // later, when the window narrows.
    return (isCompact ? tree.onActivate { _ in self.showCard() } : tree)
      .rowActivates(on: rowActivation)
      .frame(maxHeight: .lines(fit.tabRows))
  }

  /// The card of the row the cursor is on: the pod's facts and Restart, or, on a group
  /// row, the group's name over a hint and a Restart that waits for a pod. Both are one
  /// card, so one scroll view, whose reader reports the group's shorter rows too.
  private var podCard: some View {
    let pod = cursorPod
    return card(pod ?? Pods.title(ofGroup: podCursor) ?? podCursor, scrolling: "pods") {
      Col(alignment: .stretch, spacing: .none) {
        if let pod {
          KV(podFactItems(of: pod))
        } else {
          TesseraWidgets.Text([span("Move to a pod to read it.", .muted)])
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
    .max(.lines(fit.tabRows))
  }
}

// MARK: - Config

extension DashboardDemo {
  /// The nav on the page's first row, which the page leaves free. The nav comes after the
  /// page in a `ZStack`, so Tab and the legend reach the page's views before it. Edit sits
  /// under the facts while the tab holds them all; on a shorter tab it sits on the
  /// section's title row, so it stays in sight while the facts under it scroll.
  private var configView: some View {
    let section = ConfigSection.section(configSection)
    let gap = configPadded ? 1 : 0
    let edit = Button(editing ? "Done" : "Edit", icon: .pen) { self.toggleEditing() }
      .keyboardShortcut("e")
    return ZStack(alignment: .topLeading) {
      Col(alignment: .stretch, spacing: .none) {
        Row(alignment: .center, spacing: .sm) {
          Row(alignment: .center, spacing: .sm) {
            TesseraWidgets.Text([span(section.title, .title)])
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
          KV(section.facts.map { KVItem($0.key, $0.value) })
            .padding(EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 0))
        }
        if configEditBelow {
          edit.padding(EdgeInsets(top: 1, leading: 2, bottom: 0, trailing: 0))
        }
      }
      .padding(EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
      Nav(
        [
          NavItem("General", id: "general").icon(.eye),
          NavItem("Environments", id: "environments")
            .items(
              (ConfigSection.groups["environments"] ?? []).map {
                NavSubitem(ConfigSection.section($0).title, id: $0)
              }),
          NavItem("Hooks", id: "hooks"),
          NavItem("Secrets", id: "secrets").count(2),
          NavItem("Access", id: "access"),
        ], active: section.id
      )
      .variant(.pills)
      .onSelect { id in self.chooseSection(ConfigSection.section(forItem: id).id) }
    }
  }
}

// MARK: - The dock

extension DashboardDemo {
  /// The strip at the bottom: a confirm while a change waits for the owner's yes, which
  /// takes the keys until it is answered; otherwise the last notice and the keys in force,
  /// an open menu's included. Rolling back destroys the live version, so it asks as a
  /// destructive change.
  @ViewBuilder private var dock: some View {
    if let confirm {
      let isRollBack = if case .rollBack = confirm { true } else { false }
      TesseraWidgets.Confirm(confirmWords(confirm), action: confirmTitle(confirm))
        .destructive(isRollBack)
        .onConfirm { self.accept() }
        .onCancel { self.cancel() }
    } else if notice != nil || fit.showsLegend {
      Status {
        if let notice {
          Seg(notice, icon: .info, priority: 9)
        }
        // Where the legend has given way, the notice takes the row alone and reads whole.
        if fit.showsLegend {
          legend
        }
      }
    }
  }

  private var legend: some View {
    KeyLegend(look: .keycaps)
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
      Row(alignment: .center, spacing: .sm) {
        if isCompact {
          Button("Back", icon: .back) { self.back() }
        }
        TesseraWidgets.Text(title)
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

/// A page and a card: side by side while the page is wide, `asideWidth` columns given to
/// the card; on the narrow page, one in the other's place, the card while `showsCard`,
/// with Esc and its Back going back to the page. The page out of sight stays in the tree,
/// hidden, so its cursor and its scroll come back with it, and both arrangements keep
/// every view in the same place of the tree, so a focus and a state survive a resize.
///
/// The first draft of the library's screen stack (slice 3.3a), which replaces it.
private struct CardScreen<Page: View, Card: View>: View {
  /// The card's width beside the page; `nil` on the narrow page.
  var asideWidth: Int?
  /// Narrow: whether the card shows in the page's place.
  var showsCard: Bool
  /// Going back from the card to the page.
  var back: () -> Void
  @ViewBuilder var page: Page
  @ViewBuilder var card: Card

  var body: some View {
    let swaps = asideWidth == nil
    DashboardAside(asideWidth: asideWidth) {
      page.hidden(swaps && showsCard)
      card.hidden(swaps && !showsCard)
    }
    .keyBinding("esc", label: "back", priority: 4.5, isEnabled: swaps && showsCard) {
      back()
    }
  }
}

/// A main view and an aside: side by side, the aside `asideWidth` columns wide, the main
/// view as tall as the page offers and the aside as tall as its content, held to the
/// page; with no width, each takes the whole of it, the one hidden taking none.
private struct DashboardAside: Layout {
  var asideWidth: Int?

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let width = proposal.width ?? 80
    func rows(_ index: Int, _ width: Int) -> Int {
      subviews[index].sizeThatFits(ProposedSize(width: width, height: nil)).rows
    }
    let natural =
      asideWidth.map { aside in max(rows(0, max(width - aside - 2, 0)), rows(1, aside)) }
      ?? max(rows(0, width), rows(1, width))
    return TerminalSize(columns: width, rows: proposal.height ?? natural)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let height = bounds.size.rows
    guard let asideWidth else {
      for subview in subviews {
        subview.place(
          at: bounds.origin,
          proposal: ProposedSize(width: bounds.size.columns, height: height))
      }
      return
    }
    let mainWidth = max(bounds.size.columns - asideWidth - 2, 0)
    subviews[0].place(
      at: bounds.origin, proposal: ProposedSize(width: mainWidth, height: height))
    let asideRows = min(
      subviews[1].sizeThatFits(ProposedSize(width: asideWidth, height: nil)).rows, height)
    subviews[1].place(
      at: TerminalPosition(
        column: bounds.origin.column + mainWidth + 2, row: bounds.origin.row),
      proposal: ProposedSize(width: asideWidth, height: asideRows))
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
