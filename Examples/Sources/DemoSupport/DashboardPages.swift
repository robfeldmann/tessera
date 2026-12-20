import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

// MARK: - The page

extension DashboardDemo {
  /// The menubar strip over the content, so an open menu is drawn over the page and pushes
  /// nothing down, and the dock under both.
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
      "esc", label: "cancel", priority: 3, isEnabled: editorShows
    ) { self.cancel() }
    .keyBinding("J", label: "scroll", priority: 2, isEnabled: isCut) {
      self.page(down: true)
    }
    .keyBinding("K", label: "scroll", priority: 2, isEnabled: isCut) {
      self.page(down: false)
    }
    // A card's button the card has scrolled away is inert; its key stays the program's.
    .keyBinding(
      "p", label: "promote", priority: 0, isEnabled: shortcutHidden(0, "deploys")
    ) { self.askPromote() }
    .keyBinding(
      "R", label: "roll back", priority: 0,
      isEnabled: shortcutHidden(deployCardRows - 2, "deploys")
    ) { self.askRollBack() }
    .keyBinding(
      "l", label: "logs", priority: 0,
      isEnabled: shortcutHidden(deployCardRows - 2, "deploys")
    ) { self.openLogs() }
    .keyBinding(
      "S", label: "restart", priority: 0,
      isEnabled: shortcutHidden(podCardRows - 2, "pods")
    ) { self.askRestart() }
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

  /// Whether the button on `row` of the tab `id`'s card is out of sight, so the program
  /// takes its key.
  private func shortcutHidden(_ row: Int, _ id: String) -> Bool {
    tab == id && confirm == nil && !inSight(row, of: id)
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
    DashboardAside(
      compact: isCompact, asideWidth: cardWidth, stretchAside: true, gap: fit.hasGap
    ) {
      deployTable
      scrolled("deploys") {
        deployCard.frame(minHeight: deployCardViewport)
      }
    }
  }

  /// The cells the Change column gets: the table drops a whole column before it shortens
  /// one that grows, so the program cuts the text to what the other columns leave, each
  /// as wide as its widest cell, and the table's scroll mark. Beside the card that is all
  /// four columns; stacked over the card, Version, Change and State, and the table drops
  /// When.
  private var changeWidth: Int {
    let rows = deploys
    let version = max(7, rows.map(\.version.count).max() ?? 0)
    let state = max(5, (rows.map(\.state.words.count).max() ?? 0) + 2)
    let when = max(4, rows.map(\.when.count).max() ?? 0)
    let others = isCompact ? [version, state] : [version, state, when]
    let table = isCompact ? size.columns : size.columns - cardWidth - 2
    // The gutter's two cells, the gap of two cells before each other column, and, while
    // the rows overflow the table's lines under its heads, the scroll mark's column and
    // the blank before it.
    let mark = rows.count > deployLines - 2 ? 2 : 0
    return max(table - 2 - others.reduce(0, +) - 2 * others.count - mark, 10)
  }

  private var deployTable: some View {
    Table(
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
    .prefersDefaultFocus()
    .frame(maxHeight: .lines(deployLines))
  }

  private var deployCard: some View {
    let current = deploy
    return Card(current.version) {
      Col(alignment: .stretch, spacing: .none) {
        if !isCompact {
          TesseraWidgets.Text(current.change)
        }
        KV(facts(of: current))
        checksView(of: current).padding(
          EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
        actions(of: current).padding(
          EdgeInsets(top: isCompact ? 0 : 1, leading: 0, bottom: 0, trailing: 0)
        )
        .inert(!inSight(deployCardRows - 2, of: "deploys"))
      }
    } end: {
      Button("Promote", icon: .rocket) { self.askPromote() }
        .variant(.primary)
        .keyboardShortcut("p")
        .disabled(!canPromote(current.version))
        .inert(!inSight(0, of: "deploys"))
    }
  }

  /// The tab's scroll view, `viewport(of:)` rows tall, at the rows the program scrolled
  /// it to.
  private func scrolled(_ id: String, @ViewBuilder _ content: () -> some View)
    -> some View
  {
    content().scrolledBy(scroll(of: id), rows: viewport(of: id), fixed: true)
  }

  /// The facts the deploy card lists; ``deployCardRows`` counts them.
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
      .inert(!checksInSight)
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
  @ViewBuilder
  private var podsView: some View {
    DashboardAside(
      compact: isCompact, asideWidth: cardWidth, stretchAside: false, gap: fit.hasGap
    ) {
      podTree
      scrolled("pods") {
        podCard
      }
    }
  }

  private var podTree: some View {
    Tree(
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
    .scrolledBy(treeScroll, rows: treeShown)
  }

  /// The card of the row the cursor is on: the pod's facts and Restart, or, on a group
  /// row, the group's name over a hint and a Restart that waits for a pod.
  @ViewBuilder
  private var podCard: some View {
    if let pod = cursorPod {
      podFacts(of: pod)
    } else {
      Card(Pods.title(ofGroup: podCursor) ?? podCursor) {
        Col(alignment: .stretch, spacing: .none) {
          TesseraWidgets.Text([span("Move to a pod to read it.", .muted)])
          restartButton
        }
      }
    }
  }

  private var restartButton: some View {
    Button("Restart", icon: .repeat) { self.askRestart() }
      .keyboardShortcut("S")
      .disabled(cursorPod == nil)
      .inert(!inSight(podCardRows - 2, of: "pods"))
      .padding(EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
  }

  private func podFacts(of pod: String) -> some View {
    Card(pod) {
      Col(alignment: .stretch, spacing: .none) {
        KV(podFactItems(of: pod))
        restartButton
      }
    }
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
  /// The nav over the page, as the menubar is over the content: an open group's menu is
  /// drawn over the rows under it and pushes nothing down, and the page leaves the nav's
  /// one closed row free. Edit sits under the facts while the tab holds them all; on a
  /// shorter tab it sits on the section's title row, so it stays in sight while the facts
  /// under it scroll.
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

/// A main view and an aside, the last view: side by side while the page is wide, each as
/// tall as the page offers, and stacked, the aside under a blank row and the main view
/// given what the aside leaves, while it is narrow. Both arrangements keep
/// every view in the same place of the tree, so a focus and a state survive a resize.
private struct DashboardAside: Layout {
  var compact: Bool
  var asideWidth: Int
  /// Wide: whether the aside is as tall as the page, not as tall as its content.
  var stretchAside: Bool
  /// Narrow: whether a blank row parts the aside from the main view.
  var gap: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let width = proposal.width ?? 80
    func rows(_ index: Int, _ width: Int) -> Int {
      subviews[index].sizeThatFits(ProposedSize(width: width, height: nil)).rows
    }
    let aside = subviews.count - 1
    let natural: Int
    if compact {
      natural = (0..<subviews.count).reduce(gap ? 1 : 0) { $0 + rows($1, width) }
    } else {
      let mainWidth = max(width - asideWidth - 2, 0)
      natural = max(
        (0..<aside).reduce(0) { $0 + rows($1, mainWidth) }, rows(aside, asideWidth))
    }
    return TerminalSize(columns: width, rows: proposal.height ?? natural)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let width = bounds.size.columns
    let height = bounds.size.rows
    let origin = bounds.origin
    let aside = subviews.count - 1
    if compact {
      let natural = (0..<subviews.count).map {
        subviews[$0].sizeThatFits(ProposedSize(width: width, height: nil)).rows
      }
      let others = natural.dropFirst().reduce(0, +) + (gap ? 1 : 0)
      let first = max(min(natural[0], height - others), 0)
      var row = origin.row
      for index in 0..<subviews.count {
        let rows = index == 0 ? first : natural[index]
        if index == aside, gap {
          row += 1
        }
        subviews[index].place(
          at: TerminalPosition(column: origin.column, row: row),
          proposal: ProposedSize(width: width, height: rows))
        row += rows
      }
      return
    }
    let mainWidth = max(width - asideWidth - 2, 0)
    subviews[0].place(
      at: origin, proposal: ProposedSize(width: mainWidth, height: height))
    let asideRows =
      stretchAside
      ? height
      : min(
        subviews[aside].sizeThatFits(ProposedSize(width: asideWidth, height: nil)).rows,
        height)
    subviews[aside].place(
      at: TerminalPosition(column: origin.column + mainWidth + 2, row: origin.row),
      proposal: ProposedSize(width: asideWidth, height: asideRows))
  }
}

extension View {
  /// This view in a scroll view scrolled `offset` rows, `rows` tall when `fixed`, and
  /// otherwise at most `rows` tall: the program scrolls it, as `ScrollView` takes no input.
  fileprivate func scrolledBy(_ offset: Int, rows: Int, fixed: Bool = false) -> some View
  {
    let position = TerminalPosition(column: 0, row: offset)
    return ScrollView(offset: Binding(get: { position }, set: { _ in })) {
      self
    }
    .frame(minHeight: fixed ? rows : nil, maxHeight: rows)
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
