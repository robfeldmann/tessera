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
      "q", label: "quit", priority: 4, isEnabled: confirm == nil && !editorShows
    ) {
      self.quit()
    }
    .keyBinding(
      "esc", label: "cancel", priority: 3, isEnabled: editing && tab == "config"
    ) { self.cancel() }
    .keyBinding("1", label: "section", isEnabled: tab == "config") { self.pickSection(1) }
    .keyBinding("2", label: "section", isEnabled: tab == "config") { self.pickSection(2) }
    .keyBinding("3", label: "section", isEnabled: tab == "config") { self.pickSection(3) }
    .keyBinding("4", label: "section", isEnabled: tab == "config") { self.pickSection(4) }
    .keyBinding("5", label: "section", isEnabled: tab == "config") { self.pickSection(5) }
  }

  /// The head row, the tab strip and the view of the tab, under the two rows of the strip.
  private var content: some View {
    Col(alignment: .stretch, spacing: .none) {
      head
      tabs.padding(EdgeInsets(top: isCompact ? 0 : 1, leading: 0, bottom: 0, trailing: 0))
      tabView.padding(
        EdgeInsets(
          top: isCompact ? 0 : 1, leading: 0, bottom: isCompact ? 0 : 1, trailing: 0)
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
          MenuItem("logs", label: "Logs").keyboardShortcut("l"),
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
      compact: isCompact, asideWidth: cardWidth, stretchAside: true, pinLast: true
    ) {
      deployTable
      deployPager
      deployCard
    }
  }

  /// The cells the Change column gets: the table drops a whole column before it shortens
  /// one that grows, so the program cuts the text to what the other columns leave, each
  /// as wide as its widest cell on the page. Beside the card that is all four columns;
  /// stacked over the card, Version, Change and State, and the table drops When.
  private var changeWidth: Int {
    let rows = pageDeploys
    let version = max(7, rows.map(\.version.count).max() ?? 0)
    let state = max(5, (rows.map(\.state.words.count).max() ?? 0) + 2)
    let when = max(4, rows.map(\.when.count).max() ?? 0)
    let others = isCompact ? [version, state] : [version, state, when]
    let table = isCompact ? size.columns : size.columns - cardWidth - 2
    // The gutter's two cells, and the gap of two cells before each other column.
    return max(table - 2 - others.reduce(0, +) - 2 * others.count, 10)
  }

  private var deployTable: some View {
    Table(
      columns: [
        TableColumn("version", head: "Version", priority: 4, monospaced: true),
        TableColumn("change", head: "Change", priority: 3, grow: 1),
        TableColumn("state", head: "State", priority: 2),
        TableColumn("when", head: "When", alignment: .end, priority: 1),
      ],
      rows: pageDeploys.map { deploy in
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
  }

  private var deployPager: some View {
    Pager(page: page, total: deploys.count, size: deployRows, label: "deploys")
      .variant(.range)
      .onChange { page in self.turnTo(page) }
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
          EdgeInsets(top: isCompact ? 0 : 1, leading: 0, bottom: 0, trailing: 0))
      }
    } end: {
      Button("Promote", icon: .rocket) { self.askPromote() }
        .variant(.primary)
        .keyboardShortcut("p")
        .disabled(!canPromote(current.version))
    }
  }

  private func facts(of deploy: DashboardDeploy) -> [KVItem] {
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
      Button("Logs") { self.openLogs() }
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
      compact: isCompact, asideWidth: cardWidth, stretchAside: false, pinLast: false
    ) {
      podTree
      podCard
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
                TreeNode(pod, id: pod, icon: .enabled)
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
      .padding(EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
  }

  private func podFacts(of pod: String) -> some View {
    let home = home(of: pod)
    var facts = [
      ("image", Pods.image(of: pod)),
      ("node", home?.node ?? ""),
    ]
    if !isCompact {
      facts.append(("zone", home?.zone ?? ""))
    }
    facts += [
      ("age", replaced.contains(pod) ? "just now" : "26m"),
      ("restarts", "\(Pods.restarted[pod, default: 0])"),
    ]
    if !isCompact {
      facts += [
        ("cpu", "310m of 1"),
        ("memory", "612 MiB of 1 GiB"),
      ]
    }
    // The status line is a row with an icon, which draws its dot in the terminal's glyphs
    // where a pair of the key-value kind would not, so its key takes the pairs' key column
    // and the gap they leave.
    let keyColumn = (facts.map(\.0.count).max() ?? 0) + 2
    return Card(pod) {
      Col(alignment: .stretch, spacing: .none) {
        Row(spacing: .none) {
          TesseraWidgets.Text([span("status", .muted)])
            .frame(width: keyColumn, alignment: .leading)
          Icon(.enabled).tone(.success)
          TesseraWidgets.Text(" ready")
        }
        KV(facts.map { KVItem($0.0, $0.1) })
        restartButton
      }
    }
  }
}

// MARK: - Activity

extension DashboardDemo {
  private var activityView: some View {
    let selected = selectedEvent
    return Col(alignment: .stretch, spacing: .none) {
      List(selection: selected) {
        ForEach(pageEvents, id: \.id) { entry in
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
      Spacer().grow()
      Pager(page: feedPage, total: feedTotal, size: feedRows, label: "events")
        .variant(.range)
        .onChange { page in self.turnTo(page) }
    }
    .frame(minHeight: .lines(feedRows + 2))
  }
}

// MARK: - Config

extension DashboardDemo {
  /// The nav over the page, as the menubar is over the content: an open group's menu is
  /// drawn over the rows under it and pushes nothing down, and the page leaves the nav's
  /// one closed row free.
  private var configView: some View {
    let section = ConfigSection.section(configSection)
    return ZStack(alignment: .topLeading) {
      Col(alignment: .stretch, spacing: .none) {
        Row(alignment: .center, spacing: .sm) {
          TesseraWidgets.Text([span(section.title, .title)])
          if editing {
            Badge("editing").tone(.warning)
          }
        }
        .padding(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
        KV(section.facts.map { KVItem($0.key, $0.value) })
          .padding(EdgeInsets(top: 0, leading: 2, bottom: 1, trailing: 0))
        Button(editing ? "Done" : "Edit", icon: .pen) { self.toggleEditing() }
          .keyboardShortcut("e")
          .padding(EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 0))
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
        ], active: section.group ?? section.id
      )
      .variant(.pills)
      .onSelect { id in self.chooseSection(id) }
    }
  }
}

// MARK: - The dock

extension DashboardDemo {
  /// The strip at the bottom: a confirm strip while a change waits for the owner's yes, the
  /// last notice, and otherwise the keys in force, an open menu's included.
  private var dock: some View {
    Status {
      if let confirm {
        let isRollBack = if case .rollBack = confirm { true } else { false }
        // The buttons outlast the question, which gives way to its icon and a few words
        // before the strip drops it, so the strip never offers a yes that is not drawn.
        Seg(confirmWords(confirm), icon: .warn, priority: 9)
          .frame(minWidth: .characters(6))
          .tone(isRollBack ? .error : .warning)
        Seg(priority: 10) {
          Row(alignment: .center, spacing: .sm) {
            Button(confirmTitle(confirm)) { self.accept() }
              .variant(isRollBack ? .danger : .primary)
              .keyboardShortcut("y")
            Button("Cancel") { self.cancel() }
              .variant(.quiet)
              .keyboardShortcut("esc")
          }
        }
      } else if let notice {
        Seg(notice, icon: .info, priority: 9)
      } else {
        legend
      }
    }
  }

  private var legend: some View {
    KeyLegend(look: .keycaps)
  }

  private func confirmWords(_ confirm: Confirm) -> String {
    switch confirm {
    case .promote(let version): "Promote \(version) to \(canaryStep == 25 ? 50 : 100)%?"
    case .rollBack(let version): "Roll back \(version)?"
    case .restart(let pod): "Restart \(pod)?"
    }
  }

  private func confirmTitle(_ confirm: Confirm) -> String {
    switch confirm {
    case .promote: "Promote"
    case .rollBack: "Roll back"
    case .restart: "Restart"
    }
  }
}

/// A main column of views and one aside, the last view: side by side while the page is wide,
/// and stacked, the aside under a blank row, while it is narrow. Both arrangements keep
/// every view in the same place of the tree, so a focus and a state survive a resize.
private struct DashboardAside: Layout {
  var compact: Bool
  var asideWidth: Int
  /// Wide: whether the aside is as tall as the page, not as tall as its content.
  var stretchAside: Bool
  /// Wide: whether the last main view sits at the bottom of the main column.
  var pinLast: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let width = proposal.width ?? 80
    func rows(_ index: Int, _ width: Int) -> Int {
      subviews[index].sizeThatFits(ProposedSize(width: width, height: nil)).rows
    }
    let aside = subviews.count - 1
    let natural: Int
    if compact {
      natural = (0..<subviews.count).reduce(1) { $0 + rows($1, width) }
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
      let others = natural.dropFirst().reduce(0, +) + 1
      let first = max(min(natural[0], height - others), 0)
      var row = origin.row
      for index in 0..<subviews.count {
        let rows = index == 0 ? first : natural[index]
        if index == aside {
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
    var bottom = origin.row + height
    if pinLast, aside > 1 {
      let rows = subviews[aside - 1].sizeThatFits(
        ProposedSize(width: mainWidth, height: nil)
      ).rows
      bottom -= rows
      subviews[aside - 1].place(
        at: TerminalPosition(column: origin.column, row: bottom),
        proposal: ProposedSize(width: mainWidth, height: rows))
    }
    subviews[0].place(
      at: origin,
      proposal: ProposedSize(
        width: mainWidth, height: pinLast ? nil : bottom - origin.row))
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

/// `text`, cut to `width` cells when it is longer. The cut carries no mark: the mark that
/// follows the charset belongs to the table, and a program cannot tell the charset.
private func cut(_ text: String, to width: Int) -> String {
  String(text.prefix(width))
}

/// A run of `text` in the span style `tokens`.
private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}
