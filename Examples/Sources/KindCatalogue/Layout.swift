import Tessera
@_spi(Kinds) import TesseraWidgets

// The Layout page's states, with the sample data of the reference's `layout` elements module
// and the Layout previews of its preview catalogue.

extension LayoutPage {
  /// The states of the Layout page's kinds.
  public static var states: [KindState] {
    [
      KindState("col", "default") { colAndRow() },
      KindState("col", "preview") { colPreview() },

      KindState("row", "flex-sizing") { flexSizing() },
      KindState("row", "preview") { rowPreview() },

      KindState("card", "default", contentCharacters: "·") { card() },
      KindState("card", "status") { cardStatus() },
      KindState("card", "tones") { cardTones() },
      KindState("card", "fold") { cardFold() },
      KindState("card", "preview") { cardPreview(selected: false) },
      KindState("card", "preview-selected") { cardPreview(selected: true) },

      KindState("section", "default") { section() },
      KindState("section", "preview", contentCharacters: "…") { sectionPreview() },

      KindState("split", "default", rows: 29) { split() },
      KindState("split", "drag") { splitDrag(sizes: [0.36, 0.64], active: nil) },
      KindState("split", "drag-step-1") { splitDrag(sizes: [0.3, 0.7], active: 0) },
      KindState("split", "preview") { splitPreview() },

      KindState("scroll", "default") { scroll() },
      KindState("scroll", "stick") { scrollStick(buildLog) },
      KindState("scroll", "stick-step-1") { scrollStick(buildLog + ["deploy: start"]) },
      KindState("scroll", "preview") { scrollPreview() },

      KindState("empty", "default", rows: 18, contentCharacters: "“”") { empty() },
      KindState("empty", "drop", rows: 10) {
        emptyDrop(text: "Drop a .toml file here, or", over: false)
      },
      KindState("empty", "drop-step-1", rows: 8) {
        emptyDrop(text: "Let go to import", over: true)
      },
      KindState("empty", "blank-pane", rows: 12) { blankPane() },
      KindState("empty", "preview", rows: 27, contentCharacters: "“”") { emptyPreview() },

      KindState("rule", "default", contentCharacters: "·→") { rule() },

      KindState("spacer", "default") { spacer() },
      KindState("spacer", "preview") { spacerPreview() },
    ]
  }

  /// The Layout states the kinds cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap("card", "preview-chips", lacks: "the props `kind` and `expansion`")
    ]
  }
}

// MARK: - Column and row

extension LayoutPage {
  /// The section `col and row`: every gap, both alignments, justification, and wrapping.
  /// Its justified columns show no spread: neither is given a height, so each takes its
  /// content's.
  @ViewBuilder
  private static func colAndRow() -> some View {
    VStack(spacing: .md) {
      HStack(alignment: .top, spacing: .lg) {
        VStack(spacing: .none) {
          Text("none")
          Text("another line")
        }
        VStack(spacing: .xs) {
          Text("xs")
          Text("another line")
        }
        VStack(spacing: .sm) {
          Text("sm")
          Text("another line")
        }
        VStack(spacing: .md) {
          Text("md")
          Text("another line")
        }
        VStack(spacing: .lg) {
          Text("lg")
          Text("another line")
        }
      }
      VStack(spacing: .sm) {
        rowAligned(.top, "start")
        rowAligned(.center, "center")
        rowAligned(.bottom, "end")
        rowAligned(.top, "baseline").alignedToBaseline()
        rowAligned(.top, "stretch").stretchingChildren()
      }
      HStack(spacing: .sm) {
        Text("justify between: left")
        Text("right")
      }.justify(.between)
      HStack(spacing: .sm) {
        Text("justify end: left")
        Text("right")
      }.justify(.end)
      HStack(spacing: .sm) {
        Text("justify start")
        Text("next")
      }
      // The row stands the column, as wide as its longer line, at the end of the width.
      HStack {
        VStack(alignment: .trailing, spacing: .xs) {
          Text("col align end, justify between")
          Text("another line")
        }
        .justify(.between)
      }
      .justify(.end)
      HStack(spacing: .none) {
        HStack(spacing: .none) {
          Text("row gap none")
          Text("second")
        }
        HStack(spacing: .xs) {
          Text("row gap xs")
          Text("second")
        }
      }
      HStack(alignment: .top, spacing: .lg) {
        VStack(alignment: .leading, spacing: .xs) {
          Text("col align start")
          Text("wide")
        }
        VStack(alignment: .center, spacing: .xs) {
          Text("col align center")
          Text("wide")
        }
        VStack(alignment: .trailing, spacing: .xs) {
          Text("col align end")
          Text("wide")
        }
        VStack(spacing: .xs) {
          Text("col align baseline")
          Text("wide")
        }
        .alignedToBaseline()
        VStack(spacing: .xs) {
          Text("col stretch, justify end")
          Text("wide")
        }
        .stretchingChildren()
        .justify(.end)
      }
      HStack(spacing: .sm) {
        Text("one")
        Text("two")
        Text("three")
        Text("four")
        Text("five")
        Text("six")
      }
      .wrap()
    }
  }

  private static func rowAligned(_ alignment: VerticalAlignment, _ label: String)
    -> HStack<some View>
  {
    HStack(alignment: alignment, spacing: .md) {
      Text(label)
      VStack(spacing: .none) {
        Text("main.rs")
        Text("lib.rs")
      }
      Text("2 files")
    }
  }

  /// The section `flex sizing`: a row that grows, shrinks and pushes, one of bases, one of
  /// least sizes, one of greatest sizes, and a hidden line that takes no room before its
  /// sibling.
  @ViewBuilder
  private static func flexSizing() -> some View {
    VStack(spacing: .md) {
      HStack(spacing: .sm) {
        Text("grow 1, shrink 0").grow(1).shrink(0)
        Text("shrink 1").shrink(1)
        HStack {}.grow(1)
        Text("pushed to the far end")
      }
      HStack(spacing: .sm) {
        Text("basis 0.5").basis(.fraction(0.5))
        Text("basis content").basis(.content)
        Text("basis 0.25").basis(.fraction(0.25))
      }
      HStack(spacing: .sm) {
        Text("min w 40ch").frame(minWidth: .characters(40))
        Text("min h 10lines").frame(minHeight: .lines(10))
        Text("min w 0.25").frame(minWidth: .fraction(0.25))
      }
      HStack(alignment: .top, spacing: .sm) {
        Text("max w 20ch, long text").frame(maxWidth: .characters(20))
        VStack(spacing: .none) {
          Text("clipped line one")
          Text("clipped line two")
          Text("clipped line three")
          Text("clipped line four")
          Text("clipped line five")
        }
        .frame(maxHeight: .lines(3))
        Text("max w 0.5").frame(maxWidth: .fraction(0.5))
      }
      Text("hidden: not laid out").hidden()
      Text("the sibling after a hidden node")
    }
  }

  /// The preview `col`: stretched children, a centered column between two spacers, which
  /// center it in the full width, and a hidden one that takes no room.
  @ViewBuilder
  private static func colPreview() -> some View {
    VStack(spacing: .md) {
      Text("Rows here take the column's full width,")
      Text("10 points apart with gap md.")
      HStack {
        Spacer()
        VStack(alignment: .center, spacing: .xs) {
          Text("A centered column")
          Text("2 points apart")
        }
        Spacer()
      }
      VStack {}.hidden()
    }
  }

  /// The preview `row`: a row pushed apart by a growing empty row, one spread out, one that
  /// wraps, and a long text beside an icon.
  @ViewBuilder
  private static func rowPreview() -> some View {
    HStack(spacing: .sm) {
      Text(span("api", .strong))
      HStack {}.grow(1)
      Text("pushed to the end")
    }
    HStack(spacing: .md) {
      Text("between")
      Text("spread")
      Text("out")
    }.justify(.between)
    HStack(spacing: .sm) {
      ForEach(Array(1...8), id: \.self) { Text("wrapping item \($0)") }
    }
    .wrap()
    HStack(alignment: .top, spacing: .sm) {
      Icon(.lightbulb)
      Text(
        "A long text beside a kind with no view yet wraps in the room the box leaves it."
      )
      .wrap(.word)
    }
  }
}

// MARK: - Card

extension LayoutPage {
  /// The section `card`: a head with an icon, meta, and end buttons; styled heads; the
  /// common props; a head given as a view; the selected, inset, and bare looks; no head.
  @ViewBuilder
  private static func card() -> some View {
    VStack(spacing: .md) {
      Card("Services", icon: .server, meta: "18 · 3 slow") {
        Text("queue, mailer, cache and 15 more")
      } end: {
        HStack(spacing: .sm) {
          Button("Refresh", icon: .repeat).keyboardShortcut("r")
          Button("More").controlSize(.sm).buttonStyle(.plain)
        }
      }
      Card(
        [span("Notes", .strong), span("  draft", .muted)],
        meta: [span("updated 5 min ago", .muted)]
      ) {
        Text("Body text sits beneath the head text.")
      }
      Card("git log") { Text("role lens.git.log implies a branch icon") }
        .role("lens.git.log")
        .help("Tooltip on the card")
        .accessibilityLabel("Git log card")
        .link("https://example.com/vale-api/log")
        .mark(.pick)
      Card {
        Text("the head child is a node, not text")
      } header: {
        Text("Head as a node")
      }
      Card("selected") { Text("the edge turns accented") }.selected()
      Card("inset") { Text("the body is flush with the edges") }.inset()
      Card("the bare variant") { Text("no frame: a title, then the body inset") }
        .status(.done)
        .collapsible()
        .cardStyle(.bare)
      Card {
        Text("No head: nothing above the body.")
      } header: {
      }
    }
  }

  /// The section `card status`: one card per status.
  @ViewBuilder
  private static func cardStatus() -> some View {
    VStack(spacing: .sm) {
      Card("Pending") { Text("queued") }.status(.pending)
      Card("Running") { Text("building now") }.status(.running)
      Card("Done") { Text("finished") }.status(.done)
      Card("Failed") { Text("exit 2") }.status(.failed).tone(.error)
      Card("Canceled") { Text("stopped by the user") }.status(.cancelled)
    }
  }

  /// The section `card tones`: one card per tone, two to a row where the width allows.
  @ViewBuilder
  private static func cardTones() -> some View {
    HStack(spacing: .sm) {
      Card("untoned") { Text("Body") }.status(.running).basis(.fraction(0.48)).grow(1)
      tonedCard("neutral", .neutral)
      tonedCard("accent", .accent)
      tonedCard("info", .info)
      tonedCard("success", .success, status: .done)
      tonedCard("warning", .warning)
      tonedCard("error", .error, status: .failed)
      tonedCard("pending", .pending, status: .pending)
      tonedCard("muted", .muted, status: .cancelled)
      tonedCard("user", .user)
    }
    .wrap()
  }

  private static func tonedCard(_ head: String, _ tone: Tone, status: WorkStatus? = nil)
    -> some View
  {
    Card(head) { Text("Body") }.status(status).tone(tone).basis(.fraction(0.48)).grow(1)
  }

  /// The section `card fold`: open, collapsed, and collapsed with a preview of its body.
  @ViewBuilder
  private static func cardFold() -> some View {
    VStack(spacing: .md) {
      Card("Open") {
        ForEach(Array(1...5), id: \.self) { Text("check \($0): ok") }
      }
      .status(.done)
      .collapsible()
      .role("lens.build")
      Card("Collapsed") {
        Text("check 1: ok")
        Text("check 2: ok")
      }
      .status(.done)
      .collapsible()
      .collapsed()
      Card("Collapsed, showing 2 lines") {
        Text("check 1: ok")
        Text("check 2: ok")
        Text("step 3: failed")
        Text("step 4: skipped")
        Text("step 5: skipped")
      }
      .status(.failed)
      .collapsible()
      .collapsed()
      .preview(.lines(2))
      .tone(.error)
      Card("Folded up, preview auto") {
        Text("line one")
        Text("line two")
        Text("line three")
      }
      .collapsible()
      .collapsed()
      .preview(.auto)
    }
  }

  /// The previews `card/default` and `card/selected`: omp's welcome and user message, a
  /// collapsible card with a status, and one in the error tone; the selected state selects
  /// the user message.
  @ViewBuilder
  private static func cardPreview(selected: Bool) -> some View {
    Card {
      HStack(alignment: .center, spacing: .md) {
        Image(builtin: .omp, alt: "omp")
        VStack {
          Text(span("omp", .strong)).wrap(.none)
          Text(span("v19.0.1", .dim, .monospaced)).wrap(.none)
        }
      }
      HStack(alignment: .top, spacing: .sm) {
        Icon(.lightbulb)
        Text("Start your prompt with `!` to run it as bash").wrap(.word)
      }
    } header: {
    }
    .role("omp.welcome")
    Card {
      MarkdownView("Read greet.py, then edit it.")
    } header: {
    }
    .selected(selected)
    .role("omp.user")
    .tone(.user)
    Card(span("Build", .strong), meta: "3 steps") { Text("Every step passed.") }
      .status(.done)
      .collapsible()
    Card("Failed run") { Text("exit 1") }.status(.failed).tone(.error)
  }
}

// MARK: - Section

extension LayoutPage {
  /// The section `section`: open with a styled head, collapsed, a head given as a view, and
  /// one with no fold.
  @ViewBuilder
  private static func section() -> some View {
    VStack(spacing: .md) {
      Section([span("Environment", .strong), span(" 2", .muted)]) {
        Text("PATH /usr/bin")
        Text("HOME /Users/dev")
      }
      .collapsible()
      .collapsed(false)
      Section("Collapsed section") { Text("hidden while collapsed") }
        .collapsible()
        .collapsed()
      Section {
        Text("the head child is a node")
      } header: {
        Text("Head as a node")
      }
      .collapsible()
      Section("Plain section") { Text("a section with no fold") }
    }
  }

  /// The preview `section`: one open with a text head, and a folded one whose head is a
  /// view, as omp's thinking is.
  @ViewBuilder
  private static func sectionPreview() -> some View {
    Section("Notes") { Text("A section's body is set in past a rule.") }
    Section {
      MarkdownView("Folded until opened.")
    } header: {
      Text(span("Thinking…", .muted))
    }
    .collapsible()
    .collapsed()
  }
}

// MARK: - Split

extension LayoutPage {
  /// A split in each look, of a program that hears where the dividers were moved to, and
  /// under them what it heard last. The first and the last split write their shares to a
  /// binding, and the stacked one only tells the program: all four dividers are stops of
  /// Tab.
  package final class DrivenSplit: Application {
    private var files = [0.36, 0.64]
    private var tiles = [0.5, 0.25, 0.25]
    private var heard = "nothing"

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        SplitView(sizes: Binding(get: { self.files }, set: { self.files = $0 })) {
          pane("server.lua", "client.lua")
          pane(helloSource)
        }
        .onChange { self.hear("files", $0) }
        SplitView(.vertical, sizes: [0.6, 0.4]) {
          pane("build facts")
          pane("the second card")
        }
        .height(.lines(11))
        .onChange { self.hear("cards", $0) }
        .splitViewStyle(.gutter)
        SplitView(sizes: Binding(get: { self.tiles }, set: { self.tiles = $0 })) {
          pane("one")
          pane("two")
          pane("three")
        }
        .minimum(.characters(10))
        .onChange { self.hear("tiles", $0) }
        .splitViewStyle(.tiles)
        Text("heard: \(heard)")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func hear(_ split: String, _ shares: [Double]) {
      heard = "\(split) \(shares.map { "\($0)" }.joined(separator: " "))"
    }
  }

  /// The line of Lua the sample panes show.
  private static let helloSource = "print(\"hello\")"  // swiftlint:disable:this no_print

  /// The section `split`: the three looks, minimums by pane and for every pane, and a
  /// split that grows into the height it is offered.
  @ViewBuilder
  private static func split() -> some View {
    VStack(spacing: .md) {
      SplitView(.horizontal, sizes: [0.36, 0.64]) {
        pane("server.lua", "client.lua")
        pane(helloSource)
      }
      .minimums([.characters(18), .characters(30)])
      .splitViewStyle(.hairline)
      SplitView(.vertical, sizes: [0.6, 0.4]) {
        pane("build facts")
        pane("the second card")
      }
      .height(.lines(11))
      .active(0)
      .splitViewStyle(.gutter)
      SplitView(.horizontal, sizes: [0.5, 0.25, 0.25]) {
        pane("pane one")
        pane("pane two")
        pane("pane three")
      }
      .minimum(.characters(18))
      .splitViewStyle(.tiles)
      SplitView(sizes: [0.5, 0.5]) {
        pane("no minimum")
        pane("a fifth of the split")
      }
      .minimums([nil, .fraction(0.2)])
      .frame(maxHeight: .lines(12))
      SplitView(.horizontal) {
        pane("the split keeps 30 cells")
      }
      .frame(minWidth: .characters(30))
      .grow(1)
    }
  }

  /// A pane of a split: a column of lines with no gap.
  private static func pane(_ lines: String...) -> some View {
    VStack(spacing: .none) {
      ForEach(lines, id: \.self) { Text($0) }
    }
  }

  /// The section `split drag`: a hairline split before and after its handle is dragged.
  private static func splitDrag(sizes: [Double], active: Int?) -> some View {
    SplitView(.horizontal, sizes: sizes) {
      pane("server.lua")
      pane(helloSource)
    }
    .active(active)
    .splitViewStyle(.hairline)
  }

  /// The preview `split`: the three looks, side by side and stacked.
  @ViewBuilder
  private static func splitPreview() -> some View {
    SplitView(sizes: [0.36, 0.64]) {
      pane("server.lua")
      pane("client.lua")
    }
    SplitView(.vertical, sizes: [0.6, 0.4]) {
      pane("build facts")
      pane("the second card")
    }
    .height(.lines(8))
    .splitViewStyle(.gutter)
    SplitView(sizes: [0.5, 0.25, 0.25]) {
      pane("one")
      pane("two")
      pane("three")
    }
    .minimum(.characters(10))
    .splitViewStyle(.tiles)
  }
}

// MARK: - Scroll

extension LayoutPage {
  /// The lines of the section `scroll stick` before a line arrives.
  private static let buildLog = [
    "build: start", "build: compile", "build: link", "build: test", "build: done",
  ]

  /// The section `scroll`: kept to its end, fading, with a bar, let go of its end, and each
  /// gap.
  @ViewBuilder
  private static func scroll() -> some View {
    VStack(spacing: .md) {
      ScrollView {
        lines(
          "build 1: start", "build 1: compile", "build 1: link", "build 1: test",
          "build 1: done", "build 2: start")
      }
      .stick(.end)
      .scrollIndicators(.automatic)
      .frame(maxHeight: .lines(14))
      ScrollView {
        lines(
          "change one", "change two", "change three", "change four", "change five",
          "change six", "change seven", "change eight", "change nine")
      }
      .noun("change")
      .scrollViewStyle(.fade)
      .frame(maxHeight: .lines(8))
      ScrollView(spacing: .sm) {
        lines(
          "Ada: the build is green", "Grace: deploying now", "Ada: thanks", "Grace: done")
      }
      .stick(.end)
      .noun("message", plural: "messages")
      .frame(maxHeight: .lines(20))
      ScrollView {
        lines("line one", "line two", "line three", "line four", "line five", "line six")
      }
      .noun("line")
      .scrollIndicators(.visible)
      .scrollViewStyle(.bar)
      .frame(maxHeight: .lines(4))
      ScrollView {
        lines("opens at its start", "line two", "line three", "line four")
      }
      .stick(.end)
      .pinned(false)
      .frame(maxHeight: .lines(4))
      ScrollView(spacing: .none) { lines("gap none", "second", "third") }
        .frame(maxHeight: .lines(3))
      ScrollView(spacing: .xs) { lines("gap xs", "second", "third") }
        .frame(maxHeight: .lines(3))
      ScrollView(spacing: .md) { lines("gap md", "second", "third") }
        .frame(maxHeight: .lines(3))
      ScrollView(spacing: .lg) { lines("gap lg", "second", "third") }
        .frame(maxHeight: .lines(3))
    }
  }

  /// Texts, one per line.
  private static func lines(_ texts: String...) -> some View {
    ForEach(texts, id: \.self) { Text($0) }
  }

  /// The section `scroll stick`: a log kept to its end, before and after a line arrives.
  private static func scrollStick(_ lines: [String]) -> some View {
    ScrollView {
      ForEach(lines, id: \.self) { Text($0) }
    }
    .stick(.end)
    .frame(maxHeight: .lines(4))
  }

  /// The preview `scroll`: a log kept to its end, one let go of its end, and a fading list,
  /// twelve lines each.
  private static func scrollPreview() -> some View {
    VStack(spacing: .sm) {
      ScrollView { numbered("build") }
        .stick(.end)
        .frame(maxHeight: .lines(4))
      ScrollView { numbered("log") }
        .stick(.end)
        .pinned(false)
        .noun("line")
        .frame(maxHeight: .lines(4))
      ScrollView { numbered("change") }
        .noun("change")
        .scrollViewStyle(.fade)
        .frame(maxHeight: .lines(5))
    }
  }

  private static func numbered(_ prefix: String) -> some View {
    ForEach(Array(1...12), id: \.self) { Text("\(prefix) \($0)") }
  }
}

// MARK: - Empty

extension LayoutPage {
  /// The section `empty`: centred with an action, inline and framed, inline in the error
  /// tone, and with no icon in the warning tone.
  @ViewBuilder
  private static func empty() -> some View {
    VStack(spacing: .md) {
      Empty("No bookings yet", icon: .inbox, text: "Add a slot or load a calendar.") {
        Button("New booking", icon: .plus, role: .primary)
      }
      .emptyStyle(.center)
      Empty(icon: .search, text: "Nothing matches “vale”") {
        Button("Clear").controlSize(.sm).keyboardShortcut("esc").buttonStyle(.plain)
      }
      .framed()
      .emptyStyle(.inline)
      Empty(span("Offline", .strong), icon: .warning, text: "Could not reach vale-api") {
        Button("Retry", icon: .repeat).controlSize(.sm)
      }
      .emptyStyle(.inline)
      .tone(.error)
      Empty("Nothing indexed", text: "Run the indexer first.").tone(.warning)
    }
  }

  /// The section `empty drop`: a drop target before and while a file is held over it.
  private static func emptyDrop(text: String, over: Bool) -> some View {
    Empty("No config yet", icon: .filePlus, text: text) {
      Button("Create", role: .primary).keyboardShortcut("n")
    }
    .dropZone()
    .over(over)
  }

  /// The section `blank pane`: an error pane that takes the height it is offered.
  private static func blankPane() -> some View {
    Empty(
      "Could not load releases", icon: .warning,
      text: "The API said 503 Service Unavailable"
    ) {
      Button("Try again", role: .primary)
      Button("Open logs").buttonStyle(.plain)
    }
    .emptyStyle(.center)
    .tone(.error)
    .grow(1)
  }

  /// The preview `empty`: the three looks of an empty state, and the error pane.
  @ViewBuilder
  private static func emptyPreview() -> some View {
    Empty("No bookings so far", text: "Add a slot or import a calendar.") {
      Button("New event slot", icon: .plus, role: .primary)
    }
    Empty(icon: .search, text: "No dishes match “zzz”") {
      Button("Clear").controlSize(.sm).buttonStyle(.plain)
    }
    .framed()
    .emptyStyle(.inline)
    Empty("No menu loaded yet", text: "Drop a .csv file here, or") {
      Button("Create")
    }
    .dropZone()
    Empty("Could not load the catalog", text: "The API said 503 Service Unavailable") {
      Button("Try again")
    }
    .tone(.error)
  }
}

// MARK: - Rule

extension LayoutPage {
  /// The section `rule`: bare, labelled, styled, with an icon and a time, toned, with an end
  /// button, and the note and pin variants.
  @ViewBuilder
  private static func rule() -> some View {
    VStack(spacing: .sm) {
      Text("today")
      Rule()
      Rule("Yesterday")
      Rule([span("Yesterday", .strong), span("  12 files", .muted)])
      Rule("Save point 3", icon: .history, time: "14:02")
      Rule("History trimmed · 96k → 22k", icon: .warning).tone(.warning)
      Rule("Checkpoint 4", time: "14:10") {
        Button("Open").controlSize(.sm).buttonStyle(.plain)
      }
      Rule("Kai joined the meeting", icon: .user, time: "14:01").kind(.note)
      Rule("Save point 3", icon: .history, time: "14:02") {
        Button("Restore").controlSize(.sm).buttonStyle(.plain)
      }
      .kind(.note)
      Rule("Save point 3", icon: .history, time: "14:02").kind(.pin)
      Rule("Joined", icon: .user, time: "14:05") {
        Button("Restore", icon: .undo).controlSize(.sm).buttonStyle(.plain)
      }
      .kind(.pin)
      .tone(.success)
    }
  }
}

// MARK: - Spacer

extension LayoutPage {
  /// The section `spacer`: a spacer of each size, and the default, between two labels.
  @ViewBuilder
  private static func spacer() -> some View {
    HStack(alignment: .top, spacing: .lg) {
      spaced("none", .none)
      spaced("xs", .xs)
      spaced("sm", .sm)
      spaced("md", .md)
      spaced("lg", .lg)
      VStack(spacing: .none) {
        Text("default")
        Spacer(.md)
        Text("default")
      }
    }
  }

  private static func spaced(_ label: String, _ size: Spacing) -> some View {
    VStack(spacing: .none) {
      Text(label)
      Spacer(size)
      Text(label)
    }
  }

  /// The preview `spacer`: a spacer of each size, under a line naming it.
  @ViewBuilder
  private static func spacerPreview() -> some View {
    spacedPreview("none", .none)
    spacedPreview("xs", .xs)
    spacedPreview("sm", .sm)
    spacedPreview("md", .md)
    spacedPreview("lg", .lg)
  }

  @ViewBuilder
  private static func spacedPreview(_ label: String, _ size: Spacing) -> some View {
    Text("Above a spacer of size \(label)")
    Spacer(size)
  }
}
