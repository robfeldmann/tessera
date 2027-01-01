import Tessera
@_spi(Kinds) import TesseraWidgets

extension CalendarValue: WireDecodable {
  /// A day, or `[from, to]` with a `null` `to` while the range is open.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string(let day):
      self = .day(day)
    case .array(let ends) where ends.count == 2:
      self = .range(try String(wire: ends[0]), try String?(wire: ends[1]))
    default:
      throw .expected("a day or a pair of days", got: wire)
    }
  }
}

extension EditorDecor: WireDecodable {
  /// `{from, to, s, fx}`, `s` holding the style's tokens, space-joined.
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let from: Int = try f.required("from")
    let to: Int = try f.required("to")
    let tokens = (try f.optional("s") as String? ?? "").split(separator: " ").map {
      SpanToken(wireName: String($0))
    }
    let effect: SpanEffect? = try f.optional("fx")
    try f.finish()
    // The initializer takes its tokens as a variadic list, which only a call can fill.
    switch tokens.count {
    case 0: self.init(from: from, to: to, effect: effect)
    case 1: self.init(from: from, to: to, tokens[0], effect: effect)
    case 2: self.init(from: from, to: to, tokens[0], tokens[1], effect: effect)
    case 3: self.init(from: from, to: to, tokens[0], tokens[1], tokens[2], effect: effect)
    case 4:
      self.init(
        from: from, to: to, tokens[0], tokens[1], tokens[2], tokens[3], effect: effect)
    default:
      throw WireFault(
        "field `s`: a decoration of \(tokens.count) tokens, at most 4 are read")
    }
  }
}

/// The `error` or `warning` of a `field`: `true` for the state alone, or the note as spans.
enum FieldNoteValue: WireDecodable {
  case flag
  case message(Spans)

  init(wire: WireValue) throws(WireFault) {
    if case .bool(true) = wire {
      self = .flag
    } else {
      self = .message(try Spans(wire: wire))
    }
  }
}

extension OneTimeCodeFieldCursor: WireDecodable {
  /// The cell as a number, or `false` for none.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .bool(false): self = .absent
    case .integer(let cell): self = .cell(cell)
    default: throw .expected("a cell or `false`", got: wire)
    }
  }
}

/// The looks of a `button`, each a role or a style of the view that draws it.
enum ButtonVariant: WireCases {
  case `default`
  case danger
  case primary
  case quiet

  var role: ButtonRole? {
    switch self {
    case .danger: .destructive
    case .primary: .primary
    case .default, .quiet: nil
    }
  }

  var style: ButtonStyle {
    self == .quiet ? .plain : .automatic
  }
}

/// The looks of a `buttons`: a style of the view that draws it, or a split group.
enum ButtonsVariant: WireCases {
  case joined
  case split
  case toolbar

  var style: ButtonsStyle {
    switch self {
    case .joined: .joined
    case .split: .automatic
    case .toolbar: .toolbar
    }
  }
}

/// The looks of a `select`, each a style of the view that draws it.
enum SelectVariant: WireCases {
  case field
  case quiet

  var style: PickerStyle {
    switch self {
    case .field: .menu
    case .quiet: .quietMenu
    }
  }
}

/// The keys of an input's shortcut: one key as a string, or a chord as a list of them.
struct ShortcutKeys: WireDecodable {
  let keys: [String]

  init(wire: WireValue) throws(WireFault) {
    if case .string(let key) = wire {
      keys = [key]
    } else {
      keys = try [String](wire: wire)
    }
  }
}

/// An option of a `select`.
struct SelectOption: WireDecodable {
  let option: PickerOption<String>

  /// A bare value, or `{value, label, detail, icon, group, disabled}`.
  init(wire: WireValue) throws(WireFault) {
    if case .string(let value) = wire {
      option = PickerOption(value, value: value)
      return
    }
    var f = try Fields(wire)
    let value: String = try f.required("value")
    var option = PickerOption(try f.optional("label") ?? value, value: value)
    if let detail: String = try f.optional("detail") {
      option = option.hint(detail)
    }
    if let icon = f.icon() {
      option = option.icon(icon)
    }
    if let group: String = try f.optional("group") {
      option = option.group(group)
    }
    self.option = option.disabled(try f.optional("disabled") ?? false)
    try f.finish()
  }
}

extension SliderValue: WireDecodable {
  /// A number, or `[low, high]`.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .integer, .number:
      self = .single(try Double(wire: wire))
    default:
      let ends = try [Double](wire: wire)
      guard ends.count == 2, ends[0] <= ends[1] else {
        throw .expected("a number or an ordered pair", got: wire)
      }
      self = .range(ends[0]...ends[1])
    }
  }
}

/// The looks of an `editor`, each a style of the view that draws it.
enum EditorVariant: WireCases {
  case field
  case well

  var style: EditorStyle {
    switch self {
    case .field: .field
    case .well: .well
    }
  }
}

/// The looks of an `input`, each a style of the view that draws it.
enum InputVariant: WireCases {
  case field
  case well

  var style: InputStyle {
    switch self {
    case .field: .field
    case .well: .well
    }
  }
}

/// What a `calendar` shows: a month's grid, or one week.
enum CalendarVariant: WireCases {
  case month
  case week
}

/// The looks of a `field`, each a style of the view that draws it.
enum FieldVariant: WireCases {
  case grid
  case row
  case stacked

  var style: FieldStyle {
    switch self {
    case .grid: .grid
    case .row: .row
    case .stacked: .stacked
    }
  }
}

/// The looks of an `otp`, each a style of the view that draws it.
enum OneTimeCodeFieldVariant: WireCases {
  case cells
  case joined
  case underline

  var style: OneTimeCodeFieldStyle {
    switch self {
    case .cells: .cells
    case .joined: .joined
    case .underline: .underline
    }
  }
}

/// The looks of a `slider`, each a style of the view that draws it.
enum SliderVariant: WireCases {
  case `default`
  case accent

  var style: SliderStyle {
    switch self {
    case .default: .automatic
    case .accent: .accent
    }
  }
}

/// The looks of a `switch`, each a style of the view that draws it.
enum SwitchVariant: WireCases {
  case `default`
  case compact
  case segment

  var style: BuiltInToggleStyle {
    switch self {
    case .compact: .compactSwitch
    case .default: .switch
    case .segment: .segmented
    }
  }
}

/// The names of the two sides of a `switch`.
struct SideNames: WireDecodable {
  let off: String
  let on: String

  /// `[off, on]`.
  init(wire: WireValue) throws(WireFault) {
    let words = try [String](wire: wire)
    guard words.count == 2 else { throw .expected("`[off, on]`", got: wire) }
    off = words[0]
    on = words[1]
  }
}

extension CalendarMark: WireDecodable {
  /// A day, or `{date, tone}`.
  init(wire: WireValue) throws(WireFault) {
    if case .string(let day) = wire {
      self.init(stringLiteral: day)
      return
    }
    var f = try Fields(wire)
    self.init(try f.required("date"), tone: try f.optional("tone"))
    try f.finish()
  }
}

extension EditorButton: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let variant: ButtonVariant? = try f.optional("variant")
    var v = Self(
      try f.required("act"), text: try f.optional("text"), icon: f.icon(),
      role: variant?.role, style: variant?.style)
    try f.set(&v, "keys", \.keys)
    try f.set(&v, "title", \.help)
    try f.set(&v, "disabled", \.disabled)
    try f.set(&v, "busy", \.isBusy)
    try f.finish()
    self = v
  }
}

extension OneTimeCodeFieldMask: WireDecodable {
  /// `true` for dots, `false` for none, or the character to show.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .bool(true): self = .dot
    case .bool(false): self = .visible
    case .string(let character): self = .character(character)
    default: throw .expected("`true`, `false` or a character", got: wire)
    }
  }
}

extension SliderTicks: WireDecodable {
  /// A list of values, a count of divisions, `true` for every step, or `false` for none.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .array: self = .at(try [Double](wire: wire))
    case .integer(let count): self = .divisions(count)
    case .bool(true): self = .everyStep
    case .bool(false): self = .hidden
    default: throw .expected("values, a count, or a flag", got: wire)
    }
  }
}

extension CalendarPreset: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(try f.required("id"), label: try f.optional("label"))
    try f.finish()
  }
}
