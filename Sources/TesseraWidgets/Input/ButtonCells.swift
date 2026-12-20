import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// How a button looks once its state is settled: a disabled button draws disabled, between
/// brackets unless it is quiet or in a group, a pressed one draws pressed, and any other
/// draws its variant; a solid `danger` button draws as a `primary` one does, in
/// `destructive`.
enum ButtonLook: Equatable {
  case danger
  case disabled
  case disabledQuiet
  case pressed
  case primary
  case quiet
  case solidDanger
  case standard

  /// Whether the look draws caps around the label: every look but the quiet ones.
  var drawsCaps: Bool {
    self != .quiet && self != .disabledQuiet
  }

  /// Whether the caps are the ASCII brackets in every charset: a disabled button has no
  /// fill to end, so it draws `[` and `]` as wide as the half blocks of the enabled one.
  var bracketsCaps: Bool {
    self == .disabled
  }
}

/// The styles a button's cells draw in.
struct ButtonPalette: Equatable {
  /// The caps' style, in the fill's colour.
  var caps: Style
  /// The caps' style in ASCII, where the brackets draw in the fill's role.
  var bracket: Style
  /// The label.
  var label: Style
  /// The icon and the spinner.
  var icon: Style
  /// The key, and the gap before it.
  var key: Style
  /// The blank cell between the icon and the label.
  var gap: Style
  /// The divider before a button in a group, and its blank cells.
  var divider: Style

  /// The palette of `look`, on the plain page or, with `group`, inside a group's fill.
  static func make(
    _ look: ButtonLook, group: ButtonGroupContext?, roles: StyleRoles
  ) -> Self {
    let surface = roles[.surface]
    let isMonochrome = roles.inputs.tier == .monochrome
    let standard = standardPalette(roles: roles, surface: surface)
    var palette: Self
    switch look {
    case .primary:
      palette = solidPalette(.accent, roles: roles)
    case .solidDanger:
      palette = solidPalette(.destructive, roles: roles)
    case .standard:
      palette = standard
    case .quiet where group == nil:
      let label = roles[.primary]
      palette = Self(
        caps: Style(), bracket: label, label: label, icon: roles[.accent],
        key: roles[.secondary], gap: label, divider: standard.divider)
    case .quiet:
      palette = standard
    case .danger where isMonochrome:
      palette = standard
    case .danger:
      let faint = roles.faint(.destructive)
      var tint = faint
      if group?.shape == .toolbar {
        tint = roles[.destructive].merging(surface)
      }
      palette = Self(
        caps: faint.chipCaps ?? Style(), bracket: tint, label: tint, icon: tint,
        key: tint,
        gap: tint, divider: standard.divider)
    case .pressed:
      let faint = roles.faint(.accent)
      palette = Self(
        caps: faint.chipCaps ?? Style(), bracket: faint, label: faint, icon: faint,
        key: faint, gap: faint, divider: standard.divider)
    case .disabled where group != nil, .disabledQuiet where group != nil:
      let dim = roles[.disabled].merging(surface)
      palette = Self(
        caps: dim, bracket: dim, label: dim, icon: dim, key: dim, gap: dim,
        divider: standard.divider)
    case .disabledQuiet:
      let dim = roles[.disabled]
      palette = Self(
        caps: Style(), bracket: dim, label: dim, icon: dim, key: dim, gap: dim,
        divider: standard.divider)
    case .disabled:
      // No fill, so no half blocks: the brackets and everything between them draw in the
      // one dim ink.
      let dim = roles[.disabled]
      palette = Self(
        caps: dim, bracket: dim, label: dim, icon: dim, key: dim, gap: dim,
        divider: standard.divider)
    }
    if let group {
      palette.divider = group.isPrimary ? primaryDivider(roles) : dividerStyle(roles)
    }
    return palette
  }

  /// A solid chip in `role` with a bold label, and its icon and key not bold unless the
  /// page has no colour.
  private static func solidPalette(_ role: StyleRole, roles: StyleRoles) -> Self {
    let solid = roles.solid(role)
    var plain = solid
    if roles.inputs.tier != .monochrome {
      plain.attributes.remove(.bold)
    }
    return Self(
      caps: solid.chipCaps ?? Style(), bracket: roles[role], label: solid, icon: plain,
      key: plain, gap: plain, divider: plain)
  }

  private static func standardPalette(roles: StyleRoles, surface: Style) -> Self {
    let label = roles[.primary].merging(surface)
    return Self(
      caps: surface.chipCaps ?? Style(), bracket: label, label: label,
      icon: roles[.accent].merging(surface), key: roles[.secondary].merging(surface),
      gap: label, divider: dividerStyle(roles))
  }

  /// The divider between the buttons of a group on the raised fill.
  static func dividerStyle(_ roles: StyleRoles) -> Style {
    roles[.border].merging(roles[.surface])
  }

  /// The divider inside a solid group: the label's colour, not bold unless the page has no
  /// colour, where bold is what sets it apart.
  static func primaryDivider(_ roles: StyleRoles) -> Style {
    var style = roles.solid(.accent)
    if roles.inputs.tier != .monochrome {
      style.attributes.remove(.bold)
    }
    return style
  }

  /// Whether a chip of `look` in this palette draws without reverse video in
  /// `environment`: on a fill that reverse video paints, as every fill is with no colour, a
  /// chip that reverse video paints would draw as the fill does. A quiet look has no chip.
  func unreverses(_ look: ButtonLook, in environment: EnvironmentValues) -> Bool {
    look.drawsCaps && environment.defaultStyle.attributes.contains(.reverse)
      && label.attributes.contains(.reverse)
  }

  /// This palette without reverse video, for a chip on a fill that reverse video paints,
  /// where a reversed chip would draw as the fill does: the brackets take the label's style.
  func unreversed() -> Self {
    func plain(_ style: Style) -> Style {
      var style = style
      style.attributes.remove(.reverse)
      return style
    }
    return Self(
      caps: plain(caps), bracket: plain(label), label: plain(label), icon: plain(icon),
      key: plain(key), gap: plain(gap), divider: plain(divider))
  }
}

/// One stretch of a button's cells in one style.
struct ButtonRun: Equatable {
  var text: String
  var style: Style

  /// The cells the text takes.
  var width: Int {
    text.reduce(0) { $0 + terminalCellWidth(of: String($1)) }
  }
}

/// A button's cells: runs of text on one row, as wide as they are however wide the button is
/// offered, so a row that is too narrow clips a button and never narrows it.
///
/// A button after the first of a joined group leads with its divider. Offered no more than
/// its cells without it, the button leaves the divider out: it is the first the group kept.
struct ButtonCells: Equatable, LeafView {
  typealias Body = Never

  var runs: [ButtonRun]
  /// The cells of the first run when it is a divider, else zero.
  var dividerWidth = 0
  /// Whether the runs draw without the reverse video of the fill they sit on.
  var clearsReverse = false

  private var naturalWidth: Int {
    runs.reduce(0) { $0 + $1.width }
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let natural = naturalWidth
    if dividerWidth > 0, let width = proposal.width, width <= natural - dividerWidth {
      return TerminalSize(columns: natural - dividerWidth, rows: 1)
    }
    return TerminalSize(columns: natural, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let withdrawsDivider = dividerWidth > 0 && region.bounds.size.columns < naturalWidth
    var base = environment.defaultStyle
    if clearsReverse {
      base.attributes.remove(.reverse)
    }
    var column = 0
    for (index, run) in runs.enumerated() {
      if index == 0, withdrawsDivider {
        continue
      }
      region.write(
        run.text, at: TerminalPosition(column: column, row: 0),
        style: base.merging(run.style))
      column += run.width
    }
  }
}
