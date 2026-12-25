import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
private let noColour = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

/// The card page's `status` state: one card per status, `sm` apart.
@MainActor
@ViewBuilder
private func statusState() -> some View {
  Col(spacing: .sm) {
    Card("Pending") { TesseraCore.Text("queued") }.status(.pending)
    Card("Running") { TesseraCore.Text("building now") }.status(.running)
    Card("Done") { TesseraCore.Text("finished") }.status(.done)
    Card("Failed") { TesseraCore.Text("exit 2") }.status(.error).tone(.error)
    Card("Canceled") { TesseraCore.Text("stopped by the user") }.status(.cancelled)
  }
}

/// The card page's `tones` state: one card per tone in a wrapping row.
@MainActor
@ViewBuilder
private func tonesState() -> some View {
  Row(spacing: .sm) {
    Card("untoned") { TesseraCore.Text("Body") }.status(.running).basis(.fraction(0.48))
      .grow(1)
    toned("neutral", .neutral)
    toned("accent", .accent)
    toned("info", .info)
    toned("success", .success, status: .done)
    toned("warning", .warning)
    toned("error", .error, status: .error)
    toned("pending", .pending, status: .pending)
    toned("muted", .muted, status: .cancelled)
    toned("user", .user)
  }
  .wrap()
}

@MainActor
private func toned(_ head: String, _ tone: Tone, status: WorkStatus? = nil) -> some View {
  Card(head) { TesseraCore.Text("Body") }.status(status).tone(tone).basis(.fraction(0.48))
    .grow(1)
}

/// The card page's `fold` state: open, collapsed, and collapsed with each preview.
@MainActor
@ViewBuilder
private func foldState() -> some View {
  Col(spacing: .md) {
    Card("Open") {
      ForEach(Array(1...5), id: \.self) { TesseraCore.Text("check \($0): ok") }
    }
    .status(.done)
    .collapsible()
    .role("lens.build")
    Card("Collapsed") {
      TesseraCore.Text("check 1: ok")
      TesseraCore.Text("check 2: ok")
    }
    .status(.done)
    .collapsible()
    .collapsed()
    Card("Collapsed, showing 2 lines") {
      TesseraCore.Text("check 1: ok")
      TesseraCore.Text("check 2: ok")
      TesseraCore.Text("step 3: failed")
      TesseraCore.Text("step 4: skipped")
      TesseraCore.Text("step 5: skipped")
    }
    .status(.error)
    .collapsible()
    .collapsed()
    .preview(.lines(2))
    .tone(.error)
    Card("Folded up, preview auto") {
      TesseraCore.Text("line one")
      TesseraCore.Text("line two")
      TesseraCore.Text("line three")
    }
    .collapsible()
    .collapsed()
    .preview(.auto)
  }
}

/// Whether every row holds only printable ASCII bytes.
private func isPrintableASCII(_ rows: [String]) -> Bool {
  rows.allSatisfy { $0.utf8.allSatisfy { (0x20...0x7E).contains($0) } }
}

@MainActor
@Suite
struct `Card kind` {
  // MARK: The page's wireframes

  @Test(arguments: [("status", 80), ("status", 40), ("tones", 80), ("tones", 40)])
  func `the status and tones states are the page's wireframes`(
    state: String, columns: Int
  ) async throws {
    let wireframe = try Wireframe.fence(
      "docs/design/kinds/card.md", "\(state)-\(columns)")
    let screen = try await screen(
      of: { state == "status" ? AnyView(statusState()) : AnyView(tonesState()) },
      columns: columns, rows: wireframe.rowCount, profile: probe)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(state) \(columns): \(difference.map { "\($0)" } ?? "")")
  }

  @Test(arguments: [80, 40])
  func `the fold state is the page's wireframe`(columns: Int) async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/card.md", "fold-\(columns)")
    let screen = try await screen(
      of: foldState, columns: columns, rows: wireframe.rowCount, profile: probe)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(columns): \(difference.map { "\($0)" } ?? "")")
  }

  // MARK: The head

  @Test
  func
    `a head carries the icon, title and meta on the left and the end slot at the right`()
    async throws
  {
    let screen = try await screen(
      of: {
        Card("Services", icon: .server, meta: "18 · 3 slow") {
          TesseraCore.Text("queue, mailer, cache and 15 more")
        } end: {
          TesseraCore.Text("[Refresh] More")
        }
      }, columns: 60, rows: 3, profile: noColour)
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ╭─ ▤ Services  18 · 3 slow ─────────────── [Refresh] More ─╮
      │ queue, mailer, cache and 15 more                         │
      ╰──────────────────────────────────────────────────────────╯
      """
    }
  }

  @Test
  func `the end slot does not take the title's bold`() async throws {
    let screen = try await screen(
      of: {
        Card("Build", meta: "3 steps") {
          TesseraCore.Text("body")
        } end: {
          TesseraCore.Text("end")
        }
      }, columns: 30, rows: 3, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      ╭─ Build  3 steps ───── end ─╮
      │ body                       │
      ╰────────────────────────────╯
      ── style ──
      AA.BBBBB..CCCCCCCDAAAAADDDD.AA
      A............................A
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=secondary
      D  fg=primary

      """
    }
  }

  @Test
  func `a head given as a view, no head, and the bare look`() async throws {
    let screen = try await screen(
      of: {
        Col(spacing: .none) {
          Card {
            TesseraCore.Text("the head child is a node")
          } header: {
            TesseraCore.Text("Head as a node")
          }
          Card {
            TesseraCore.Text("No head: nothing above the body.")
          } header: {
          }
          Card("the bare variant") {
            TesseraCore.Text("no frame: a title, then the body inset")
          }
          .status(.done)
          .collapsible()
          .cardStyle(.bare)
        }
      }, columns: 44, rows: 9, profile: noColour)
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ╭─ Head as a node ─────────────────────────╮
      │ the head child is a node                 │
      ╰──────────────────────────────────────────╯
      ╭──────────────────────────────────────────╮
      │ No head: nothing above the body.         │
      ╰──────────────────────────────────────────╯
      ▾ the bare variant                    ✔ Done
        no frame: a title, then the body inset

      """
    }
  }

  @Test
  func `an inset card's body is flush with its ring`() async throws {
    let screen = try await screen(
      of: { Card("inset") { TesseraCore.Text("the body is flush") }.inset() },
      columns: 30, rows: 3,
      profile: noColour)
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ╭─ inset ────────────────────╮
      │the body is flush           │
      ╰────────────────────────────╯
      """
    }
  }

  @Test
  func `a head too wide for its chip shrinks the chip to its mark, never the head`()
    async throws
  {
    let screen = try await screen(
      of: { Card("A long card head") { TesseraCore.Text("Body") }.status(.error) },
      columns: 24, rows: 3,
      profile: noColour)
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ╭─ A long card h… ─ ✘ ─╮
      │ Body                 │
      ╰──────────────────────╯
      """
    }
  }

  @Test
  func `a head too wide for its row is cut with an ellipsis`() async throws {
    let screen = try await screen(
      of: {
        Card("A head that is far too long for this card") { TesseraCore.Text("Body") }
      },
      columns: 20, rows: 3, profile: noColour)
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ╭─ A head that i… ─╮
      │ Body             │
      ╰──────────────────╯
      """
    }
  }

  // MARK: Fold

  @Test
  func `a collapsed card with no preview draws its head and its bottom edge`()
    async throws
  {
    let screen = try await screen(
      of: { Card("Collapsed") { TesseraCore.Text("hidden") }.collapsible().collapsed() },
      columns: 30,
      rows: 3, profile: noColour)
    #expect(screen.textRows[0].hasPrefix("╭─ ▸ Collapsed "))
    #expect(screen.textRows[1].hasPrefix("╰"))
    #expect(screen.textRows[2].isEmpty)
  }

  @Test
  func `the automatic preview shows ten rows and counts the rest`() async throws {
    let screen = try await screen(
      of: {
        Card("Log") {
          ForEach(Array(1...12), id: \.self) { TesseraCore.Text("line \($0)") }
        }
        .collapsible().collapsed().preview(.auto)
      }, columns: 30, rows: 14, profile: noColour)
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ╭─ ▸ Log ────────────────────╮
      │ line 1                     │
      │ line 2                     │
      │ line 3                     │
      │ line 4                     │
      │ line 5                     │
      │ line 6                     │
      │ line 7                     │
      │ line 8                     │
      │ line 9                     │
      │ line 10                    │
      │ ▸ 2 more lines             │
      ╰────────────────────────────╯

      """
    }
  }

  @Test
  func `a collapsed card is not folded unless it is collapsible`() async throws {
    let screen = try await screen(
      of: { Card("Open") { TesseraCore.Text("shown") }.collapsed() }, columns: 30,
      rows: 3,
      profile: noColour)
    #expect(screen.textRows[1].contains("shown"))
    #expect(!screen.textRows[0].contains("▸"))
  }

  // MARK: Selection and tone

  @Test(arguments: [80, 40])
  func `a selected card trades the rounded ring for a heavy one, with colour off too`(
    columns: Int
  ) async throws {
    let screen = try await screen(
      of: {
        Col(spacing: .none) {
          Card("one") { TesseraCore.Text("plain") }
          Card("two") { TesseraCore.Text("chosen") }.selected()
        }
      }, columns: columns, rows: 6, profile: noColour)
    #expect(screen.textRows[0].hasPrefix("╭") && screen.textRows[0].hasSuffix("╮"))
    #expect(screen.textRows[3].hasPrefix("┏━ two ") && screen.textRows[3].hasSuffix("┓"))
    #expect(screen.textRows[4].hasPrefix("┃ chosen") && screen.textRows[4].hasSuffix("┃"))
    #expect(screen.textRows[5].hasPrefix("┗") && screen.textRows[5].hasSuffix("┛"))
  }

  @Test
  func `the ring takes its tone's role, and a selected ring takes accent over the tone`()
    async throws
  {
    let screen = try await screen(
      of: {
        Col(spacing: .none) {
          Card("none") { TesseraCore.Text("x") }
          Card("neutral") { TesseraCore.Text("x") }.tone(.neutral)
          Card("muted") { TesseraCore.Text("x") }.tone(.muted)
          Card("error") { TesseraCore.Text("x") }.tone(.error)
          Card("user") { TesseraCore.Text("x") }.tone(.user)
          Card("sel") { TesseraCore.Text("x") }.selected().tone(.error)
        }
      }, columns: 14, rows: 18, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      ╭─ none ─────╮
      │ x          │
      ╰────────────╯
      ╭─ neutral ──╮
      │ x          │
      ╰────────────╯
      ╭─ muted ────╮
      │ x          │
      ╰────────────╯
      ╭─ error ────╮
      │ x          │
      ╰────────────╯
      ╭─ user ─────╮
      │ x          │
      ╰────────────╯
      ┏━ sel ━━━━━━┓
      ┃ x          ┃
      ┗━━━━━━━━━━━━┛
      ── style ──
      AA.BBBB.AAAAAA
      A............A
      AAAAAAAAAAAAAA
      CC.BBBBBBB.CCC
      C............C
      CCCCCCCCCCCCCC
      DD.BBBBB.DDDDD
      D............D
      DDDDDDDDDDDDDD
      EE.BBBBB.EEEEE
      E............E
      EEEEEEEEEEEEEE
      FF.BBBB.FFFFFF
      F............F
      FFFFFFFFFFFFFF
      GG.BBB.GGGGGGG
      G............G
      GGGGGGGGGGGGGG
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=primary
      D  fg=secondary
      E  fg=error
      F  fg=user
      G  fg=accent

      """
    }
  }

  @Test
  func `the head's title is primary and bold, its meta and disclosure secondary`()
    async throws
  {
    let screen = try await screen(
      of: {
        Card("Build", meta: "3 steps") { TesseraCore.Text("body") }.status(.done)
          .collapsible()
      }, columns: 30, rows: 3, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      ╭─ ▾ Build  3 steps ───── ✔ ─╮
      │ body                       │
      ╰────────────────────────────╯
      ── style ──
      AA.BBCCCCC..BBBBBBBDAAAAADE.AA
      A............................A
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=primary bold
      D  fg=primary
      E  fg=success

      """
    }
  }

  @Test
  func `a bare card's title is primary and bold, as the ringed card's is`() async throws {
    let screen = try await screen(
      of: {
        Card("Build", meta: "3 steps") { TesseraCore.Text("body") }
          .collapsible().cardStyle(.bare)
      }, columns: 30, rows: 2, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      ▾ Build  3 steps
        body
      ── style ──
      AABBBBB..AAAAAAA
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary bold

      """
    }
  }

  @Test
  func `each status's chip takes its role, and running is the first spinner frame`()
    async throws
  {
    let screen = try await screen(
      of: {
        Col(spacing: .none) {
          Card("a") { TesseraCore.Text("x") }.status(.pending)
          Card("b") { TesseraCore.Text("x") }.status(.running)
          Card("c") { TesseraCore.Text("x") }.status(.done)
          Card("d") { TesseraCore.Text("x") }.status(.error)
          Card("e") { TesseraCore.Text("x") }.status(.cancelled)
        }
      }, columns: 20, rows: 15, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      ╭─ a ── ◷ Pending ─╮
      │ x                │
      ╰──────────────────╯
      ╭─ b ── ⠋ Running ─╮
      │ x                │
      ╰──────────────────╯
      ╭─ c ───── ✔ Done ─╮
      │ x                │
      ╰──────────────────╯
      ╭─ d ─── ✘ Failed ─╮
      │ x                │
      ╰──────────────────╯
      ╭─ e ─ ■ Canceled ─╮
      │ x                │
      ╰──────────────────╯
      ── style ──
      AA.BCAACDDDDDDDDD.AA
      A..................A
      AAAAAAAAAAAAAAAAAAAA
      AA.BCAACEEEEEEEEE.AA
      A..................A
      AAAAAAAAAAAAAAAAAAAA
      AA.BCAAAAACFFFFFF.AA
      A..................A
      AAAAAAAAAAAAAAAAAAAA
      AA.BCAAACGGGGGGGG.AA
      A..................A
      AAAAAAAAAAAAAAAAAAAA
      AA.BCACHHHHHHHHHH.AA
      A..................A
      AAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=primary
      D  fg=pending
      E  fg=accent
      F  fg=success
      G  fg=error
      H  fg=secondary

      """
    }
  }

  @Test
  func
    `a tone with no status draws no chip, so with colour off its card is a plain ring`()
    async throws
  {
    let toned = try await screen(
      of: { Card("warn") { TesseraCore.Text("x") }.tone(.warning) }, columns: 20, rows: 3,
      profile: noColour)
    let plain = try await screen(
      of: { Card("warn") { TesseraCore.Text("x") } }, columns: 20, rows: 3,
      profile: noColour)
    #expect(toned.textRows == plain.textRows)
  }

  // MARK: Invariants

  @Test
  func
    `a card keeps every invariant rule at every height, content taller than it is cut`()
    async throws
  {
    for columns in [40, 80] {
      for rows in [1, 2, 3, 4, 6, 20] {
        let found = errors(
          in: try await violations(
            of: {
              Card("Long", meta: "ten lines") {
                ForEach(1...10, id: \.self) { TesseraCore.Text("line \($0)") }
              }.status(.running)
            }, columns: columns, rows: rows))
        #expect(found.isEmpty, "at \(columns)x\(rows): \(found)")
      }
    }
  }

  @Test
  func `a card keeps every invariant rule at every size from 1x1 to 4x3`() async throws {
    func card(_ state: Int) -> AnyView {
      switch state {
      case 0:
        AnyView(
          Card("Title", icon: .branch, meta: "meta") {
            TesseraCore.Text("body")
          } end: {
            Row(spacing: .sm) {
              Button("Refresh", icon: .repeat).keyboardShortcut("r")
              Button("More").controlSize(.sm).buttonStyle(.plain)
            }
          }.status(.running).selected())
      case 1:
        AnyView(
          Card("Folded", meta: "m") {
            TesseraCore.Text("a\nb")
          } end: {
            Row(spacing: .sm) {
              Button("Refresh", icon: .repeat).keyboardShortcut("r")
              Button("More").controlSize(.sm).buttonStyle(.plain)
            }
          }.collapsible().collapsed().preview(.lines(1)))
      case 2:
        AnyView(
          Card("Bare", meta: "m") {
            TesseraCore.Text("body")
          } end: {
            Row(spacing: .sm) {
              Button("Refresh", icon: .repeat).keyboardShortcut("r")
              Button("More").controlSize(.sm).buttonStyle(.plain)
            }
          }.cardStyle(.bare))
      default:
        AnyView(
          Card("Inset") {
            TesseraCore.Text("body")
          } end: {
            Row(spacing: .sm) {
              Button("Refresh", icon: .repeat).keyboardShortcut("r")
              Button("More").controlSize(.sm).buttonStyle(.plain)
            }
          }.inset())
      }
    }
    for state in 0..<4 {
      for columns in 1...4 {
        for rows in 1...3 {
          let found = errors(
            in: try await violations(of: { card(state) }, columns: columns, rows: rows))
          #expect(found.isEmpty, "state \(state) at \(columns)x\(rows): \(found)")
        }
      }
    }
  }

  @Test
  func `in ASCII a selected card's ring is bold, so selection never rests on colour`()
    async throws
  {
    func cards() -> some View {
      Col(spacing: .none) {
        Card("one") { TesseraCore.Text("plain") }
        Card("two") { TesseraCore.Text("chosen") }.selected()
      }
    }
    let coloured = try await screen(
      of: cards, columns: 14, rows: 6,
      profile: TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe))
    assertInlineSnapshot(of: try coloured.styledGridText(), as: .lines) {
      """
      ── chars ──
      +- one ------+
      | plain      |
      +------------+
      +- two ------+
      | chosen     |
      +------------+
      ── style ──
      AA.BBB.AAAAAAA
      A............A
      AAAAAAAAAAAAAA
      CC.BBB.CCCCCCC
      C............C
      CCCCCCCCCCCCCC
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=accent bold

      """
    }
    let plain = try await screen(
      of: cards, columns: 14, rows: 6,
      profile: TerminalProfile(colors: .none, glyphs: .ascii))
    assertInlineSnapshot(of: try plain.styledGridText(), as: .lines) {
      """
      ── chars ──
      +- one ------+
      | plain      |
      +------------+
      +- two ------+
      | chosen     |
      +------------+
      ── style ──
      AA.BBB.AAAAAAA
      A............A
      AAAAAAAAAAAAAA
      BB.BBB.BBBBBBB
      B............B
      BBBBBBBBBBBBBB
      ── legend ──
      .  default
      A  dim
      B  bold

      """
    }
  }

  // MARK: Degradation

  @Test
  func `in ASCII at 80 columns the ring, the disclosure and the chips are ASCII`()
    async throws
  {
    let screen = try await screen(of: asciiCards, columns: 80, rows: 16, profile: ascii)
    #expect(isPrintableASCII(screen.textRows))
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      +- - Open --------------------------------------------------------- [ok] Done -+
      | body                                                                         |
      +------------------------------------------------------------------------------+
      +- + Shut --------------------------------------------------------- | Running -+
      | one                                                                          |
      | + 2 more lines                                                               |
      +------------------------------------------------------------------------------+
      +- Bad ---------------------------------------------------------- [!!] Failed -+
      | body                                                                         |
      +------------------------------------------------------------------------------+
      +- Wait --------------------------------------------------------- [*] Pending -+
      | body                                                                         |
      +------------------------------------------------------------------------------+
      +- Stop -------------------------------------------------------- [#] Canceled -+
      | body                                                                         |
      +------------------------------------------------------------------------------+
      """
    }
  }

  @Test
  func `in ASCII at 40 columns the ring, the disclosure and the chips are ASCII`()
    async throws
  {
    let screen = try await screen(of: asciiCards, columns: 40, rows: 16, profile: ascii)
    #expect(isPrintableASCII(screen.textRows))
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      +- - Open ----------------- [ok] Done -+
      | body                                 |
      +--------------------------------------+
      +- + Shut ----------------- | Running -+
      | one                                  |
      | + 2 more lines                       |
      +--------------------------------------+
      +- Bad ------------------ [!!] Failed -+
      | body                                 |
      +--------------------------------------+
      +- Wait ----------------- [*] Pending -+
      | body                                 |
      +--------------------------------------+
      +- Stop ---------------- [#] Canceled -+
      | body                                 |
      +--------------------------------------+
      """
    }
  }
}

/// An open, a folded, a selected, a pending, and a canceled card.
@MainActor
@ViewBuilder
private func asciiCards() -> some View {
  Col(spacing: .none) {
    Card("Open") { TesseraCore.Text("body") }.status(.done).collapsible()
    Card("Shut") {
      TesseraCore.Text("one")
      TesseraCore.Text("two")
      TesseraCore.Text("three")
    }
    .status(.running).collapsible().collapsed().preview(.lines(1))
    Card("Bad") { TesseraCore.Text("body") }.status(.error).selected()
    Card("Wait") { TesseraCore.Text("body") }.status(.pending)
    Card("Stop") { TesseraCore.Text("body") }.status(.cancelled)
  }
}
