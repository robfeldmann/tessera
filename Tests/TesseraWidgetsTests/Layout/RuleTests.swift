import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite
struct `Rule drawing` {
  private let hairline80 = String(repeating: "─", count: 80)

  @Test
  func `a bare rule is a hairline the full width`() {
    #expect(drawnText(Rule(), columns: 80, rows: 1) == hairline80)
    #expect(drawnText(Rule(), columns: 40, rows: 1) == String(repeating: "─", count: 40))
  }

  @Test
  func `a label sits centred in the line one cell clear of it`() {
    #expect(
      drawnText(Rule("Yesterday"), columns: 80, rows: 1)
        == String(repeating: "─", count: 34) + " Yesterday "
        + String(repeating: "─", count: 35))
    #expect(
      drawnText(Rule("Yesterday"), columns: 40, rows: 1)
        == String(repeating: "─", count: 14) + " Yesterday "
        + String(repeating: "─", count: 15))
  }

  @Test
  func `a time follows the label after a separator`() {
    #expect(
      drawnText(Rule("Checkpoint 4", time: "14:10"), columns: 40, rows: 1)
        == "───────── Checkpoint 4 · 14:10 ─────────")
  }

  @Test
  func `an end control sits after the line at the right edge`() {
    let rule = Rule("Checkpoint 4", time: "14:10") { TextRows("Open") }
    #expect(
      drawnText(rule, columns: 80, rows: 1)
        == "────────────────────────── Checkpoint 4 · 14:10 ─────────────────────────── Open"
    )
    #expect(
      drawnText(rule, columns: 40, rows: 1)
        == "────── Checkpoint 4 · 14:10 ─────── Open")
  }

  @Test
  func `a label too long for the line is cut and the line keeps a cell each side`() {
    let drawn = drawnText(
      Rule("History trimmed · 96k → 22k"), columns: 20, rows: 2)
    #expect(drawn.hasPrefix("─ History trimmed"))
  }

  /// The rule drawn in each width from 0 to 40 columns, one row of text each.
  private func rows(of rule: Rule<EmptyView>) -> String {
    (0...40).map { "\($0): |\(drawnText(rule, columns: $0, rows: 1))|" }.joined(
      separator: "\n")
  }

  /// What a line rule shows besides its hairline, its blanks and its ellipsis, in each
  /// width from 0 to 40 columns.
  private func shown(of rule: Rule<EmptyView>) -> [String] {
    (0...40).map { columns in
      drawnText(rule, columns: columns, rows: 1).filter { !"─ …".contains($0) }
    }
  }

  /// Whether `short` is `long` with characters left out.
  private func isSubsequence(_ short: String, of long: String) -> Bool {
    var rest = long[...]
    for character in short {
      guard let found = rest.firstIndex(of: character) else {
        return false
      }
      rest = rest[rest.index(after: found)...]
    }
    return true
  }

  @Test
  func `a line with an icon, a label and a time gives way from the label to the icon`() {
    let rule = Rule("History trimmed · 96k → 22k", icon: .warning, time: "14:02")
    assertInlineSnapshot(of: rows(of: rule), as: .lines) {
      """
      0: ||
      1: |─|
      2: |──|
      3: |───|
      4: |────|
      5: |─────|
      6: |──────|
      7: |───────|
      8: |────────|
      9: |─────────|
      10: |──────────|
      11: |───────────|
      12: |─ History… ─|
      13: |─ History… ──|
      14: |─ ⚠ History… ─|
      15: |─ ⚠ History… ──|
      16: |── ⚠ History… ──|
      17: |── ⚠ History… ───|
      18: |─── ⚠ History… ───|
      19: |─── ⚠ History… ────|
      20: |──── ⚠ History… ────|
      21: |──── ⚠ History… ─────|
      22: |─ ⚠ History… · 14:02 ─|
      23: |─ ⚠ History … · 14:02 ─|
      24: |─ ⚠ History t… · 14:02 ─|
      25: |─ ⚠ History tr… · 14:02 ─|
      26: |─ ⚠ History tri… · 14:02 ─|
      27: |─ ⚠ History trim… · 14:02 ─|
      28: |─ ⚠ History trimm… · 14:02 ─|
      29: |─ ⚠ History trimme… · 14:02 ─|
      30: |─ ⚠ History trimmed… · 14:02 ─|
      31: |─ ⚠ History trimmed … · 14:02 ─|
      32: |─ ⚠ History trimmed ·… · 14:02 ─|
      33: |─ ⚠ History trimmed · … · 14:02 ─|
      34: |─ ⚠ History trimmed · 9… · 14:02 ─|
      35: |─ ⚠ History trimmed · 96… · 14:02 ─|
      36: |─ ⚠ History trimmed · 96k… · 14:02 ─|
      37: |─ ⚠ History trimmed · 96k … · 14:02 ─|
      38: |─ ⚠ History trimmed · 96k →… · 14:02 ─|
      39: |─ ⚠ History trimmed · 96k → … · 14:02 ─|
      40: |─ ⚠ History trimmed · 96k → 2… · 14:02 ─|
      """
    }
  }

  @Test
  func `a line with no label gives up its time whole and then its icon`() {
    let rule = Rule(icon: .warning, time: "14:02")
    assertInlineSnapshot(of: rows(of: rule), as: .lines) {
      """
      0: ||
      1: |─|
      2: |──|
      3: |───|
      4: |────|
      5: |─ ⚠ ─|
      6: |─ ⚠ ──|
      7: |── ⚠ ──|
      8: |── ⚠ ───|
      9: |─── ⚠ ───|
      10: |─── ⚠ ────|
      11: |──── ⚠ ────|
      12: |──── ⚠ ─────|
      13: |─ ⚠ · 14:02 ─|
      14: |─ ⚠ · 14:02 ──|
      15: |── ⚠ · 14:02 ──|
      16: |── ⚠ · 14:02 ───|
      17: |─── ⚠ · 14:02 ───|
      18: |─── ⚠ · 14:02 ────|
      19: |──── ⚠ · 14:02 ────|
      20: |──── ⚠ · 14:02 ─────|
      21: |───── ⚠ · 14:02 ─────|
      22: |───── ⚠ · 14:02 ──────|
      23: |────── ⚠ · 14:02 ──────|
      24: |────── ⚠ · 14:02 ───────|
      25: |─────── ⚠ · 14:02 ───────|
      26: |─────── ⚠ · 14:02 ────────|
      27: |──────── ⚠ · 14:02 ────────|
      28: |──────── ⚠ · 14:02 ─────────|
      29: |───────── ⚠ · 14:02 ─────────|
      30: |───────── ⚠ · 14:02 ──────────|
      31: |────────── ⚠ · 14:02 ──────────|
      32: |────────── ⚠ · 14:02 ───────────|
      33: |─────────── ⚠ · 14:02 ───────────|
      34: |─────────── ⚠ · 14:02 ────────────|
      35: |──────────── ⚠ · 14:02 ────────────|
      36: |──────────── ⚠ · 14:02 ─────────────|
      37: |───────────── ⚠ · 14:02 ─────────────|
      38: |───────────── ⚠ · 14:02 ──────────────|
      39: |────────────── ⚠ · 14:02 ──────────────|
      40: |────────────── ⚠ · 14:02 ───────────────|
      """
    }
  }

  @Test
  func `a line with only a label cuts it to eight cells and then drops it`() {
    let rule = Rule("History trimmed · 96k → 22k")
    assertInlineSnapshot(of: rows(of: rule), as: .lines) {
      """
      0: ||
      1: |─|
      2: |──|
      3: |───|
      4: |────|
      5: |─────|
      6: |──────|
      7: |───────|
      8: |────────|
      9: |─────────|
      10: |──────────|
      11: |───────────|
      12: |─ History… ─|
      13: |─ History … ─|
      14: |─ History t… ─|
      15: |─ History tr… ─|
      16: |─ History tri… ─|
      17: |─ History trim… ─|
      18: |─ History trimm… ─|
      19: |─ History trimme… ─|
      20: |─ History trimmed… ─|
      21: |─ History trimmed … ─|
      22: |─ History trimmed ·… ─|
      23: |─ History trimmed · … ─|
      24: |─ History trimmed · 9… ─|
      25: |─ History trimmed · 96… ─|
      26: |─ History trimmed · 96k… ─|
      27: |─ History trimmed · 96k … ─|
      28: |─ History trimmed · 96k →… ─|
      29: |─ History trimmed · 96k → … ─|
      30: |─ History trimmed · 96k → 2… ─|
      31: |─ History trimmed · 96k → 22k ─|
      32: |─ History trimmed · 96k → 22k ──|
      33: |── History trimmed · 96k → 22k ──|
      34: |── History trimmed · 96k → 22k ───|
      35: |─── History trimmed · 96k → 22k ───|
      36: |─── History trimmed · 96k → 22k ────|
      37: |──── History trimmed · 96k → 22k ────|
      38: |──── History trimmed · 96k → 22k ─────|
      39: |───── History trimmed · 96k → 22k ─────|
      40: |───── History trimmed · 96k → 22k ──────|
      """
    }
  }

  @Test
  func `a label shorter than eight cells is never cut before the rest drops`() {
    let rule = Rule("Done", icon: .warning, time: "14:02")
    assertInlineSnapshot(of: rows(of: rule), as: .lines) {
      """
      0: ||
      1: |─|
      2: |──|
      3: |───|
      4: |────|
      5: |─────|
      6: |──────|
      7: |───────|
      8: |─ Done ─|
      9: |─ Done ──|
      10: |─ ⚠ Done ─|
      11: |─ ⚠ Done ──|
      12: |── ⚠ Done ──|
      13: |── ⚠ Done ───|
      14: |─── ⚠ Done ───|
      15: |─── ⚠ Done ────|
      16: |──── ⚠ Done ────|
      17: |──── ⚠ Done ─────|
      18: |─ ⚠ Done · 14:02 ─|
      19: |─ ⚠ Done · 14:02 ──|
      20: |── ⚠ Done · 14:02 ──|
      21: |── ⚠ Done · 14:02 ───|
      22: |─── ⚠ Done · 14:02 ───|
      23: |─── ⚠ Done · 14:02 ────|
      24: |──── ⚠ Done · 14:02 ────|
      25: |──── ⚠ Done · 14:02 ─────|
      26: |───── ⚠ Done · 14:02 ─────|
      27: |───── ⚠ Done · 14:02 ──────|
      28: |────── ⚠ Done · 14:02 ──────|
      29: |────── ⚠ Done · 14:02 ───────|
      30: |─────── ⚠ Done · 14:02 ───────|
      31: |─────── ⚠ Done · 14:02 ────────|
      32: |──────── ⚠ Done · 14:02 ────────|
      33: |──────── ⚠ Done · 14:02 ─────────|
      34: |───────── ⚠ Done · 14:02 ─────────|
      35: |───────── ⚠ Done · 14:02 ──────────|
      36: |────────── ⚠ Done · 14:02 ──────────|
      37: |────────── ⚠ Done · 14:02 ───────────|
      38: |─────────── ⚠ Done · 14:02 ───────────|
      39: |─────────── ⚠ Done · 14:02 ────────────|
      40: |──────────── ⚠ Done · 14:02 ────────────|
      """
    }
  }

  @Test
  func `widening a line never removes a character that was showing`() {
    for rule in [
      Rule("History trimmed · 96k → 22k", icon: .warning, time: "14:02"),
      Rule(icon: .warning, time: "14:02"),
      Rule("History trimmed · 96k → 22k"),
      Rule("History trimmed · 96k → 22k", time: "14:02"),
      Rule("Done", icon: .warning, time: "14:02"),
      Rule(time: "14:02"),
    ] {
      let marks = shown(of: rule)
      for columns in 1...40 {
        #expect(
          isSubsequence(marks[columns - 1], of: marks[columns]),
          "\(marks[columns - 1]) → \(marks[columns]) at \(columns) columns")
      }
    }
  }

  @Test
  func `a time is shown whole or not at all and a label is never a bare ellipsis`() {
    let time = "14:02"
    for rule in [
      Rule("History trimmed · 96k → 22k", icon: .warning, time: time),
      Rule(icon: .warning, time: time),
      Rule(time: time),
    ] {
      for columns in 0...40 {
        let line = drawnText(rule, columns: columns, rows: 1)
        #expect(
          line.contains(time) || !line.contains("14"), "\(line) at \(columns) columns")
      }
    }
    let label = Rule("History trimmed · 96k → 22k", icon: .warning)
    for columns in 0...40 {
      let line = drawnText(label, columns: columns, rows: 1).filter { !"─ ".contains($0) }
      #expect(line != "…" && line != "⚠…", "\(line) at \(columns) columns")
    }
  }

  @Test
  func `a note puts the time at the right edge`() {
    let rule = Rule("Kai joined the meeting", time: "14:01").kind(.note)
    #expect(
      drawnText(rule, columns: 80, rows: 1)
        == "Kai joined the meeting" + String(repeating: " ", count: 53) + "14:01")
    #expect(
      drawnText(rule, columns: 40, rows: 1)
        == "Kai joined the meeting" + String(repeating: " ", count: 13) + "14:01")
  }

  @Test
  func `a note with an end is framed and the end follows the time`() {
    let rule = Rule("Save point 3", time: "14:02") { TextRows("Restore") }.kind(.note)
    #expect(
      drawnText(rule, columns: 40, rows: 3)
        == """
        ╭──────────────────────────────────────╮
        │ Save point 3          14:02  Restore │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a pin is a tee and a label on a raised pill with the end after it`() {
    let rule = Rule("Joined", time: "14:05") { TextRows("Restore") }.kind(.pin)
    #expect(drawnText(rule, columns: 40, rows: 1) == "├─ Joined · 14:05  Restore")
  }

  /// The rule drawn in each width from 1 to 40 columns on an ASCII terminal, which has no
  /// terminal of no columns.
  private func asciiRows(of rule: Rule<EmptyView>) async throws -> String {
    var lines: [String] = []
    for columns in 1...40 {
      let screen = try await screen(
        of: { rule }, columns: columns, rows: 1, profile: TerminalProfile(glyphs: .ascii))
      lines.append("\(columns): |\(screen.textRows.joined())|")
    }
    return lines.joined(separator: "\n")
  }

  @Test
  func `in ascii a three cell icon and the cut mark give way in the same order`()
    async throws
  {
    let rule = Rule("History trimmed · 96k → 22k", icon: .warning, time: "14:02")
    let rows = try await asciiRows(of: rule)
    assertInlineSnapshot(of: rows, as: .lines) {
      """
      1: |-|
      2: |--|
      3: |---|
      4: |----|
      5: |-----|
      6: |------|
      7: |-------|
      8: |--------|
      9: |---------|
      10: |----------|
      11: |-----------|
      12: |- History~ -|
      13: |- History~ --|
      14: |-- History~ --|
      15: |-- History~ ---|
      16: |- [!] History~ -|
      17: |- [!] History~ --|
      18: |-- [!] History~ --|
      19: |-- [!] History~ ---|
      20: |--- [!] History~ ---|
      21: |--- [!] History~ ----|
      22: |---- [!] History~ ----|
      23: |---- [!] History~ -----|
      24: |- [!] History~ | 14:02 -|
      25: |- [!] History ~ | 14:02 -|
      26: |- [!] History t~ | 14:02 -|
      27: |- [!] History tr~ | 14:02 -|
      28: |- [!] History tri~ | 14:02 -|
      29: |- [!] History trim~ | 14:02 -|
      30: |- [!] History trimm~ | 14:02 -|
      31: |- [!] History trimme~ | 14:02 -|
      32: |- [!] History trimmed~ | 14:02 -|
      33: |- [!] History trimmed ~ | 14:02 -|
      34: |- [!] History trimmed ·~ | 14:02 -|
      35: |- [!] History trimmed · ~ | 14:02 -|
      36: |- [!] History trimmed · 9~ | 14:02 -|
      37: |- [!] History trimmed · 96~ | 14:02 -|
      38: |- [!] History trimmed · 96k~ | 14:02 -|
      39: |- [!] History trimmed · 96k ~ | 14:02 -|
      40: |- [!] History trimmed · 96k →~ | 14:02 -|
      """
    }
  }

  @Test
  func `in ascii an icon with no glyph leaves no separator before the time`() async throws
  {
    let rule = Rule(icon: .lock, time: "14:02")
    let screen = try await screen(
      of: { rule }, columns: 20, rows: 1, profile: TerminalProfile(glyphs: .ascii))
    #expect(screen.textRows == ["------ 14:02 -------"])
  }

  @Test
  func `in ascii a pinned icon with no glyph leaves no separator before the time`()
    async throws
  {
    let rule = Rule(icon: .history, time: "14:02").kind(.pin)
    let screen = try await screen(
      of: { rule }, columns: 20, rows: 1, profile: TerminalProfile(glyphs: .ascii))
    #expect(screen.textRows == ["+- 14:02"])
  }

  /// A real terminal leaves `primary` empty, which is a frame style all the same.
  @Test(arguments: [nil, Tone.neutral, .user])
  func `a framed note rings in its tone, primary as the terminal's own style`(
    tone: Tone?
  ) async throws {
    // With no colour the untoned frame is the dim of `border`, a toned one plain.
    for profile in [TerminalProfile(colors: .truecolor, theme: .dark), TerminalProfile()]
    {
      let grid = try await screen(
        of: {
          Rule("Saved") { TextRows("Restore") }.kind(.note).tone(tone)
        }, columns: 30, rows: 3, profile: profile)
      // The top corner and edge, a side, and the bottom edge.
      let ring = [(0, 0), (15, 0), (0, 1), (29, 1), (15, 2)]
      let styles = Set(
        ring.map { column, row in
          grid.styleRuns.first {
            $0.row == row && ($0.column..<($0.column + $0.columns)).contains(column)
          }?.style ?? ""
        })
      #expect(styles.count == 1, "\(styles)")
      // Untoned it is the `border` role's.
      #expect(styles.first?.isEmpty == (tone != nil), "\(styles)")
    }
  }

  @Test
  func `ascii folds the hairline and the tee`() async throws {
    let picture = try await drawnPicture(
      VStack(spacing: .none) {
        Rule("Yesterday")
        Rule("Save point", time: "14:02").kind(.pin)
      },
      columns: 30, rows: 2, profile: .ascii)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      --------- Yesterday ----------
      +- Save point | 14:02
      ── style ──
      AAAAAAAAA.BBBBBBBBB.AAAAAAAAAA
      AACDDDDDDDDDDCDCEEEEEC
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  bg=surface
      D  fg=secondary bg=surface
      E  fg=secondary bg=surface dim

      """
    }
  }

  @Test
  func `with no colour a toned pin is marked by its tee and its pill in reverse`()
    async throws
  {
    let picture = try await drawnPicture(
      VStack(spacing: .none) {
        Rule("Yesterday").tone(.warning)
        Rule("Save point", time: "14:02").kind(.pin).tone(.warning)
      },
      columns: 30, rows: 2, profile: .noColor)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ───────── Yesterday ──────────
      ├─ Save point · 14:02
      ── style ──
      ..........AAAAAAAAA
      ..BCCCCCCCCCCBCBCCCCCB
      ── legend ──
      .  default
      A  dim
      B  reverse
      C  dim reverse

      """
    }
  }

  @Test
  func `a tone colours the line and the pill`() async throws {
    let picture = try await drawnPicture(
      VStack(spacing: .none) {
        Rule("Yesterday", time: "12:00").tone(.warning)
        Rule("Save point", time: "14:02").kind(.pin).tone(.warning)
        Rule("Plain", time: "14:03").kind(.pin)
      },
      columns: 30, rows: 3, profile: .roles)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ───── Yesterday · 12:00 ──────
      ├─ Save point · 14:02
      ├─ Plain · 14:03
      ── style ──
      AAAAA.BBBBBBBBB.B.CCCCC.AAAAAA
      AADEEEEEEEEEEDEDFFFFFD
      GGHIIIIIHIHJJJJJH
      ── legend ──
      .  default
      A  fg=warning
      B  fg=secondary
      C  fg=secondary dim
      D  fg=warning bg=faint(warning)
      E  fg=secondary bg=faint(warning)
      F  fg=secondary bg=faint(warning) dim
      G  fg=border
      H  bg=surface
      I  fg=secondary bg=surface
      J  fg=secondary bg=surface dim

      """
    }
  }
}
