import TesseraCore

/// A small labeled chip: its text, its color, and its tooltip.
public struct Chip: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["help", "text", "tone"] }

  /// The chip's text.
  public var text: String
  /// Its tone.
  public var tone: Tone?
  /// Its tooltip, in a terminal that draws its own controls.
  public var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["text": .string(text)]
    fields["tone"] = tone?.descriptionValue
    fields["help"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A chip reading `text` in `tone`, with `help` as its tooltip.
  public init(_ text: String, tone: Tone? = nil, help: String? = nil) {
    self.text = text
    self.tone = tone
    self.help = help
  }
}

/// An icon button that runs an act.
@_spi(Kinds) public struct IconAct: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["act", "help", "icon"] }

  /// The act a click runs.
  public var action: ActionName
  /// Its icon.
  public var icon: IconName?
  /// Its tooltip and accessible name.
  public var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["act": action.descriptionValue]
    fields["icon"] = icon?.descriptionValue
    fields["help"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A button running `action`, drawn as `icon`, with `help` as its tooltip.
  public init(_ action: ActionName, icon: IconName? = nil, help: String? = nil) {
    self.action = action
    self.icon = icon
    self.help = help
  }
}

/// One stacked part of a ``Gauge``.
public struct GaugePart: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["hatch", "label", "token", "value"] }

  /// How much of the gauge's range the part takes, in its units.
  package var value: Double
  /// The style token it is filled with.
  package var token: SpanToken?
  /// Its name in the tooltip, which only a host shows.
  package var label: String?
  /// Whether it is striped.
  package var hatch: Bool

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["value": .number(value)]
    fields["token"] = token?.descriptionValue
    fields["label"] = label.map(DescriptionValue.string)
    if hatch {
      fields["hatch"] = .bool(true)
    }
    return .record(fields)
  }

  /// A part of `value` filled in the color of `token`, or in the gauge's own without one,
  /// striped when `hatch` is true.
  public init(_ value: Double, token: SpanToken? = nil, hatch: Bool = false) {
    self.value = value
    self.token = token
    self.hatch = hatch
  }

  /// A part named `label` in the tooltip a host shows.
  @_spi(Kinds) public init(
    _ value: Double, token: SpanToken? = nil, label: String?, hatch: Bool = false
  ) {
    self.init(value, token: token, hatch: hatch)
    self.label = label
  }

  /// A part of `value` that stays empty track, between the parts around it. It adds
  /// nothing to what the thresholds read.
  public static func gap(_ value: Double) -> Self {
    Self(value, token: "track")
  }
}

/// The levels at which a ``Gauge`` warns and reads as bad, in the units of its range.
public struct Thresholds: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["bad", "warn"] }

  /// The warning level.
  package var warn: Double?
  /// The danger level.
  package var bad: Double?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [:]
    fields["warn"] = warn.map(DescriptionValue.number)
    fields["bad"] = bad.map(DescriptionValue.number)
    return .record(fields)
  }

  /// Levels warning at `warn` and bad at `bad`.
  public init(warn: Double? = nil, bad: Double? = nil) {
    self.warn = warn
    self.bad = bad
  }
}
