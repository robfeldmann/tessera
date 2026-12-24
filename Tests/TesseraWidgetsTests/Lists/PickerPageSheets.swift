import TesseraCore

@_spi(Kinds) @testable import TesseraWidgets

/// The sheets of the page with parts around their rows, or rows laid out another way.
extension PickerSheets {
  /// Sessions in rows, with scopes, tabs, a strip and a preview, `focus` driven.
  /// `hasMoreChips` gives the strip more chips than a narrow sheet has room for.
  static func sessions(focus: PickerFocus, hasMoreChips: Bool = false) -> some View {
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
      Text(
        focus == .preview
          ? """
          fix-login: 6 turns, last one ran the tests.
          1  read the login handler
          2  found the expired token path
          3  refreshed the token first
          4  added a test for an expired token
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
        ]
          + (hasMoreChips
            ? [
              PickerStripItem("Web", id: "web"),
              PickerStripItem("Pinned", id: "pinned").on(),
              PickerStripItem("Archived", id: "archived").on(),
            ] : []),
        selection: "slow")
    )
    .columns([
      PickerColumn(id: "turns", head: "Turns", format: .num, priority: 90),
      PickerColumn(id: "age", head: "Age", format: .elapsed, priority: 40),
    ])
  }

  /// Providers in cards, with the preview below.
  static func providers() -> some View {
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

  /// The turns of a session, each with who acted.
  static func turns() -> some View {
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

  /// Folders and files, a query over them.
  static func files() -> some View {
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

  /// Services with a column of every format.
  static func fleet() -> some View {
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

  /// Jobs, with a question in the selected row.
  static func jobs() -> some View {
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

  /// The preview `cards`.
  static func cards() -> some View {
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

  /// The preview `rows-with-a-preview`.
  static func rowsWithPreview() -> some View {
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
}
