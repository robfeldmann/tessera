import InlineSnapshotTesting
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTestSupport
import Testing

@testable import TesseraCore

/// xterm's default slots, the palette the harness's themes report.
private let xtermSlots: [Int: TerminalRGBColor] = Dictionary(
  uniqueKeysWithValues: [
    (0x00, 0x00, 0x00), (0xCD, 0x00, 0x00), (0x00, 0xCD, 0x00), (0xCD, 0xCD, 0x00),
    (0x00, 0x00, 0xEE), (0xCD, 0x00, 0xCD), (0x00, 0xCD, 0xCD), (0xE5, 0xE5, 0xE5),
    (0x7F, 0x7F, 0x7F), (0xFF, 0x00, 0x00), (0x00, 0xFF, 0x00), (0xFF, 0xFF, 0x00),
    (0x5C, 0x5C, 0xFF), (0xFF, 0x00, 0xFF), (0x00, 0xFF, 0xFF), (0xFF, 0xFF, 0xFF),
  ].enumerated().map { slot, channels in
    (slot, TerminalRGBColor(red: channels.0, green: channels.1, blue: channels.2))
  }
)

private func rgb(_ red: UInt8, _ green: UInt8, _ blue: UInt8) -> TerminalRGBColor {
  TerminalRGBColor(red: red, green: green, blue: blue)
}

private func describe(_ color: Color) -> String {
  switch color {
  case .default: "default"
  case .ansi(let named): "\(named)"
  case .indexed(let index): "indexed(\(index))"
  case .rgb(let red, let green, let blue):
    "#" + [red, green, blue].map { String(format: "%02x", $0) }.joined()
  }
}

private func describe(_ style: Style) -> String {
  var parts: [String] = []
  if style.foreground != .default {
    parts.append("fg=\(describe(style.foreground))")
  }
  if style.background != .default {
    parts.append("bg=\(describe(style.background))")
  }
  let names: [(TextAttributes, String)] = [
    (.bold, "bold"), (.dim, "dim"), (.italic, "italic"), (.reverse, "reverse"),
    (.strikethrough, "strikethrough"),
  ]
  parts += names.filter { style.attributes.contains($0.0) }.map(\.1)
  if style.underlineStyle != .none {
    parts.append("underline=\(style.underlineStyle)")
  }
  return parts.isEmpty ? "plain" : parts.joined(separator: " ")
}

/// One line per role: its name, the tier it resolved in, and its style.
private func table(_ roles: StyleRoles) -> String {
  StyleRole.allCases.map { role in
    let resolution = roles.resolution(of: role)
    let name = "\(role)".padding(toLength: 18, withPad: " ", startingAt: 0)
    let tier = "\(resolution.tier)".padding(toLength: 11, withPad: " ", startingAt: 0)
    return name + tier + describe(resolution.style)
  }.joined(separator: "\n")
}

/// A theme of the catalog's review set, and the selection on a well it resolves.
private struct ReviewTheme: CustomTestStringConvertible, Sendable {
  static let all = [
    Self(
      testDescription: "Miniwinter Dark", foreground: rgb(0xD8, 0xD4, 0xCD),
      background: rgb(0x11, 0x26, 0x2D),
      cyan: (rgb(0x88, 0xD4, 0xD5), rgb(0xA6, 0xE1, 0xE2)), selection: "#365055",
      soft: "#5c8488", overSoft: "fg=#11262d bg=#5c8488"),
    Self(
      testDescription: "Miniwinter Light", foreground: rgb(0x31, 0x2E, 0x29),
      background: rgb(0xDC, 0xE4, 0xE8),
      cyan: (rgb(0x00, 0x6F, 0x71), rgb(0x00, 0x56, 0x57)), selection: "#adc1c4",
      soft: "#4d888a", overSoft: "bg=#4d888a"),
    Self(
      testDescription: "Catppuccin Mocha", foreground: rgb(0xCD, 0xD6, 0xF4),
      background: rgb(0x1E, 0x1E, 0x2E),
      cyan: (rgb(0x94, 0xE2, 0xD5), rgb(0xB1, 0xEA, 0xE1)), selection: "#414b58",
      soft: "#688488", overSoft: "fg=#1e1e2e bg=#688488"),
    Self(
      testDescription: "Catppuccin Latte", foreground: rgb(0x4C, 0x4F, 0x69),
      background: rgb(0xEF, 0xF1, 0xF5),
      cyan: (rgb(0x17, 0x92, 0x99), rgb(0x19, 0xA1, 0xA8)), selection: "#c0d0d6",
      soft: "#539094", overSoft: "fg=#eff1f5 bg=#539094"),
    Self(
      testDescription: "xterm", foreground: rgb(0x00, 0x00, 0x00),
      background: rgb(0xFF, 0xFF, 0xFF),
      cyan: (rgb(0x00, 0xCD, 0xCD), rgb(0x00, 0xFF, 0xFF)), selection: "#c5d6d6",
      soft: "#599c9c", overSoft: "bg=#599c9c"),
  ]

  var testDescription: String
  var foreground: TerminalRGBColor
  var background: TerminalRGBColor
  /// Slots 6 and 14, the accent's pair.
  var cyan: (normal: TerminalRGBColor, bright: TerminalRGBColor)
  var selection: String
  /// `soft(accent)`.
  var soft: String
  /// `overSoft(accent)`.
  var overSoft: String

  var roles: StyleRoles {
    StyleRoles(
      TerminalColorInputs(
        depth: .truecolor, foreground: foreground, background: background,
        slots: [6: cyan.normal, 14: cyan.bright]))
  }
}

@Suite
struct StyleRolesTests {
  @Test
  func `a dark terminal that reports its colours resolves every role derived`() {
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .truecolor,
        foreground: rgb(0xD4, 0xD4, 0xD4),
        background: rgb(0x1E, 0x1E, 0x1E),
        slots: xtermSlots
      ))

    #expect(roles.scheme == .dark)
    assertInlineSnapshot(of: table(roles), as: .lines) {
      """
      accent            derived    fg=brightCyan
      border            derived    fg=#707070
      destructive       derived    fg=#ff8080
      disabled          derived    fg=#707070
      error             derived    fg=#ff8080
      focus             derived    bold
      hover             derived    bg=#343434
      info              derived    fg=#9d9dff
      offFill           derived    bg=#4a4a4a
      pending           derived    fg=#ff66ff
      primary           derived    plain
      secondary         derived    fg=#8b8b8b
      selectionFill     derived    bg=#194242
      selectionInactive derived    bg=#3b3b3b
      success           derived    fg=brightGreen
      surface           derived    bg=#2d2d2d
      syntaxComment     derived    fg=#8b8b8b italic
      syntaxConstant    derived    fg=#ff66ff
      syntaxFunction    derived    fg=#9d9dff
      syntaxKeyword     derived    fg=brightCyan
      syntaxPlain       derived    plain
      syntaxPunctuation derived    fg=#8b8b8b
      syntaxString      derived    fg=brightGreen
      syntaxType        derived    fg=brightYellow
      user              derived    plain
      warning           derived    fg=brightYellow
      """
    }
  }

  @Test
  func `a light terminal that reports its colours resolves every role derived`() {
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .truecolor,
        foreground: rgb(0x1E, 0x1E, 0x1E),
        background: rgb(0xFF, 0xFF, 0xFF),
        slots: xtermSlots
      ))

    #expect(roles.scheme == .light)
    assertInlineSnapshot(of: table(roles), as: .lines) {
      """
      accent            derived    fg=#006767
      border            derived    fg=#8f8f8f
      destructive       derived    fg=#c30000
      disabled          derived    fg=#8f8f8f
      error             derived    fg=#c30000
      focus             derived    bold
      hover             derived    bg=#e4e4e4
      info              derived    fg=blue
      offFill           derived    bg=#c9c9c9
      pending           derived    fg=#a400a4
      primary           derived    plain
      secondary         derived    fg=#6d6d6d
      selectionFill     derived    bg=#d6e7e7
      selectionInactive derived    bg=#dbdbdb
      success           derived    fg=#007100
      surface           derived    bg=#ededed
      syntaxComment     derived    fg=#6d6d6d italic
      syntaxConstant    derived    fg=#a400a4
      syntaxFunction    derived    fg=blue
      syntaxKeyword     derived    fg=#006767
      syntaxPlain       derived    plain
      syntaxPunctuation derived    fg=#6d6d6d
      syntaxString      derived    fg=#007100
      syntaxType        derived    fg=#5c5c00
      user              derived    plain
      warning           derived    fg=#5c5c00
      """
    }
  }

  @Test
  func `a terminal that reports no colours resolves every role from its slots`() {
    let roles = StyleRoles(TerminalColorInputs(depth: .ansi16))

    assertInlineSnapshot(of: table(roles), as: .lines) {
      """
      accent            slots      fg=brightCyan
      border            slots      dim
      destructive       slots      fg=brightRed
      disabled          slots      dim
      error             slots      fg=brightRed
      focus             slots      bold
      hover             slots      underline=single
      info              slots      fg=brightBlue
      offFill           slots      bg=brightBlack
      pending           slots      fg=brightMagenta
      primary           slots      plain
      secondary         slots      dim
      selectionFill     slots      reverse
      selectionInactive slots      dim
      success           slots      fg=brightGreen
      surface           slots      bg=brightBlack
      syntaxComment     slots      dim italic
      syntaxConstant    slots      fg=brightMagenta
      syntaxFunction    slots      fg=brightBlue
      syntaxKeyword     slots      fg=brightCyan
      syntaxPlain       slots      plain
      syntaxPunctuation slots      dim
      syntaxString      slots      fg=brightGreen
      syntaxType        slots      fg=brightYellow
      user              slots      plain
      warning           slots      fg=brightYellow
      """
    }
  }

  @Test
  func `a light scheme named by COLORFGBG picks the light slots`() {
    let roles = StyleRoles(TerminalColorInputs(depth: .ansi16, colorFGBG: "0;15"))

    #expect(roles.scheme == .light)
    assertInlineSnapshot(of: table(roles), as: .lines) {
      """
      accent            slots      fg=cyan
      border            slots      dim
      destructive       slots      fg=red
      disabled          slots      dim
      error             slots      fg=red
      focus             slots      bold
      hover             slots      underline=single
      info              slots      fg=blue
      offFill           slots      plain
      pending           slots      fg=magenta
      primary           slots      plain
      secondary         slots      dim
      selectionFill     slots      reverse
      selectionInactive slots      dim
      success           slots      fg=green
      surface           slots      plain
      syntaxComment     slots      dim italic
      syntaxConstant    slots      fg=magenta
      syntaxFunction    slots      fg=blue
      syntaxKeyword     slots      fg=cyan
      syntaxPlain       slots      plain
      syntaxPunctuation slots      dim
      syntaxString      slots      fg=green
      syntaxType        slots      fg=yellow
      user              slots      plain
      warning           slots      fg=yellow
      """
    }
  }

  @Test
  func `a session that draws no colour resolves every role monochrome`() {
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .noColor,
        foreground: rgb(0xD4, 0xD4, 0xD4),
        background: rgb(0x1E, 0x1E, 0x1E),
        slots: xtermSlots
      ))

    assertInlineSnapshot(of: table(roles), as: .lines) {
      """
      accent            monochrome bold
      border            monochrome dim
      destructive       monochrome plain
      disabled          monochrome dim
      error             monochrome plain
      focus             monochrome bold
      hover             monochrome underline=single
      info              monochrome plain
      offFill           monochrome plain
      pending           monochrome plain
      primary           monochrome plain
      secondary         monochrome dim
      selectionFill     monochrome reverse
      selectionInactive monochrome dim
      success           monochrome plain
      surface           monochrome plain
      syntaxComment     monochrome dim italic
      syntaxConstant    monochrome plain
      syntaxFunction    monochrome plain
      syntaxKeyword     monochrome plain
      syntaxPlain       monochrome plain
      syntaxPunctuation monochrome dim
      syntaxString      monochrome plain
      syntaxType        monochrome plain
      user              monochrome plain
      warning           monochrome plain
      """
    }
  }

  @Test
  func `a known background at 256 colours still needs the slots for a hue role`() {
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .indexed256,
        foreground: rgb(0xD4, 0xD4, 0xD4),
        background: rgb(0x1E, 0x1E, 0x1E)
      ))

    #expect(roles.resolution(of: .secondary).tier == .derived)
    #expect(roles.resolution(of: .error).tier == .slots)
  }

  @Test
  func `a tint moves the accent and the selection fill made from it`() {
    var roles = StyleRoles(
      TerminalColorInputs(
        depth: .truecolor,
        foreground: rgb(0xD4, 0xD4, 0xD4),
        background: rgb(0x1E, 0x1E, 0x1E),
        slots: xtermSlots
      ))
    let fill = roles[.selectionFill]
    roles.tint(.ansi(.green))

    #expect(roles[.accent].foreground == .ansi(.green))
    #expect(roles[.selectionFill] != fill)
  }

  @Test
  func `a tint in a session that draws no colour keeps the accent bold`() {
    var roles = StyleRoles(TerminalColorInputs(depth: .noColor))
    roles.tint(.ansi(.magenta))

    #expect(roles[.accent] == Style(attributes: .bold))
    #expect(roles[.selectionFill] == Style(attributes: .reverse))
  }

  @Test
  func `an accent that falls to its slots takes the reverse selection fill with it`() {
    // Slot 6 is unanswered, as a partial report from tmux leaves it.
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .truecolor,
        foreground: rgb(0xD8, 0xD4, 0xCD),
        background: rgb(0x11, 0x26, 0x2D),
        slots: [14: rgb(0xA6, 0xE1, 0xE2)]
      ))

    #expect(roles.resolution(of: .accent).tier == .slots)
    #expect(roles.resolution(of: .selectionFill).tier == .slots)
    #expect(roles[.selectionFill] == Style(attributes: .reverse))
  }

  @Test
  func `the selection fill at 256 colours is reverse video`() {
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .indexed256,
        foreground: rgb(0xD4, 0xD4, 0xD4),
        background: rgb(0x1E, 0x1E, 0x1E),
        slots: xtermSlots
      ))

    #expect(roles.resolution(of: .accent).tier == .derived)
    #expect(roles[.selectionFill] == Style(attributes: .reverse))
  }

  @Test(arguments: ReviewTheme.all)
  fileprivate func
    `a tinted selection on a well is mixed from the well and keeps its text`(
      theme: ReviewTheme
    ) throws
  {
    let roles = theme.roles
    let fill = roles.selectionFill(on: roles[.surface])

    #expect(describe(fill) == "bg=\(theme.selection)")
    #expect(fill != roles[.selectionFill])
    guard case .rgb(let red, let green, let blue) = fill.background else {
      Issue.record("the selection on a well is a colour")
      return
    }
    #expect(rgb(red, green, blue).contrast(with: theme.foreground) >= 4.5)
  }

  @Test(arguments: ReviewTheme.all)
  fileprivate func
    `the soft accent takes the first strength from half that reaches three`(
      theme: ReviewTheme
    )
  {
    #expect(describe(theme.roles.soft(.accent)) == "fg=\(theme.soft)")
  }

  @Test(arguments: ReviewTheme.all)
  fileprivate func `text over a soft accent fill is on its shade and reads there`(
    theme: ReviewTheme
  ) {
    #expect(describe(theme.roles.overSoft(.accent)) == theme.overSoft)
  }

  @Test
  func `a light terminal's soft fill takes the normal slot under a bright role`() {
    let light = ReviewTheme.all[1]
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .ansi16, foreground: light.foreground, background: light.background,
        slots: [6: light.cyan.normal, 14: light.cyan.bright]))

    // The role takes the slot with more contrast, which here is the bright one.
    #expect(describe(roles[.accent]) == "fg=brightCyan")
    #expect(describe(roles.soft(.accent)) == "fg=cyan")
    #expect(describe(roles.overSoft(.accent)) == "fg=cyan reverse")
  }

  @Test
  func `a soft fill follows the role's tier`() {
    let foreground = rgb(0xD4, 0xD4, 0xD4)
    let background = rgb(0x1E, 0x1E, 0x1E)
    func inputs(_ depth: ColorCapability) -> TerminalColorInputs {
      TerminalColorInputs(
        depth: depth, foreground: foreground, background: background, slots: xtermSlots)
    }
    let cases: [(String, TerminalColorInputs)] = [
      ("truecolor", inputs(.truecolor)),
      ("256 colours", inputs(.indexed256)),
      (
        "background unknown",
        TerminalColorInputs(depth: .truecolor, foreground: foreground, slots: xtermSlots)
      ),
      ("slots dark", inputs(.ansi16)),
      ("slots light", TerminalColorInputs(depth: .ansi16, colorFGBG: "0;15")),
      ("no colour", inputs(.noColor)),
    ]
    let sections = cases.map { name, inputs in
      let roles = StyleRoles(inputs)
      let lines = [StyleRole.accent, .error, .primary, .secondary].map { role in
        "  " + "\(role)".padding(toLength: 10, withPad: " ", startingAt: 0)
          + describe(roles.soft(role)).padding(toLength: 12, withPad: " ", startingAt: 0)
          + "over  " + describe(roles.overSoft(role))
      }
      return ([name] + lines).joined(separator: "\n")
    }

    assertInlineSnapshot(of: sections.joined(separator: "\n"), as: .lines) {
      """
      truecolor
        accent    fg=#0f8f8f  over  fg=#1e1e1e bg=#0f8f8f
        error     fg=#a55959  over  bg=#a55959
        primary   fg=#797979  over  fg=#1e1e1e bg=#797979
        secondary fg=#6a6a6a  over  bg=#6a6a6a
      256 colours
        accent    fg=#0f8f8f  over  fg=#1e1e1e bg=#0f8f8f
        error     fg=#a55959  over  bg=#a55959
        primary   fg=#797979  over  fg=#1e1e1e bg=#797979
        secondary fg=#6a6a6a  over  bg=#6a6a6a
      background unknown
        accent    fg=cyan     over  fg=cyan reverse
        error     fg=red      over  fg=red reverse
        primary   plain       over  reverse
        secondary dim         over  dim reverse
      slots dark
        accent    fg=cyan     over  fg=cyan reverse
        error     fg=red      over  fg=red reverse
        primary   plain       over  reverse
        secondary dim         over  dim reverse
      slots light
        accent    fg=cyan     over  fg=cyan reverse
        error     fg=red      over  fg=red reverse
        primary   plain       over  reverse
        secondary dim         over  dim reverse
      no colour
        accent    dim         over  dim reverse
        error     dim         over  dim reverse
        primary   dim         over  dim reverse
        secondary dim         over  dim reverse
      """
    }
  }

  @Test
  func `a soft fill keeps an app's colour, whole where no shade reaches three to one`() {
    var derived = ReviewTheme.all[0].roles
    derived.tint(.rgb(0x20, 0x30, 0x38))
    #expect(derived.soft(.accent) == Style(foreground: .rgb(0x20, 0x30, 0x38)))
    #expect(derived.overSoft(.accent) == Style(background: .rgb(0x20, 0x30, 0x38)))
  }

  @Test(arguments: [
    (Color.ansi(.brightGreen), Color.ansi(.green)),
    (.indexed(12), .indexed(4)),
    (.ansi(.green), .ansi(.green)),
    (.ansi(.brightBlack), .ansi(.brightBlack)),
    (.indexed(208), .indexed(208)),
  ])
  func `a soft fill in the slots steps a bright hue slot down`(tint: Color, soft: Color) {
    var roles = StyleRoles(TerminalColorInputs(depth: .ansi16))
    roles.tint(tint)

    #expect(roles.soft(.accent) == Style(foreground: soft))
  }

  @Test
  func `a selection off a well, and one that is no tint, is the selection fill`() {
    var roles = ReviewTheme.all[0].roles
    #expect(roles.selectionFill(on: Style()) == roles[.selectionFill])

    let reverse = StyleRoles(
      TerminalColorInputs(
        depth: .indexed256, foreground: rgb(0xD4, 0xD4, 0xD4),
        background: rgb(0x1E, 0x1E, 0x1E), slots: xtermSlots))
    #expect(reverse.selectionFill(on: reverse[.surface]) == Style(attributes: .reverse))

    let given = Style(background: .rgb(0x40, 0x00, 0x40))
    roles.override(.selectionFill, with: given)
    #expect(roles.selectionFill(on: roles[.surface]) == given)
  }

  @Test
  func `a tint moves the selection on a well with the accent`() {
    var roles = ReviewTheme.all[0].roles
    let untinted = roles.selectionFill(on: roles[.surface])
    roles.tint(.rgb(0xFF, 0x00, 0xFF))

    // `mix(surface, accent, 16)`: #21343a toward #ff00ff.
    #expect(describe(roles.selectionFill(on: roles[.surface])) == "bg=#452c5a")
    #expect(roles.selectionFill(on: roles[.surface]) != untinted)
  }

  @Test
  func `a syntax hue below 3 to 1 at 16 colours draws plain`() {
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .ansi16,
        foreground: rgb(0x00, 0x00, 0x00),
        background: rgb(0xFF, 0xFF, 0xFF),
        slots: xtermSlots
      ))
    let syntax = StyleRole.allCases.filter { "\($0)".hasPrefix("syntax") }
    let lines = syntax.map { role in
      "\(role)".padding(toLength: 18, withPad: " ", startingAt: 0)
        + describe(roles[role])
    }

    #expect(roles.scheme == .light)
    assertInlineSnapshot(of: lines.joined(separator: "\n"), as: .lines) {
      """
      syntaxComment     dim italic
      syntaxConstant    fg=magenta
      syntaxFunction    fg=blue
      syntaxKeyword     plain
      syntaxPlain       plain
      syntaxPunctuation dim
      syntaxString      plain
      syntaxType        plain
      """
    }
  }

  @Test
  func `a pair of equal contrast takes the scheme's slot`() {
    var slots = xtermSlots
    slots[6] = slots[14]
    let dark = StyleRoles(
      TerminalColorInputs(
        depth: .ansi16, foreground: rgb(0xFF, 0xFF, 0xFF),
        background: rgb(0x00, 0x00, 0x00), slots: slots))
    let light = StyleRoles(
      TerminalColorInputs(
        depth: .ansi16, foreground: rgb(0x00, 0x00, 0x00),
        background: rgb(0xFF, 0xFF, 0xFF), slots: slots))

    #expect(dark[.accent].foreground == .ansi(.brightCyan))
    #expect(light[.accent].foreground == .ansi(.cyan))
  }

  @Test
  func `a measured pair takes the slot with more contrast whatever the scheme`() {
    // On a dark background whose bright cyan is darker than its cyan, the cyan wins.
    var slots = xtermSlots
    slots[14] = rgb(0x00, 0x30, 0x30)
    let roles = StyleRoles(
      TerminalColorInputs(
        depth: .ansi16, foreground: rgb(0xFF, 0xFF, 0xFF),
        background: rgb(0x00, 0x00, 0x00), slots: slots))

    #expect(roles.scheme == .dark)
    #expect(roles[.accent].foreground == .ansi(.cyan))
  }

  @Test
  func `solid and faint fills follow the role's tier`() {
    let cases: [(String, TerminalColorInputs)] = [
      (
        "derived dark",
        TerminalColorInputs(
          depth: .truecolor, foreground: rgb(0xD4, 0xD4, 0xD4),
          background: rgb(0x1E, 0x1E, 0x1E), slots: xtermSlots)
      ),
      ("slots dark", TerminalColorInputs(depth: .ansi16)),
      ("slots light", TerminalColorInputs(depth: .ansi16, colorFGBG: "0;15")),
      ("monochrome", TerminalColorInputs(depth: .noColor)),
    ]
    let sections = cases.map { name, inputs in
      let roles = StyleRoles(inputs)
      let lines = [StyleRole.accent, .error, .secondary, .focus, .primary].map { role in
        "  " + "\(role)".padding(toLength: 10, withPad: " ", startingAt: 0) + "solid "
          + describe(roles.solid(role)).padding(toLength: 30, withPad: " ", startingAt: 0)
          + "faint " + describe(roles.faint(role))
      }
      return ([name] + lines).joined(separator: "\n")
    }

    assertInlineSnapshot(of: sections.joined(separator: "\n"), as: .lines) {
      """
      derived dark
        accent    solid fg=#1e1e1e bg=brightCyan bold faint fg=brightCyan bg=#194242
        error     solid fg=#1e1e1e bg=#ff8080 bold    faint fg=#ff8080 bg=#422e2e
        secondary solid fg=#1e1e1e bg=#8b8b8b bold    faint fg=#8b8b8b bg=#2f2f2f
        focus     solid bold reverse                  faint bg=#3b3b3b bold
        primary   solid bold reverse                  faint bg=#3b3b3b
      slots dark
        accent    solid fg=brightCyan bold reverse    faint fg=brightCyan bg=brightBlack
        error     solid fg=brightRed bold reverse     faint fg=brightRed bg=brightBlack
        secondary solid bg=brightBlack bold           faint bg=brightBlack dim
        focus     solid bold reverse                  faint bg=brightBlack bold
        primary   solid bold reverse                  faint bg=brightBlack
      slots light
        accent    solid fg=cyan bold reverse          faint fg=cyan
        error     solid fg=red bold reverse           faint fg=red
        secondary solid bold reverse                  faint dim
        focus     solid bold reverse                  faint bold
        primary   solid bold reverse                  faint plain
      monochrome
        accent    solid bold reverse                  faint reverse
        error     solid bold reverse                  faint reverse
        secondary solid bold reverse                  faint reverse
        focus     solid bold reverse                  faint reverse
        primary   solid bold reverse                  faint reverse
      """
    }
  }
}

@Suite
struct StyleModifierTests {
  @Test
  func `a tint reaches the accent its content reads`() {
    let size = TerminalSize(columns: 2, rows: 1)
    let graph = ViewGraph(
      root: {
        EnvironmentReader { environment in
          TextRows("ab", style: environment.styleRoles[.accent])
        }
        .tint(.ansi(.green))
      },
      size: size
    )
    let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      a{fg=ansi(TesseraTerminalANSI.ANSIColor.green)} b{fg=ansi(TesseraTerminalANSI.ANSIColor.green)}
      """
    }
  }

  @Test
  func
    `a text's own default colour and plain style inherit until a modifier forces them`()
  {
    let size = TerminalSize(columns: 2, rows: 1)
    let plain = Style(foreground: .default, attributes: [], underlineStyle: .none)
    let inherits = ViewGraph(
      root: { TextRows("ab", style: plain).foreground(.ansi(.red)).underline().bold() },
      size: size
    )
    let forced = ViewGraph(
      root: {
        TextRows("ab", style: plain).foreground(.default).underline(false).bold(false)
          .foreground(.ansi(.red)).underline().bold()
      },
      size: size
    )

    assertInlineSnapshot(
      of: withTestFrame(size: size) { inherits.render(into: $0) }.buffer, as: .bufferState
    ) {
      """
      a{fg=ansi(TesseraTerminalANSI.ANSIColor.red),bold,underline=single} b{fg=ansi(TesseraTerminalANSI.ANSIColor.red),bold,underline=single}
      """
    }
    assertInlineSnapshot(
      of: withTestFrame(size: size) { forced.render(into: $0) }.buffer, as: .bufferState
    ) {
      """
      a b
      """
    }
  }

  @Test
  func `text inherits the style its ancestors set and its own style wins`() {
    let size = TerminalSize(columns: 2, rows: 1)
    let plain = ViewGraph(
      root: { TextRows("ab").foreground(.ansi(.blue)).bold() }, size: size)
    let styled = ViewGraph(
      root: {
        TextRows("cd", style: Style(foreground: .ansi(.red))).foreground(.ansi(.blue))
          .bold()
      },
      size: size
    )

    assertInlineSnapshot(
      of: withTestFrame(size: size) { plain.render(into: $0) }.buffer, as: .bufferState
    ) {
      """
      a{fg=ansi(TesseraTerminalANSI.ANSIColor.blue),bold} b{fg=ansi(TesseraTerminalANSI.ANSIColor.blue),bold}
      """
    }
    assertInlineSnapshot(
      of: withTestFrame(size: size) { styled.render(into: $0) }.buffer, as: .bufferState
    ) {
      """
      c{fg=ansi(TesseraTerminalANSI.ANSIColor.red),bold} d{fg=ansi(TesseraTerminalANSI.ANSIColor.red),bold}
      """
    }
  }

  @Test
  func `wrapped text carries the inherited style on every row and on the mark`() {
    let size = TerminalSize(columns: 3, rows: 2)
    let graph = ViewGraph(
      root: {
        TextRows(
          TextSpan("ab "),
          TextSpan("cd", style: Style(attributes: [.italic])),
          TextSpan(" ef")
        )
        .lineLimit(2)
        .foreground(.ansi(.blue)).bold()
      },
      size: size
    )
    let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      a{fg=ansi(TesseraTerminalANSI.ANSIColor.blue),bold} b{fg=ansi(TesseraTerminalANSI.ANSIColor.blue),bold} ·
      c{fg=ansi(TesseraTerminalANSI.ANSIColor.blue),bold,italic} d{fg=ansi(TesseraTerminalANSI.ANSIColor.blue),bold,italic} …{fg=ansi(TesseraTerminalANSI.ANSIColor.blue),bold}
      """
    }
  }

  @Test
  func
    `a span's fill stays beside its role in every tier and where a tier has none it is reverse`()
  {
    let derived = StyleRoles(
      TerminalColorInputs(
        depth: .truecolor,
        foreground: rgb(0xD4, 0xD4, 0xD4),
        background: rgb(0x1E, 0x1E, 0x1E),
        slots: xtermSlots
      ))
    let dark = StyleRoles(TerminalColorInputs(depth: .ansi16))
    let light = StyleRoles(TerminalColorInputs(depth: .ansi16, colorFGBG: "0;15"))
    let monochrome = StyleRoles(TerminalColorInputs(depth: .noColor))
    let mark = SpanLook(fill: .faint(.accent))
    let toned = SpanLook(role: .error, fill: .faint(.accent))
    let code = SpanLook(role: .warning, fill: .surface)

    #expect(
      mark.style(in: derived) == Style(background: derived.faint(.accent).background))
    #expect(derived.faint(.accent).background != .default)
    #expect(toned.style(in: derived).foreground == derived[.error].foreground)
    #expect(toned.style(in: derived).background == derived.faint(.accent).background)
    #expect(code.style(in: derived).background == derived[.surface].background)
    #expect(code.style(in: derived).foreground == derived[.warning].foreground)

    #expect(mark.style(in: dark) == Style(background: .ansi(.brightBlack)))
    #expect(code.style(in: dark).background == .ansi(.brightBlack))

    #expect(mark.style(in: light) == Style(attributes: .reverse))
    #expect(toned.style(in: light).attributes == .reverse)
    #expect(toned.style(in: light).foreground == light[.error].foreground)
    #expect(code.style(in: light) == light[.warning])

    #expect(mark.style(in: monochrome) == Style(attributes: .reverse))
    #expect(code.style(in: monochrome) == monochrome[.warning])
  }

  @Test
  func `a span's look resolves from the environment under the span's own style`() {
    let size = TerminalSize(columns: 4, rows: 1)
    let graph = ViewGraph(
      root: {
        TextRows(
          TextSpan("ab", look: .role(.accent)),
          TextSpan("cd", look: .role(.accent), style: Style(attributes: [.italic]))
        )
        .tint(.ansi(.green))
      },
      size: size
    )
    let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      a{fg=ansi(TesseraTerminalANSI.ANSIColor.green)} b{fg=ansi(TesseraTerminalANSI.ANSIColor.green)} c{fg=ansi(TesseraTerminalANSI.ANSIColor.green),italic} d{fg=ansi(TesseraTerminalANSI.ANSIColor.green),italic}
      """
    }
  }

  @Test
  func `a nested modifier turns off what an outer one turned on`() {
    let size = TerminalSize(columns: 2, rows: 1)
    let graph = ViewGraph(
      root: { TextRows("ab").bold(false).underline().bold() },
      size: size
    )
    let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      a{underline=single} b{underline=single}
      """
    }
  }
}
