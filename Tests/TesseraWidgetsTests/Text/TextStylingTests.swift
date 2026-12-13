import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The Text kind, which the core text view of the same name would hide.
private typealias Text = TesseraWidgets.Text

/// A terminal that tells every role apart.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal without colour, drawing in `glyphs`.
private func monochrome(_ glyphs: TerminalGlyphs) -> TerminalProfile {
  TerminalProfile(colors: .none, glyphs: glyphs)
}

private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}

/// The tone, key, icon and mark tokens of the page's `tokens` state, in four rows.
@MainActor
private func tokens() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Text(
      span("muted", .muted), span(" "), span("strong", .strong), span(" "),
      span("link", .link), span(" "), span("mark", .mark), span(" "),
      span("strong mark", .strong, .mark), span(" "), span("error mark", .error, .mark))
    Text(
      span("ctrl+r", .key), span(" "), span("shift+enter", .key), span(" "),
      span("Tab to accept", .key), span(" "), span("code", .code))
    Text(
      span("\u{F00C}", .icon, .success), span("done"), span(" "),
      span("\u{F07B}", .icon), span("dir"), span(" "), span("\u{F00D}", .icon, .error),
      span("closed"))
    Text(
      span("~/src/views/", .path), span("Text.swift", .path), span(" "),
      span("-removed", .del), span(" "), span("+added", .ins))
  }
}

@MainActor
@Suite
struct `Text styling` {
  @Test
  func `the token rows draw in cells and in roles on a terminal that tells roles apart`()
    async throws
  {
    let wide = try await screen(of: tokens, columns: 80, rows: 4, profile: probe)
    assertInlineSnapshot(of: try wide.styledGridText(), as: .lines) {
      """
      ── chars ──
      muted strong link mark strong mark error mark
       ⌃R   ⇧⏎   Tab to accept  code
      ✔ done dir ✘ closed
      ~/src/views/Text.swift -removed +added
      ── style ──
      AAAAABCCCCCCBDDDDBEEEEBFFFFFFFFFFFBGGGGGGGGGG
      HHHHBHHHHBHHHHHHHHHHHHHHHBIIII
      JBBBBBBBBBBKBBBBBBB
      AAAAAAAAAAAABBBBBBBBBBBLLLLLLLLBJJJJJJ
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=primary bold
      D  fg=accent underline
      E  fg=primary bg=faint(accent)
      F  fg=primary bg=faint(accent) bold
      G  fg=error bg=faint(accent)
      H  fg=primary bg=surface
      I  fg=warning bg=surface
      J  fg=success
      K  fg=error
      L  fg=error strikethrough

      """
    }
    let narrow = try await screen(of: tokens, columns: 40, rows: 8, profile: probe)
    assertInlineSnapshot(of: try narrow.styledGridText(), as: .lines) {
      """
      ── chars ──
      muted strong link mark strong mark error
      mark
       ⌃R   ⇧⏎   Tab to accept  code
      ✔ done dir ✘ closed
      ~/src/views/Text.swift -removed +added
      ── style ──
      AAAAABCCCCCCBDDDDBEEEEBFFFFFFFFFFFBGGGGG
      GGGG
      HHHHBHHHHBHHHHHHHHHHHHHHHBIIII
      JBBBBBBBBBBKBBBBBBB
      AAAAAAAAAAAABBBBBBBBBBBLLLLLLLLBJJJJJJ
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=primary bold
      D  fg=accent underline
      E  fg=primary bg=faint(accent)
      F  fg=primary bg=faint(accent) bold
      G  fg=error bg=faint(accent)
      H  fg=primary bg=surface
      I  fg=warning bg=surface
      J  fg=success
      K  fg=error
      L  fg=error strikethrough

      """
    }
  }

  @Test
  func `without colour the tokens keep their attributes and a keycap keeps its padding`()
    async throws
  {
    let wide = try await screen(
      of: tokens, columns: 80, rows: 4, profile: monochrome(.unicode))
    assertInlineSnapshot(of: try wide.styledGridText(), as: .lines) {
      """
      ── chars ──
      muted strong link mark strong mark error mark
       ⌃R   ⇧⏎   Tab to accept  code
      ✔ done dir ✘ closed
      ~/src/views/Text.swift -removed +added
      ── style ──
      AAAAA.BBBBBB.CCCC.DDDD.EEEEEEEEEEE.DDDDDDDDDD


      AAAAAAAAAAAA...........FFFFFFFF
      ── legend ──
      .  default
      A  dim
      B  bold
      C  bold underline
      D  reverse
      E  bold reverse
      F  strikethrough

      """
    }
    let narrow = try await screen(
      of: tokens, columns: 40, rows: 8, profile: monochrome(.unicode))
    assertInlineSnapshot(of: try narrow.styledGridText(), as: .lines) {
      """
      ── chars ──
      muted strong link mark strong mark error
      mark
       ⌃R   ⇧⏎   Tab to accept  code
      ✔ done dir ✘ closed
      ~/src/views/Text.swift -removed +added
      ── style ──
      AAAAA.BBBBBB.CCCC.DDDD.EEEEEEEEEEE.DDDDD
      DDDD


      AAAAAAAAAAAA...........FFFFFFFF
      ── legend ──
      .  default
      A  dim
      B  bold
      C  bold underline
      D  reverse
      E  bold reverse
      F  strikethrough

      """
    }
  }

  @Test
  func
    `in ASCII keycaps are words, the path and the cut mark are ASCII, and icons are names`()
    async throws
  {
    let wide = try await screen(
      of: tokens, columns: 80, rows: 4, profile: monochrome(.ascii))
    assertInlineSnapshot(of: wide.textRows.joined(separator: "\n"), as: .lines) {
      """
      muted strong link mark strong mark error mark
       ctrl+R   shift+enter   Tab to accept  code
      [ok] done [D] dir [!!] closed
      ~/src/views/Text.swift -removed +added
      """
    }
    let narrow = try await screen(
      of: tokens, columns: 40, rows: 8, profile: monochrome(.ascii))
    assertInlineSnapshot(of: narrow.textRows.joined(separator: "\n"), as: .lines) {
      """
      muted strong link mark strong mark error
      mark
       ctrl+R   shift+enter   Tab to accept
      code
      [ok] done [D] dir [!!] closed
      ~/src/views/Text.swift -removed +added


      """
    }
    for screen in [wide, narrow] {
      #expect(
        screen.textRows.allSatisfy { $0.utf8.allSatisfy { (0x20...0x7E).contains($0) } })
    }
  }

  @Test
  func
    `a Nerd Font draws an icon as written and every other charset draws its own glyph`()
    async throws
  {
    let icons: @MainActor @Sendable () -> Text = {
      Text(
        span("\u{F00D}", .icon, .error), span("closed"), span(" "),
        span("\u{F071}", .icon), span("warn"))
    }
    for (glyphs, expected) in [
      (TerminalGlyphs.nerdFont, "\u{F00D} closed \u{F071} warn"),
      (.unicode, "✘ closed ⚠ warn"),
      (.ascii, "[!!] closed [!] warn"),
    ] {
      let screen = try await screen(
        of: icons, columns: 30, rows: 1, profile: monochrome(glyphs))
      #expect(screen.textRows.first?.trimmingTrailingSpaces == expected, "\(glyphs)")
    }
  }

  @Test
  func
    `a mark that cuts the start stands in the span beside it, not in the label it hides`()
    async throws
  {
    let cut: @MainActor @Sendable () -> Text = {
      Text(span("end    ", .dim), span("Scanning the project for symbols and imports"))
        .wrap(.none).truncationMode(.start)
    }
    let screen = try await screen(of: cut, columns: 24, rows: 1, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      …for symbols and imports
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=primary

      """
    }
  }

  @Test
  func
    `a mark in a toned span takes that span's style and a mark on light slots is reversed`()
    async throws
  {
    let cut: @MainActor @Sendable () -> Text = {
      Text(span("ok ", .success), span("error text that is long", .error)).lineLimit(1)
    }
    let derived = try await screen(of: cut, columns: 12, rows: 1, profile: probe)
    assertInlineSnapshot(of: try derived.styledGridText(), as: .lines) {
      """
      ── chars ──
      ok error…
      ── style ──
      AAABBBBBB
      ── legend ──
      .  default
      A  fg=success
      B  fg=error

      """
    }
    let light = try await screen(
      of: { Text(span("mark", .mark)) }, columns: 8, rows: 1,
      profile: TerminalProfile(colors: .ansi16, theme: .light))
    assertInlineSnapshot(of: try light.styledGridText(), as: .lines) {
      """
      ── chars ──
      mark
      ── style ──
      AAAA
      ── legend ──
      .  default
      A  reverse

      """
    }
  }
}

extension String {
  fileprivate var trimmingTrailingSpaces: String {
    String(reversed().drop { $0 == " " }.reversed())
  }
}
