import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
private let noColour = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

/// A stand-in for a Button, which the page draws and a fallback box does not yet: a cap
/// around a label.
@MainActor
private func button(_ label: String) -> TextRows {
  TextRows("▐\(label)▌")
}

/// The page's mail example: icon, title, description, and one action.
@MainActor
private func mail() -> some View {
  Empty("No messages", icon: .mail, text: "Messages from your team appear here.") {
    button("New Message")
  }
}

/// The page's error state: a warning icon, a message, and two actions.
@MainActor
private func errorState() -> some View {
  Empty(
    "Can't reach the server", icon: .warning,
    text: "Changes are saved here and sent when the connection returns."
  ) {
    button("Retry")
    TextRows("Settings")
  }
  .tone(.error)
}

/// Whether every row holds only printable ASCII bytes.
private func isPrintableASCII(_ rows: [String]) -> Bool {
  rows.allSatisfy { $0.utf8.allSatisfy { (0x20...0x7E).contains($0) } }
}

/// An inline empty state framed, and one in the error tone.
@MainActor
private func inlineLooks() -> some View {
  VStack(spacing: .none) {
    Empty(icon: .search, text: "Nothing matches “vale”") { button("Clear") }
      .framed().emptyStyle(.inline)
    Empty(
      TextSpan("Offline", tokens: [.strong]), icon: .warning,
      text: "Could not reach vale-api"
    ) {
      button("↻ Retry")
    }
    .emptyStyle(.inline).tone(.error)
  }
}

/// A drop zone and one with a file over it.
@MainActor
private func dropLooks() -> some View {
  VStack(spacing: .none) {
    Empty("No config yet", icon: .filePlus, text: "Drop a .toml file here, or") {
      button("Create  n")
    }
    .dropZone()
    Empty("No config yet", icon: .filePlus, text: "Let go to import") {
      button("Create  n")
    }
    .dropZone().over()
  }
}

/// The rows of `view` drawn at `columns` by `rows`, trailing spaces kept.
@MainActor
private func draw<Root: View>(
  _ view: @escaping @MainActor () -> Root, columns: Int, rows: Int,
  profile: TerminalProfile = noColour
) async throws -> [String] {
  try await screen(of: view, columns: columns, rows: rows, profile: profile).textRows
}

@MainActor
@Suite
struct `Empty kind` {
  // MARK: Anatomy and sizing

  @Test
  func `empty state centres the icon, title, description, and actions in the proposal`()
    async throws
  {
    let rows = try await draw(mail, columns: 40, rows: 12)
    #expect(
      rows == [
        "", "", "",
        "                   ✉",
        "",
        "              No messages",
        "  Messages from your team appear here.",
        "",
        "             ▐New Message▌",
        "", "", "",
      ])
  }

  @Test
  func `a wider proposal centres the same column`() async throws {
    let rows = try await draw(mail, columns: 80, rows: 12)
    #expect(rows[3] == String(repeating: " ", count: 39) + "✉")
    #expect(rows[5] == String(repeating: " ", count: 34) + "No messages")
    #expect(
      rows[6] == String(repeating: " ", count: 22)
        + "Messages from your team appear here.")
    #expect(rows[8] == String(repeating: " ", count: 33) + "▐New Message▌")
  }

  @Test
  func
    `an unproposed empty state is as wide as its description and margins, and as tall as its rows`()
    async throws
  {
    let rows = try await draw(
      {
        VStack(spacing: .none) {
          HStack(spacing: .none) { mail().shrink(0) }.shrink(0)
          TextRows("end")
        }
      }, columns: 80, rows: 8)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
                        ✉

                   No messages
       Messages from your team appear here.

                  ▐New Message▌
      end

      """
    }
  }

  @Test
  func `the description wraps to the width less one-cell margins and stays centred`()
    async throws
  {
    let rows = try await draw(mail, columns: 24, rows: 7)
    #expect(
      rows == [
        "           ✉",
        "",
        "      No messages",
        "   Messages from your",
        "   team appear here.",
        "",
        "     ▐New Message▌",
      ])
  }

  @Test
  func
    `mobile state draws the content at 40 columns and natural height, with no blank rows`()
    async throws
  {
    let rows = try await draw(mail, columns: 40, rows: 6)
    #expect(
      rows == [
        "                   ✉",
        "",
        "              No messages",
        "  Messages from your team appear here.",
        "",
        "             ▐New Message▌",
      ])
  }

  @Test
  func
    `content column is capped at the readable width and the view centres it when the proposal is wider`()
    async throws
  {
    let long = "word " + String(repeating: "wide ", count: 20) + "end"
    let rows = try await draw(
      { Empty("Title", icon: .mail, text: long) { button("Go") } }, columns: 100, rows: 12
    )
    // A 72-cell column leaves the description 70 cells; it is centred in the 100.
    let description = rows.filter { $0.contains("wide") }
    #expect(description.count == 2)
    #expect(description.allSatisfy { $0.count <= 15 + 100 })
    let widest =
      description.map { $0.trimmingCharacters(in: .whitespaces).count }.max() ?? 0
    #expect(widest <= 70 && widest > 60)
    let leading = description.map { $0.prefix { $0 == " " }.count }.min() ?? 0
    #expect(leading >= 15 && leading <= 16)
  }

  @Test
  func `the description wraps to the width less two, so wider never draws more rows`()
    async throws
  {
    // The description is 36 cells: it fits from a 38-column view, and wraps below it.
    var rowCounts: [Int] = []
    for columns in [36, 37, 38] {
      let rows = try await draw(
        {
          Empty("No messages", icon: .mail, text: "Messages from your team appear here.")
        },
        columns: columns, rows: 8)
      rowCounts.append(
        rows.filter { $0.contains("Messages") || $0.contains("here.") }.count)
    }
    #expect(rowCounts == [2, 2, 1])
  }

  @Test
  func `a row shared by the description and a tall action is as tall as the action`()
    async throws
  {
    let rows = try await draw(
      {
        Empty("Title", icon: .mail, text: "Drop it, or") {
          VStack(spacing: .none) {
            TextRows("┌──┐")
            TextRows("└──┘")
          }
        }.dropZone()
      }, columns: 30, rows: 10)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
      ╎                            ╎
      ╎             ✉              ╎
      ╎                            ╎
      ╎           Title            ╎
      ╎      Drop it, or ┌──┐      ╎
      ╎                  └──┘      ╎
      ╎                            ╎
      ╎                            ╎
      ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
      """
    }
  }

  @Test
  func `view fills a finite proposal`() async throws {
    let rows = try await draw(mail, columns: 100, rows: 30)
    #expect(rows.count == 30)
    // Six rows of content, centred in thirty: twelve blank rows above.
    let blank = rows.prefix(12).allSatisfy(\.isEmpty)
    #expect(blank)
    #expect(rows[12].hasSuffix("✉"))
    #expect(rows[17].hasSuffix("▐New Message▌"))
  }

  @Test
  func
    `under the 13x3 floor the title wraps and the description, icon, then later actions give up rows first`()
    async throws
  {
    let floor = try await draw(mail, columns: 13, rows: 3)
    #expect(floor == [" No messages", "", "▐New Message▌"])
    let tight = try await draw(mail, columns: 11, rows: 2)
    assertInlineSnapshot(of: tight.joined(separator: "\n"), as: .lines) {
      """
       N…
      ▐New Messa…
      """
    }
  }

  @Test
  func `an empty state keeps every invariant rule in each look at any size`() async throws
  {
    let looks: [(String, @MainActor () -> AnyView)] = [
      (
        "centre",
        { AnyView(Empty("Title", icon: .mail, text: "A line.") { button("Go") }) }
      ),
      (
        "inline",
        {
          AnyView(
            Empty("Title", icon: .mail, text: "A line.") { button("Go") }.emptyStyle(
              .inline)
          )
        }
      ),
      (
        "drop",
        {
          AnyView(
            Empty("Title", icon: .mail, text: "A line.") { button("Go") }.dropZone())
        }
      ),
    ]
    for (name, look) in looks {
      for (columns, rows) in [(80, 12), (40, 12), (40, 3), (13, 3), (12, 2), (6, 1)] {
        let found = errors(
          in: try await violations(of: { look() }, columns: columns, rows: rows))
        #expect(found.isEmpty, "\(name) at \(columns)x\(rows): \(found)")
      }
    }
  }

  // MARK: States

  @Test
  func `the search state is the page's wireframe`()
    async throws
  {
    let wireframe = try Wireframe.fence("docs/design/kinds/empty.md", "11")
    let screen = try await screen(
      of: { Empty.search(text: "deploy").border() }, columns: 40,
      rows: wireframe.rowCount,
      profile: TerminalProfile(colors: .truecolor, glyphs: .unicode, theme: .probe))
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `search state shows the framework no-results title and description`()
    async throws
  {
    let rows = try await draw(
      { Empty.search(text: "deploy") }, columns: 40, rows: 12,
      profile: TerminalProfile(colors: .none, glyphs: .unicode))
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """




              No results for "deploy"
          Check the spelling or try a new
                      search.





      """
    }
  }

  @Test
  func
    `search state collapses the glyphless icon row and its gap under the unicode charset`()
    async throws
  {
    let unicode = try await draw(
      { Empty.search(text: "deploy") }, columns: 40, rows: 12,
      profile: TerminalProfile(colors: .none, glyphs: .unicode))
    // Without the icon row and its gap the stack is three rows, centred in twelve.
    #expect(unicode.firstIndex { !$0.isEmpty } == 4)
    #expect(unicode.lastIndex { !$0.isEmpty } == 6)
    #expect(unicode.joined().contains("[/]") == false)
    let withIcon = try await draw(
      {
        Empty(
          "No results for \"deploy\"", icon: .inbox,
          text: "Check the spelling or try a new search.")
      },
      columns: 40, rows: 12)
    // An icon that does draw adds its row and the gap, and the stack recentres.
    #expect(withIcon.firstIndex { !$0.isEmpty } == 3)
    #expect(withIcon.lastIndex { !$0.isEmpty } == 7)
  }

  @Test
  func `search state draws the search icon row under the ascii and nerd font charsets`()
    async throws
  {
    let asciiRows = try await draw(
      { Empty.search(text: "deploy") }, columns: 40, rows: 12, profile: ascii)
    let nerd = try await draw(
      { Empty.search(text: "deploy") }, columns: 40, rows: 12,
      profile: TerminalProfile(colors: .none, glyphs: .nerdFont))
    #expect(asciiRows.joined().contains("[/]"))
    #expect(nerd.joined().contains("\u{F002}"))
    assertInlineSnapshot(of: asciiRows.joined(separator: "\n"), as: .lines) {
      """



                        [/]

              No results for "deploy"
          Check the spelling or try a new
                      search.




      """
    }
  }

  @Test
  func `error state draws a warning-toned icon above two actions`() async throws {
    let rows = try await draw(errorState, columns: 40, rows: 12)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """


                         ⚠

               Can't reach the server
        Changes are saved here and sent when
              the connection returns.

                 ▐Retry▌  Settings



      """
    }
    let styled = try await screen(of: errorState, columns: 40, rows: 12, profile: probe)
    assertInlineSnapshot(of: try styled.styledGridText(), as: .lines) {
      """
      ── chars ──


                         ⚠

               Can't reach the server
        Changes are saved here and sent when
              the connection returns.

                 ▐Retry▌  Settings
      ── style ──


      ...................A

      .........BBBBBBBBBBBBBBBBBBBBBB
      ..CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
      ........CCCCCCCCCCCCCCCCCCCCCCC
      ── legend ──
      .  default
      A  fg=warning
      B  fg=primary bold
      C  fg=secondary

      """
    }
  }

  @Test
  func `the error tone and the warning tone draw their own marks when no icon is named`()
    async throws
  {
    let rows = try await draw(
      {
        VStack(spacing: .none) {
          Empty("Failed", text: "Try again.").tone(.error)
          Empty("Careful", text: "Slowly.").tone(.warning)
        }
      }, columns: 20, rows: 10)
    #expect(rows[0].contains("✘"))
    #expect(rows[5].contains("⚠"))
  }

  // MARK: Looks

  @Test
  func `the inline look is one row, framed or not, at 80 columns`() async throws {
    let rows = try await draw(inlineLooks, columns: 80, rows: 6)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ╭──────────────────────────────────────────────────────────────────────────────╮
      │ Nothing matches “vale”                                               ▐Clear▌ │
      ╰──────────────────────────────────────────────────────────────────────────────╯
      ⚠ Offline  Could not reach vale-api                                    ▐↻ Retry▌


      """
    }
  }

  @Test
  func `the inline look drops its actions under the text at 40 columns`() async throws {
    let rows = try await draw(inlineLooks, columns: 40, rows: 6)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ╭──────────────────────────────────────╮
      │ Nothing matches “vale”       ▐Clear▌ │
      ╰──────────────────────────────────────╯
      ⚠ Offline  Could not reach vale-api
                                     ▐↻ Retry▌

      """
    }
  }

  @Test
  func `the inline look wraps its title and text past the icon when they pass the row`()
    async throws
  {
    let rows = try await draw(
      {
        VStack(spacing: .none) {
          Empty("No open incidents", icon: .check, text: "Last one closed 6 days ago.")
            .emptyStyle(.inline)
          Empty(icon: .search, text: "Nothing matches the filter “vale-booking-api”") {
            button("Clear")
          }
          .framed().emptyStyle(.inline)
        }
      }, columns: 40, rows: 7)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ✔ No open incidents  Last one closed 6
        days ago.
      ╭──────────────────────────────────────╮
      │ Nothing matches the filter           │
      │ “vale-booking-api”                   │
      │                              ▐Clear▌ │
      ╰──────────────────────────────────────╯
      """
    }
  }

  @Test
  func `the inline look under a fixed height keeps the actions' row and cuts the text`()
    async throws
  {
    let rows = try await draw(
      {
        Empty(
          "No open incidents", icon: .check,
          text: "Last one closed 6 days ago, by Ana, after a rollback."
        ) {
          button("Open")
        }
        .emptyStyle(.inline)
        .frame(height: 3)
      }, columns: 30, rows: 4)
    // The text wants three rows; the actions keep the third, so the text's second ends in
    // the truncation mark.
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ✔ No open incidents  Last one
        closed 6 days ago, by Ana, …
                              ▐Open▌

      """
    }
  }

  @Test
  func `the inline look honours a head truncation mode under a fixed height`()
    async throws
  {
    let rows = try await draw(
      {
        Empty("No open incidents", icon: .check, text: "Last one closed 6 days ago.")
          .emptyStyle(.inline)
          .truncationMode(.head)
          .frame(height: 1)
      }, columns: 30, rows: 2)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ✔ …Last one closed 6 days ago.

      """
    }
  }

  @Test
  func `the inline look in ASCII hangs its wrapped text past the icon's text form`()
    async throws
  {
    let rows = try await draw(
      {
        Empty("No open incidents", icon: .check, text: "Last one closed 6 days ago.")
          .emptyStyle(.inline)
      }, columns: 30, rows: 3, profile: ascii)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      [ok] No open incidents  Last
           one closed 6 days ago.

      """
    }
  }

  @Test
  func
    `the drop look is a dashed ring and a heavy dashed one when a file is over it at 80 columns`()
    async throws
  {
    let rows = try await draw(dropLooks, columns: 80, rows: 16)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
      ╎                                                                              ╎
      ╎                                      ▯                                       ╎
      ╎                                                                              ╎
      ╎                                No config yet                                 ╎
      ╎                    Drop a .toml file here, or ▐Create  n▌                    ╎
      ╎                                                                              ╎
      ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
      ╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍
      ╏                                                                              ╏
      ╏                                      ▯                                       ╏
      ╏                                                                              ╏
      ╏                                No config yet                                 ╏
      ╏                         Let go to import ▐Create  n▌                         ╏
      ╏                                                                              ╏
      ╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍
      """
    }
  }

  @Test
  func
    `the drop look is a dashed ring and a heavy dashed one when a file is over it at 40 columns`()
    async throws
  {
    let rows = try await draw(dropLooks, columns: 40, rows: 17)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
      ╎                                      ╎
      ╎                  ▯                   ╎
      ╎                                      ╎
      ╎            No config yet             ╎
      ╎      Drop a .toml file here, or      ╎
      ╎             ▐Create  n▌              ╎
      ╎                                      ╎
      ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
      ╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍
      ╏                                      ╏
      ╏                  ▯                   ╏
      ╏                                      ╏
      ╏            No config yet             ╏
      ╏     Let go to import ▐Create  n▌     ╏
      ╏                                      ╏
      ╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍╍
      """
    }
  }

  @Test
  func `a held drop zone draws its ring in accent and a dashed one in border`()
    async throws
  {
    let styled = try await screen(
      of: {
        VStack(spacing: .none) {
          Empty("a", text: "b").dropZone()
          Empty("a", text: "b").dropZone().over()
        }
      }, columns: 12, rows: 16, profile: probe)
    assertInlineSnapshot(of: try styled.styledGridText(), as: .lines) {
      """
      ── chars ──
      ╌╌╌╌╌╌╌╌╌╌╌╌
      ╎          ╎
      ╎    ▯     ╎
      ╎          ╎
      ╎    a     ╎
      ╎    b     ╎
      ╎          ╎
      ╌╌╌╌╌╌╌╌╌╌╌╌
      ╍╍╍╍╍╍╍╍╍╍╍╍
      ╏          ╏
      ╏    ▯     ╏
      ╏          ╏
      ╏    a     ╏
      ╏    b     ╏
      ╏          ╏
      ╍╍╍╍╍╍╍╍╍╍╍╍
      ── style ──
      AAAAAAAAAAAA
      A..........A
      A....B.....A
      A..........A
      A....C.....A
      A....B.....A
      A..........A
      AAAAAAAAAAAA
      DDDDDDDDDDDD
      D..........D
      D....B.....D
      D..........D
      D....C.....D
      D....B.....D
      D..........D
      DDDDDDDDDDDD
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=primary bold
      D  fg=accent

      """
    }
  }

  // MARK: Colour

  @Test
  func
    `the icon takes secondary, a tone icon its tone's role, the title is primary bold, the text secondary`()
    async throws
  {
    let styled = try await screen(
      of: {
        VStack(spacing: .none) {
          Empty("Title", icon: .mail, text: "Text")
          Empty("Warn", icon: .warning, text: "Text").tone(.warning)
        }
      }, columns: 12, rows: 10, profile: probe)
    assertInlineSnapshot(of: try styled.styledGridText(), as: .lines) {
      """
      ── chars ──
           ✉

         Title
          Text

           ⚠

          Warn
          Text
      ── style ──
      .....A

      ...BBBBB
      ....AAAA

      .....C

      ....BBBB
      ....AAAA
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary bold
      C  fg=warning

      """
    }
  }

  // MARK: Degradation

  @Test
  func `icons render their ASCII text forms when the icon catalog is ASCII`() async throws
  {
    let rows = try await draw(
      {
        VStack(spacing: .none) {
          Empty("Mail", icon: .mail, text: "Text")
          Empty("Warn", icon: .warning, text: "Text")
        }
      }, columns: 20, rows: 12, profile: ascii)
    #expect(rows.contains { $0.contains("[@]") })
    #expect(rows.contains { $0.contains("[!]") })
    #expect(isPrintableASCII(rows))
  }

  @Test
  func
    `the default inbox icon has no ASCII form, so its row and gap collapse, and file-plus is a plus`()
    async throws
  {
    let center = try await draw(
      { Empty("No bookings yet", text: "Add a slot.") }, columns: 24, rows: 6,
      profile: ascii)
    #expect(center.filter { !$0.isEmpty }.count == 2)
    let drop = try await draw(
      { Empty("No config", text: "Drop a file.").dropZone() }, columns: 20, rows: 8,
      profile: ascii)
    assertInlineSnapshot(of: drop.joined(separator: "\n"), as: .lines) {
      """
      +------------------+
      :                  :
      :        +         :
      :                  :
      :    No config     :
      :   Drop a file.   :
      :                  :
      +------------------+
      """
    }
  }

  @Test
  func `without colour the ring weight, the marks and the words carry everything`()
    async throws
  {
    let rows = try await draw(
      {
        VStack(spacing: .none) {
          Empty("a", text: "b").dropZone().over()
          Empty("c", text: "d").tone(.warning)
        }
      }, columns: 12, rows: 12)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ╍╍╍╍╍╍╍╍╍╍╍╍
      ╏          ╏
      ╏    ▯     ╏
      ╏          ╏
      ╏    a     ╏
      ╏    b     ╏
      ╏          ╏
      ╍╍╍╍╍╍╍╍╍╍╍╍
           ⚠

           c
           d
      """
    }
  }

  // MARK: Pointer

  @Test
  func `an empty state owns no keys, responder or pointer regions`() throws {
    let graph = ViewGraph(root: { mail() }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()
    let empty = try #require(
      graph.describedNodes().first { $0.viewDescription?.role == "empty" })

    #expect(
      try graph.deliver(DescribedEvent(name: "activate"), to: empty.identity) == .ignored)
    #expect(
      try graph.deliver(DescribedEvent(name: "select"), to: empty.identity) == .ignored)
    #expect(graph.dispatch(.key(Key(code: .enter))) == .ignored)
    #expect(graph.dispatch(.key(Key(code: .tab))) == .ignored)
    let click = TerminalPosition(column: 19, row: 3)
    #expect(
      graph.dispatch(.mouse(MouseEvent(kind: .press(.left), position: click))) == .ignored
    )
  }

  @Test
  func `the description breaks a row at a tab, which draws nothing`() async throws {
    let rows = try await draw(
      { Empty("T", text: "hello\tworld") }, columns: 8, rows: 5)
    #expect(
      rows.filter { $0.contains("o") }.map { $0.trimmingCharacters(in: .whitespaces) }
        == ["hello", "world"])
  }

  @Test(arguments: ["\u{2028}", "\u{2029}"])
  func `the description starts a line at a line or paragraph separator`(
    separator: String
  ) async throws {
    let rows = try await draw(
      { Empty("T", text: "hello\(separator)world") }, columns: 30, rows: 5)
    #expect(
      rows.filter { $0.contains("o") }.map { $0.trimmingCharacters(in: .whitespaces) }
        == ["hello", "world"])
  }
}
