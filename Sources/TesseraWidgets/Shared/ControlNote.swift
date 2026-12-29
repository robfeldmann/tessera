import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The line a control draws under its label or itself: its hint, or, while it is disabled
/// with a reason, that reason in italic in the hint's place.
struct ControlNote: Equatable {
  /// The words of the line.
  let text: String
  private let isDisabled: Bool
  private let isReason: Bool

  /// The line of a control with `hint` and `disabled`: the reason `disabled` gives, else
  /// `hint`; `nil` when it has neither. An empty one counts as none.
  init?(hint: String? = nil, disabled: Disabling?) {
    if case .reason(let reason)? = disabled, !reason.isEmpty {
      text = reason
      isReason = true
    } else if let hint, !hint.isEmpty {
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
    TextSpan.words(row ?? text[...], style: style(in: roles))
  }
}

extension TextSpan {
  /// The words of `text` in `style`, the blanks between them in none.
  static func words(_ text: Substring, style: Style) -> [TextSpan] {
    let words = text.split(separator: " ", omittingEmptySubsequences: false)
    return words.enumerated().flatMap { index, word in
      let span = TextSpan(String(word), style: style)
      return index == 0 ? [span] : [TextSpan(" "), span]
    }
  }
}

/// A control's note on rows of its own, wrapped to their width.
struct ControlNoteLine: View {
  let note: ControlNote

  var body: some View {
    EnvironmentReader { environment in
      TextRows(note.spans(in: environment.styleRoles))
    }
  }
}

/// A control, its first child, with a note on the rows under it when it has a second. The
/// control is measured and placed as it would be alone, and the note adds its rows under
/// it.
struct ControlNoteLayout: Equatable, Layout {
  private struct Plan {
    /// What the control is offered.
    var offer: ProposedSize
    var control: TerminalSize
    var noteWidth: Int?
    var noteColumns = 0
    var noteRows = 0
  }

  /// Whether the note wraps within the control's width, so that it moves nothing. A note
  /// that does not takes the width offered, and is as wide as its line.
  let wrapsAtControlWidth: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let plan = plan(proposal, subviews)
    return TerminalSize(
      columns: wrapsAtControlWidth
        ? plan.control.columns : max(plan.control.columns, plan.noteColumns),
      rows: plan.control.rows + plan.noteRows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let plan = plan(proposal, subviews)
    subviews[0].place(at: bounds.origin, proposal: plan.offer)
    if subviews.count > 1, plan.noteWidth != 0 {
      subviews[1].place(
        at: TerminalPosition(
          column: bounds.origin.column, row: bounds.origin.row + plan.control.rows),
        proposal: ProposedSize(width: plan.noteWidth, height: plan.noteRows))
    }
  }

  private func plan(_ proposal: ProposedSize, _ subviews: Subviews) -> Plan {
    var plan = Plan(offer: proposal, control: subviews[0].sizeThatFits(proposal))
    plan.noteWidth = wrapsAtControlWidth ? plan.control.columns : proposal.width
    guard subviews.count > 1, plan.noteWidth != 0 else {
      return plan
    }
    let note = subviews[1].sizeThatFits(
      ProposedSize(width: plan.noteWidth, height: nil))
    plan.noteColumns = note.columns
    plan.noteRows = note.rows
    guard let height = proposal.height else {
      return plan
    }
    // A control that fills its height leaves the note its rows, and keeps one of its own.
    // One that does not keeps all its rows, and the note is cut.
    plan.offer = proposal.with(height: max(height - note.rows, min(height, 1)))
    plan.control = subviews[0].sizeThatFits(plan.offer)
    plan.noteRows = min(note.rows, max(height - plan.control.rows, 0))
    return plan
  }
}

extension View {
  /// This control, with the reason `disabled` gives on the rows under it, within its
  /// width.
  func reasoned(_ disabled: Disabling?) -> some View {
    ControlNoteLayout(wrapsAtControlWidth: true) {
      self
      if let note = ControlNote(disabled: disabled) {
        ControlNoteLine(note: note)
      }
    }
  }
}
