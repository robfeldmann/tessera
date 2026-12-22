import TesseraCore
import TesseraTerminalBuffer

/// The line a control draws under its label: its hint, or, while it is disabled with a
/// reason, that reason in italic in the hint's place.
struct ControlNote: Equatable {
  /// The words of the line.
  let text: String
  private let isDisabled: Bool
  private let isReason: Bool

  /// The line of a control with `hint` and `disabled`; `nil` when it has neither a hint nor
  /// a reason. An empty reason counts as none.
  init?(hint: String?, disabled: Disabling?) {
    if case .reason(let reason)? = disabled, !reason.isEmpty {
      text = reason
      isReason = true
    } else if let hint {
      text = hint
      isReason = false
    } else {
      return nil
    }
    isDisabled = disabled != nil
  }

  /// The style the line draws in: `secondary`, `disabled` while the control is, and italic
  /// for a reason.
  func style(in roles: StyleRoles) -> Style {
    var style = roles[isDisabled ? .disabled : .secondary]
    if isReason {
      style.attributes.insert(.italic)
    }
    return style
  }

  /// The words of the line in its style, the blanks between them in none. `row`, one of
  /// the rows the line wraps into, gives that row's words alone.
  func spans(of row: Substring? = nil, in roles: StyleRoles) -> [TextSpan] {
    let style = style(in: roles)
    let words = (row ?? text[...]).split(separator: " ", omittingEmptySubsequences: false)
    return words.enumerated().flatMap { index, word in
      let span = TextSpan(String(word), style: style)
      return index == 0 ? [span] : [TextSpan(" "), span]
    }
  }
}
