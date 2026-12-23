import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a field's drawing depends on beside its text.
package struct TextEntryStatus: Equatable, Sendable {
  /// Whether the field has focus.
  package var isFocused = false
  /// Whether the program refused the value.
  package var isInvalid = false
  /// Whether the field is dimmed and inert.
  package var isDisabled = false
  /// Whether the text can be read and not edited.
  package var isReadonly = false
  /// Whether a ring frames the field in place of its well.
  package var isRinged = false

  /// A field at rest.
  package init() {}
}

/// The styles and edges a field of editable text draws in: its well, or its ring, at rest,
/// focused, refused, disabled and read-only.
///
/// At rest a field is a well on `surface` with blank edges. Focus keeps the fill and puts
/// ``focusedEdges(in:)`` at both ends, so only the field with focus has heavy bars and no
/// field at rest looks selected beside it. Disabled it keeps the fill and greys its text,
/// and in ASCII or with no color, where the grey alone does not tell it from a field at
/// rest, it stands between brackets. A terminal with no `surface` draws the edges at rest as
/// bars, so the field keeps its extent. A field that can only be read has no well.
package struct TextEntryLook {
  /// The well's fill, which paints nothing where the field has none.
  package private(set) var fill = Style()
  /// The blank cells of the well.
  package var blank: Style { fill.merging(isDisabled ? value : Style()) }
  /// The glyphs at the start and the end of the well, a blank where it has no edge.
  package private(set) var edges: (leading: String, trailing: String) = (" ", " ")
  /// The edges and the ring.
  package private(set) var edge = Style()
  /// The glyphs of the ring; `nil` for a well.
  package private(set) var ring: BorderGlyphs?
  /// The person's text, and the controls in the field.
  package let value: Style
  /// The placeholder, the prompt, the affixes and the other marks in the field.
  package let secondary: Style
  /// The dividers in the field.
  package let divider: Style
  /// A mark that says something is wrong.
  package let error: Style
  /// The selection.
  package let selection: Style

  private let isDisabled: Bool

  /// The styles of the text's own parts, on the fill.
  package var text: TextEntryDrawing.Styles {
    TextEntryDrawing.Styles(
      value: fill.merging(value), secondary: fill.merging(secondary), selection: selection
    )
  }

  /// The look of a field in `status`, with the roles and glyphs of `environment`.
  package init(_ status: TextEntryStatus, in environment: EnvironmentValues) {
    let roles = environment.styleRoles
    let isAscii = environment.charset == .ascii
    func ink(_ role: StyleRole) -> Style {
      roles[status.isDisabled ? .disabled : role]
    }
    isDisabled = status.isDisabled
    value = ink(.primary)
    secondary = ink(.secondary)
    divider = ink(.border)
    error = ink(.error)

    let isActive = status.isFocused && !status.isDisabled
    if status.isRinged {
      selection = roles[.primary].merging(roles[.selectionFill])
      ring = (isActive ? BorderStyle.heavy : .rounded).glyphs(in: environment.charset)
      edge = ink(status.isInvalid ? .error : isActive ? .focus : .border)
      if isActive {
        edge.attributes.insert(.bold)
      }
      return
    }

    let hasSurface = roles[.surface].background != .default
    let restEdges: (leading: String, trailing: String) = isAscii ? ("|", "|") : ("│", "│")
    // A text that can only be read has no well, unless the program refused it.
    if !status.isReadonly || status.isInvalid || status.isDisabled {
      fill = roles[.surface]
    }
    selection = roles[.primary].merging(roles.selectionFill(on: fill))
    if status.isDisabled {
      edge = roles[.disabled]
      if isAscii || roles.inputs.tier == .monochrome {
        edges = ("[", "]")
      } else if !hasSurface {
        edges = restEdges
      }
    } else if isActive {
      edge = roles[status.isInvalid ? .error : .focus]
      edge.attributes.insert(.bold)
      edges = Self.focusedEdges(in: environment)
    } else if status.isInvalid {
      edges = restEdges
      edge = roles[.error]
    } else if !status.isReadonly && !hasSurface {
      edges = restEdges
      edge = roles[.border]
    }
  }

  /// The edges of a field with focus: heavy bars on a `surface` fill. With no fill the bars at
  /// rest are there already, so focus draws half blocks, which stay apart from them without
  /// color. In ASCII a bold `|` looks like `|` and brackets mean disabled, so focus points
  /// inward with `>` and `<`.
  package static func focusedEdges(
    in environment: EnvironmentValues
  ) -> (leading: String, trailing: String) {
    if environment.charset == .ascii {
      return (">", "<")
    }
    guard environment.styleRoles[.surface].background == .default else {
      return ("┃", "┃")
    }
    // A squared shape's two half blocks, each turned to the outer side of its cell.
    let caps = CapShape.squared.caps(in: environment.charset)
    return (caps.trailing, caps.leading)
  }
}
