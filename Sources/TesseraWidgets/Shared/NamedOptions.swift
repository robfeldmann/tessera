/// How the children of a `row` or a `col`, or the cells of a column, line up across the
/// main axis.
package struct Alignment: NamedOption {
  /// On their first line's text baseline.
  package static let baseline = Self(rawValue: "baseline")
  /// Centered.
  package static let center = Self(rawValue: "center")
  /// At the end.
  package static let end = Self(rawValue: "end")
  /// At the start.
  package static let start = Self(rawValue: "start")
  /// Stretched to fill.
  package static let stretch = Self(rawValue: "stretch")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// A name a handler answers: the act a pointer action or a menu row runs. `copy` and `open`
/// are the surface's own; an app names its own acts with a string literal.
package struct Act: ExpressibleByStringLiteral, NamedOption {
  /// Copies the node's text, or its link.
  package static let copy = Self(rawValue: "copy")
  /// Opens the node's link.
  package static let open = Self(rawValue: "open")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }

  package init(stringLiteral value: String) {
    self.init(rawValue: value)
  }
}

/// How a button draws.
package struct ButtonVariant: NamedOption {
  /// In the error color, for an action that destroys.
  package static let danger = Self(rawValue: "danger")
  /// The plain button.
  package static let `default` = Self(rawValue: "default")
  /// Filled in the accent color, for the main action.
  package static let primary = Self(rawValue: "primary")
  /// Without a frame.
  package static let quiet = Self(rawValue: "quiet")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The size of a control.
package struct ControlSize: NamedOption {
  /// The standard size.
  package static let md = Self(rawValue: "md")
  /// The compact size.
  package static let sm = Self(rawValue: "sm")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The name of an icon: it carries the reference's icon name, such as `app-vim` or
/// `mi-rust`, written as a string literal.
package struct IconName: ExpressibleByStringLiteral, NamedOption {
  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }

  package init(stringLiteral value: String) {
    self.init(rawValue: value)
  }
}

/// A mark a surface draws on a node for a drag in progress.
package struct Mark: NamedOption {
  /// Where a drop would land.
  package static let drop = Self(rawValue: "drop")
  /// What the drag picked up.
  package static let pick = Self(rawValue: "pick")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// A style token of a run of text, such as `muted` or `ins`. A theme or an app names its
/// own tokens with a string literal.
package struct SpanToken: ExpressibleByStringLiteral, NamedOption {
  /// The accent color.
  package static let accent = Self(rawValue: "accent")
  /// Inline code.
  package static let code = Self(rawValue: "code")
  /// Deleted text.
  package static let del = Self(rawValue: "del")
  /// Dimmed.
  package static let dim = Self(rawValue: "dim")
  /// Emphasis.
  package static let em = Self(rawValue: "em")
  /// The error color.
  package static let error = Self(rawValue: "error")
  /// Hidden.
  package static let hide = Self(rawValue: "hide")
  /// An icon glyph.
  package static let icon = Self(rawValue: "icon")
  /// The info color.
  package static let info = Self(rawValue: "info")
  /// Inserted text.
  package static let ins = Self(rawValue: "ins")
  /// A key cap.
  package static let key = Self(rawValue: "key")
  /// A link.
  package static let link = Self(rawValue: "link")
  /// Highlighted.
  package static let mark = Self(rawValue: "mark")
  /// Monospaced.
  package static let mono = Self(rawValue: "mono")
  /// Muted.
  package static let muted = Self(rawValue: "muted")
  /// A number.
  package static let num = Self(rawValue: "num")
  /// A path.
  package static let path = Self(rawValue: "path")
  /// The pending color.
  package static let pending = Self(rawValue: "pending")
  /// Strong.
  package static let strong = Self(rawValue: "strong")
  /// The success color.
  package static let success = Self(rawValue: "success")
  /// A title.
  package static let title = Self(rawValue: "title")
  /// A typographic mark.
  package static let typo = Self(rawValue: "typo")
  /// The warning color.
  package static let warning = Self(rawValue: "warning")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }

  package init(stringLiteral value: String) {
    self.init(rawValue: value)
  }
}

/// The meaning a node's color carries.
package struct Tone: NamedOption {
  /// The accent color.
  package static let accent = Self(rawValue: "accent")
  /// An error.
  package static let error = Self(rawValue: "error")
  /// Information.
  package static let info = Self(rawValue: "info")
  /// Muted.
  package static let muted = Self(rawValue: "muted")
  /// No meaning.
  package static let neutral = Self(rawValue: "neutral")
  /// Work waiting to finish.
  package static let pending = Self(rawValue: "pending")
  /// Success.
  package static let success = Self(rawValue: "success")
  /// The person's own.
  package static let user = Self(rawValue: "user")
  /// A warning.
  package static let warning = Self(rawValue: "warning")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// Where text that does not fit is cut.
package struct Truncation: NamedOption {
  /// At the end, keeping the start.
  package static let end = Self(rawValue: "end")
  /// In the middle, keeping both ends.
  package static let middle = Self(rawValue: "middle")
  /// At the start, keeping the end.
  package static let start = Self(rawValue: "start")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The state of a piece of work, such as a card's or a tool's.
package struct WorkStatus: NamedOption {
  /// Waiting for the person's approval.
  package static let ask = Self(rawValue: "ask")
  /// Cancelled.
  package static let cancelled = Self(rawValue: "cancelled")
  /// Done.
  package static let done = Self(rawValue: "done")
  /// Failed.
  package static let error = Self(rawValue: "error")
  /// Waiting to start.
  package static let pending = Self(rawValue: "pending")
  /// Running.
  package static let running = Self(rawValue: "running")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}
