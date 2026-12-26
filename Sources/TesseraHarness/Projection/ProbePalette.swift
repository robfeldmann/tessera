import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport

/// The palette `term theme=probe` gives a session: every style role resolves to a colour of its
/// own, so a cell's colour names the role that drew it.
///
/// The terminal reports a fixed foreground, background, and set of slots, and every role is
/// overridden with a distinct 24-bit colour: a foreground role as the colour of its text, a
/// fill role as a background. The colours are all light enough that `on(R)`, the label colour
/// of a solid fill, is the terminal's background, which the probe spells `contrast`, and every
/// two roles differ in some channel, so the tinted fills derived from them (`faint(R)`) differ
/// too. The grid of a probed screen spells a colour as the role that owns it, which is the
/// spelling the catalog's styled grids use, and a scenario asserts `fg=focus` instead of an
/// RGB value. Text in the terminal's default foreground is `fg=primary`, the role that is the
/// default foreground in every tier (see ``CellStyleSpec``).
package struct ProbePalette: Equatable, Sendable {
  /// The default foreground the terminal reports.
  static let foreground = TerminalTheme.RGB(0xF4, 0xF4, 0xF4)

  /// The default background the terminal reports. A solid fill's label takes it, so it is
  /// named `contrast`.
  static let background = TerminalTheme.RGB(0x10, 0x10, 0x10)

  /// Every role name a legend or an assertion may use: the roles of the catalog's tokens, the
  /// label colour of a solid fill, and the tinted fill and soft shade of each foreground
  /// role.
  package static let names: Set<String> = {
    var names: Set<String> = ["contrast"]
    for role in StyleRole.allCases {
      names.insert(role.tokenName)
      names.insert("faint(\(role.tokenName))")
      names.insert("soft(\(role.tokenName))")
    }
    return names
  }()

  /// The shared palette, built once.
  package static let shared = Self()

  /// The colours the terminal reports under this theme.
  static var inputs: TerminalColorInputs {
    var slots: [Int: TerminalRGBColor] = [:]
    for (index, color) in TerminalTheme.probe.palette.enumerated() {
      slots[index] = TerminalRGBColor(
        red: color.red, green: color.green, blue: color.blue)
    }
    return TerminalColorInputs(
      depth: .truecolor,
      foreground: TerminalRGBColor(
        red: foreground.red, green: foreground.green, blue: foreground.blue),
      background: TerminalRGBColor(
        red: background.red, green: background.green, blue: background.blue),
      slots: slots)
  }

  private let roleNames: [UInt32: String]

  package init() {
    var names: [UInt32: String] = [:]
    let roles = Self.roles(for: Self.inputs)
    for role in StyleRole.allCases {
      let style = roles[role]
      for color in [style.foreground, style.background] {
        if let key = Self.key(of: color) {
          names[key] = role.tokenName
        }
      }
      if style.background == .default,
        let key = Self.key(of: roles.faint(role).background)
      {
        names[key] = "faint(\(role.tokenName))"
      }
    }
    // A soft shade that is a role's own colour keeps the role's name.
    for role in StyleRole.allCases where roles[role].background == .default {
      if let key = Self.key(of: roles.soft(role).foreground), names[key] == nil {
        names[key] = "soft(\(role.tokenName))"
      }
    }
    names[Self.key(rgb: Self.background)] = "contrast"
    roleNames = names
  }

  /// The colour `role` is drawn in.
  static func color(of role: StyleRole) -> TerminalTheme.RGB {
    let index = StyleRole.allCases.firstIndex(of: role) ?? 0
    let levels: [UInt8] = [0x98, 0xB0, 0xC8, 0xE0, 0xF8]
    return TerminalTheme.RGB(
      levels[index % 5], levels[(index / 5) % 5], levels[(index / 25) % 5])
  }

  /// The roles of a session that reports the probe colours, every one overridden with its
  /// own colour and keeping the attributes its tier gives it.
  static func roles(for inputs: TerminalColorInputs) -> StyleRoles {
    var roles = StyleRoles(inputs)
    let base = roles
    // The accent comes before the selection fill, which an accent override moves.
    let order =
      StyleRole.allCases.filter { $0 != .selectionFill } + [StyleRole.selectionFill]
    for role in order {
      let rgb = color(of: role)
      let style = base[role]
      let probe = Color.rgb(rgb.red, rgb.green, rgb.blue)
      roles.override(
        role,
        with: role.isFill
          ? Style(background: probe, attributes: style.attributes)
          : Style(foreground: probe, attributes: style.attributes))
    }
    return roles
  }

  private static func key(rgb: TerminalTheme.RGB) -> UInt32 {
    UInt32(rgb.red) << 16 | UInt32(rgb.green) << 8 | UInt32(rgb.blue)
  }

  private static func key(of color: Color) -> UInt32? {
    guard case .rgb(let red, let green, let blue) = color else {
      return nil
    }
    return key(rgb: TerminalTheme.RGB(red, green, blue))
  }

  /// The name of the role that owns `color`, or `nil` for a colour no role owns.
  package func name(of color: RenderedColor) -> String? {
    guard case .rgb(let red, let green, let blue) = color else {
      return nil
    }
    return roleNames[Self.key(rgb: TerminalTheme.RGB(red, green, blue))]
  }
}

extension StyleRole {
  /// The role as the catalog's tokens spell it, in a legend or an assertion.
  package var tokenName: String {
    switch self {
    case .accent: "accent"
    case .border: "border"
    case .destructive: "destructive"
    case .disabled: "disabled"
    case .error: "error"
    case .focus: "focus"
    case .hover: "hover"
    case .info: "info"
    case .offFill: "off.fill"
    case .pending: "pending"
    case .primary: "primary"
    case .secondary: "secondary"
    case .selectionFill: "selection.fill"
    case .selectionInactive: "selection.inactive"
    case .success: "success"
    case .surface: "surface"
    case .syntaxComment: "syntax.comment"
    case .syntaxConstant: "syntax.constant"
    case .syntaxFunction: "syntax.function"
    case .syntaxKeyword: "syntax.keyword"
    case .syntaxPlain: "syntax.plain"
    case .syntaxPunctuation: "syntax.punctuation"
    case .syntaxString: "syntax.string"
    case .syntaxType: "syntax.type"
    case .user: "user"
    case .warning: "warning"
    }
  }

  /// A role drawn as a background: the fills and the pointer-hovered row.
  var isFill: Bool {
    switch self {
    case .hover, .offFill, .selectionFill, .selectionInactive, .surface: true
    case .accent, .border, .destructive, .disabled, .error, .focus,
      .info, .pending, .primary, .secondary, .success, .syntaxComment,
      .syntaxConstant, .syntaxFunction, .syntaxKeyword, .syntaxPlain,
      .syntaxPunctuation, .syntaxString, .syntaxType, .user, .warning:
      false
    }
  }
}
