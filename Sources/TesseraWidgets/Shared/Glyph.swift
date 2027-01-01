import TesseraCore
import TesseraTerminalBuffer

/// One glyph token as drawn in one charset: the text a kind writes and the cells it takes.
///
/// A Nerd Font glyph is its private-use codepoint and the blank cell after it, two cells in
/// all, and the blank cell is the gap to a label that follows. A Unicode or ASCII glyph is
/// its own text and takes its own width. ``none`` is a deliberate blank: it draws nothing
/// and takes no cell.
package struct Glyph: Hashable, Sendable {
  /// The glyph that draws nothing and takes no cell.
  package static let none = Self(text: "", cells: 0, endsInGap: false)

  /// What the kind writes, the blank cell of a Nerd Font glyph included.
  package let text: String
  /// The cells ``text`` takes.
  package let cells: Int
  /// Whether ``text`` ends in the blank cell that is its gap to a label.
  package let endsInGap: Bool

  /// Whether the glyph draws nothing.
  package var isNone: Bool { cells == 0 }

  /// The glyph and the one-cell gap before a label that follows it: the Nerd Font blank
  /// cell, or one space after a Unicode or ASCII glyph; empty for ``none``, which takes no
  /// gap either.
  package var beforeLabel: String {
    isNone || endsInGap ? text : text + " "
  }

  /// A Unicode or ASCII glyph of one cell per character.
  init(_ text: String) {
    self.init(text: text, cells: text.count, endsInGap: false)
  }

  /// The Nerd Font glyph `scalar` and its blank cell.
  init(nerdFont scalar: Unicode.Scalar) {
    self.init(text: String(Character(scalar)) + " ", cells: 2, endsInGap: true)
  }

  private init(text: String, cells: Int, endsInGap: Bool) {
    self.text = text
    self.cells = cells
    self.endsInGap = endsInGap
  }
}

/// A glyph token's forms in the three charsets, as a row of the design catalog's glyph
/// tables reads.
///
/// A nil Nerd Font form falls back to the Unicode form; a nil Unicode or ASCII form reads
/// "none" and draws nothing in that charset.
struct GlyphRow: Sendable {
  var nerdFont: Unicode.Scalar?
  var unicode: String?
  var ascii: String?

  init(nerdFont: Unicode.Scalar? = nil, _ unicode: String?, ascii: String?) {
    self.nerdFont = nerdFont
    self.unicode = unicode
    self.ascii = ascii
  }

  /// The row's glyph in `charset`.
  func glyph(in charset: Charset) -> Glyph {
    switch charset {
    case .ascii: ascii.map(Glyph.init) ?? .none
    case .nerdFont:
      nerdFont.map { Glyph(nerdFont: $0) } ?? unicode.map(Glyph.init) ?? .none
    case .unicode: unicode.map(Glyph.init) ?? .none
    }
  }
}

// MARK: - Words

extension Charset {
  /// `words` with the marks in them this charset has: in ASCII an ellipsis is three dots and
  /// a dash is a hyphen.
  func spelled(_ words: String) -> String {
    guard self == .ascii else {
      return words
    }
    return words.replacing("…", with: "...").replacing("–", with: "-")
  }
}

// MARK: - Tone marks

extension Tone {
  /// The icon that marks this tone where a kind draws a status glyph: `info`, `check`,
  /// `warning`, `xmark`, and `clock` for `pending`; nil for the tones with no mark.
  package var markIcon: IconName? {
    switch self {
    case .error: .xmark
    case .info: .info
    case .pending: .clock
    case .success: .check
    case .warning: .warning
    case .accent, .muted, .neutral, .user: nil
    }
  }

  /// The tone mark in `charset`, drawn in ``role``: ``Glyph/none`` for a tone with no mark.
  package func mark(in charset: Charset) -> Glyph {
    markIcon?.glyph(in: charset) ?? .none
  }
}

// MARK: - Marks

/// A mark of the design catalog's glyph tokens that is not an icon.
///
/// The line marks are the glyphs of a `rule` and a `section`; ``TesseraLayout/Divider`` is
/// core's own line and keeps its own glyphs. A truncation mark is the one `Text` draws when
/// it cuts, and is not a mark here.
package enum GlyphMark: CaseIterable, Sendable {
  /// `-` in every charset: the dash of a mixed toggle, inside a filled box of three cells.
  case boxMixed
  /// `✓`, `x` in ASCII: the tick inside a filled box of three cells.
  case boxTick
  /// `[-]` in every charset: a checkbox over boxes that differ.
  case checkboxMixed
  /// `[ ]` in every charset: an empty checkbox.
  case checkboxOff
  /// `[✓]`, `[x]` in ASCII: a checked checkbox.
  case checkboxOn
  /// `❯`, `>` in ASCII: the cursor of a form, picker, or tab row.
  case cursor
  /// `▸`, `+` in ASCII: a closed disclosure, in `secondary`.
  case disclosureCollapsed
  /// `▾`, `-` in ASCII: an open disclosure, in `secondary`.
  case disclosureExpanded
  /// `◆`, `#` in ASCII: the dot of the person's own status.
  case dotDiamond
  /// `◌`, `.` in ASCII: the hollow dot of a muted status.
  case dotDotted
  /// `○`, `o` in ASCII: the hollow dot of a status with no icon, beside ``selectionMember``.
  case dotHollow
  /// `▾`, `v` in ASCII: the marker after a value that opens a menu, in `secondary`.
  case dropdown
  /// `─`, `-` in ASCII: the hairline of a rule, repeated across its width.
  case hairline
  /// `▌`, `|` in ASCII: the bar at the start of the active preset's row of a calendar.
  case presetBar
  /// `○`, `( )` in ASCII: a radio button that is not the chosen one, in `secondary`.
  case radioOff
  /// `◉`, `(*)` in ASCII: the radio button of the choice, in `accent`.
  case radioOn
  /// `│`, `|` in ASCII: the rail down a section's body, repeated down its height.
  case rail
  /// `*` in every charset: the mark of a field that must be filled.
  case required
  /// `▌`, `>` in ASCII: the bar at the start of a selected row.
  case selectionBar
  /// `●`, `*` in ASCII: a selected member of a multiple selection.
  case selectionMember
  /// `·`, `|` in ASCII: the separator between the pairs of an inline list, in `border`.
  case separator
  /// `↑`, `^` in ASCII: a column sorted ascending.
  case sortAscending
  /// `↓`, `v` in ASCII: a column sorted descending.
  case sortDescending
  /// `├─`, `+-` in ASCII: the tee of a pinned rule, two cells.
  case tee

  private var row: GlyphRow {
    switch self {
    case .boxMixed: GlyphRow("-", ascii: "-")
    case .boxTick: GlyphRow("✓", ascii: "x")
    case .checkboxMixed: GlyphRow("[-]", ascii: "[-]")
    case .checkboxOff: GlyphRow("[ ]", ascii: "[ ]")
    case .checkboxOn: GlyphRow("[✓]", ascii: "[x]")
    case .cursor: GlyphRow(nerdFont: "\u{F054}", "❯", ascii: ">")
    case .disclosureCollapsed: GlyphRow("▸", ascii: "+")
    case .disclosureExpanded: GlyphRow("▾", ascii: "-")
    case .dotHollow: GlyphRow("○", ascii: "o")
    case .dotDiamond: GlyphRow("◆", ascii: "#")
    case .dotDotted: GlyphRow("◌", ascii: ".")
    case .dropdown: GlyphRow("▾", ascii: "v")
    case .hairline: GlyphRow("─", ascii: "-")
    case .presetBar: GlyphRow("▌", ascii: "|")
    case .radioOff: GlyphRow("○", ascii: "( )")
    case .radioOn: GlyphRow("◉", ascii: "(*)")
    case .rail: GlyphRow("│", ascii: "|")
    case .required: GlyphRow("*", ascii: "*")
    case .selectionBar: GlyphRow("▌", ascii: ">")
    case .selectionMember: GlyphRow("●", ascii: "*")
    case .separator: GlyphRow("·", ascii: "|")
    case .sortAscending: GlyphRow("↑", ascii: "^")
    case .sortDescending: GlyphRow("↓", ascii: "v")
    case .tee: GlyphRow("├─", ascii: "+-")
    }
  }

  /// The mark in `charset`.
  package func glyph(in charset: Charset) -> Glyph {
    row.glyph(in: charset)
  }
}

// MARK: - Bars and ramps

/// A cell of a bar, a block grid, or a step row, as `progress` and a gauge draw them; the
/// same in Unicode and Nerd Font.
package enum BarGlyph: CaseIterable, Sendable {
  /// `▨`, `/` in ASCII: a hatched block, in the fill's role.
  case blockHatched
  /// `■`, `#` in ASCII: a lit block, in the fill's role.
  case blockLit
  /// `□`, `.` in ASCII: an unlit block, in `border`.
  case blockUnlit
  /// `█`, `#` in ASCII: a filled cell of a medium or large bar, in the fill's role.
  case fill
  /// `━`, `=` in ASCII: a filled cell of a small bar, in the fill's role.
  case fillSmall
  /// `▒`, `/` in ASCII: a hatched part, in the part's role.
  case hatched
  /// `▮`, `#` in ASCII: a lit step, in the fill's role.
  case stepLit
  /// `▯`, `.` in ASCII: an unlit step, in `border`.
  case stepUnlit
  /// `│`, `|` in ASCII: a tick mark on a bar.
  case tick
  /// `░`, `.` in ASCII: an empty cell of a medium or large bar, in `border`.
  case track
  /// `─`, `-` in ASCII: an empty cell of a small bar, in `border`.
  case trackSmall
  /// `╌`, `-` in ASCII: the track of a bar with no value, in `border`.
  case unknownTrack

  private var row: GlyphRow {
    switch self {
    case .blockHatched: GlyphRow("▨", ascii: "/")
    case .blockLit: GlyphRow("■", ascii: "#")
    case .blockUnlit: GlyphRow("□", ascii: ".")
    case .fill: GlyphRow("█", ascii: "#")
    case .fillSmall: GlyphRow("━", ascii: "=")
    case .hatched: GlyphRow("▒", ascii: "/")
    case .stepLit: GlyphRow("▮", ascii: "#")
    case .stepUnlit: GlyphRow("▯", ascii: ".")
    case .tick: GlyphRow("│", ascii: "|")
    case .track: GlyphRow("░", ascii: ".")
    case .trackSmall: GlyphRow("─", ascii: "-")
    case .unknownTrack: GlyphRow("╌", ascii: "-")
    }
  }

  /// The cell in `charset`.
  package func glyph(in charset: Charset) -> Glyph {
    row.glyph(in: charset)
  }
}

/// A ramp of one-cell glyphs, from its emptiest step to its fullest.
package enum Ramp: CaseIterable, Sendable {
  /// The eighths of a row, `▁ ▂ ▃ ▄ ▅ ▆ ▇ █`, and in ASCII `_ , - : + * # @`. A
  /// sparkline and a chart's bars take their steps from it.
  case eighths
  /// A gauge's ring, zero to four quarters: `○ ◔ ◑ ◕ ●`, `. : o O @` in ASCII.
  case ring

  private static let eighthsSteps: [Glyph] =
    ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"].map(Glyph.init)
  private static let eighthsASCIISteps: [Glyph] =
    ["_", ",", "-", ":", "+", "*", "#", "@"].map(Glyph.init)
  private static let ringSteps: [Glyph] =
    ["○", "◔", "◑", "◕", "●"].map(Glyph.init)
  private static let ringASCIISteps: [Glyph] =
    [".", ":", "o", "O", "@"].map(Glyph.init)

  /// The steps in `charset`, emptiest first. They are built once, so reading them
  /// allocates nothing.
  package func steps(in charset: Charset) -> [Glyph] {
    switch (self, charset) {
    case (.eighths, .ascii): Self.eighthsASCIISteps
    case (.eighths, _): Self.eighthsSteps
    case (.ring, .ascii): Self.ringASCIISteps
    case (.ring, .nerdFont), (.ring, .unicode): Self.ringSteps
    }
  }

  /// The step of `fraction`, clamped to 0 through 1 and rounded to the nearest step. A
  /// fraction that is not a number counts as 0.
  package func step(_ fraction: Double, in charset: Charset) -> Glyph {
    let steps = steps(in: charset)
    let clamped = fraction.isNaN ? 0 : min(max(fraction, 0), 1)
    return steps[Int((clamped * Double(steps.count - 1)).rounded())]
  }
}

// MARK: - Spinners

/// A set of spinner frames, as a spinner, an indeterminate progress view and a running chip
/// draw them.
///
/// A spinner keeps no state and reads no clock: a kind asks for the frame of a time, which
/// counts from zero, so every spinner of one set shows the same frame at once, however
/// long it has been on screen. A set a charset cannot draw falls back to one it can, which runs at its own
/// interval: the Nerd Font sets to ``orbit``, and every set but ``dots`` and ``line`` to
/// ``line`` in ASCII, where ``dots`` has frames of its own.
package enum SpinnerFrames: CaseIterable, Sendable {
  /// Six Nerd Font arcs every 100 ms.
  case arc
  /// `⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏` every 80 ms: the default set.
  case braille
  /// Twelve Nerd Font clock faces every 80 ms.
  case clock
  /// `•·· ·•· ··• ···` every 320 ms, three cells wide; `o.. .o. ..o ...` in ASCII.
  case dots
  /// `◐ ◓ ◑ ◒` every 120 ms.
  case halves
  /// `| / - \` every 120 ms, the same in every charset.
  case line
  /// `⣾ ⣷ ⣯ ⣟ ⡿ ⢿ ⣻ ⣽` every 80 ms: the gap goes round clockwise.
  case orbit
  /// Eight Nerd Font pie slices every 125 ms.
  case slices
  /// `· ✢ ✳ ✶ ✻ ✽ ✻ ✶ ✳ ✢` every 120 ms.
  case starburst

  private static let arcFrames = nerdFont(0xEE06...0xEE0B)
  private static let brailleFrames: [Glyph] =
    ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"].map(Glyph.init)
  private static let clockFrames =
    [Glyph(nerdFont: "\u{F1456}")] + nerdFont(0xF144B...0xF1455)
  private static let dotsFrames: [Glyph] = ["•··", "·•·", "··•", "···"].map(Glyph.init)
  private static let dotsASCIIFrames: [Glyph] =
    ["o..", ".o.", "..o", "..."].map(Glyph.init)
  private static let halvesFrames: [Glyph] = ["◐", "◓", "◑", "◒"].map(Glyph.init)
  private static let lineFrames: [Glyph] = ["|", "/", "-", "\\"].map(Glyph.init)
  private static let orbitFrames: [Glyph] =
    ["⣾", "⣷", "⣯", "⣟", "⡿", "⢿", "⣻", "⣽"].map(Glyph.init)
  private static let slicesFrames = nerdFont(0xF0A9E...0xF0AA5)
  private static let starburstFrames: [Glyph] =
    ["·", "✢", "✳", "✶", "✻", "✽", "✻", "✶", "✳", "✢"].map(Glyph.init)

  private static func nerdFont(_ codepoints: ClosedRange<UInt32>) -> [Glyph] {
    codepoints.compactMap(Unicode.Scalar.init).map { Glyph(nerdFont: $0) }
  }

  /// The set that draws in `charset`: this one, or the one it falls back to.
  package func resolved(in charset: Charset) -> Self {
    switch (self, charset) {
    case (.dots, _): .dots
    case (.line, _), (_, .ascii): .line
    case (.arc, .unicode), (.clock, .unicode), (.slices, .unicode): .orbit
    default: self
    }
  }

  /// The frames in `charset`, in order: one cell each, or a Nerd Font glyph and its blank
  /// cell, all of a set as wide as its first. They are built once, so reading them
  /// allocates nothing.
  package func frames(in charset: Charset) -> [Glyph] {
    switch resolved(in: charset) {
    case .arc: Self.arcFrames
    case .braille: Self.brailleFrames
    case .clock: Self.clockFrames
    case .dots: charset == .ascii ? Self.dotsASCIIFrames : Self.dotsFrames
    case .halves: Self.halvesFrames
    case .line: Self.lineFrames
    case .orbit: Self.orbitFrames
    case .slices: Self.slicesFrames
    case .starburst: Self.starburstFrames
    }
  }

  /// The frame of tick `index` in `charset`, the frames repeating.
  package func frame(_ index: Int, in charset: Charset) -> Glyph {
    let frames = frames(in: charset)
    return frames[((index % frames.count) + frames.count) % frames.count]
  }

  /// The frame shown at `time`, counted from zero, where the set shows its first.
  package func frame(at time: Duration, in charset: Charset) -> Glyph {
    frame(Int(time.attoseconds / interval(in: charset).attoseconds), in: charset)
  }

  /// The time each frame of the set that draws in `charset` shows.
  package func interval(in charset: Charset) -> Duration {
    switch resolved(in: charset) {
    case .arc: .milliseconds(100)
    case .braille, .clock, .orbit: .milliseconds(80)
    case .dots: .milliseconds(320)
    case .halves, .line, .starburst: .milliseconds(120)
    case .slices: .milliseconds(125)
    }
  }
}

// MARK: - Caps

/// The ends of a badge, chip, or avatar tile; a button draws its own ends in ASCII.
package enum CapShape: CaseIterable, Sendable {
  /// The Powerline round caps U+E0B6 and U+E0B4 in the fill colour under a Nerd Font, and
  /// ``squared`` in every other charset.
  case capsule
  /// `▐` and `▌` in the fill colour; `[` and `]` with no fill in ASCII.
  case squared

  /// The caps in `charset`.
  package func caps(in charset: Charset) -> Caps {
    switch (self, charset) {
    case (_, .ascii): Caps(leading: "[", trailing: "]", inFill: false)
    case (.capsule, .nerdFont):
      Caps(leading: "\u{E0B6}", trailing: "\u{E0B4}", inFill: true)
    case (.capsule, .unicode), (.squared, .nerdFont), (.squared, .unicode):
      Caps(leading: "▐", trailing: "▌", inFill: true)
    }
  }
}

/// The two ends of a shape: one cell each.
package struct Caps: Hashable, Sendable {
  /// The cap before the label.
  package let leading: String
  /// The cap after the label.
  package let trailing: String
  /// Whether the caps draw in the fill's colour, as the ends of a filled shape; false for
  /// the ASCII brackets, which draw in the tone's colour around a label with no fill.
  package let inFill: Bool
}

/// The top and the bottom row of a tall filled tile, whose quadrant glyphs round the fill:
/// `▗▄▄▄▄▖` over `▝▀▀▀▀▘`.
package struct TileEdges: Hashable, Sendable {
  /// The corners and the edge of one row.
  package struct Row: Hashable, Sendable {
    /// The corner before the edge.
    package let leading: String
    /// The glyph repeated between the corners.
    package let edge: String
    /// The corner after the edge.
    package let trailing: String
  }

  /// The top row.
  package let top: Row
  /// The bottom row.
  package let bottom: Row

  /// The edges in `charset`; `nil` in ASCII, which has no quadrant glyphs and no fill to
  /// round.
  package static func edges(in charset: Charset) -> Self? {
    switch charset {
    case .ascii: nil
    case .unicode, .nerdFont:
      Self(
        top: Row(leading: "▗", edge: "▄", trailing: "▖"),
        bottom: Row(leading: "▝", edge: "▀", trailing: "▘"))
    }
  }
}

// MARK: - Keys

/// The glyphs of keys on keycaps, in `kbd` and in a text's `key` span.
package enum KeyGlyph {
  /// What a keycap shows for a key: a glyph, or the key's name in the program's words.
  private enum Face {
    case glyph(String)
    case name(any KeyPath<Wording.Keys, String> & Sendable)

    func text(in wording: Wording) -> String {
      switch self {
      case .glyph(let glyph): glyph
      case .name(let name): wording.keys[keyPath: name]
      }
    }
  }

  private struct Key {
    var unicode: Face
    var ascii: Face
  }

  private static let keys: [String: Key] = {
    let rows: [([String], Key)] = [
      (["ctrl", "control"], Key(unicode: .glyph("⌃"), ascii: .name(\.control))),
      (["alt", "option", "opt"], Key(unicode: .glyph("⌥"), ascii: .name(\.alt))),
      (["shift"], Key(unicode: .glyph("⇧"), ascii: .name(\.shift))),
      (
        ["cmd", "command", "meta", "super", "win"],
        Key(unicode: .glyph("⌘"), ascii: .name(\.command))
      ),
      (["enter", "return"], Key(unicode: .glyph("⏎"), ascii: .name(\.enter))),
      (["esc", "escape"], Key(unicode: .name(\.escape), ascii: .name(\.escape))),
      (["tab"], Key(unicode: .glyph("⇥"), ascii: .name(\.tab))),
      (["backspace"], Key(unicode: .glyph("⌫"), ascii: .name(\.backspace))),
      (["delete", "del"], Key(unicode: .glyph("⌦"), ascii: .name(\.delete))),
      (["space"], Key(unicode: .name(\.space), ascii: .name(\.space))),
      (["up"], Key(unicode: .glyph("↑"), ascii: .glyph("^"))),
      (["down"], Key(unicode: .glyph("↓"), ascii: .glyph("v"))),
      (["left"], Key(unicode: .glyph("←"), ascii: .glyph("<"))),
      (["right"], Key(unicode: .glyph("→"), ascii: .glyph(">"))),
      (["pageup"], Key(unicode: .glyph("⇞"), ascii: .name(\.pageUp))),
      (["pagedown"], Key(unicode: .glyph("⇟"), ascii: .name(\.pageDown))),
      (["home"], Key(unicode: .glyph("↖"), ascii: .name(\.home))),
      (["end"], Key(unicode: .glyph("↘"), ascii: .name(\.end))),
    ]
    var keys: [String: Key] = [:]
    for (ids, key) in rows {
      for id in ids { keys[id] = key }
      // A key written as its own glyph draws as that key, so ASCII gets its word.
      if case .glyph(let glyph) = key.unicode { keys[glyph] = key }
    }
    return keys
  }()

  /// The ids the key table names, each alias and each key's own glyph included.
  package static var ids: [String] { keys.keys.sorted() }

  /// Whether the key table names `id`, as an id or as a key's own glyph.
  package static func isNamed(_ id: String) -> Bool {
    keys[id] != nil
  }

  /// What a keycap for the key `id` shows in `charset`: the table's glyph for a named key,
  /// or its name in `wording`; one character, or `f` and digits, upper-cased; anything else as
  /// written.
  package static func label(_ id: String, in charset: Charset, wording: Wording) -> String
  {
    if let key = keys[id.lowercased()] ?? keys[id] {
      return (charset == .ascii ? key.ascii : key.unicode).text(in: wording)
    }
    if id.count == 1 || isFunctionKey(id) {
      return id.uppercased()
    }
    return id
  }

  private static func isFunctionKey(_ id: String) -> Bool {
    guard let first = id.first, first == "f" || first == "F" else {
      return false
    }
    let digits = id.dropFirst()
    return !digits.isEmpty && digits.allSatisfy(\.isASCII)
      && digits.allSatisfy(\.isNumber)
  }
}

extension StyleRoles {
  /// The keycap style: `primary` on `surface`. Where `surface` has no fill the keycap is
  /// plain text, and its padding cells keep keys apart.
  package var keycap: Style {
    self[.primary].merging(self[.surface])
  }
}
