import TesseraCore

@_spi(Kinds) @testable import TesseraWidgets

/// The sheets of the page with parts around their rows, or rows laid out another way.
extension SearchPanels {
  /// Sessions in rows, with scopes, tabs, a strip and a preview, `focus` driven.
  /// `hasMoreChips` gives the strip more chips than a narrow sheet has room for.
  static func sessions(focus: SearchPanelFocus, hasMoreChips: Bool = false) -> some View {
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
      Text(
        focus == .preview
          ? """
          blog-feed: 6 turns, last one ran the tests.
          1  read the feed renderer
          2  found the undated entry path
          3  sorted entries by updated
          4  added a test for an undated entry
          5  ran the tests
          """
          : "Select a session to see its turns.")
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
        ]
          + (hasMoreChips
            ? [
              SearchPanelStripItem("Web", id: "web"),
              SearchPanelStripItem("Pinned", id: "pinned").on(),
              SearchPanelStripItem("Archived", id: "archived").on(),
            ] : []),
        selection: "slow")
    )
    .columns([
      SearchPanelColumnRecord(id: "turns", head: "Turns", format: .num, priority: 90),
      SearchPanelColumnRecord(id: "age", head: "Age", format: .elapsed, priority: 40),
    ])
  }

  /// Providers in cards, with the preview below.
  static func providers() -> some View {
    SearchPanelControl(
      items: [
        SearchPanelRow("Tidewater", id: "tidewater")
          .detail("API key set, 3 models")
          .mark(SearchPanelMark("Tidewater", icon: .provider("tidewater")))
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

  /// The turns of a session, each with who acted.
  static func turns() -> some View {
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

  /// Folders and files, a query over them.
  static func files() -> some View {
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

  /// Services with a column of every format.
  static func fleet() -> some View {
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

  /// Jobs, with a question in the selected row.
  static func jobs() -> some View {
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

  /// The preview `cards`.
  static func cards() -> some View {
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

  /// The preview `rows-with-a-preview`.
  static func rowsWithPreview() -> some View {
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
}
