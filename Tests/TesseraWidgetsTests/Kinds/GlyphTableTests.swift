import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalBuffer
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The cells the buffer gives `text`, one grapheme at a time.
private func measured(_ text: String) -> Int {
  text.reduce(0) { $0 + Cell(character: $1).width }
}

/// The text of the key `id` as `charset` draws it.
private func label(_ id: String, in charset: Charset) -> String {
  KeyGlyph.label(id, in: charset, wording: Wording())
}

/// Whether `text` holds only printable ASCII bytes, the `ascii` charset's promise.
private func isPrintableASCII(_ text: String) -> Bool {
  text.utf8.allSatisfy { (0x20...0x7E).contains($0) }
}

/// A glyph as a table row shows it: its text, private-use scalars as `U+XXXX`, and its
/// cells; `none` for the deliberate blank.
private func show(_ glyph: Glyph) -> String {
  guard !glyph.isNone else {
    return "none"
  }
  let text = glyph.text.unicodeScalars.map { scalar in
    (0xE000...0xF8FF).contains(scalar.value) || (0xF0000...0xFFFFD).contains(scalar.value)
      ? "U+" + String(scalar.value, radix: 16, uppercase: true) : String(scalar)
  }
  return "\(text.joined())(\(glyph.cells))"
}

/// The three charsets in the fallback order: Nerd Font, Unicode, ASCII.
private let tiers: [Charset] = [.nerdFont, .unicode, .ascii]

/// A table of `cases` in every charset, one line per case.
private func table<Case>(
  _ cases: [Case], name: (Case) -> String, glyph: (Case, Charset) -> Glyph
) -> String {
  cases.map { item in
    ([name(item)] + tiers.map { show(glyph(item, $0)) }).joined(separator: " | ")
  }.joined(separator: "\n")
}

/// Holds the width promise of one glyph in `charset`: the buffer measures the cells it
/// claims, ASCII stays ASCII, and a Nerd Font glyph is its scalar and a blank cell.
private func expectHolds(_ glyph: Glyph, in charset: Charset, _ name: String) {
  #expect(measured(glyph.text) == glyph.cells, "\(name) in \(charset)")
  if charset == .ascii {
    #expect(isPrintableASCII(glyph.text), "\(name) in ASCII")
  }
  if glyph.endsInGap {
    #expect(charset == .nerdFont, "\(name) in \(charset)")
    #expect(glyph.cells == 2 && glyph.text.hasSuffix(" "), "\(name) in \(charset)")
  }
}

@Suite struct GlyphTableTests {
  @Test func `every icon of the catalog holds its cells in every charset`() {
    for icon in IconName.listed + IconName.unlisted {
      for charset in Charset.allCases {
        let glyph = icon.glyph(in: charset)
        expectHolds(glyph, in: charset, "\(icon)")
        if charset == .unicode, !glyph.isNone {
          #expect(glyph.cells == (icon == .image ? 5 : 1), "\(icon)")
        }
      }
    }
  }

  @Test func `a Nerd Font icon is two cells and every other icon falls back to Unicode`()
  {
    let nerdFont = IconName.listed.filter { $0.glyph(in: .nerdFont).endsInGap }
    assertInlineSnapshot(
      of: table(nerdFont, name: { "\($0)" }, glyph: { $0.glyph(in: $1) }), as: .lines
    ) {
      """
      activity | U+F110 (2) | ∿(1) | [~](3)
      branch | U+F1D3 (2) | ⎇(1) | git:(4)
      check | U+F00C (2) | ✔(1) | [ok](4)
      clock | U+F017 (2) | ◷(1) | [*](3)
      cursor | U+F054 (2) | ❯(1) | >(1)
      diff | U+EAE9 (2) | ±(1) | +-(2)
      file | U+F15B (2) | none | [F](3)
      folder | U+F07B (2) | none | [D](3)
      folderOpen | U+F07C (2) | none | [O](3)
      gear | U+F013 (2) | ⚙(1) | gear(4)
      grid | U+F00A (2) | ▦(1) | grid(4)
      image | U+F03E (2) | [img](5) | [img](5)
      info | U+F05A (2) | ℹ(1) | (i)(3)
      list | U+F03A (2) | ≡(1) | list(4)
      lock | U+F023 (2) | ⚿(1) | none
      search | U+F002 (2) | none | [/](3)
      stop | U+F28D (2) | ■(1) | [#](3)
      terminal | U+F120 (2) | none | term(4)
      warning | U+F071 (2) | ⚠(1) | [!](3)
      xmark | U+F00D (2) | ✘(1) | [!!](4)
      """
    }
    for icon in IconName.listed where !nerdFont.contains(icon) {
      #expect(icon.glyph(in: .nerdFont) == icon.glyph(in: .unicode), "\(icon)")
    }
  }

  @Test func `the icons the surface lacks take their catalog rows`() {
    assertInlineSnapshot(
      of: table(IconName.unlisted, name: { "\($0)" }, glyph: { $0.glyph(in: $1) }),
      as: .lines
    ) {
      """
      enabled | U+F111 (2) | ●(1) | [x](3)
      fileDiff | U+EAE9 (2) | ▤(1) | [F](3)
      home | U+F015 (2) | none | home(4)
      idle | U+F10C (2) | ○(1) | [-](3)
      mail | U+F0E0 (2) | ✉(1) | [@](3)
      parked | U+F04C (2) | ⏸(1) | [|](3)
      secret | U+F023 (2) | none | [**](4)
      stopped | U+F28D (2) | ⏹(1) | [#](3)
      """
    }
  }

  @Test func `a codepoint an unlisted icon shares names the listed icon`() {
    #expect(IconName(nerdFont: "\u{F28D}") == .stop)
    #expect(IconName(nerdFont: "\u{EAE9}") == .diff)
    #expect(IconName(nerdFont: "\u{F023}") == .lock)
    #expect(IconName(nerdFont: "\u{F0E0}") == nil)
    #expect(IconName(nerdFont: "\u{F10C}") == nil)
  }

  @Test func `every icon outside the tones and the secondary few takes accent`() {
    let roles = (IconName.listed + IconName.unlisted)
      .filter { $0.defaultRole != .accent }
      .map { "\($0) \($0.defaultRole)" }
    assertInlineSnapshot(of: roles.joined(separator: "\n"), as: .lines) {
      """
      check success
      clock secondary
      image secondary
      info info
      lock secondary
      warning warning
      xmark error
      secret secondary
      """
    }
  }

  @Test func `a spinner's frames fall back by charset and repeat by tick`() {
    let rows = SpinnerFrames.allCases.flatMap { spinner in
      tiers.map { charset in
        "\(spinner) \(charset) \(spinner.interval(in: charset)): "
          + spinner.frames(in: charset).map(show).joined(separator: " ")
      }
    }
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      #"""
      arc nerdFont 0.1 seconds: U+EE06 (2) U+EE07 (2) U+EE08 (2) U+EE09 (2) U+EE0A (2) U+EE0B (2)
      arc unicode 0.08 seconds: ⣾(1) ⣷(1) ⣯(1) ⣟(1) ⡿(1) ⢿(1) ⣻(1) ⣽(1)
      arc ascii 0.12 seconds: |(1) /(1) -(1) \(1)
      braille nerdFont 0.08 seconds: ⠋(1) ⠙(1) ⠹(1) ⠸(1) ⠼(1) ⠴(1) ⠦(1) ⠧(1) ⠇(1) ⠏(1)
      braille unicode 0.08 seconds: ⠋(1) ⠙(1) ⠹(1) ⠸(1) ⠼(1) ⠴(1) ⠦(1) ⠧(1) ⠇(1) ⠏(1)
      braille ascii 0.12 seconds: |(1) /(1) -(1) \(1)
      clock nerdFont 0.08 seconds: U+F1456 (2) U+F144B (2) U+F144C (2) U+F144D (2) U+F144E (2) U+F144F (2) U+F1450 (2) U+F1451 (2) U+F1452 (2) U+F1453 (2) U+F1454 (2) U+F1455 (2)
      clock unicode 0.08 seconds: ⣾(1) ⣷(1) ⣯(1) ⣟(1) ⡿(1) ⢿(1) ⣻(1) ⣽(1)
      clock ascii 0.12 seconds: |(1) /(1) -(1) \(1)
      dots nerdFont 0.32 seconds: •··(3) ·•·(3) ··•(3) ···(3)
      dots unicode 0.32 seconds: •··(3) ·•·(3) ··•(3) ···(3)
      dots ascii 0.32 seconds: o..(3) .o.(3) ..o(3) ...(3)
      halves nerdFont 0.12 seconds: ◐(1) ◓(1) ◑(1) ◒(1)
      halves unicode 0.12 seconds: ◐(1) ◓(1) ◑(1) ◒(1)
      halves ascii 0.12 seconds: |(1) /(1) -(1) \(1)
      line nerdFont 0.12 seconds: |(1) /(1) -(1) \(1)
      line unicode 0.12 seconds: |(1) /(1) -(1) \(1)
      line ascii 0.12 seconds: |(1) /(1) -(1) \(1)
      orbit nerdFont 0.08 seconds: ⣾(1) ⣷(1) ⣯(1) ⣟(1) ⡿(1) ⢿(1) ⣻(1) ⣽(1)
      orbit unicode 0.08 seconds: ⣾(1) ⣷(1) ⣯(1) ⣟(1) ⡿(1) ⢿(1) ⣻(1) ⣽(1)
      orbit ascii 0.12 seconds: |(1) /(1) -(1) \(1)
      slices nerdFont 0.125 seconds: U+F0A9E (2) U+F0A9F (2) U+F0AA0 (2) U+F0AA1 (2) U+F0AA2 (2) U+F0AA3 (2) U+F0AA4 (2) U+F0AA5 (2)
      slices unicode 0.08 seconds: ⣾(1) ⣷(1) ⣯(1) ⣟(1) ⡿(1) ⢿(1) ⣻(1) ⣽(1)
      slices ascii 0.12 seconds: |(1) /(1) -(1) \(1)
      starburst nerdFont 0.12 seconds: ·(1) ✢(1) ✳(1) ✶(1) ✻(1) ✽(1) ✻(1) ✶(1) ✳(1) ✢(1)
      starburst unicode 0.12 seconds: ·(1) ✢(1) ✳(1) ✶(1) ✻(1) ✽(1) ✻(1) ✶(1) ✳(1) ✢(1)
      starburst ascii 0.12 seconds: |(1) /(1) -(1) \(1)
      """#
    }
    for spinner in SpinnerFrames.allCases {
      for charset in Charset.allCases {
        let frames = spinner.frames(in: charset)
        for frame in frames {
          expectHolds(frame, in: charset, "\(spinner)")
        }
        #expect(spinner.frame(frames.count + 1, in: charset) == frames[1])
        #expect(spinner.frame(-1, in: charset) == frames[frames.count - 1])
      }
    }
    #expect(SpinnerFrames.braille.frame(0, in: .unicode).text == "⠋")
    #expect(SpinnerFrames.braille.frame(0, in: .ascii).text == "|")
  }

  @Test func `program and brand icons draw nothing in any charset`() {
    let icons: [IconName] = [
      .app("docker"), .app("logo"), .app("no-such-name"), .app("tern"),
      .material("folder-src"), .provider("anthropic"),
    ]
    for icon in icons {
      for charset in Charset.allCases {
        #expect(icon.glyph(in: charset) == .none, "\(icon) in \(charset)")
      }
    }
  }

  @Test func `a Nerd Font codepoint names the icon whose glyph it is`() {
    for icon in IconName.listed {
      guard let scalar = icon.glyph(in: .nerdFont).text.unicodeScalars.first,
        icon.glyph(in: .nerdFont).endsInGap
      else {
        continue
      }
      #expect(IconName(nerdFont: scalar) == icon, "\(icon)")
    }
    #expect(IconName(nerdFont: "\u{F121}") == nil)
  }

  @Test func `the tone marks`() {
    assertInlineSnapshot(
      of: table(Tone.allCases, name: { "\($0) \($0.role)" }, glyph: { $0.mark(in: $1) }),
      as: .lines
    ) {
      """
      accent accent | none | none | none
      error error | U+F00D (2) | ✘(1) | [!!](4)
      info info | U+F05A (2) | ℹ(1) | (i)(3)
      muted secondary | none | none | none
      neutral primary | none | none | none
      pending pending | U+F017 (2) | ◷(1) | [*](3)
      success success | U+F00C (2) | ✔(1) | [ok](4)
      user user | none | none | none
      warning warning | U+F071 (2) | ⚠(1) | [!](3)
      """
    }
    for tone in Tone.allCases {
      for charset in Charset.allCases {
        expectHolds(tone.mark(in: charset), in: charset, "\(tone)")
      }
    }
  }

  @Test func `the marks`() {
    assertInlineSnapshot(
      of: table(GlyphMark.allCases, name: { "\($0)" }, glyph: { $0.glyph(in: $1) }),
      as: .lines
    ) {
      """
      boxMixed | -(1) | -(1) | -(1)
      boxTick | ✓(1) | ✓(1) | x(1)
      checkboxMixed | [-](3) | [-](3) | [-](3)
      checkboxOff | [ ](3) | [ ](3) | [ ](3)
      checkboxOn | [✓](3) | [✓](3) | [x](3)
      cursor | U+F054 (2) | ❯(1) | >(1)
      disclosureCollapsed | ▸(1) | ▸(1) | +(1)
      disclosureExpanded | ▾(1) | ▾(1) | -(1)
      dotDiamond | ◆(1) | ◆(1) | #(1)
      dotDotted | ◌(1) | ◌(1) | .(1)
      dotHollow | ○(1) | ○(1) | o(1)
      dropdown | ▾(1) | ▾(1) | v(1)
      hairline | ─(1) | ─(1) | -(1)
      presetBar | ▌(1) | ▌(1) | |(1)
      radioOff | ○(1) | ○(1) | ( )(3)
      radioOn | ◉(1) | ◉(1) | (*)(3)
      rail | │(1) | │(1) | |(1)
      required | *(1) | *(1) | *(1)
      selectionBar | ▌(1) | ▌(1) | >(1)
      selectionMember | ●(1) | ●(1) | *(1)
      separator | ·(1) | ·(1) | |(1)
      sortAscending | ↑(1) | ↑(1) | ^(1)
      sortDescending | ↓(1) | ↓(1) | v(1)
      tee | ├─(2) | ├─(2) | +-(2)
      """
    }
    for mark in GlyphMark.allCases {
      for charset in Charset.allCases {
        let glyph = mark.glyph(in: charset)
        expectHolds(glyph, in: charset, "\(mark)")
        #expect(!glyph.isNone, "\(mark) in \(charset)")
      }
    }
  }

  @Test func `the bar glyphs are one cell in every charset`() {
    assertInlineSnapshot(
      of: table(BarGlyph.allCases, name: { "\($0)" }, glyph: { $0.glyph(in: $1) }),
      as: .lines
    ) {
      """
      blockHatched | ▨(1) | ▨(1) | /(1)
      blockLit | ■(1) | ■(1) | #(1)
      blockUnlit | □(1) | □(1) | .(1)
      fill | █(1) | █(1) | #(1)
      fillSmall | ━(1) | ━(1) | =(1)
      hatched | ▒(1) | ▒(1) | /(1)
      stepLit | ▮(1) | ▮(1) | #(1)
      stepUnlit | ▯(1) | ▯(1) | .(1)
      tick | │(1) | │(1) | |(1)
      track | ░(1) | ░(1) | .(1)
      trackSmall | ─(1) | ─(1) | -(1)
      unknownTrack | ╌(1) | ╌(1) | -(1)
      """
    }
    for bar in BarGlyph.allCases {
      for charset in Charset.allCases {
        let glyph = bar.glyph(in: charset)
        expectHolds(glyph, in: charset, "\(bar)")
        #expect(glyph.cells == 1, "\(bar) in \(charset)")
      }
    }
  }

  @Test func `the ramps run from the emptiest step to the fullest one cell a step`() {
    let rows = Ramp.allCases.flatMap { ramp in
      tiers.map { charset in
        "\(ramp) \(charset): "
          + ramp.steps(in: charset).map(\.text).joined(separator: " ")
      }
    }
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      eighths nerdFont: ▁ ▂ ▃ ▄ ▅ ▆ ▇ █
      eighths unicode: ▁ ▂ ▃ ▄ ▅ ▆ ▇ █
      eighths ascii: _ , - : + * # @
      ring nerdFont: ○ ◔ ◑ ◕ ●
      ring unicode: ○ ◔ ◑ ◕ ●
      ring ascii: . : o O @
      """
    }
    for ramp in Ramp.allCases {
      for charset in Charset.allCases {
        for step in ramp.steps(in: charset) {
          expectHolds(step, in: charset, "\(ramp)")
          #expect(step.cells == 1, "\(ramp) in \(charset)")
        }
      }
    }
    #expect(Ramp.ring.step(0.5, in: .unicode).text == "◑")
    #expect(Ramp.ring.step(-1, in: .unicode).text == "○")
    #expect(Ramp.ring.step(2, in: .ascii).text == "@")
    // A fraction worked out as 0 / 0 is the emptiest step.
    #expect(Ramp.eighths.step(.nan, in: .unicode).text == "▁")
  }

  @Test func `the caps`() {
    let rows = CapShape.allCases.map { shape in
      ["\(shape)"]
        + tiers.map { charset in
          let caps = shape.caps(in: charset)
          let ends = show(Glyph(caps.leading)) + " " + show(Glyph(caps.trailing))
          return ends + (caps.inFill ? " in fill" : "")
        }
    }
    assertInlineSnapshot(
      of: rows.map { $0.joined(separator: " | ") }.joined(separator: "\n"), as: .lines
    ) {
      """
      capsule | U+E0B6(1) U+E0B4(1) in fill | ▐(1) ▌(1) in fill | [(1) ](1)
      squared | ▐(1) ▌(1) in fill | ▐(1) ▌(1) in fill | [(1) ](1)
      """
    }
    for shape in CapShape.allCases {
      for charset in Charset.allCases {
        let caps = shape.caps(in: charset)
        #expect(measured(caps.leading) == 1 && measured(caps.trailing) == 1)
        if charset == .ascii {
          #expect(isPrintableASCII(caps.leading + caps.trailing))
        }
      }
    }
  }

  @Test func `a key draws its table glyph, or its word in ASCII`() {
    let ids = [
      "ctrl", "control", "alt", "option", "opt", "shift", "cmd", "command", "meta",
      "super",
      "win", "enter", "return", "esc", "escape", "tab", "backspace", "delete", "del",
      "space", "up", "down", "left", "right", "pageup", "pagedown", "home", "end", "o",
      "/",
      "f1", "F24", "fn", "\u{2318}", "Ctrl", "pgup",
    ]
    let rows = ids.map { id in
      "\(id): \(label(id, in: .unicode)) | \(label(id, in: .ascii))"
    }
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      ctrl: ⌃ | ctrl
      control: ⌃ | ctrl
      alt: ⌥ | alt
      option: ⌥ | alt
      opt: ⌥ | alt
      shift: ⇧ | shift
      cmd: ⌘ | cmd
      command: ⌘ | cmd
      meta: ⌘ | cmd
      super: ⌘ | cmd
      win: ⌘ | cmd
      enter: ⏎ | enter
      return: ⏎ | enter
      esc: esc | esc
      escape: esc | esc
      tab: ⇥ | tab
      backspace: ⌫ | bksp
      delete: ⌦ | del
      del: ⌦ | del
      space: space | space
      up: ↑ | ^
      down: ↓ | v
      left: ← | <
      right: → | >
      pageup: ⇞ | pgup
      pagedown: ⇟ | pgdn
      home: ↖ | home
      end: ↘ | end
      o: O | O
      /: / | /
      f1: F1 | F1
      F24: F24 | F24
      fn: fn | fn
      ⌘: ⌘ | cmd
      Ctrl: ⌃ | ctrl
      pgup: pgup | pgup
      """
    }
    for id in KeyGlyph.ids {
      #expect(isPrintableASCII(label(id, in: .ascii)), "\(id)")
      #expect(label(id, in: .nerdFont) == label(id, in: .unicode))
    }
  }

  @Test func `a glyph before a label takes one gap cell in every charset`() {
    #expect(IconName.check.glyph(in: .nerdFont).beforeLabel == "\u{F00C} ")
    #expect(IconName.check.glyph(in: .unicode).beforeLabel == "✔ ")
    #expect(IconName.check.glyph(in: .ascii).beforeLabel == "[ok] ")
    #expect(IconName.file.glyph(in: .unicode).beforeLabel.isEmpty)
  }
}
