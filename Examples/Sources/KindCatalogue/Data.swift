import Tessera
@_spi(Kinds) import TesseraWidgets

// The Data page's states, with the sample data of the reference's `data` elements module and
// the Data previews of its preview catalogue. The sample pictures are named by blob ids; the
// states that show one hand over the harbour's pixels, and the rest, such as `not-sent`,
// stand for pictures the program has no bytes of.

extension DataPage {
  /// The states of the Data page's kinds.
  public static var states: [KindState] {
    [
      KindState("kv", "default") { kv() },
      KindState("kv", "tone") { kvTone() },

      KindState("stats", "default") { stats() },
      KindState("stats", "preview") { statsPreview() },

      KindState("table", "pods") { tablePods() },
      KindState("table", "text") { tableText() },
      KindState("table", "pick") { tablePick() },
      KindState("table", "empty") { tableEmpty() },
      KindState("table", "bulk") { tableBulk() },
      KindState("table", "bar") { tableBar() },
      KindState("table", "preview-selectable") { tableSelectablePreview() },
      KindState("table", "preview-multi") { tableMultiPreview() },
      KindState("table", "preview-hotkeys") { tableHotkeysPreview() },

      KindState("tree", "default") { tree() },
      KindState("tree", "preview") { treePreview() },
      KindState("tree", "tone") { treeTone() },
      KindState("tree", "bounded", rows: 6) { treeBounded() },

      KindState("json", "default") { json() },
      KindState("json", "folded") { jsonFolded() },
      KindState("json", "text", contentCharacters: "✓✗") { jsonText() },
      KindState("json", "empty") { jsonEmpty() },
      KindState("json", "invalid") { jsonInvalid() },
      KindState("json", "partial") { jsonPartial() },

      KindState("badge", "default") { badge() },
      KindState("badge", "preview-badges-and-elapsed") { badgesPreview() },

      KindState("kbd", "default") { kbd() },

      KindState("icon", "glyphs") { iconGlyphs() },

      KindState("avatar", "sizes") { avatarSizes() },
      KindState("avatar", "status") { avatarStatus() },
      KindState("avatar", "preview") { avatarPreview() },

      KindState("avatars", "default") { avatars() },

      KindState("image", "anatomy") { harbour().pictures(harbourPictures) },
      KindState("image", "boxed") { boxedImage() },
      KindState("image", "children") { commentedHarbour().pictures(harbourPictures) },
      KindState("image", "default") { image().pictures(harbourPictures) },
      KindState("image", "small") { smallHarbours().pictures(harbourPictures) },
      KindState("image", "unsized") { unsizedImage() },

      KindState("carousel", "default", contentCharacters: "•") { carousel() },
      KindState("carousel", "preview") { carouselPreview() },
      KindState("carousel", "focused") { carouselFocused() },
      KindState("carousel", "first-peek") { numberedCarousel(.peek, index: 0).inert() },
      KindState("carousel", "middle-peek") { numberedCarousel(.peek, index: 1).inert() },
      KindState("carousel", "last-peek") { numberedCarousel(.peek, index: 2).inert() },
      KindState("carousel", "first-arrows") {
        numberedCarousel(.arrows, index: 0).inert()
      },
      KindState("carousel", "last-arrows") {
        numberedCarousel(.arrows, index: 2).inert()
      },
      KindState("carousel", "loop-peek") {
        numberedCarousel(.peek, index: 2, loop: true).inert()
      },
      KindState("carousel", "loop-arrows") {
        numberedCarousel(.arrows, index: 2, loop: true).inert()
      },
      KindState("carousel", "short-slide", contentCharacters: "•") {
        unevenCarousel(index: 0).inert()
      },
      KindState("carousel", "tall-slide", contentCharacters: "•") {
        unevenCarousel(index: 1).inert()
      },
      KindState("carousel", "wide-slide") {
        Carousel {
          Text("a line that is far wider than the slide that holds it, and is cut there")
            .frame(width: 140)
          Text("the second one")
        }
        .slideHeight(.lines(3))
        .onChange { _ in }
        .inert()
      },
      KindState("carousel", "one-peek") {
        Carousel { slide(nil, "All checks passed.").help("Summary") }
          .slideHeight(.lines(5))
          .onChange { _ in }
          .inert()
      },
      KindState("carousel", "one-strip") {
        Carousel { slide("Slide 1", "Some release notes.") }
          .slideHeight(.lines(5))
          .onChange { _ in }
          .inert()
          .carouselStyle(.strip)
      },
      KindState("carousel", "none") {
        VStack(alignment: .leading, spacing: 0) {
          Text("before")
          Carousel {}
          Text("after")
        }
      },
      KindState("carousel", "many-arrows") { manyCarousel(.arrows).inert() },
      KindState("carousel", "many-strip") { manyCarousel(.strip).inert() },
      KindState("carousel", "narrow", contentCharacters: "•") { narrowCarousels() },

      KindState("attachment", "anatomy") { attachmentAnatomy() },
      KindState("attachment", "busy") { attachmentBusy() },
      KindState("attachment", "chips") { attachmentChips().pictures(harbourPictures) },
      KindState("attachment", "failed") { attachmentFailed() },
      KindState("attachment", "long-name") { attachmentLongName() },
      KindState("attachment", "mixed") { attachmentMixed() },
      KindState("attachment", "narrow-tiles") {
        attachmentNarrowTiles().pictures(harbourPictures)
      },
      KindState("attachment", "pills") { attachmentPills() },
      KindState("attachment", "tile-states") { attachmentTileStates() },
      KindState("attachment", "tiles") { attachmentTiles().pictures(harbourPictures) },
      KindState("attachment", "preview") {
        attachmentPreview().pictures(harbourPictures)
      },
    ]
  }

  /// The Data states the kinds cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap(
        "icon", "extras",
        lacks:
          "the role-prefixed name `icon.folder`, the alias names `success`, `error`, "
          + "`warning`, `pending`, `git`, `omp` and `path`, and the unknown name "
          + "`provider-anthropic`: `IconName` holds only its listed icons, `.app`, "
          + "`.material` and `.provider`"
      ),
      KindGap(
        "icon", "preview-badges-and-elapsed",
        lacks: "the role-prefixed icon name `status.error` (the reference draws it as "
          + "`error`, the `x` icon): `IconName` cannot carry a prefix"
      ),
      KindGap(
        "avatar", "sources",
        lacks:
          "an icon name outside the listed ones (`not-an-icon`): `Avatar(icon:)` takes "
          + "an `IconName`, which cannot hold an unknown name"
      ),
    ]
  }
}

// MARK: - Kv

extension DataPage {
  /// The section `kv`: a grid with styled keys and values, and an inline list.
  @ViewBuilder
  private static func kv() -> some View {
    KV([
      KVItem("context", [span("prod", .error, .strong)]),
      KVItem("namespace", "default"),
      KVItem("pods", [span("9 running", .success)]),
      KVItem([span("region", .muted)], [span("eu-west-1", .mono)]),
    ])
    KV(
      [
        KVItem("branch", "main"),
        KVItem("ahead", "2"),
        KVItem("draft", "yes"),
      ],
      layout: .inline
    )
  }
}

// MARK: - Kv tone

extension DataPage {
  /// The section `kv` with a tone on each fact: a grid of one fact for each tone, its icon
  /// in the tone's colour, then a fact with a tone and no icon, whose value takes the colour,
  /// and a fact with an icon and no tone, whose icon stays `accent`; and an inline line of
  /// the same two kinds of fact. It takes no keys and no pointer.
  @ViewBuilder
  private static func kvTone() -> some View {
    KV([
      KVItem("success", "passing", icon: .check, tone: .success),
      KVItem("warning", "2 flaky", icon: .warn, tone: .warning),
      KVItem("error", "1 failing", icon: .x, tone: .error),
      KVItem("info", "3 notes", icon: .info, tone: .info),
      KVItem("pending", "queued", icon: .clock, tone: .pending),
      KVItem("muted", "paused", icon: .pause, tone: .muted),
      KVItem("neutral", "v1.2", icon: .tag, tone: .neutral),
      KVItem("accent", "fast", icon: .bolt, tone: .accent),
      KVItem("user", "kim", icon: .user, tone: .user),
      KVItem("no icon", "failing", tone: .error),
      KVItem("no tone", "passing", icon: .check),
    ])
    KV(
      [
        KVItem("build", "passing", icon: .check, tone: .success),
        KVItem("tests", "1 failing", icon: .x, tone: .error),
        KVItem("docs", "stale", tone: .warning),
      ],
      layout: .inline
    )
  }
}

// MARK: - Stats

extension DataPage {
  /// The section `stats`: an overview of four tiles, and two alert tiles.
  @ViewBuilder
  private static func stats() -> some View {
    Stats([
      StatsItem("Services", value: "24", sub: "2 lagging"),
      StatsItem(
        "Failure rate", value: "0.42%", sub: "last quarter hour", tone: .warning,
        help: "Errors over 15 minutes"
      ),
      StatsItem("Response time", value: [span("182", .mono), TextSpan(" ms")]),
      StatsItem(
        [span("Deploys this week", .muted)], value: "7",
        sub: [span("1 reverted", .error)]
      ),
    ])
    Stats([
      StatsItem("Open alerts", value: "3", sub: "1 paging", tone: .error),
      StatsItem("Queue", value: "0", tone: .success),
    ])
  }

  /// The preview of `stats`: four tiles with a tone and sub lines.
  @ViewBuilder
  private static func statsPreview() -> some View {
    Stats([
      StatsItem("Services", value: "24", sub: "2 degraded"),
      StatsItem("Error rate", value: "0.42%", sub: "past 15 min", tone: .warning),
      StatsItem("Median wait", value: "182 ms"),
      StatsItem("Updates today", value: "7", sub: "1 turned back"),
    ])
  }
}

// MARK: - Table

extension DataPage {
  private static let usageThresholds = Thresholds(warn: 0.7, bad: 0.9)

  /// The section `table pods`: a sorted table with a meter per row, one row with a tooltip.
  ///
  /// The table takes no focus here, so only the pointer reaches it: a click on a sortable
  /// head is `action` with `act` `sort`, the `column` and the `direction`.
  @ViewBuilder
  private static func tablePods() -> some View {
    Table(
      columns: [
        TableColumn("name", head: "Pod", truncation: .middle, priority: 3, grow: 1),
        TableColumn(
          "cpu", head: "CPU", alignment: .end, priority: 1, monospaced: true,
          sortable: true
        ),
        TableColumn("mem", head: "Memory", priority: 2, grow: 1),
      ],
      rows: [
        TableRow(
          "api-6c8e7b5d4-p3nrv",
          cells: [
            "name": "api-6c8e7b5d4-p3nrv",
            "cpu": "120m",
            "mem": .meter(0.42, thresholds: usageThresholds, help: "42% of 2Gi"),
          ]
        ),
        TableRow(
          "worker-4b7c6e8a3-h5wqz",
          cells: [
            "name": "worker-4b7c6e8a3-h5wqz",
            "cpu": "860m",
            "mem": .meter(0.76, thresholds: usageThresholds),
          ],
          help: "The worker pod"
        ),
        TableRow(
          "scheduler-5a8b3c7e6-kk4tm",
          cells: [
            "name": "scheduler-5a8b3c7e6-kk4tm",
            "cpu": "35m",
            "mem": .meter(0.93, thresholds: usageThresholds),
          ]
        ),
      ]
    )
    .sort(TableSort("cpu", .ascending))
  }

  /// The section `table text`: every kind of cell, a disabled row and a row with a menu.
  ///
  /// The table takes no focus; a click on a button cell is `action` with its `act` and the
  /// row's id as `item`.
  @ViewBuilder
  private static func tableText() -> some View {
    Table(
      columns: [
        TableColumn("name", head: "Service", truncation: .start, priority: 9, grow: 1),
        TableColumn("state", head: "State", alignment: .center, priority: 6),
        TableColumn("act", head: "Action", alignment: .end, priority: 8),
        TableColumn("trend", head: "Latency", priority: 1),
        TableColumn("usage", head: "Usage", priority: 2),
      ],
      rows: [
        TableRow(
          "api",
          cells: [
            "name": .text("api", dot: .success, help: "Live"),
            "state": .badge("live", tone: .success, help: "Serving traffic"),
            "act": .button(
              TableButton("Restart", act: "restart", icon: .repeat, role: .primary)
                .keyboardShortcut("r")
            ),
            "trend": .spark(
              [4, 5, 3, 6, 4], tone: .success, min: 0, max: 10, help: "last hour"
            ),
            "usage": .meter(
              parts: [
                MeterPart(0.5, token: "toolDiffAdded", label: "used"),
                MeterPart(0.2, token: .error, label: "cache", hatch: true),
              ],
              tone: .info,
              thresholds: usageThresholds,
              help: "used 50% and cache 20%"
            ),
          ]
        ),
        TableRow(
          "worker",
          cells: [
            "name": .text("worker", icon: .cpu, tone: .warning),
            "state": .badge("degraded", tone: .warning),
            "act": .button(
              TableButton("Promote", act: "promote", style: .plain).disabled()
            ),
            "trend": .spark([9, 7, 8, 6, 7]),
            "usage": .meter(0.8, tone: .warning),
          ]
        )
        .disabled(),
        TableRow(
          "scheduler",
          cells: [
            "name": [span("scheduler", .strong)],
            "state": .badge("down", tone: .error),
            "act": .button(TableButton("Delete", act: "delete", role: .danger)),
            "trend": "flat",
            "usage": .meter(),
          ],
          menu: ["logs", "restart"]
        ),
      ]
    )
  }

  /// The section `table pick`: a selectable table with a selected row, menus, a disabled
  /// row with its reason, and an empty text.
  ///
  /// The state has no handlers, so the table declares no key and a key reaches the program;
  /// a table with them sends these events for its keys and clicks:
  /// - `Down`, `Up`, `Home`, `End` are `select` with the id of the next, previous, first,
  ///   last enabled row, which `onSelect` reports; `PgDn` and `PgUp` are `select` with the
  ///   id of the enabled row a view of rows further, the rows that show, clamped to the
  ///   last or first; a click on a row is the same `select`. `Enter` and a double click are
  ///   `activate` with the row's id, which `onActivate` reports.
  /// - A head that sorts reports through `onAction` when clicked: `act` is `sort`, with the
  ///   `column` and the `direction`. So does a button cell, with its own `act` and its row
  ///   in `item`.
  @ViewBuilder
  private static func tablePick() -> some View {
    Table(
      columns: [
        TableColumn("name", head: "Service", truncation: .middle, priority: 9, grow: 1),
        TableColumn("state", head: "State", priority: 6),
        TableColumn("version", head: "Version", priority: 2, monospaced: true),
        TableColumn("p95", head: "p95", alignment: .end, priority: 7, monospaced: true),
        TableColumn("trend", head: "Latency", priority: 1),
        TableColumn("act", alignment: .end, priority: 8),
      ],
      rows: [
        TableRow(
          "booking-api",
          cells: [
            "name": .text("booking-api", dot: .success),
            "state": .badge("live", tone: .success),
            "version": "1.4.2",
            "p95": "182 ms",
            "trend": .spark([3, 4, 4, 5, 4], min: 0),
            "act": "",
          ],
          menu: ["logs", "restart"]
        ),
        TableRow(
          "billing",
          cells: [
            "name": .text("billing", dot: .pending),
            "state": .badge("waiting", tone: .pending),
            "version": "2.0.0",
            "p95": "96 ms",
            "trend": .spark([2, 2, 3, 2, 4], tone: .pending),
            "act": .button(
              TableButton("Promote", act: "promote", role: .primary).keyboardShortcut(
                "p")
            ),
          ],
          help: "Owned by the billing team",
          menu: ["logs", "restart"]
        ),
        TableRow(
          "legacy",
          cells: [
            "name": .text("legacy", dot: .muted, icon: .box),
            "state": .badge("waiting", tone: .pending),
            "version": "0.9.8",
            "p95": "340 ms",
            "trend": .spark([5, 5, 5, 5, 5], tone: .muted, min: 0, max: 10),
            "act": .button(TableButton("Promote", act: "promote")),
          ],
          menu: ["logs"]
        ),
        TableRow(
          "worker",
          cells: [
            "name": .text("worker", dot: .error),
            "state": .badge("down", tone: .error),
            "version": "1.4.2",
            "p95": "-",
            "trend": .spark([0, 0, 0, 0, 0], tone: .error),
            "act": "",
          ]
        )
        .disabled(reason: "Restarting"),
      ]
    )
    .selectable()
    .selected("billing")
    .empty("No hosts yet")
  }

  /// The section `table empty`: no rows, so the empty text shows.
  ///
  /// Nothing to press: there are no rows.
  @ViewBuilder
  private static func tableEmpty() -> some View {
    Table(
      columns: [TableColumn("name", head: "Service", grow: 1)],
      rows: []
    )
    .empty("No services match that search")
  }

  /// The section `table bulk`: rows to pick with a mark, a sort, a selection bar and a
  /// hint.
  ///
  /// Keys and the described events they are the same as:
  /// - `Down`, `Up`, `Home`, `End` are `cursor` with the id of the row the cursor moves
  ///   to; `PgDn` and `PgUp` are `cursor` with the id of the enabled row a view of rows
  ///   further, the rows that show, clamped to the last or first. `Space` and a click on a
  ///   row are `change` with the new picks as `value` and the row; a shift-click picks the
  ///   range from the row picked last;
  ///   `Enter` and a double click are `activate`.
  /// - A button of the selection bar is `action` with its `act` and the picked ids as
  ///   `value`, the same as its key; `Clear` is `change` with no picks. A click on a
  ///   sortable head is `action` with `act` `sort`, the `column` and the `direction`.
  @ViewBuilder
  private static func tableBulk() -> some View {
    Table(
      columns: [
        TableColumn(
          "name", head: "Service", priority: 9, grow: 1, monospaced: true, sortable: true
        ),
        TableColumn("status", head: "Status", priority: 5, sortable: true),
        TableColumn(
          "age", head: "Updated", alignment: .end, priority: 7, monospaced: true,
          sortable: true
        ),
      ],
      rows: [
        TableRow(
          "billing",
          cells: [
            "name": "billing",
            "status": .text("live", dot: .success),
            "age": "4m 12s",
          ]
        ),
        TableRow(
          "web",
          cells: [
            "name": "web",
            "status": .text("degraded", dot: .warning),
            "age": "18m",
          ]
        ),
        TableRow(
          "api",
          cells: [
            "name": "api",
            "status": .text("live", dot: .success),
            "age": "1h 2m",
          ]
        ),
        TableRow(
          "worker",
          cells: [
            "name": "worker",
            "status": .text("down", dot: .error),
            "age": "3d",
          ]
        )
        .disabled(reason: "locked by a rollout"),
      ]
    )
    .multi()
    .picked(["billing", "web"])
    .sort(TableSort("name", .descending))
    .bar([
      TableButton("Restart", act: "restart", icon: .repeat),
      TableButton("Delete", act: "delete", role: .danger)
        .help("Delete the picked services"),
      TableButton("Hold", act: "hold", style: .plain).disabled(),
    ])
    .hint([
      span("Space", .key), TextSpan(" picks, "), span("cmd+a", .key), TextSpan(" all"),
    ])
    .tableStyle(.check)
  }

  /// The section `table bar`: rows to pick with the bar style, a protected row, and a
  /// selection bar with a key and a tooltip.
  ///
  /// Keys and the described events they are the same as:
  /// - `Down`, `Up`, `Home`, `End` are `cursor` with the id of the row the cursor moves
  ///   to; `PgDn` and `PgUp` are `cursor` with the id of the enabled row a view of rows
  ///   further, the rows that show, clamped to the last or first. `Space` and a click on a
  ///   row are `change` with the new picks as `value` and the row; a shift-click picks the
  ///   range from the row picked last;
  ///   `Enter` and a double click are `activate`.
  /// - A button of the selection bar is `action` with its `act` and the picked ids as
  ///   `value`, the same as its key; `Clear` is `change` with no picks. A click on a
  ///   sortable head is `action` with `act` `sort`, the `column` and the `direction`.
  @ViewBuilder
  private static func tableBar() -> some View {
    Table(
      columns: [
        TableColumn(
          "branch", head: "Branch", truncation: .start, priority: 9, grow: 1,
          monospaced: true
        ),
        TableColumn("status", head: "Status", priority: 5),
        TableColumn(
          "age", head: "Updated", alignment: .end, priority: 7, monospaced: true,
          sortable: true
        ),
      ],
      rows: [
        TableRow(
          "main",
          cells: [
            "branch": "main",
            "status": .text("protected", icon: .lock, tone: .muted),
            "age": "2d",
          ]
        )
        .disabled(),
        TableRow(
          "feature-photo-resize-for-large-galleries",
          cells: [
            "branch": "feature/photo-resize-for-large-galleries",
            "status": .text("ahead 3", dot: .info),
            "age": "12m",
          ]
        ),
        TableRow(
          "fix-price-rounding",
          cells: [
            "branch": "fix/price-rounding",
            "status": .text("merged", dot: .success),
            "age": "1h",
          ]
        ),
        TableRow(
          "chore-bump-deps",
          cells: [
            "branch": "chore/bump-deps",
            "status": .text("behind 1", dot: .warning),
            "age": "3h",
          ]
        ),
      ]
    )
    .multi()
    .picked(["chore-bump-deps"])
    .sort(TableSort("age", .descending))
    .hint([span("Enter", .key), TextSpan(" opens the chosen row")])
    .bar([
      TableButton("Merge", act: "merge", icon: .merge),
      TableButton("Delete", act: "delete", role: .danger).keyboardShortcut("delete"),
      TableButton("Rebase", act: "rebase", style: .plain).disabled()
        .help("Nothing to rebase"),
    ])
    .tableStyle(.bar)
  }

  /// The preview of `table` with a selected row: every kind of cell, and a disabled row.
  ///
  /// The previews are inert, so they draw unfocused and no key reaches them; the events of
  /// `table pick` apply.
  @ViewBuilder
  private static func tableSelectablePreview() -> some View {
    Table(
      columns: [
        TableColumn("name", head: "Service", truncation: .middle, priority: 9, grow: 1),
        TableColumn("state", head: "State", priority: 6),
        TableColumn("p95", head: "p95", alignment: .end, priority: 7, monospaced: true),
        TableColumn("trend", head: "Latency", priority: 1),
        TableColumn("act", alignment: .end, priority: 8),
      ],
      rows: [
        TableRow(
          "booking-api",
          cells: [
            "name": .text("booking-api", dot: .success),
            "state": .badge("live", tone: .success),
            "p95": "182 ms",
            "trend": .spark([4, 5, 3, 6, 4], tone: .success),
          ],
          menu: ["logs", "restart"]
        ),
        TableRow(
          "billing",
          cells: [
            "name": .text("billing", dot: .pending),
            "state": .badge("waiting", tone: .pending),
            "p95": "96 ms",
            "trend": .spark([2, 3, 4, 7]),
            "act": .button(TableButton("Promote", act: "promote").keyboardShortcut("p")),
          ]
        ),
        TableRow(
          "worker",
          cells: [
            "name": .text("worker", dot: .error),
            "state": .badge("down", tone: .error),
          ]
        )
        .disabled(reason: "Restarting"),
      ]
    )
    .selectable()
    .selected("billing")
    .empty("No hosts yet")
    .inert()
  }

  /// The preview of `table` to pick several rows of: sorted by name descending, two picked,
  /// with the selection bar's buttons.
  ///
  /// The previews are inert, so they draw unfocused and no key reaches them; the events of
  /// `table bulk` apply.
  @ViewBuilder
  private static func tableMultiPreview() -> some View {
    Table(
      columns: [
        TableColumn("name", head: "Service", grow: 1, monospaced: true, sortable: true),
        TableColumn("status", head: "Status", sortable: true),
        TableColumn(
          "age", head: "Updated", alignment: .end, monospaced: true, sortable: true
        ),
      ],
      rows: [
        TableRow(
          "web",
          cells: [
            "name": "web", "status": .text("degraded", dot: .warning), "age": "18m",
          ]
        ),
        TableRow(
          "billing",
          cells: ["name": "billing", "status": .text("live", dot: .success), "age": "4m"]
        ),
        TableRow(
          "api",
          cells: ["name": "api", "status": .text("live", dot: .success), "age": "1h"]
        ),
      ]
    )
    .multi()
    .picked(["billing", "web"])
    .sort(TableSort("name", .descending))
    .bar([
      TableButton("Restart", act: "restart", icon: .repeat),
      TableButton("Delete", act: "delete", role: .danger),
    ])
    .hint([span("Space", .key), TextSpan(" picks")])
    .inert()
  }

  /// The preview of omp's hotkeys table: keys as styled spans, and the action in a growing
  /// column.
  ///
  /// The previews draw unfocused, so no key reaches them; the table takes no focus.
  @ViewBuilder
  private static func tableHotkeysPreview() -> some View {
    Table(
      columns: [
        TableColumn("keys", head: "Key"),
        TableColumn("action", head: "Action", grow: 1),
      ],
      rows: [
        TableRow(
          "0",
          cells: [
            "keys": [span("alt+left", .key), span(" ", .dim), span("alt+right", .key)],
            "action": "Move by word",
          ]
        ),
        TableRow(
          "1",
          cells: [
            "keys": [span("enter", .key)],
            "action": "Send message",
          ]
        ),
      ]
    )
    .role("omp.hotkeys.table")
  }
}

// MARK: - Tree

extension DataPage {
  /// The section `tree`: an open folder with a styled leaf and a closed folder, an open
  /// empty folder, and a leaf.
  ///
  /// Keys and the described events they are the same as:
  /// - `Down`, `Up`, `Home`, `End` are `cursor` with the id of the next, the previous, the
  ///   first, the last row; a click on a row's label is the same `cursor`.
  /// - `Right` on a closed parent is `toggle` with its id as `key` and `collapsed` false;
  ///   on an open parent it is `cursor` with the id of its first child.
  /// - `Left` on an open parent is `toggle` with `collapsed` true; on a closed parent or a
  ///   leaf it is `cursor` with the id of its parent, and it is not declared at the top.
  /// - `Enter` and `Space` are `toggle` on a parent and are not declared on a leaf; a click
  ///   on a parent's chevron is the same `toggle`, which `onToggle` reports.
  ///
  /// This tree keeps its cursor itself and says nothing of it. `kinds/tree/driven` shows a
  /// program that owns the cursor: it states the row with `cursor`, and a key or a click that
  /// asks for another row is `cursor` with that row's id, which `onCursor` reports.
  private static func tree() -> Tree {
    Tree(treeItems.map(\.node))
  }

  /// The preview of `tree`: an open folder, a closed one, and a leaf. It is inert, so it
  /// draws unfocused and no key reaches it; the events of `tree` apply.
  @ViewBuilder
  private static func treePreview() -> some View {
    Tree([
      TreeNode(
        "src", id: "src", icon: .folder,
        children: [
          TreeNode("main.rs", id: "src/main.rs", icon: .fileCode),
          TreeNode(
            "pages", id: "src/pages", icon: .folder,
            children: [TreeNode("menu.rs", id: "src/pages/menu.rs", icon: .fileCode)]
          )
          .open(false),
        ]
      )
      .open(),
      TreeNode("Cargo.toml", id: "Cargo.toml", icon: .file),
    ])
    .inert()
  }

  /// The tree of thirteen rows in a frame of six: an open folder with two files and an open
  /// folder, a closed folder, another open folder, and two files. The cursor is on the first
  /// row; the tree draws the rows from the top, with the scroll mark in the last column, and a
  /// turn of the wheel moves the rows and leaves the cursor where it was.
  private static func treeBounded() -> Tree {
    Tree([
      TreeNode(
        "src", id: "src", icon: .folder,
        children: [
          TreeNode("main.rs", id: "src/main.rs", icon: .fileCode),
          TreeNode("lib.rs", id: "src/lib.rs", icon: .fileCode),
          TreeNode(
            "pages", id: "src/pages", icon: .folder,
            children: [
              TreeNode("menu.rs", id: "src/pages/menu.rs", icon: .fileCode),
              TreeNode("table.rs", id: "src/pages/table.rs", icon: .fileCode),
              TreeNode("tree.rs", id: "src/pages/tree.rs", icon: .fileCode),
            ]
          )
          .open(),
        ]
      )
      .open(),
      TreeNode(
        "tests", id: "tests", icon: .folder,
        children: [TreeNode("unit.rs", id: "tests/unit.rs", icon: .fileCode)]
      )
      .open(false),
      TreeNode(
        "docs", id: "docs", icon: .folder,
        children: [
          TreeNode("guide.md", id: "docs/guide.md", icon: .file),
          TreeNode("api.md", id: "docs/api.md", icon: .file),
        ]
      )
      .open(),
      TreeNode("Cargo.toml", id: "Cargo.toml", icon: .file),
      TreeNode("README.md", id: "README.md", icon: .file),
    ])
  }
}

extension DataPage {
  /// The `default` tree with the program owning the cursor: the first line over the tree
  /// names the row the program states and how many times the tree has asked for a row, the
  /// second the last fold.
  ///
  /// `Tab` focuses the tree. Every key or click that asks for another row changes the first
  /// line once, a key that leaves the cursor where it is changes nothing, and the bar is
  /// where the first line says. A fold that hides the cursor's row asks for the parent, then
  /// folds. `x` removes the cursor's row, and what is under it, and states the row after
  /// it, so the next frame already names a row that is there; the program never sees the
  /// tree move the bar itself.
  @MainActor
  package final class DrivenTree: Application {
    private var items = DataPage.treeItems
    private var cursor: String? = "src"
    private var asked = 0
    private var fold = "none"

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Text("cursor: \(cursor ?? "none") x\(asked)")
        Text("fold: \(fold)")
        Tree(items.map(\.node))
          .cursor(cursor)
          .onCursor {
            self.cursor = $0
            self.asked += 1
          }
          .onToggle { id, collapsed in
            self.fold = "\(id) \(collapsed ? "closed" : "open")"
            self.items = self.items.setting(id, open: !collapsed)
          }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      guard case .key(let key) = event, key.kind != .release, key.code == .character("x"),
        let cursor
      else {
        return
      }
      let shown = items.shown
      guard let place = shown.firstIndex(of: cursor) else {
        return
      }
      items = items.removing(cursor)
      let left = items.shown
      self.cursor = shown[(place + 1)...].first { left.contains($0) } ?? left.last
    }
  }

  /// An item of the example tree that the program keeps as its own model.
  struct TreeItem {
    var id: String
    var label: String
    var icon: IconName
    var isOpen = false
    var children: [Self] = []

    /// The node the tree is given for this item.
    var node: TreeNode {
      let node: TreeNode
      if label == "lib.rs" {
        node = TreeNode([span(label, .muted)], id: id, icon: icon)
      } else if children.isEmpty && icon != .folder {
        node = TreeNode(label, id: id, icon: icon)
      } else {
        node = TreeNode(label, id: id, icon: icon, children: children.map(\.node))
      }
      return icon == .folder ? node.open(isOpen) : node
    }
  }

  /// The items of the `default` tree.
  static var treeItems: [TreeItem] {
    [
      TreeItem(
        id: "src", label: "src", icon: .folder, isOpen: true,
        children: [
          TreeItem(id: "src/main.rs", label: "main.rs", icon: .fileCode),
          TreeItem(id: "src/lib.rs", label: "lib.rs", icon: .fileCode),
          TreeItem(
            id: "src/pages", label: "pages", icon: .folder, isOpen: false,
            children: [
              TreeItem(id: "src/pages/menu.rs", label: "menu.rs", icon: .fileCode)
            ]
          ),
        ]),
      TreeItem(id: "docs", label: "docs", icon: .folder, isOpen: true),
      TreeItem(id: "Cargo.toml", label: "Cargo.toml", icon: .file),
    ]
  }
}

extension [DataPage.TreeItem] {
  /// The ids of the rows the folds show, in order.
  var shown: [String] {
    flatMap { item in
      [item.id] + (item.isOpen ? item.children.shown : [])
    }
  }

  /// These items with the item `id` and what is under it taken out.
  func removing(_ id: String) -> Self {
    filter { $0.id != id }.map { item in
      var item = item
      item.children = item.children.removing(id)
      return item
    }
  }

  /// These items with the item `id` opened or closed.
  func setting(_ id: String, open: Bool) -> Self {
    map { item in
      var item = item
      if item.id == id {
        item.isOpen = open
      }
      item.children = item.children.setting(id, open: open)
      return item
    }
  }
}

// MARK: - Tree tone

extension DataPage {
  /// The section `tree` with a tone on each row: a leaf for each tone, its icon in the
  /// tone's colour, then a leaf with a tone and no icon, whose label takes the colour. It
  /// is inert, so it draws unfocused and no key reaches it; the events of `tree` apply.
  @ViewBuilder
  private static func treeTone() -> some View {
    Tree([
      TreeNode("untoned", id: "untoned", icon: .rocket),
      TreeNode("success", id: "success", icon: .rocket, tone: .success),
      TreeNode("warning", id: "warning", icon: .warn, tone: .warning),
      TreeNode("error", id: "error", icon: .xCircle, tone: .error),
      TreeNode("info", id: "info", icon: .info, tone: .info),
      TreeNode("pending", id: "pending", icon: .clock, tone: .pending),
      TreeNode("muted", id: "muted", icon: .pause, tone: .muted),
      TreeNode("neutral", id: "neutral", icon: .tag, tone: .neutral),
      TreeNode("accent", id: "accent", icon: .bolt, tone: .accent),
      TreeNode("user", id: "user", icon: .user, tone: .user),
      TreeNode("no icon", id: "no-icon", tone: .error),
    ])
    .inert()
  }
}

// MARK: - Json

extension DataPage {
  /// The `harbours.json` Noor's first program draws: five harbours, the fourth of them
  /// without a lamp.
  fileprivate static let harbours = """
    {"harbours": [
      {"name": "Gull Quay", "weather": "cloudy", "lamp": {"colour": "green"}, "tide": 3.1,
       "boats": ["Marigold", "Tern", "Old Bess"]},
      {"name": "Old Mole", "weather": "clear", "lamp": {"colour": "red"}, "tide": 2.4,
       "boats": ["Kittiwake"]},
      {"name": "Fennick", "weather": "rain", "lamp": {"colour": "white"}, "tide": 0.9,
       "boats": []},
      {"name": "Skerry Point", "weather": "clear", "lamp": null, "tide": 1.7,
       "boats": ["Petrel", "Fulmar"]},
      {"name": "Tarn Landing", "weather": "cloudy", "lamp": {"colour": "amber"}, "tide": 2.0,
       "boats": ["Heron"]}
    ]}
    """

  /// The harbours, their list unfolded and each of them folded.
  private static func json() -> JSON {
    JSON(text: harbours, open: 1)
  }

  /// An exercise with every entry folded, a list among them.
  private static func jsonFolded() -> JSON {
    JSON(
      text: """
        {"exercise": "Harbour Lights",
         "harbours": [{"tide": 3.1}, {"tide": 2.4}, {"tide": 0.9}, {"tide": 1.7}, {"tide": 2.0}],
         "due": "2026-11-20"}
        """)
  }

  /// Two strings longer than a narrow row, the second with line breaks.
  private static func jsonText() -> JSON {
    JSON(
      text: #"""
        {"exercise": "Harbour Lights",
         "brief": "One harbour has no lamp. Your program should still draw it.",
         "printed": "Reading harbours.json: 5 harbours\n✓ Gull Quay\n✗ Skerry Point"}
        """#)
  }

  /// An object without keys.
  private static func jsonEmpty() -> JSON {
    JSON(text: "{}")
  }

  /// The start of a reply about a harbour, with more of it coming.
  private static func jsonPartial() -> JSON {
    JSON(
      text: """
        {
          "name": "Skerry Point",
          "tide": 1.8,
          "lamp": {"colour": "gre
        """
    )
    .partial()
  }

  /// A harbour with a comma missing after its tide.
  private static func jsonInvalid() -> JSON {
    JSON(
      text: """
        {
          "name": "Skerry Point",
          "tide": 1.8
          "lamp": null
        }
        """)
  }
}

/// The `json` programs that keys and the pointer drive.
extension DataPage {
  /// The harbours in eight lines, so that the keys and the wheel move, scroll, fold and
  /// unfold them.
  package final class DrivenJSON: Application {
    package var body: some View {
      JSON(text: DataPage.harbours, open: 1)
        .frame(maxHeight: .lines(8))
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// The harbours in five lines over a second value, so that focus can leave them.
  package final class PairedJSON: Application {
    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        JSON(text: DataPage.harbours, open: 1)
          .frame(maxHeight: .lines(5))
        JSON(text: "{}")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - Badge and kbd

extension DataPage {
  /// The section `badge`: one badge untoned and one in each tone.
  @ViewBuilder
  private static func badge() -> some View {
    Row(spacing: .sm) {
      Badge("untoned")
      Badge("neutral").tone(.neutral)
      Badge("accent").tone(.accent)
      Badge("info").tone(.info)
      Badge("passed").tone(.success)
      Badge("warning").tone(.warning)
      Badge("failed").tone(.error)
      Badge("pending").tone(.pending)
      Badge("muted").tone(.muted)
      Badge("user").tone(.user)
    }
    .wrap()
  }

  /// The preview `badges-and-elapsed`, the badges of its row: one in the success tone and one
  /// untoned.
  @ViewBuilder
  private static func badgesPreview() -> some View {
    Row(spacing: .sm) {
      Badge("passed").tone(.success)
      Badge("untoned")
    }
  }

  /// The section `kbd`: a combination with its label, then the modifier, named, and letter
  /// keys, and a combination with an accessible name.
  @ViewBuilder
  private static func kbd() -> some View {
    Row(alignment: .center, spacing: .sm) {
      Kbd("cmd", "shift", "p")
      TesseraWidgets.Text(span("quick switcher", .muted))
    }
    Kbd([
      "ctrl", "control", "alt", "option", "opt", "shift",
      "cmd", "command", "meta", "super", "win",
    ])
    Kbd([
      "enter", "return", "esc", "escape", "tab", "backspace", "delete", "del", "space",
      "up", "down", "left", "right", "pageup", "pagedown", "home", "end",
    ])
    Kbd(["o", "/", "f1", "f5", "f24", "fn", "\u{2318}"])
    Kbd("ctrl", "o").accessibilityLabel("Control O")
  }
}

// MARK: - Icon

extension DataPage {
  private static let glyphs: [IconName] = [
    .app(.btop), .app(.bun), .app(.claude), .app(.codex), .app(.deno), .app(.docker),
    .app(.go), .app(.hammer), .app(.helix), .app(.hermes), .app(.htop), .app(.java),
    .app(.node), .app(.omp), .app(.python), .app(.ruby), .app(.rust), .app(.vim),
    .logo, .tern, .piMark, .arrowUp, .arrowDown, .arrowLeft, .arrowRight, .back,
    .forward, .chev, .chevR, .chevUp, .cornerDownRight, .expand, .shrink, .minimize,
    .fit, .zoomIn, .zoomOut, .more, .grip, .compass, .check, .x, .xCircle, .warn,
    .info, .help, .bell, .shield, .shieldAlert, .slash, .slashCircle, .lock, .key,
    .keyRound, .plus, .minus, .clock, .timer, .doc, .file, .fileCode, .fileImage,
    .filePdf, .filePlus, .files, .folder, .folderGo, .folderMinus, .folderOpen,
    .folderPlus, .markdown, .note, .clipboard, .save, .inbox, .image, .newspaper,
    .trash, .branch, .commit, .merge, .rebase, .pull, .push, .fetch, .stash, .cherry,
    .diff, .unified, .split, .splitDown, .revert, .history, .play, .pause, .stop,
    .rewind, .fastForward, .frameNext, .framePrev, .repeat, .redo, .undo, .run, .reel,
    .mic, .wave, .vibrate, .power, .send, .share, .open, .download, .copy, .scissors,
    .bold, .italic, .underline, .type, .alignLeft, .alignCenter, .alignRight,
    .alignJustify, .pen, .eraser, .wand, .cursor, .selection, .pathInsert, .prompt,
    .vector, .blur, .ink, .palette, .columns, .grid, .sidebar, .tabsH, .tabsV, .dockUp,
    .dockDown, .dockLeft, .dockRight, .pip, .pipTl, .pipTr, .pipBl, .pipExit, .layers,
    .stack, .kanban, .canvas, .diagram, .flow, .peek, .tree, .box, .eye, .eyeOff,
    .terminal, .code, .braces, .binary, .bug, .cpu, .database, .server, .laptop,
    .monitor, .gauge, .activity, .chart, .plug, .puzzle, .wrench, .gear, .sliders,
    .stethoscope, .hash, .tag, .link, .globe, .broadcast, .search, .funnel, .funnelX,
    .sortX, .swap, .list, .listChecks, .pin, .keyboard, .user, .users, .message,
    .brain, .sparkle, .lightbulb, .bolt, .flame, .rocket, .moon, .sun, .cart,
    .footprints, .scale, .logIn, .logOut,
  ]

  /// The section `icon glyphs`: every listed glyph, the apps' icons and the brand marks
  /// among them.
  @ViewBuilder
  private static func iconGlyphs() -> some View {
    Row(spacing: .sm) {
      ForEach(glyphs, id: \.self) { Icon($0) }
    }
    .wrap()
  }
}

// MARK: - Avatar and avatars

extension DataPage {
  /// The section `avatar sizes`: circles and squares at each size.
  @ViewBuilder
  private static func avatarSizes() -> some View {
    Row(alignment: .center, spacing: .sm) {
      Avatar("Ada", seed: "ada@example.com").size(.xs)
      Avatar("Ada", seed: "ada@example.com").size(.sm)
      Avatar("Ada", seed: "ada@example.com").size(.md)
      Avatar("Ada", seed: "ada@example.com").size(.lg)
    }
    Row(alignment: .center, spacing: .sm) {
      square("ci", seed: "vale/ci", size: .xs)
      square("ci", seed: "vale/ci", size: .sm)
      square("ci", seed: "vale/ci", size: .md)
      square("ci", seed: "vale/ci", size: .lg)
    }
  }

  private static func square(_ text: String, seed: String, size: AvatarSize) -> some View
  {
    Avatar(text, seed: seed).square().size(size).help(seed)
  }

  /// The section `avatar status`: a status dot in each tone on a circle, and on squares.
  @ViewBuilder
  private static func avatarStatus() -> some View {
    Row(alignment: .center, spacing: .sm) {
      Avatar("Grace", seed: "grace").status(.neutral)
      Avatar("Grace", seed: "grace").status(.accent)
      Avatar("Grace", seed: "grace").status(.info)
      Avatar("Grace", seed: "grace").status(.success)
      Avatar("Grace", seed: "grace").status(.warning)
      Avatar("Grace", seed: "grace").status(.error)
      Avatar("Grace", seed: "grace").status(.pending)
      Avatar("Grace", seed: "grace").status(.muted)
      Avatar("Grace", seed: "grace").status(.user)
    }
    Row(alignment: .center, spacing: .sm) {
      Avatar("ci", seed: "vale/ci").square().status(.success).help("CI bot")
      Avatar("k8", seed: "vale/k8").square().status(.error).size(.lg)
    }
  }

  /// The preview of `avatar`: circles at each size, squares, status dots, a blank avatar, a
  /// provider's logo, and a labelled stack that counts who it leaves out.
  @ViewBuilder
  private static func avatarPreview() -> some View {
    Row(alignment: .center, spacing: .md) {
      Avatar("Ivy Moe", seed: "ivy@example.com").size(.xs)
      Avatar("Ivy Moe", seed: "ivy@example.com").size(.sm)
      Avatar("Ivy Moe", seed: "ivy@example.com").size(.md)
      Avatar("Ivy Moe", seed: "ivy@example.com").size(.lg)
    }
    Row(alignment: .center, spacing: .md) {
      Avatar("ci", seed: "vale/ci").square().status(.success)
      Avatar("k8", seed: "vale/k8").square().size(.lg)
      Avatar("main", icon: .branch).square()
    }
    Row(alignment: .center, spacing: .md) {
      Avatar("Grace", seed: "grace").status(.success)
      Avatar("Grace", seed: "grace").status(.warning)
      Avatar("Grace", seed: "grace").status(.error)
      Avatar("Grace", seed: "grace").status(.pending)
      Avatar("Grace", seed: "grace").status(.info)
      Avatar("Grace", seed: "grace").status(.muted)
    }
    Row(alignment: .center, spacing: .md) {
      Avatar()
      Avatar(icon: .provider("anthropic")).size(.lg).help("Anthropic")
    }
    Avatars(
      [
        AvatarsItem("Ada", seed: "ada@example.com"),
        AvatarsItem("Grace"),
        AvatarsItem("Linus"),
        AvatarsItem("Eve"),
        AvatarsItem("Ben"),
        AvatarsItem("Noor"),
        AvatarsItem("Dan"),
      ],
      max: 4,
      label: "7 approvers"
    )
  }

  /// The section `avatars`: stacks of people with an overflow chip, of providers' logos, of
  /// squares, and of pictures.
  @ViewBuilder
  private static func avatars() -> some View {
    Avatars(
      [
        AvatarsItem("Ada", seed: "ada@example.com", status: .success),
        AvatarsItem("Grace", seed: "grace@example.com"),
        AvatarsItem("Linus"),
        AvatarsItem("Eve"),
        AvatarsItem("Ben"),
      ],
      max: 4,
      size: .md,
      label: "5 reviewers"
    )
    Avatars(
      [
        AvatarsItem(icon: .provider("anthropic"), help: "Anthropic"),
        AvatarsItem(icon: .provider("openai"), help: "OpenAI"),
        AvatarsItem(icon: .provider("llama.cpp"), help: "llama.cpp"),
      ],
      size: .lg
    )
    Avatars(
      [
        AvatarsItem("infra", seed: "vale/infra", square: true, help: "vale/infra"),
        AvatarsItem("web", seed: "vale/web", square: true, help: "vale/web"),
        AvatarsItem("api", seed: "vale/api", square: true, help: "vale/api"),
        AvatarsItem("ops", seed: "vale/ops", square: true, help: "vale/ops"),
        AvatarsItem("ml", seed: "vale/ml", square: true, help: "vale/ml"),
      ],
      max: 3,
      size: .sm,
      label: "vale/infra - 5 repos"
    )
    Avatars(
      [
        AvatarsItem("Ada", blob: "face"),
        AvatarsItem("Eve"),
        AvatarsItem("Ben"),
        AvatarsItem("Noor"),
      ],
      max: 2,
      size: .xs,
      label: "9 watching"
    )
  }
}

// MARK: - Image

extension DataPage {
  /// The harbour, `#` for its teal lines and `~` for the water, at half its pixels.
  private static let harbourArt = [
    "................................",
    "....###.........................",
    "....#.#..................#......",
    "....###..................##.....",
    "....###......#...........###....",
    "....###.....###....#.....####...",
    "....###....#####..###....#####..",
    "...#####...#.#.#.#####...#......",
    "...#####...#####.#.#.#...#......",
    "...#####...#.#.#.#####..#######.",
    "#######################..#####..",
    "#######################.........",
    "#######################.........",
    "................................",
    ".~~..~~~..~~..~~~..~~..~~~..~~..",
    "...~~...~~...~~...~~...~~...~~..",
  ]

  /// The pictures the program has decoded: the harbour, 64 by 32 pixels.
  static var harbourPictures: [String: Picture] {
    var rgba: [UInt8] = []
    for line in harbourArt {
      let row = line.flatMap { pixel -> [UInt8] in
        let color: [UInt8] =
          switch pixel {
          case "#": [20, 140, 160, 255]
          case "~": [70, 100, 190, 255]
          default: [0, 0, 0, 0]
          }
        return color + color
      }
      rgba += row + row
    }
    return Picture(width: 64, height: 32, rgba: rgba).map { ["harbour": $0] } ?? [:]
  }

  /// The harbour at most eight rows high.
  private static func harbour() -> some View {
    Image(blob: "harbour", alt: "Gull Quay at high tide")
      .naturalSize(width: 64, height: 32)
      .frame(maxHeight: 8)
  }

  /// A picture that was never handed over, in the box the harbour would take.
  private static func boxedImage() -> some View {
    Image(
      blob: "not-sent",
      alt: "Gull Quay at high tide, with the lamp lit and one boat tied up"
    )
    .naturalSize(width: 64, height: 32)
    .frame(maxHeight: 8)
  }

  /// The harbour with a badge over it.
  private static func commentedHarbour() -> some View {
    Image(blob: "harbour", alt: "Gull Quay at high tide") { Badge("1 comment") }
      .naturalSize(width: 64, height: 32)
      .frame(maxHeight: 8)
  }

  /// Two harbours side by side, at most four rows high.
  private static func smallHarbours() -> some View {
    Row(spacing: .sm) {
      ForEach(Array(1...2), id: \.self) { _ in
        Image(blob: "harbour", alt: "Gull Quay at high tide")
          .naturalSize(width: 64, height: 32)
          .frame(maxHeight: 4)
      }
    }
  }

  /// A picture of no known size that was never handed over, in a column of text.
  private static func unsizedImage() -> some View {
    Col(alignment: .start) {
      Image(blob: "not-sent", alt: "Gull Quay at high tide")
    }
  }

  /// The section `image`: the harbour in the program's pixels, the same with a child over
  /// it and narrowed by a height limit, and boxes for pictures it has no pixels for.
  private static func image() -> some View {
    Col(spacing: .sm) {
      Image(blob: "harbour", alt: "Gull Quay at high tide")
        .help("Gull Quay at high tide")
        .frame(maxHeight: .lines(8))
      Image(blob: "harbour", alt: "Harbour Lights cover") { Badge("1 comment") }
        .frame(maxHeight: .lines(4))
      Image(blob: "proof", alt: "Proof of the back cover, with the blurb under the lamp")
        .naturalSize(width: 64, height: 16)
      Image(blob: "spine").path("proofs/spine.png")
    }
  }
}

// MARK: - Carousel

extension DataPage {
  /// The section `carousel`: a peeking one over pictures and text, a looping one with
  /// arrows, and a strip.
  @ViewBuilder
  private static func carousel() -> some View {
    Col(spacing: .sm) {
      Carousel(index: 1) {
        Image(blob: "photo", alt: "Mountain").help("screenshot-1.png")
        Image(blob: "chart", alt: "Chart").help("screenshot-2.png")
        releaseNotes()
      }
      .slideHeight(.pixels(200))
      .onChange { _ in }
      .help("Screenshots")
      .inert()
      .carouselStyle(.peek)
      Carousel(index: 2) {
        Image(blob: "photo", alt: "Mountain").help("frame-1.png")
        Image(blob: "chart", alt: "Chart").help("frame-2.png")
        releaseNotes()
      }
      .loop()
      .slideHeight(.lines(10))
      .onChange { _ in }
      .inert()
      .carouselStyle(.arrows)
      Carousel {
        Image(blob: "photo", alt: "Mountain").help("frame-1.png")
        releaseNotes()
      }
      .loop(false)
      .slideHeight(.characters(40))
      .onChange { _ in }
      .inert()
      .carouselStyle(.strip)
    }
  }

  /// The preview of `carousel`: three slides of text in each look.
  @ViewBuilder
  private static func carouselPreview() -> some View {
    carouselLooks { $0.inert() }
  }

  /// The preview with its carousels live: the first has focus, and Tab goes to the next.
  @ViewBuilder
  private static func carouselFocused() -> some View {
    carouselLooks { $0 }
  }

  /// Three slides of text in each look, on the second, each as `drawn` shows it.
  @ViewBuilder
  private static func carouselLooks<Drawn: View>(
    _ drawn: @escaping (AnyView) -> Drawn
  ) -> some View {
    Col(spacing: .sm) {
      ForEach(Array([CarouselStyle.peek, .arrows, .strip].enumerated()), id: \.offset) {
        drawn(AnyView(numberedCarousel($0.element, index: 1)))
      }
    }
  }

  /// Three slides of text in the look `style`, showing the one at `index`.
  private static func numberedCarousel(
    _ style: CarouselStyle, index: Int, loop: Bool = false
  ) -> some View {
    Carousel(index: index) {
      ForEach(Array(1...3), id: \.self) { number in
        slide("Slide \(number)", "Some release notes.")
      }
    }
    .loop(loop)
    .slideHeight(.pixels(120))
    .onChange { _ in }
    .carouselStyle(style)
  }

  /// A short slide beside a tall one, showing the one at `index`.
  private static func unevenCarousel(index: Int) -> some View {
    Carousel(index: index) {
      slide(nil, "All checks passed.").help("Summary")
      slide(
        "Migration guide", "• rename the old keys", "• run the check",
        "• restart the workers", "• clear the cache"
      )
      .help("Migration guide")
    }
    .slideHeight(.pixels(120))
    .onChange { _ in }
  }

  /// Forty pictures, on the seventeenth, in the look `style`.
  private static func manyCarousel(_ style: CarouselStyle) -> some View {
    Carousel(index: 16) {
      ForEach(Array(1...40), id: \.self) { number in
        Image(blob: "frame-\(number)", alt: "Frame \(number)")
      }
    }
    .slideHeight(.lines(5))
    .onChange { _ in }
    .carouselStyle(style)
  }

  /// Three slides of release notes in each look, on the second, for a narrow surface.
  @ViewBuilder
  private static func narrowCarousels() -> some View {
    Col(spacing: .sm) {
      ForEach(Array([CarouselStyle.peek, .arrows, .strip].enumerated()), id: \.offset) {
        Carousel(index: 1) {
          ForEach(Array(1...3), id: \.self) { _ in
            releaseNotes().help("Release notes")
          }
        }
        .slideHeight(.lines(6))
        .onChange { _ in }
        .inert()
        .carouselStyle($0.element)
      }
    }
  }

  /// A slide of text: `heading` over a blank row and `lines`, or `lines` alone.
  private static func slide(_ heading: String?, _ lines: String...) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if let heading {
        Text(heading).bold().underline()
        Text("")
      }
      ForEach(lines, id: \.self) { Text($0) }
    }
  }

  private static func releaseNotes() -> some View {
    slide("Release notes", "• faster sync")
  }
}

// MARK: - Carousel, driven

extension DataPage {
  /// A carousel of each look over the same three slides, and under them the slides they
  /// have moved to, in order.
  @MainActor
  package final class DrivenCarousel: Application {
    private var moves: [String] = []

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        carousel(.peek, "peek")
        carousel(.arrows, "arrows")
        carousel(.strip, "strip")
        Text("moves: \(moves.joined(separator: " "))")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func carousel(_ style: CarouselStyle, _ name: String) -> some View {
      Carousel {
        ForEach(Array(1...4), id: \.self) { number in
          Text("Slide \(number)").bold().underline()
        }
      }
      .slideHeight(.lines(4))
      .onChange { self.moves.append("\(name)=\($0 + 1)") }
      .carouselStyle(style)
    }
  }
}

// MARK: - Attachment

extension DataPage {
  /// One chip of each kind of row: at rest, sent, under way and failed.
  @ViewBuilder
  private static func attachmentAnatomy() -> some View {
    Attachment("draw.py", size: 1_200)
    Attachment("report.md").state(.done).meta("Checked").link("https://example.com")
    Attachment("harbour.png").state(.uploading).progress(0.62).removable()
    Attachment("harbours.csv").state(.error).error("The file is over 10 MB").removable()
  }

  /// Files under way: a known part, an unknown one, and one being processed.
  @ViewBuilder
  private static func attachmentBusy() -> some View {
    Attachment("harbour.png").state(.uploading).progress(0.62).removable()
    Attachment("gull-quay.png").state(.uploading).removable()
    Attachment("report.md").state(.processing).meta("Checking the spelling")
  }

  /// The section `attachment chips`: a chip at rest with an action, with a thumbnail, and in
  /// each state.
  @ViewBuilder
  private static func attachmentChips() -> some View {
    Attachment("harbour-map.pdf", size: 2_400_000)
      .path("/tmp/harbour-map.pdf")
      .actions([IconAct("download", icon: .download, help: "Download")])
    Attachment("gull-quay.png", size: 183_000, mime: "image/png")
      .blob("harbour")
      .meta("Low tide")
    Attachment("tide-times.csv", size: 4_200)
      .state(.uploading)
      .progress(0.62)
      .removable()
    Attachment("lamp-log", size: 88_000)
      .fileExtension("json")
      .state(.processing)
    Attachment("proofs.zip")
      .state(.error)
      .error("Upload halted: the laptop went to sleep")
      .removable()
      .actions([IconAct("open", icon: .open, help: "Open")])
    Attachment("notes.md", size: 1_500, mime: "text/markdown")
      .state(.done)
      .link("https://example.com/notes")
    Attachment("foghorn", size: 3_100_000, mime: "audio/mpeg")
      .fileExtension("mp3")
  }

  /// Two files that failed, one with a reason longer than a narrow row.
  @ViewBuilder
  private static func attachmentFailed() -> some View {
    Attachment("harbours.csv").state(.error).error("The file is over 10 MB").removable()
    Attachment("draw.py")
      .state(.error)
      .error("The connection was lost before the last part arrived")
      .removable()
  }

  /// A name too long for its row, as a chip and as a pill.
  @ViewBuilder
  private static func attachmentLongName() -> some View {
    let name = "harbour_lights_marking_notes_spring_term_group_b.pdf"
    Attachment(name, size: 212_000)
    Attachment(name).removable().attachmentStyle(.pill)
  }

  /// Chips and pills in one list: at rest, sent, under way and failed.
  @ViewBuilder
  private static func attachmentMixed() -> some View {
    Attachment("draw.py", size: 1_200)
    Attachment("report.md").state(.done).meta("Checked").link("https://example.com")
    Attachment("harbour.png").state(.uploading).progress(0.62).removable()
    Attachment("harbours.csv").state(.error).error("The file is over 10 MB").removable()
    Attachment("report.md").removable().attachmentStyle(.pill)
    Attachment("harbours.csv").state(.error).error("The file is over 10 MB").removable()
      .attachmentStyle(.pill)
  }

  /// A tray of tiles that wraps: a picture, a failed file and one more.
  private static func attachmentNarrowTiles() -> some View {
    Row(alignment: .start, spacing: .lg) {
      Attachment("harbour.png").blob("harbour").removable()
      Attachment("notes.pdf").state(.error).error("The file is over 10 MB").removable()
      Attachment("draw.py")
    }
    .wrap()
    .attachmentStyle(.tile)
  }

  /// A tray of pills: at rest, under way and failed.
  private static func attachmentPills() -> some View {
    Row(alignment: .start, spacing: .xs) {
      Attachment("draw.py").removable()
      Attachment("report.md").removable()
      Attachment("harbour.png").state(.uploading).removable()
      Attachment("harbours.csv").state(.error).error("The file is over 10 MB").removable()
    }
    .wrap()
    .attachmentStyle(.pill)
  }

  /// Two tiles without a picture: one under way and one failed.
  private static func attachmentTileStates() -> some View {
    Row(alignment: .start, spacing: .lg) {
      Attachment("harbours.csv").state(.uploading).progress(0.62).removable()
      Attachment("notes.pdf").state(.error).error("The file is over 10 MB").removable()
    }
    .attachmentStyle(.tile)
  }

  /// A tray of tiles: a picture, an upload, a failed file and one being processed.
  private static func attachmentTiles() -> some View {
    Row(alignment: .start, spacing: .lg) {
      Attachment("harbour.png").blob("harbour").removable()
      Attachment("harbours.csv").state(.uploading).progress(0.62).removable()
      Attachment("notes.pdf").state(.error).error("The file is over 10 MB").removable()
      Attachment("report.md").state(.processing).meta("Checking the spelling")
        .removable()
    }
    .wrap()
    .attachmentStyle(.tile)
  }

  /// The preview of `attachment`: chips at rest, with a thumbnail, a meta line and actions,
  /// uploading with and without a progress, processing, done and failed; tiles and pills at
  /// rest and in each state.
  @ViewBuilder
  private static func attachmentPreview() -> some View {
    Attachment("harbour-map.pdf", size: 2_400_000)
      .actions([IconAct("download", icon: .download, help: "Download")])
    Attachment("screenshot.png", size: 183_000, mime: "image/png")
      .blob("harbour")
      .removable()
    Attachment("contract.pdf", size: 88_000).meta("Signed, 3 pages")
    Attachment("notes.txt", size: 1_200)
      .removable()
      .actions([IconAct("open", icon: .open, help: "Open"), IconAct("copy", icon: .copy)])
    Attachment("tide-times.csv").state(.uploading).progress(0.62).removable()
    Attachment("sketches.zip").state(.uploading).removable()
    Attachment("events.json").state(.processing).progress(0.35)
    Attachment("launch-notes.md", size: 9_400).state(.done)
    Attachment("proofs.zip")
      .state(.error)
      .error("Upload halted: the laptop went to sleep")
      .removable()
    Row(alignment: .start, spacing: .lg) {
      Attachment("tides.csv", size: 4_200)
      Attachment("Harbour-Lights-launch-final-v3.key")
      Attachment("spec.pdf").state(.error).removable()
    }
    .wrap()
    .attachmentStyle(.tile)
    Row(alignment: .start, spacing: .lg) {
      Attachment("harbour.png", mime: "image/png").blob("harbour").removable()
      Attachment("sketches.zip").state(.uploading).progress(0.4)
      Attachment("proofs.zip").state(.uploading)
      Attachment("frame.png", mime: "image/png").blob("harbour").state(.processing)
      Attachment("draw.py").state(.done)
    }
    .wrap()
    .attachmentStyle(.tile)
    Row(alignment: .start, spacing: .xs) {
      Attachment("report.pdf").removable()
      Attachment("harbour-lights/proofs/back-cover-with-the-blurb.pdf")
      Attachment("foghorn.mov").state(.uploading)
    }
    .wrap()
    .attachmentStyle(.pill)
    Row(alignment: .start, spacing: .xs) {
      Attachment("foghorn.mov").state(.uploading).progress(0.7).removable()
      Attachment("walkthrough.mp4").state(.processing)
      Attachment("proofs.zip").state(.error).removable()
    }
    .wrap()
    .attachmentStyle(.pill)
  }
}

// MARK: - Attachment, driven

extension DataPage {
  /// Two files listed as chips, a tile and a pill, and under them every act they have
  /// sent. The act `Preview` of the picture's chip, or `p`, opens the picture over the
  /// page; `Close`, Escape and a press outside it shut it.
  @MainActor
  package final class DrivenAttachments: Application {
    private var acts: [String] = []
    private var isPreviewing = false

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Attachment("harbour.png", size: 212_000)
          .blob("harbour")
          .actions([IconAct("preview", icon: .open, help: "Preview")])
          .removable()
          .onAction { self.take("harbour", $0) }
        Attachment("harbours.csv")
          .state(.error)
          .error("The file is over 10 MB")
          .removable()
          .onAction { self.take("harbours", $0) }
        Attachment("harbour.png")
          .blob("harbour")
          .removable()
          .onAction { self.take("tile", $0) }
          .attachmentStyle(.tile)
        Attachment("draw.py")
          .removable()
          .onAction { self.take("pill", $0) }
          .attachmentStyle(.pill)
        Text("acts: \(acts.joined(separator: " "))")
        if isPreviewing {
          preview
        }
      }
      .keyBinding("p", label: "preview") { self.isPreviewing = true }
      .pictures(DataPage.harbourPictures)
    }

    private var preview: some View {
      Overlay("harbour.png") {
        Image(blob: "harbour", alt: "Gull Quay at high tide").frame(maxHeight: 8)
      } end: {
        EmptyView()
      } foot: {
        Button("Close") { self.isPreviewing = false }
          .keyboardShortcut("esc")
          .buttonStyle(.plain)
      }
      .modal()
      .onClose { self.isPreviewing = false }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func take(_ name: String, _ act: Act) {
      acts.append("\(name)=\(act.name)")
      if act.name == "preview" {
        isPreviewing = true
      }
    }
  }
}
