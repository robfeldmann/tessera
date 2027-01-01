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

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

/// A label in `secondary`, as the muted text span after a combination draws.
private struct MutedLabel: View {
  let text: String

  var body: some View {
    EnvironmentReader { environment in
      TextRows(text, style: environment.styleRoles[.secondary])
    }
  }
}

/// `content` with its text in `role`, as a container that colours its text gives it.
private struct InRole<Content: View>: View {
  let role: StyleRole
  @ViewBuilder let content: Content

  var body: some View {
    EnvironmentReader { environment in
      content.style(environment.styleRoles[role])
    }
  }
}

/// The kbd page's `default` state: a combination and its label, then the modifier, named,
/// and letter keys, and a combination with an accessible name.
@MainActor
@ViewBuilder
private func keyCapsDefault() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    HStack(alignment: .center, spacing: .sm) {
      KeyCaps("cmd", "shift", "p")
      MutedLabel(text: "quick switcher")
    }
    KeyCaps([
      "ctrl", "control", "alt", "option", "opt", "shift",
      "cmd", "command", "meta", "super", "win",
    ])
    KeyCaps([
      "enter", "return", "esc", "escape", "tab", "backspace", "delete", "del", "space",
      "up", "down", "left", "right", "pageup", "pagedown", "home", "end",
    ])
    KeyCaps(["o", "/", "f1", "f5", "f24", "fn", "\u{2318}"])
    KeyCaps("ctrl", "o").accessibilityLabel("Control O")
  }
}

/// A check and an x around icons that have no glyph in any charset.
@MainActor
private func iconsWithNoGlyph() -> some View {
  HStack(spacing: .sm) {
    Icon(.check)
    Icon(.app("bun"))
    Icon(.app("logo"))
    Icon(.app("no-such-name"))
    Icon(.xmark)
  }
}

/// A ring, a rule, a cut line, and a kind drawn as its fallback box: the drawings that
/// read the charset for their own glyphs.
@MainActor
private func charsetReaders() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Text("ring").border(.rounded)
    Divider()
    Text("a line too long to fit").lineLimit(1)
    Fixture("new") {}
  }
}

/// Whether every row holds only printable ASCII bytes.
private func isPrintableASCII(_ rows: [String]) -> Bool {
  rows.allSatisfy { $0.utf8.allSatisfy { (0x20...0x7E).contains($0) } }
}

@MainActor
@Suite
struct `Icon and kbd` {
  // MARK: KeyCaps

  @Test
  func `without colour a keycap keeps its padding cells, so keys stay one gap apart`()
    async throws
  {
    let screen = try await screen(
      of: { KeyCaps("cmd", "shift", "p") }, columns: 40, rows: 1,
      profile: TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"]))
    #expect(screen.textRows == [" ⌘   ⇧   P"])
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
       ⌘   ⇧   P
      ── style ──
      ── legend ──
      .  default

      """
    }
  }

  @Test
  func `in ASCII the keys are words and every byte is printable ASCII`() async throws {
    let screen = try await screen(
      of: keyCapsDefault, columns: 80, rows: 7, profile: ascii)
    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
       cmd   shift   P   quick switcher
       ctrl   ctrl   alt   alt   alt   shift   cmd   cmd   cmd   cmd   cmd
       enter   enter   esc   esc   tab   bksp   del   del   space   ^   v   <   >
       pgup   pgdn   home   end
       O   /   F1   F5   F24   fn   cmd
       ctrl   O

      """
    }
    #expect(isPrintableASCII(screen.textRows))
  }

  @Test
  func `a combination wider than the view breaks between keycaps`() async throws {
    let screen = try await screen(
      of: { KeyCaps("backspace", "space", "space") }, columns: 12, rows: 3)
    #expect(screen.textRows == [" ⌫   space", " space", ""])
  }

  // MARK: Icon

  @Test
  func `an icon is never shrunk below its glyph in a row short of room`() async throws {
    let none = ProposedSize(width: 0, height: nil)
    #expect(measuredSize(Icon(.lightbulb), none).columns == 1)
    #expect(measuredSize(Icon(.check), .unspecified).columns == 1)

    let screen = try await screen(
      of: {
        HStack(alignment: .start, spacing: .sm) {
          Icon(.lightbulb)
          Text("a long text that wraps in the room the icon leaves it").wrap(.word)
        }
      }, columns: 20, rows: 4)
    #expect(screen.textRows[0].hasPrefix("☀  a long text"))
  }

  @Test
  func `an icon draws its glyph in the current text colour`() async throws {
    let screen = try await screen(
      of: { InRole(role: .success) { Icon(.check) } }, columns: 4, rows: 1, profile: probe
    )
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      ✔
      ── style ──
      A
      ── legend ──
      .  default
      A  fg=success

      """
    }
  }

  @Test
  func `an icon draws in its tone, whatever text style is around it`() async throws {
    let screen = try await screen(
      of: {
        InRole(role: .success) {
          HStack(spacing: .none) {
            Icon(.check).tone(.error)
            Icon(.check).tone(.error).foreground(.indexed(4))
            Icon(.check).tone(.error).disabledContent()
            Icon(.check)
          }
        }
      }, columns: 4, rows: 1, profile: probe
    )
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      ✔✔✔✔
      ── style ──
      AAAB
      ── legend ──
      .  default
      A  fg=error
      B  fg=success

      """
    }
  }

  @Test
  func `under a Nerd Font an icon is its glyph and one blank cell`() async throws {
    let screen = try await screen(
      of: {
        HStack(spacing: .none) {
          Icon(.check)
          Icon(.app("pi"))
          Icon(.xmark)
        }
      },
      columns: 10, rows: 1, profile: TerminalProfile(glyphs: .nerdFont))
    #expect(screen.textRows == ["\u{F00C} π\u{F00D}"])
  }

  @Test
  func
    `under a Nerd Font borders, rules, the cut mark, and fallback boxes draw in Unicode`()
    async throws
  {
    let nerdFont = try await screen(
      of: charsetReaders, columns: 14, rows: 8,
      profile: TerminalProfile(colors: .none, glyphs: .nerdFont))
    let unicode = try await screen(
      of: charsetReaders, columns: 14, rows: 8,
      profile: TerminalProfile(colors: .none, glyphs: .unicode))

    #expect(nerdFont.textRows == unicode.textRows)
    assertInlineSnapshot(of: nerdFont.textRows.joined(separator: "\n"), as: .lines) {
      """
      ╭────╮
      │ring│
      ╰────╯
      ──────────────
      a line too…
      ┌╌ fixture …╌┐
      └╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `program and brand icons draw nothing and take no cell in every charset`()
    async throws
  {
    let unicode = try await screen(of: iconsWithNoGlyph, columns: 20, rows: 1)
    let nerdFont = try await screen(
      of: iconsWithNoGlyph, columns: 20, rows: 1,
      profile: TerminalProfile(glyphs: .nerdFont))
    let inASCII = try await screen(
      of: iconsWithNoGlyph, columns: 20, rows: 1, profile: ascii)
    #expect(unicode.textRows == ["✔  ✘"])
    #expect(nerdFont.textRows == ["\u{F00C}   \u{F00D}"])
    #expect(inASCII.textRows == ["[ok]  [!!]"])
  }

  @Test
  func `in ASCII every listed icon draws only printable ASCII`() async throws {
    let screen = try await screen(
      of: {
        HStack(spacing: .sm) {
          ForEach(IconName.listed, id: \.self) { Icon($0) }
        }
        .wrap()
      },
      columns: 80, rows: 40, profile: ascii)
    #expect(isPrintableASCII(screen.textRows))
    #expect(screen.textRows.joined().contains("[img]"))
  }
}
