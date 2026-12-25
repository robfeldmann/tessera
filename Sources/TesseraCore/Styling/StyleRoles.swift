import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalInput

/// Whether the terminal's background is light or dark.
public enum ColorScheme: Equatable, Hashable, Sendable {
  /// Light text on a dark background.
  case dark
  /// Dark text on a light background.
  case light
}

/// How a role finds its colour: blended from the terminal's own colours, taken from its ANSI
/// slots, or carried by attributes alone.
package enum ColorTier: Equatable, Hashable, Sendable {
  /// Blends of the reported foreground, background, and slot colours, with contrast guards.
  case derived
  /// Attributes only, with no colour: under `NO_COLOR`, `TERM=dumb`, or a forced level of no
  /// colour.
  case monochrome
  /// ANSI slot indices plus attributes, from the colour scheme's column.
  case slots
}

/// What the terminal said about its colours: the inputs every role resolves from.
package struct TerminalColorInputs: Equatable, Sendable {
  /// The colour depth the session renders at, after `NO_COLOR` and any override.
  package var depth: ColorCapability
  /// The default foreground, or `nil` when unknown.
  package var foreground: TerminalRGBColor?
  /// The default background, or `nil` when unknown.
  package var background: TerminalRGBColor?
  /// The reported ANSI slots 0 through 15; a slot with no entry is unknown.
  package var slots: [Int: TerminalRGBColor]
  /// The `COLORFGBG` variable, which names the scheme when the background is unknown.
  package var colorFGBG: String?

  /// Light when black text would out-contrast white text on the background; otherwise light
  /// only when `COLORFGBG`'s last field is background slot 7 or 15. Dark when nothing says.
  package var scheme: ColorScheme {
    if let background {
      let shifted = background.luminance + 0.05
      return shifted * shifted > 0.0525 ? .light : .dark
    }
    let fields = colorFGBG?.split(separator: ";", omittingEmptySubsequences: false) ?? []
    guard (2...3).contains(fields.count), let last = fields.last, let slot = Int(last)
    else {
      return .dark
    }
    return slot == 7 || slot == 15 ? .light : .dark
  }

  /// The tier the neutral roles resolve in; a hue role whose slot pair is unknown, and the
  /// selection fill at 256 colours, fall to `slots` from `derived`.
  package var tier: ColorTier {
    switch depth {
    case .noColor:
      .monochrome
    case .indexed256, .truecolor:
      foreground != nil && background != nil ? .derived : .slots
    case .ansi16, .unknown:
      .slots
    }
  }

  package init(
    depth: ColorCapability = .unknown,
    foreground: TerminalRGBColor? = nil,
    background: TerminalRGBColor? = nil,
    slots: [Int: TerminalRGBColor] = [:],
    colorFGBG: String? = nil
  ) {
    self.depth = depth
    self.foreground = foreground
    self.background = background
    self.slots = slots
    self.colorFGBG = colorFGBG
  }
}

/// A role a view draws in: a meaning, resolved to a complete `Style` for the terminal at hand.
package enum StyleRole: CaseIterable, Hashable, Sendable {
  /// The program's own color, marking what is selected, the main button and whatever is
  /// under way.
  case accent
  /// Structural lines: frames, rules, separators, tracks.
  case border
  /// A destructive action: the error colour without an underline.
  case destructive
  /// Disabled labels and glyphs.
  case disabled
  /// Errors and failures.
  case error
  /// The focus owner: the default foreground in bold.
  case focus
  /// The background of the pointer-hovered row.
  case hover
  /// Neutral information.
  case info
  /// The background of a control that is off.
  case offFill
  /// Work that is held up: in a queue, waiting for a yes, or not yet begun.
  case pending
  /// Ordinary content.
  case primary
  /// Receding text: descriptions, captions, idle or muted states.
  case secondary
  /// The selected rows of a focused list or table.
  case selectionFill
  /// The selected rows of an unfocused list or table.
  case selectionInactive
  /// Success and healthy states.
  case success
  /// A quiet raised background: keycaps, stripes, inline code.
  case surface
  /// Comments.
  case syntaxComment
  /// Numbers and named constants.
  case syntaxConstant
  /// Functions and macros.
  case syntaxFunction
  /// Keywords.
  case syntaxKeyword
  /// Identifiers and plain code.
  case syntaxPlain
  /// Punctuation and operators.
  case syntaxPunctuation
  /// String literals.
  case syntaxString
  /// Types.
  case syntaxType
  /// The person's own content: ordinary content an app may restyle on its own.
  case user
  /// Warnings.
  case warning

  /// The normal ANSI slot, 1 through 6, of a role drawn in a hue; its bright slot is 8 more.
  package var hueSlot: Int? {
    switch self {
    case .destructive, .error: 1
    case .success, .syntaxString: 2
    case .syntaxType, .warning: 3
    case .info, .syntaxFunction: 4
    case .pending, .syntaxConstant: 5
    case .accent, .syntaxKeyword: 6
    default: nil
    }
  }

  var isSyntax: Bool {
    switch self {
    case .syntaxComment, .syntaxConstant, .syntaxFunction, .syntaxKeyword, .syntaxPlain,
      .syntaxPunctuation, .syntaxString, .syntaxType:
      true
    default:
      false
    }
  }
}

/// Every role resolved for one terminal's colours, plus the app's overrides.
///
/// A role resolves in the best tier its inputs allow: `monochrome` when the session draws no
/// colour, `derived` when the depth is 256 colours or more and the foreground and background
/// are known (a hue role also needs its slot pair), and `slots` otherwise. The arithmetic and
/// the tables are the catalog's design tokens.
package struct StyleRoles: Equatable, Sendable {
  /// One resolved role.
  package struct Resolved: Equatable, Sendable {
    /// The complete style a view draws the role in.
    package var style: Style
    /// The tier the role resolved in.
    package var tier: ColorTier
    /// The role's colour as RGB, when known: what its composite styles blend.
    package var rgb: TerminalRGBColor?
  }

  static let slotColors: [ANSIColor] = [
    .black, .red, .green, .yellow, .blue, .magenta, .cyan, .white,
    .brightBlack, .brightRed, .brightGreen, .brightYellow,
    .brightBlue, .brightMagenta, .brightCyan, .brightWhite,
  ]

  /// The inputs the roles resolved from.
  package let inputs: TerminalColorInputs
  /// The colour scheme the inputs name.
  package let scheme: ColorScheme
  private var resolved: [StyleRole: Resolved] = [:]
  /// Whether `selectionFill` is a style given by `override(_:with:)`, not one made from the
  /// accent.
  private var overridesSelectionFill = false

  /// Resolves every role from `inputs`.
  package init(_ inputs: TerminalColorInputs = TerminalColorInputs()) {
    self.inputs = inputs
    scheme = inputs.scheme
    let resolver = Resolver(inputs: inputs, scheme: scheme)
    for role in StyleRole.allCases where role != .selectionFill {
      resolved[role] = resolver.resolve(role)
    }
    resolved[.selectionFill] = resolver.selectionFill(accent: resolution(of: .accent))
  }

  static func color(_ rgb: TerminalRGBColor) -> Color {
    .rgb(rgb.red, rgb.green, rgb.blue)
  }

  static func slot(of color: ANSIColor) -> Int {
    slotColors.firstIndex(of: color) ?? 0
  }

  /// The resolved `role`: its style, tier, and colour.
  package func resolution(of role: StyleRole) -> Resolved {
    guard let resolution = resolved[role] else {
      preconditionFailure("Every role resolves when the roles are made.")
    }
    return resolution
  }

  /// A solid fill in `role` with a readable bold label: the role's colour behind the
  /// contrasting label in `derived`, reverse video in `slots`, and reverse bold with no
  /// colour.
  package func solid(_ role: StyleRole) -> Style {
    let base = resolution(of: role)
    let reverse = Style(attributes: [.reverse, .bold])
    switch base.tier {
    case .monochrome:
      return reverse
    case .derived:
      guard base.style.foreground != .default, let color = base.rgb,
        let label = label(on: color)
      else {
        return reverse
      }
      return Style(
        foreground: label, background: base.style.foreground, attributes: .bold)
    case .slots:
      if base.style.foreground != .default {
        return Style(foreground: base.style.foreground, attributes: [.reverse, .bold])
      }
      if base.style.attributes.contains(.dim), scheme == .dark {
        return Style(background: .ansi(.brightBlack), attributes: .bold)
      }
      return reverse
    }
  }

  /// A tinted fill derived from `role` with the label in the role: the role blended 16 percent
  /// over the background in `derived`, the ANSI 8 fill on dark slots, no fill on light slots,
  /// and reverse video with no colour.
  package func faint(_ role: StyleRole) -> Style {
    let base = resolution(of: role)
    var style = base.style
    switch base.tier {
    case .monochrome:
      return Style(attributes: .reverse)
    case .derived:
      if let color = base.rgb, let background = inputs.background {
        style.background = Self.color(background.mixed(with: color, percent: 16))
      } else if scheme == .dark {
        style.background = .ansi(.brightBlack)
      }
    case .slots:
      if scheme == .dark {
        style.background = .ansi(.brightBlack)
      }
    }
    return style
  }

  /// The label colour on a fill of `color`: the terminal's background or its default
  /// foreground, whichever contrasts more with the fill; `nil` when either is unknown.
  private func label(on color: TerminalRGBColor) -> Color? {
    guard let foreground = inputs.foreground, let background = inputs.background else {
      return nil
    }
    return background.contrast(with: color) >= foreground.contrast(with: color)
      ? Self.color(background) : .default
  }

  /// A quiet solid shade of `role` for filling cells, as the foreground of the fill. In
  /// `derived` it is the first of 50, 55, up to 100 percent of the role over the background
  /// to reach 3:1 on it. In `slots` a bright hue slot steps down to its normal one and any
  /// other colour stays, under either scheme; with no colour the fill is dim.
  package func soft(_ role: StyleRole) -> Style {
    let base = resolution(of: role)
    var style = base.style
    switch base.tier {
    case .monochrome:
      return Style(attributes: .dim)
    case .derived:
      style.foreground = softShade(of: base).color
    case .slots:
      switch style.foreground {
      case .ansi(let named) where (9...14).contains(Self.slot(of: named)):
        style.foreground = .ansi(Self.slotColors[Self.slot(of: named) - 8])
      case .indexed(let index) where (9...14).contains(index):
        style.foreground = .indexed(index - 8)
      default:
        break
      }
    }
    return style
  }

  /// What is written over ``soft(_:)``'s fill of `role`. In `derived` the fill's shade is
  /// behind a label that reads on it; where there is no background, without colour among
  /// them, it is the soft fill reversed.
  package func overSoft(_ role: StyleRole) -> Style {
    let base = resolution(of: role)
    var reversed = soft(role)
    if base.tier == .derived {
      let shade = softShade(of: base)
      if shade.color != .default, let rgb = shade.rgb, let label = label(on: rgb) {
        return Style(foreground: label, background: shade.color)
      }
    }
    reversed.attributes.insert(.reverse)
    return reversed
  }

  /// A glyph drawn across a cell that a fill of `role`, soft or full, covers, with the fill
  /// whole behind it. In `derived` it takes the colour of `ink`, or the label colour where
  /// that does not reach 3:1 on the fill; otherwise it is the fill's own look reversed.
  package func across(_ role: StyleRole, isSoft: Bool, ink: StyleRole) -> Style {
    var style = isSoft ? overSoft(role) : solid(role)
    style.attributes.remove(.bold)
    // Only `derived` puts the fill behind the glyph as a background.
    let color = self[ink].foreground
    if style.background != .default, let filled = rgb(of: style.background),
      let drawn = rgb(of: color), drawn.contrast(with: filled) >= 3
    {
      style.foreground = color
    }
    return style
  }

  /// The colour of a soft fill of a `derived` role: the first shade from 50 percent that
  /// reaches 3:1 on the background, or the role's emitted colour where none does.
  private func softShade(of base: Resolved) -> (color: Color, rgb: TerminalRGBColor?) {
    if let color = base.rgb, let background = inputs.background {
      for percent in stride(from: 50, to: 100, by: 5) {
        let shade = background.mixed(with: color, percent: percent)
        if shade.contrast(with: background) >= 3 {
          return (Self.color(shade), shade)
        }
      }
    }
    return (base.style.foreground, base.rgb)
  }

  /// The selection on a field's `well`. Where the well has a fill and `selectionFill` is the
  /// tint the roles derive, the accent is mixed into the well's colour, on which the tint of
  /// the background is too faint; everywhere else it is `selectionFill`.
  package func selectionFill(on well: Style) -> Style {
    let fill = resolution(of: .selectionFill)
    guard !overridesSelectionFill, fill.tier == .derived,
      case .rgb(let red, let green, let blue) = well.background,
      let accent = resolution(of: .accent).rgb
    else {
      return fill.style
    }
    let surface = TerminalRGBColor(red: red, green: green, blue: blue)
    return Style(background: Self.color(surface.mixed(with: accent, percent: 16)))
  }

  /// Replaces `role` with `style` verbatim; an `accent` override also moves the selection fill.
  package mutating func override(_ role: StyleRole, with style: Style) {
    let rgb = rgb(of: style.foreground)
    let tier: ColorTier = inputs.tier == .derived && rgb == nil ? .slots : inputs.tier
    resolved[role] = Resolved(style: style, tier: tier, rgb: rgb)
    if role == .accent {
      resolved[.selectionFill] = Resolver(inputs: inputs, scheme: scheme)
        .selectionFill(accent: resolution(of: .accent))
      overridesSelectionFill = false
    } else if role == .selectionFill {
      overridesSelectionFill = true
    }
  }

  /// Overrides `accent` with `color`, which moves `selectionFill` and the accent's composites
  /// with it. A session that draws no colour keeps the monochrome accent, since a tint is a
  /// colour and its bold is the accent's only cue there.
  package mutating func tint(_ color: Color) {
    guard inputs.tier != .monochrome else {
      return
    }
    override(.accent, with: Style(foreground: color))
  }

  /// The RGB of `color`, where the inputs say it: `nil` for a palette entry past the
  /// terminal's own 16, and for what the terminal did not report.
  package func rgb(of color: Color) -> TerminalRGBColor? {
    switch color {
    case .default:
      inputs.foreground
    case .ansi(let named):
      inputs.slots[Self.slot(of: named)]
    case .indexed(let index):
      index < 16 ? inputs.slots[Int(index)] : nil
    case .rgb(let red, let green, let blue):
      TerminalRGBColor(red: red, green: green, blue: blue)
    }
  }

  /// The complete style of `role`.
  package subscript(role: StyleRole) -> Style {
    resolution(of: role).style
  }
}

/// The arithmetic that resolves one role from the inputs.
private struct Resolver {
  let inputs: TerminalColorInputs
  let scheme: ColorScheme

  func resolve(_ role: StyleRole) -> StyleRoles.Resolved {
    switch inputs.tier {
    case .monochrome:
      StyleRoles.Resolved(style: monochrome(role), tier: .monochrome, rgb: nil)
    case .slots:
      slots(role)
    case .derived:
      derived(role)
    }
  }

  /// `faint(accent)` behind the label when the accent resolves `derived`, except at 256
  /// colours, where the quantised tint would land on the inactive selection's grey; reverse
  /// video otherwise.
  func selectionFill(accent: StyleRoles.Resolved) -> StyleRoles.Resolved {
    if accent.tier == .derived, inputs.depth != .indexed256, let color = accent.rgb,
      let background = inputs.background
    {
      let fill = background.mixed(with: color, percent: 16)
      return StyleRoles.Resolved(
        style: Style(background: StyleRoles.color(fill)), tier: .derived, rgb: fill)
    }
    let tier: ColorTier = inputs.tier == .monochrome ? .monochrome : .slots
    return StyleRoles.Resolved(style: Style(attributes: .reverse), tier: tier, rgb: nil)
  }

  // MARK: monochrome

  private func monochrome(_ role: StyleRole) -> Style {
    switch role {
    case .accent, .focus:
      Style(attributes: .bold)
    case .border, .disabled, .secondary, .selectionInactive, .syntaxPunctuation:
      Style(attributes: .dim)
    case .hover:
      Style(underlineStyle: .single)
    case .selectionFill:
      Style(attributes: .reverse)
    case .syntaxComment:
      Style(attributes: [.dim, .italic])
    case .destructive, .error, .info, .offFill, .pending, .primary, .success, .surface,
      .syntaxConstant, .syntaxFunction, .syntaxKeyword, .syntaxPlain, .syntaxString,
      .syntaxType, .user, .warning:
      Style()
    }
  }

  // MARK: slots

  /// The slot of the pair `n`, `n + 8` with more contrast against a measured background;
  /// without one, the bright slot on dark and the normal slot on light.
  private func pick(_ n: Int) -> Int {
    guard let background = inputs.background, let normal = inputs.slots[n],
      let bright = inputs.slots[n + 8]
    else {
      return scheme == .dark ? n + 8 : n
    }
    let normalContrast = normal.contrast(with: background)
    let brightContrast = bright.contrast(with: background)
    if normalContrast == brightContrast {
      return scheme == .dark ? n + 8 : n
    }
    return normalContrast > brightContrast ? n : n + 8
  }

  private func slots(_ role: StyleRole) -> StyleRoles.Resolved {
    if let n = role.hueSlot {
      let slot = pick(n)
      let measured = inputs.slots[slot]
      // At 16 colours a syntax hue that cannot reach 3:1 on the background reads as plain.
      if role.isSyntax, inputs.depth == .ansi16, let measured,
        let background = inputs.background, measured.contrast(with: background) < 3
      {
        return StyleRoles.Resolved(style: Style(), tier: .slots, rgb: inputs.foreground)
      }
      return StyleRoles.Resolved(
        style: Style(foreground: .ansi(StyleRoles.slotColors[slot])), tier: .slots,
        rgb: measured)
    }
    let dark = scheme == .dark
    let style: Style
    switch role {
    case .offFill, .surface:
      style = dark ? Style(background: .ansi(.brightBlack)) : Style()
    default:
      style = monochrome(role)
    }
    let rgb = style.foreground == .default ? inputs.foreground : nil
    return StyleRoles.Resolved(style: style, tier: .slots, rgb: rgb)
  }

  // MARK: derived

  private func derived(_ role: StyleRole) -> StyleRoles.Resolved {
    guard let foreground = inputs.foreground, let background = inputs.background else {
      return slots(role)
    }
    if let n = role.hueSlot {
      return hue(n, background: background) ?? slots(role)
    }

    func ink(from start: Int, floor: Double) -> StyleRoles.Resolved {
      for percent in stride(from: start, through: 100, by: 5) {
        let color = background.mixed(with: foreground, percent: percent)
        if color.contrast(with: background) >= floor {
          return StyleRoles.Resolved(
            style: Style(foreground: percent == 100 ? .default : StyleRoles.color(color)),
            tier: .derived, rgb: color)
        }
      }
      return StyleRoles.Resolved(style: Style(), tier: .derived, rgb: foreground)
    }
    func fill(_ percent: Int) -> StyleRoles.Resolved {
      let color = background.mixed(with: foreground, percent: percent)
      return StyleRoles.Resolved(
        style: Style(background: StyleRoles.color(color)), tier: .derived, rgb: color)
    }

    switch role {
    case .secondary, .syntaxPunctuation:
      return ink(from: 60, floor: 4.5)
    case .syntaxComment:
      var comment = ink(from: 60, floor: 4.5)
      comment.style.attributes.insert(.italic)
      return comment
    case .border, .disabled:
      return ink(from: 45, floor: 3)
    case .surface:
      return fill(8)
    case .hover:
      return fill(12)
    case .selectionInactive:
      return fill(16)
    case .offFill:
      return fill(24)
    case .focus:
      return StyleRoles.Resolved(
        style: Style(attributes: .bold), tier: .derived, rgb: foreground)
    default:
      return StyleRoles.Resolved(style: Style(), tier: .derived, rgb: foreground)
    }
  }

  /// The hue guard: the picked slot mixed toward the scheme's pole in steps of 5 percent
  /// until it reaches 4.5:1 on both the background and `fill16`; `nil` when a slot of the
  /// pair is unknown.
  private func hue(_ n: Int, background: TerminalRGBColor) -> StyleRoles.Resolved? {
    guard let foreground = inputs.foreground, inputs.slots[n] != nil,
      inputs.slots[n + 8] != nil
    else {
      return nil
    }
    let slot = pick(n)
    guard let color = inputs.slots[slot] else {
      return nil
    }
    let pole: TerminalRGBColor =
      if scheme == .light {
        TerminalRGBColor(red: 0, green: 0, blue: 0)
      } else {
        TerminalRGBColor(red: 255, green: 255, blue: 255)
      }
    let fill16 = background.mixed(with: foreground, percent: 16)
    for step in stride(from: 0, through: 100, by: 5) {
      let mixed = color.mixed(with: pole, percent: step)
      if min(mixed.contrast(with: background), mixed.contrast(with: fill16)) >= 4.5 {
        let emitted: Color =
          step == 0 ? .ansi(StyleRoles.slotColors[slot]) : StyleRoles.color(mixed)
        return StyleRoles.Resolved(
          style: Style(foreground: emitted), tier: .derived, rgb: mixed)
      }
    }
    return StyleRoles.Resolved(
      style: Style(foreground: StyleRoles.color(pole)), tier: .derived, rgb: pole)
  }
}
