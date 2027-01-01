import TesseraCore

/// The look a group of buttons is sent as.
package enum ButtonsVariant: NamedOption {
  /// One hairline ring and outer corners around all the buttons, dividers between them.
  case joined
  /// Two buttons that belong together, the main one and the one that opens its menu.
  case split
  /// A soft well of bare icon buttons: a pane's tool strip.
  case toolbar
}

/// A date picked out by a small dot in a calendar, colored by its tone or else by the
/// accent.
///
/// A day is written `YYYY-MM-DD`, and a string literal is a mark in the accent.
package struct CalendarMark: ExpressibleByStringLiteral, Hashable, PropValue,
  Sendable
{
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["date", "tone"] }

  /// The day.
  package let date: String
  /// The dot's tone; the accent when `nil`.
  package let tone: Tone?

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = ["date": .string(date)]
    if let tone {
      described["tone"] = tone.descriptionValue
    }
    return .record(described)
  }

  /// A dot on `day`, in `tone`'s color.
  package init(_ day: String, tone: Tone? = nil) {
    date = day
    self.tone = tone
  }

  /// Marks the date `value` with a dot of the accent color.
  package init(stringLiteral value: String) {
    self.init(value)
  }
}

/// A preset of a calendar's week: a range the user picks from the column beside the
/// week strip.
package struct CalendarPreset: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["id", "label"] }

  /// The preset's id.
  package let id: String
  /// What the column shows; the id when `nil`.
  package let label: String?

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = ["id": .string(id)]
    if let label {
      described["label"] = .string(label)
    }
    return .record(described)
  }

  /// A preset whose id is `id`, shown as `label`.
  package init(_ id: String, label: String? = nil) {
    self.id = id
    self.label = label
  }
}

/// The selection of a calendar or a date field: a day, or a range's two ends.
///
/// A day is written `YYYY-MM-DD`.
package enum CalendarValue: Hashable, PropValue, Sendable {
  /// This day.
  case day(String)
  /// The days from the first to the second, in either order; with no second end the range
  /// waits for it.
  case range(String, String?)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["day", "range"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .day(let day):
      .record(["day": .string(day)])
    case .range(let from, let to):
      .record([
        "range": .record(
          to.map { ["from": .string(from), "to": .string($0)] } ?? ["from": .string(from)]
        )
      ])
    }
  }
}

/// What a calendar is sent as.
package enum CalendarVariant: NamedOption {
  /// A month grid.
  case month
  /// One week in a line, with the program's shortcuts, where it gives any, next to it.
  case week
}

/// The day of a calendar's first column.
extension Wording.Weekday: NamedOption {
  /// The day's place in a week from Monday, which is 0.
  var daysAfterMonday: Int {
    switch self {
    case .monday: 0
    case .tuesday: 1
    case .wednesday: 2
    case .thursday: 3
    case .friday: 4
    case .saturday: 5
    case .sunday: 6
    }
  }
}

/// A button attached to an input or an editor: it sends its act when clicked, which a
/// handler of the field answers.
package struct EditorButton: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["act", "busy", "disabled", "help", "icon", "keys", "text", "variant"]
  }

  /// The act a click sends.
  package let action: ActionName
  /// The label; the button shows only its icon without one.
  package var text: String?
  /// A leading icon.
  package var icon: IconName?
  /// What the button is for, which decides its look whatever its style.
  package var role: ButtonRole?
  /// The button's style, or `nil` for the one around the field.
  package var style: ButtonStyle?
  /// The keycaps after the label.
  package var keys: [String] = []
  /// Shown on hover. A button with only an icon is also called this by assistive
  /// technology.
  package var help: String?
  /// Whether the button is faded and inert, and why.
  package var disabled: Disabling?
  /// Whether the button is working: it shows a spinner for its icon and does not react.
  package var isBusy = false

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = ["act": action.descriptionValue]
    described["text"] = text.map(DescriptionValue.string)
    described["icon"] = icon?.descriptionValue
    described["variant"] =
      ButtonVariant(role: role, style: style ?? .automatic)?.descriptionValue
    if !keys.isEmpty {
      described["keys"] = keys.descriptionValue
    }
    described["help"] = help.map(DescriptionValue.string)
    described["disabled"] = disabled?.descriptionValue
    if isBusy {
      described["busy"] = .bool(true)
    }
    return .record(described)
  }

  /// A button for `role` that sends `action`, labeled `text` after `icon`. Without a `style`
  /// it takes the one ``TesseraCore/View/buttonStyle(_:)`` sets around the field.
  package init(
    _ action: ActionName, text: String? = nil, icon: IconName? = nil,
    role: ButtonRole? = nil,
    style: ButtonStyle? = nil
  ) {
    self.action = action
    self.text = text
    self.icon = icon
    self.role = role
    self.style = style
  }

  /// This button in `style` where it names no style of its own.
  func styled(_ style: ButtonStyle) -> Self {
    self.style == nil ? setting(\.style, style) : self
  }

  /// This button showing `key` as a keycap after its label.
  package func keyboardShortcut(_ key: String) -> Self {
    setting(\.keys, [key])
  }

  /// This button showing `keys` as keycaps after its label.
  package func keyboardShortcut(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This button showing the keys `first`, `second` and `more` as keycaps after its label.
  package func keyboardShortcut(_ first: String, _ second: String, _ more: String...)
    -> Self
  {
    setting(\.keys, [first, second] + more)
  }

  /// This button explained by `help`: its tooltip, and its name when there is no label to
  /// read.
  package func help(_ help: String) -> Self {
    setting(\.help, help)
  }

  /// This button faded and inert when `disabled` is true.
  package func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This button faded and inert, with `reason` as its tooltip.
  package func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This button with a spinner, inert, when `busy` is true.
  package func busy(_ busy: Bool = true) -> Self {
    setting(\.isBusy, busy)
  }

  private func setting<Value>(_ keyPath: WritableKeyPath<Self, Value>, _ value: Value)
    -> Self
  {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

/// A styled range of an input's or an editor's text: a UTF-16 range drawn with span tokens
/// and an effect. An empty range is ignored.
package struct EditorDecor: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["effect", "from", "style", "to"] }

  /// The first UTF-16 offset.
  package let from: Int
  /// The offset after the last.
  package let to: Int
  /// The span tokens.
  package let style: [SpanToken]
  /// The effect.
  package let effect: SpanEffect?

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = [
      "from": .integer(from), "to": .integer(to), "style": style.descriptionValue,
    ]
    described["effect"] = effect?.descriptionValue
    return .record(described)
  }

  /// The UTF-16 range `from..<to` of the text drawn with the tokens `style`, and with
  /// `effect`.
  package init(from: Int, to: Int, _ style: SpanToken..., effect: SpanEffect? = nil) {
    self.from = from
    self.to = to
    self.style = style
    self.effect = effect
  }
}

/// The look an editor is sent as.
package enum EditorVariant: NamedOption {
  /// A framed field.
  case field
  /// A tinted well.
  case well
}

/// The look a one-line input is sent as.
package enum InputVariant: NamedOption {
  /// A framed field.
  case field
  /// A tinted well.
  case well
}

/// A field's error or warning: a note under its control, or only the state.
package enum FieldNote: Equatable, PropValue, Sendable {
  /// The state without a note.
  case flag
  /// The state with this note.
  case message(Spans)

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["flag"] }

  package static var fields: Set<String> { ["message"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .flag: .name("flag")
    case .message(let message): .record(["message": message.descriptionValue])
    }
  }
}

/// How a field is sent, one case for each ``FieldStyle`` that names its look.
package enum FieldVariant: NamedOption {
  /// Labels form a column, flush right, which lets every control start at the same place.
  case grid
  /// One line of a settings list: label and hint stacked on one side, the control opposite.
  case row
  /// Label, control and note, one under the other.
  case stacked
}

/// The active cell of a one-time code.
package enum OneTimeCodeFieldCursor: Hashable, PropValue, Sendable {
  /// No active cell.
  case absent
  /// The cell at this index, counted from 0.
  case cell(Int)

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["absent"] }

  package static var fields: Set<String> { ["cell"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .absent: .name("absent")
    case .cell(let index): .record(["cell": .integer(index)])
    }
  }
}

/// What a one-time code draws in a cell that holds a character.
public enum OneTimeCodeFieldMask: Hashable, PropValue, Sendable {
  /// The first character of this string, such as `"*"`.
  case character(String)
  /// A dot.
  case dot
  /// The character itself.
  case visible

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["dot", "none"] }

  package static var fields: Set<String> { ["character"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .character(let character): .record(["character": .string(character)])
    case .dot: .name("dot")
    case .visible: .name("none")
    }
  }
}

/// The verdict a one-time code is ringed as.
public enum OneTimeCodeFieldState: NamedOption {
  /// The cells ringed and the hint colored as an error, the code shaking once.
  case error
  /// The cells ringed as a success.
  case success
}

/// The look a one-time code is sent as.
package enum OneTimeCodeFieldVariant: NamedOption {
  /// Separate tiles.
  case cells
  /// Each group one field split into cells by hairlines.
  case joined
  /// No boxes: digits over rules.
  case underline
}

/// An option of the kind `select`: a text, and what a ``Picker`` shows for it in any style.
package struct PickerMenuOption: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["detail", "disabled", "group", "icon", "label", "value"]
  }

  /// What the menu's selection, its active option and its changes carry.
  let value: String
  /// The option's name in the menu, and on the closed picker while it is the chosen one.
  /// With `nil`, `value` stands in.
  let label: String?
  /// A few quiet words about the option, unless it is ruled out with a reason.
  let hint: String?
  /// An icon before the name. The closed picker shows the chosen option's.
  let icon: IconName?
  /// A heading for a section: consecutive options naming the same group sit under one.
  let group: String?
  /// Whether the option cannot be chosen, and why; it is shown dimmed.
  let disabled: Disabling?

  var isDisabled: Bool { disabled != nil }

  /// What draws of an option: ``label``, or ``value`` without one.
  var title: String { label ?? value }

  /// The option's hint, or the reason that takes its place.
  var note: ControlNote? { ControlNote(hint: hint, disabled: disabled) }

  /// The words of ``note``, which stand at the far end of the option's line in a menu.
  var detail: String? { note?.text }

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = ["value": .string(value)]
    described["label"] = label.map(DescriptionValue.string)
    described["detail"] = detail.map(DescriptionValue.string)
    described["icon"] = icon?.descriptionValue
    described["group"] = group.map(DescriptionValue.string)
    if isDisabled {
      described["disabled"] = .bool(true)
    }
    return .record(described)
  }

  init(
    value: String, label: String? = nil, hint: String? = nil, icon: IconName? = nil,
    group: String? = nil, disabled: Disabling? = nil
  ) {
    self.value = value
    self.label = label
    self.hint = hint
    self.icon = icon
    self.group = group
    self.disabled = disabled
  }

  /// This option sent as `text`, showing what it showed.
  func called(_ text: String) -> Self {
    Self(
      value: text, label: title == text ? nil : title, hint: hint, icon: icon,
      group: group,
      disabled: disabled)
  }
}

/// How a ``PickerMenu`` draws.
package enum PickerMenuVariant: NamedOption {
  /// A framed trigger, for forms and settings.
  case field
  /// No fill, and no frame until the picker has focus or an error, which suits a header or
  /// a toolbar.
  case quiet
}

/// The two ends of a slider's track.
package struct SliderBounds: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["lowerBound", "upperBound"] }

  /// The low end.
  package let lowerBound: Double
  /// The high end.
  package let upperBound: Double

  package var descriptionValue: DescriptionValue {
    .record(["lowerBound": .number(lowerBound), "upperBound": .number(upperBound)])
  }

  /// The ends of `range`.
  package init(_ range: ClosedRange<Double>) {
    lowerBound = range.lowerBound
    upperBound = range.upperBound
  }
}

/// How a slider's value reads.
public enum SliderFormat: NamedOption {
  /// A time given in milliseconds: `0`, `450 ms`, `3.5 s`, `2 min 5 s`.
  case duration
  /// The value with no more decimals than the step has, then the unit.
  case number
  /// A value of 1 is the whole, written `100%`; `0.25` is written `25%`.
  case percent
}

/// The tick marks on a slider's track.
///
/// A value outside the slider's bounds has no tick, and a track draws none at all where any
/// two would be less than two cells apart.
public enum SliderTicks: Hashable, PropValue, Sendable {
  /// One at each of these values.
  case at([Double])
  /// The track divided into this many equal parts: `4` marks 0, 25, 50, 75 and 100%.
  case divisions(Int)
  /// A tick at every value the thumb can stop on.
  case everyStep
  /// None drawn.
  case hidden

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["everyStep", "hidden"] }

  package static var fields: Set<String> { ["at", "divisions"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .at(let values): .record(["at": values.descriptionValue])
    case .divisions(let count): .record(["divisions": .integer(count)])
    case .everyStep: .name("everyStep")
    case .hidden: .name("hidden")
    }
  }
}

/// What a slider holds: a single number, or two that bound a range.
public enum SliderValue: Hashable, PropValue, Sendable {
  /// A range's low and high values.
  case range(ClosedRange<Double>)
  /// One value.
  case single(Double)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["range", "single"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .range(let range): .record(["range": SliderBounds(range).descriptionValue])
    case .single(let value): .record(["single": .number(value)])
    }
  }
}

/// The look a slider is sent as.
package enum SliderVariant: NamedOption {
  /// An accent fill and thumb, the label over the track, the end values under it.
  case accent
}

/// The words of a segmented toggle's two sides.
package struct ToggleLabels: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["off", "on"] }

  /// The off side's word.
  package let off: String
  /// The on side's word.
  package let on: String

  package var descriptionValue: DescriptionValue {
    .record(["off": .string(off), "on": .string(on)])
  }

  /// The words `off` and `on`.
  package init(off: String, on: String) {
    self.off = off
    self.on = on
  }
}

/// The looks of the kind `switch`, as a toggle describes itself: which one it is follows
/// from its style, and a toggle in the default look names none.
package enum ToggleVariant: NamedOption {
  /// The box. Beside a label it takes the whole row, label first and box at the far end, as
  /// in a list of settings.
  case `default`
  /// The box and then its label, no wider than they and the line under them need, for dense
  /// lists.
  case compact
  /// A segmented control of two words, off first.
  case segment
}
