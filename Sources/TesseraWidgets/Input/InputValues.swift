import TesseraCore

/// How a group of buttons draws.
@_spi(Kinds) public enum ButtonsVariant: NamedOption {
  /// One hairline ring and outer corners around all the buttons, dividers between them.
  case joined
  /// An action and its menu, read as one control: for two buttons.
  case split
  /// A soft well of bare icon buttons: a pane's tool strip.
  case toolbar
}

/// A day a calendar or a date field marks with a dot, in the accent or a tone's color.
///
/// A day is written `YYYY-MM-DD`, and a string literal is a mark in the accent.
@_spi(Kinds)
public struct CalendarMark: ExpressibleByStringLiteral, Hashable, PropValue,
  Sendable
{
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["date", "tone"] }

  /// The day.
  public let date: String
  /// The dot's tone; the accent when `nil`.
  public let tone: Tone?

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = ["date": .string(date)]
    if let tone {
      described["tone"] = tone.descriptionValue
    }
    return .record(described)
  }

  /// A dot on `day`, in `tone`'s color.
  public init(_ day: String, tone: Tone? = nil) {
    date = day
    self.tone = tone
  }

  /// A dot in the accent on the day `value`.
  public init(stringLiteral value: String) {
    self.init(value)
  }
}

/// A preset of a calendar's week look: a range the user picks from the column beside the
/// week strip.
@_spi(Kinds) public struct CalendarPreset: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["id", "label"] }

  /// The preset's id.
  public let id: String
  /// What the column shows; the id when `nil`.
  public let label: String?

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = ["id": .string(id)]
    if let label {
      described["label"] = .string(label)
    }
    return .record(described)
  }

  /// A preset whose id is `id`, shown as `label`.
  public init(_ id: String, label: String? = nil) {
    self.id = id
    self.label = label
  }
}

/// The selection of a calendar or a date field: a day, or a range's two ends.
///
/// A day is written `YYYY-MM-DD`.
@_spi(Kinds) public enum CalendarValue: Hashable, PropValue, Sendable {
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

/// How a calendar draws.
@_spi(Kinds) public enum CalendarVariant: NamedOption {
  /// A month grid.
  case month
  /// Presets beside a week strip.
  case week
}

/// The first column of a calendar's month grid.
@_spi(Kinds) public enum CalendarWeekStart: NamedOption {
  /// Monday.
  case mon
  /// Sunday.
  case sun
}

/// A button attached to an input or an editor: it sends its act when clicked, which a
/// handler of the field answers.
@_spi(Kinds) public struct EditorButton: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["act", "busy", "disabled", "help", "icon", "keys", "text", "variant"]
  }

  /// The act a click sends.
  public let act: Act
  /// The label; the button shows only its icon without one.
  public var text: String?
  /// A leading icon.
  public var icon: IconName?
  /// The button's look.
  public var variant: ButtonVariant?
  /// The keycaps after the label.
  public var keys: [String] = []
  /// The tooltip, and the accessible name of an icon-only button.
  public var help: String?
  /// Whether the button is faded and inert, and why.
  public var disabledState: InputDisabled?
  /// Whether a spinner takes the icon's place and the button is inert.
  public var isBusy = false

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = ["act": act.descriptionValue]
    described["text"] = text.map(DescriptionValue.string)
    described["icon"] = icon?.descriptionValue
    described["variant"] = variant?.descriptionValue
    if !keys.isEmpty {
      described["keys"] = keys.descriptionValue
    }
    described["help"] = help.map(DescriptionValue.string)
    described["disabled"] = disabledState?.descriptionValue
    if isBusy {
      described["busy"] = .bool(true)
    }
    return .record(described)
  }

  /// A button that sends `act`, labeled `text` after `icon`.
  public init(_ act: Act, text: String? = nil, icon: IconName? = nil) {
    self.act = act
    self.text = text
    self.icon = icon
  }

  /// This button's look.
  public func variant(_ variant: ButtonVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This button showing `key` as a keycap after its label.
  public func keyboardShortcut(_ key: String) -> Self {
    setting(\.keys, [key])
  }

  /// This button showing `keys` as keycaps after its label.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This button showing the keys `first`, `second` and `more` as keycaps after its label.
  public func keyboardShortcut(_ first: String, _ second: String, _ more: String...)
    -> Self
  {
    setting(\.keys, [first, second] + more)
  }

  /// This button's tooltip, also the accessible name of an icon-only button.
  public func help(_ help: String) -> Self {
    setting(\.help, help)
  }

  /// This button faded and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabledState, disabled ? .inert : nil)
  }

  /// This button faded and inert, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    setting(\.disabledState, .reason(reason))
  }

  /// This button with a spinner, inert, when `busy` is true.
  public func busy(_ busy: Bool = true) -> Self {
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
@_spi(Kinds) public struct EditorDecor: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["effect", "from", "style", "to"] }

  /// The first UTF-16 offset.
  public let from: Int
  /// The offset after the last.
  public let to: Int
  /// The span tokens.
  public let style: [SpanToken]
  /// The effect.
  public let effect: InputSpanEffect?

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = [
      "from": .integer(from), "to": .integer(to), "style": style.descriptionValue,
    ]
    described["effect"] = effect?.descriptionValue
    return .record(described)
  }

  /// The UTF-16 range `from..<to` of the text drawn with the tokens `style`, and with
  /// `effect`.
  public init(from: Int, to: Int, _ style: SpanToken..., effect: InputSpanEffect? = nil) {
    self.from = from
    self.to = to
    self.style = style
    self.effect = effect
  }
}

/// How an input or an editor draws.
@_spi(Kinds) public enum EditorVariant: NamedOption {
  /// A framed field.
  case field
  /// A tinted well.
  case well
}

/// A field's error or warning: a note under its control, or only the state.
@_spi(Kinds) public enum FieldNote: Equatable, PropValue, Sendable {
  /// The state without a note.
  case flag
  /// The state with this note.
  case message(Spans)

  package static var propKinds: PropKinds { [.bool, .spans] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .flag: .bool(true)
    case .message(let message): message.descriptionValue
    }
  }
}

/// How a field draws.
@_spi(Kinds) public enum FieldVariant: NamedOption {
  /// A right-aligned label column, so the controls of one form line up.
  case grid
  /// The label over its hint at the left, the control at the right: a settings row.
  case row
  /// The label over the control over the note.
  case stacked
}

/// Whether a control is dimmed and inert, and why.
@_spi(Kinds) public enum InputDisabled: Hashable, PropValue, Sendable {
  /// Dimmed and inert.
  case inert
  /// Dimmed and inert, with this reason as the tooltip.
  case reason(String)

  package static var propKinds: PropKinds { [.bool, .string] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .inert: .bool(true)
    case .reason(let reason): .string(reason)
    }
  }
}

/// How a styled range of text moves.
@_spi(Kinds) public enum InputSpanEffect: NamedOption {
  /// No effect.
  case none
  /// The range fades in and out.
  case pulse
  /// A highlight sweeps across the characters.
  case shimmer
}

/// The active cell of a one-time code.
@_spi(Kinds) public enum OtpCursor: Hashable, PropValue, Sendable {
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
@_spi(Kinds) public enum OtpMask: Hashable, PropValue, Sendable {
  /// The first character of this string, such as `"*"`.
  case character(String)
  /// A dot.
  case dot
  /// The character itself.
  case none

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["dot", "none"] }

  package static var fields: Set<String> { ["character"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .character(let character): .record(["character": .string(character)])
    case .dot: .name("dot")
    case .none: .name("none")
    }
  }
}

/// The verdict a one-time code is ringed as.
@_spi(Kinds) public enum OtpState: NamedOption {
  /// The cells ringed and the hint colored as an error, the code shaking once.
  case error
  /// The cells ringed as a success.
  case success
}

/// How a one-time code draws.
@_spi(Kinds) public enum OtpVariant: NamedOption {
  /// Separate tiles.
  case cells
  /// Each group one field split into cells by hairlines.
  case joined
  /// No boxes: digits over rules.
  case underline
}

/// An option of a select: a value, and what the menu and the trigger show for it.
///
/// A string literal is an option whose value and label are that string.
@_spi(Kinds)
public struct SelectOption: ExpressibleByStringLiteral, Hashable, PropValue,
  Sendable
{
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["detail", "disabled", "group", "icon", "label", "value"]
  }

  /// What the select's value, its active option and its changes carry.
  public let value: String
  /// What the option and, when current, the trigger show; the value when `nil`.
  public var label: String?
  /// Muted mono text at the option's right.
  public var detail: String?
  /// A leading icon; the current option's also leads the trigger.
  public var icon: IconName?
  /// The section header drawn over the first option of each run with the same group.
  public var group: String?
  /// Whether the option is drawn faint and never picked.
  public var isDisabled = false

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

  /// The option `value`, shown as `label`, with `detail` muted at its right, after `icon`,
  /// under the section `group`.
  public init(
    _ value: String,
    label: String? = nil,
    detail: String? = nil,
    icon: IconName? = nil,
    group: String? = nil
  ) {
    self.value = value
    self.label = label
    self.detail = detail
    self.icon = icon
    self.group = group
  }

  /// The option whose value and label are `value`.
  public init(stringLiteral value: String) {
    self.init(value)
  }

  /// This option drawn faint and never picked when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    var copy = self
    copy.isDisabled = disabled
    return copy
  }
}

/// How a select draws.
@_spi(Kinds) public enum SelectVariant: NamedOption {
  /// A framed trigger, for forms and settings.
  case field
  /// A trigger without a ring, for panel heads and bars.
  case quiet
}

/// The two ends of a slider's track.
@_spi(Kinds) public struct SliderBounds: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["lowerBound", "upperBound"] }

  /// The low end.
  public let lowerBound: Double
  /// The high end.
  public let upperBound: Double

  package var descriptionValue: DescriptionValue {
    .record(["lowerBound": .number(lowerBound), "upperBound": .number(upperBound)])
  }

  /// The ends of `range`.
  public init(_ range: ClosedRange<Double>) {
    lowerBound = range.lowerBound
    upperBound = range.upperBound
  }
}

/// How a slider's value reads.
@_spi(Kinds) public enum SliderFormat: NamedOption {
  /// Milliseconds as `0`, `200 ms`, `1.2 s`, `1 min 30 s`.
  case duration
  /// The value with the step's decimals, then the unit.
  case number
  /// A fraction as a percentage: `0.9` reads `90%`.
  case percent
}

/// The tick marks under a slider's track.
@_spi(Kinds) public enum SliderTicks: Hashable, PropValue, Sendable {
  /// One at each of these values.
  case at([Double])
  /// The track divided into this many equal parts: `4` marks 0, 25, 50, 75 and 100%.
  case divisions(Int)
  /// One at every step, up to 100.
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

/// The value of a slider: one, or a pair for a range with two thumbs.
@_spi(Kinds) public enum SliderValue: Hashable, PropValue, Sendable {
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

/// How a slider draws.
@_spi(Kinds) public enum SliderVariant: NamedOption {
  /// One row: the label, a quiet track and the value at the right.
  case `default`
  /// An accent fill and thumb, the label over the track, the end values under it.
  case accent
}

/// The words of a segmented switch's two sides.
@_spi(Kinds) public struct SwitchLabels: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["off", "on"] }

  /// The off side's word.
  public let off: String
  /// The on side's word.
  public let on: String

  package var descriptionValue: DescriptionValue {
    .record(["off": .string(off), "on": .string(on)])
  }

  /// The words `off` and `on`.
  public init(off: String, on: String) {
    self.off = off
    self.on = on
  }
}

/// How a switch draws.
@_spi(Kinds) public enum SwitchVariant: NamedOption {
  /// A pill; with a label it fills its row as a settings row.
  case `default`
  /// A smaller pill with its label to the right, for dense lists.
  case compact
  /// A segmented control of two words, off first.
  case segment
}
