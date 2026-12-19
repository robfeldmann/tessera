import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// How a button looks once its state is settled: a disabled button draws disabled, as a
/// chip unless it is quiet, a pressed one draws pressed, and any other draws its variant.
enum ButtonLook: Equatable {
  case danger
  case disabled
  case disabledQuiet
  case pressed
  case primary
  case quiet
  case standard

  /// Whether the look draws caps around the label: every look but the quiet ones.
  var drawsCaps: Bool {
    self != .quiet && self != .disabledQuiet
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
      let solid = roles.solid(.accent)
      var plain = solid
      if !isMonochrome {
        plain.attributes.remove(.bold)
      }
      palette = Self(
        caps: solid.chipCaps ?? Style(), bracket: roles[.accent], label: solid,
        icon: plain,
        key: plain, gap: plain, divider: plain)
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
      // The caps are the fill's own ends, so they and the body share one fill; a terminal
      // whose fill paints nothing has no cap to continue it, and the caps draw dim like
      // the rest.
      let fill = roles[.disabledFill]
      let dim = roles[.disabledLabel].merging(fill)
      palette = Self(
        caps: fill.chipCaps ?? roles[.disabled], bracket: dim, label: dim, icon: dim,
        key: dim, gap: dim, divider: standard.divider)
    }
    if let group {
      palette.divider = group.isPrimary ? primaryDivider(roles) : dividerStyle(roles)
    }
    return palette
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
    var column = 0
    for (index, run) in runs.enumerated() {
      if index == 0, withdrawsDivider {
        continue
      }
      region.write(
        run.text, at: TerminalPosition(column: column, row: 0),
        style: environment.defaultStyle.merging(run.style))
      column += run.width
    }
  }
}
