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
/// At rest a field is a well on `surface` with blank edges. Focused it has no fill, so the
/// caret and the selection sit on the terminal's own background, and its edges are heavy
/// bars. A terminal with no `surface` draws the edges at rest as bars, so the field keeps its
/// extent.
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

  /// The look of a field in `status`, with the roles, glyphs and open looks of
  /// `environment`.
  package init(_ status: TextEntryStatus, in environment: EnvironmentValues) {
    let roles = environment.styleRoles
    let looks = environment.kindLooks
    let isAscii = environment.charset == .ascii
    func ink(_ role: StyleRole) -> Style {
      roles[status.isDisabled ? .disabled : role]
    }
    isDisabled = status.isDisabled
    value = ink(.primary)
    secondary = ink(.secondary)
    divider = ink(.border)
    error = ink(.error)
    selection = roles[.primary].merging(roles[.selectionFill])

    let isActive = status.isFocused && !status.isDisabled
    if status.isRinged {
      ring = (isActive ? BorderStyle.heavy : .rounded).glyphs(in: environment.charset)
      edge = ink(status.isInvalid ? .error : isActive ? .focus : .border)
      if isActive {
        edge.attributes.insert(.bold)
      }
      return
    }

    let marksStart = looks.inputFocus == .start
    let hasSurface = roles[.surface].background != .default
    let restEdges: (leading: String, trailing: String) = isAscii ? ("|", "|") : ("│", "│")
    if status.isDisabled ? looks.inputDisabled == .filled : !isActive || marksStart {
      fill = roles[.surface]
    }
    if status.isDisabled {
      edge = roles[.disabled]
      if looks.inputDisabled == .bracketed {
        edges = ("[", "]")
      } else if !hasSurface {
        edges = restEdges
      }
    } else if isActive {
      edge = roles[status.isInvalid ? .error : marksStart ? .accent : .focus]
      if isAscii || !marksStart {
        edge.attributes.insert(.bold)
      }
      let bar = isAscii ? "|" : marksStart ? "▌" : "┃"
      edges = (bar, !marksStart ? bar : hasSurface ? " " : restEdges.trailing)
    } else if status.isInvalid {
      edges = restEdges
      edge = roles[.error]
    } else if status.isReadonly {
      fill = Style()
    } else if !hasSurface {
      edges = restEdges
      edge = roles[.border]
    }
  }
}

private enum IsFieldInvalidKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether the field around a control refused its value, which draws in the control's
  /// edges. The control has no error of its own.
  package var isFieldInvalid: Bool {
    get { self[IsFieldInvalidKey.self] }
    set { self[IsFieldInvalidKey.self] = newValue }
  }
}
