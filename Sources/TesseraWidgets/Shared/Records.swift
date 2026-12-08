import TesseraCore

/// A small labeled chip: its text, its tone, and its tooltip.
package struct Chip: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  /// The chip's text.
  package var text: String
  /// Its tone.
  package var tone: Tone?
  /// Its tooltip.
  package var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["text": .string(text)]
    fields["tone"] = tone?.descriptionValue
    fields["help"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A chip reading `text` in `tone`, with `help` as its tooltip.
  package init(_ text: String, tone: Tone? = nil, help: String? = nil) {
    self.text = text
    self.tone = tone
    self.help = help
  }
}

/// An icon button that runs an act.
package struct IconAct: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  /// The act a click runs.
  package var act: Act
  /// Its icon.
  package var icon: IconName?
  /// Its tooltip and accessible name.
  package var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["act": act.descriptionValue]
    fields["icon"] = icon?.descriptionValue
    fields["help"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A button running `act`, drawn as `icon`, with `help` as its tooltip.
  package init(_ act: Act, icon: IconName? = nil, help: String? = nil) {
    self.act = act
    self.icon = icon
    self.help = help
  }
}

/// One stacked part of a meter.
package struct MeterPart: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  /// The part's value.
  package var value: Double
  /// The style token it is filled with.
  package var token: SpanToken?
  /// Its name in the tooltip.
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

  /// A part of `value` filled with `token`, named `label`, striped when `hatch` is true.
  package init(
    _ value: Double,
    token: SpanToken? = nil,
    label: String? = nil,
    hatch: Bool = false
  ) {
    self.value = value
    self.token = token
    self.label = label
    self.hatch = hatch
  }
}

/// A meter's warning and danger levels.
package struct Thresholds: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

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
  package init(warn: Double? = nil, bad: Double? = nil) {
    self.warn = warn
    self.bad = bad
  }
}
