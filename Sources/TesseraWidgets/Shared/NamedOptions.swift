/// How the children of a `row` or a `col`, or the cells of a column, line up across the
/// main axis.
@_spi(Kinds) public struct Alignment: NamedOption {
  /// On their first line's text baseline.
  public static let baseline = Self(rawValue: "baseline")
  /// Centered.
  public static let center = Self(rawValue: "center")
  /// At the end.
  public static let end = Self(rawValue: "end")
  /// At the start.
  public static let start = Self(rawValue: "start")
  /// Stretched to fill.
  public static let stretch = Self(rawValue: "stretch")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// A name a handler answers: the act a pointer action or a menu row runs. `copy` and `open`
/// are the surface's own; an app names its own acts with a string literal.
@_spi(Kinds) public struct Act: ExpressibleByStringLiteral, NamedOption {
  /// Copies the node's text, or its link.
  public static let copy = Self(rawValue: "copy")
  /// Opens the node's link.
  public static let open = Self(rawValue: "open")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }

  public init(stringLiteral value: String) {
    self.init(rawValue: value)
  }
}

/// How a button draws.
@_spi(Kinds) public struct ButtonVariant: NamedOption {
  /// In the error color, for an action that destroys.
  public static let danger = Self(rawValue: "danger")
  /// The plain button.
  public static let `default` = Self(rawValue: "default")
  /// Filled in the accent color, for the main action.
  public static let primary = Self(rawValue: "primary")
  /// Without a frame.
  public static let quiet = Self(rawValue: "quiet")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The size of a control.
@_spi(Kinds) public struct ControlSize: NamedOption {
  /// The standard size.
  public static let md = Self(rawValue: "md")
  /// The compact size.
  public static let sm = Self(rawValue: "sm")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The name of an icon: it carries the reference's icon name, such as `app-vim` or
/// `mi-rust`, written as a string literal.
@_spi(Kinds) public struct IconName: ExpressibleByStringLiteral, NamedOption {
  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }

  public init(stringLiteral value: String) {
    self.init(rawValue: value)
  }
}

/// A mark a surface draws on a node for a drag in progress.
@_spi(Kinds) public struct Mark: NamedOption {
  /// Where a drop would land.
  public static let drop = Self(rawValue: "drop")
  /// What the drag picked up.
  public static let pick = Self(rawValue: "pick")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// A style token of a run of text, such as `muted` or `ins`. A theme or an app names its
/// own tokens with a string literal.
@_spi(Kinds) public struct SpanToken: ExpressibleByStringLiteral, NamedOption {
  /// The accent color.
  public static let accent = Self(rawValue: "accent")
  /// Inline code.
  public static let code = Self(rawValue: "code")
  /// Deleted text.
  public static let del = Self(rawValue: "del")
  /// Dimmed.
  public static let dim = Self(rawValue: "dim")
  /// Emphasis.
  public static let em = Self(rawValue: "em")
  /// The error color.
  public static let error = Self(rawValue: "error")
  /// Hidden.
  public static let hide = Self(rawValue: "hide")
  /// An icon glyph.
  public static let icon = Self(rawValue: "icon")
  /// The info color.
  public static let info = Self(rawValue: "info")
  /// Inserted text.
  public static let ins = Self(rawValue: "ins")
  /// A key cap.
  public static let key = Self(rawValue: "key")
  /// A link.
  public static let link = Self(rawValue: "link")
  /// Highlighted.
  public static let mark = Self(rawValue: "mark")
  /// Monospaced.
  public static let mono = Self(rawValue: "mono")
  /// Muted.
  public static let muted = Self(rawValue: "muted")
  /// A number.
  public static let num = Self(rawValue: "num")
  /// A path.
  public static let path = Self(rawValue: "path")
  /// The pending color.
  public static let pending = Self(rawValue: "pending")
  /// Strong.
  public static let strong = Self(rawValue: "strong")
  /// The success color.
  public static let success = Self(rawValue: "success")
  /// A title.
  public static let title = Self(rawValue: "title")
  /// A typographic mark.
  public static let typo = Self(rawValue: "typo")
  /// The warning color.
  public static let warning = Self(rawValue: "warning")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }

  public init(stringLiteral value: String) {
    self.init(rawValue: value)
  }
}

/// The meaning a node's color carries.
@_spi(Kinds) public struct Tone: NamedOption {
  /// The accent color.
  public static let accent = Self(rawValue: "accent")
  /// An error.
  public static let error = Self(rawValue: "error")
  /// Information.
  public static let info = Self(rawValue: "info")
  /// Muted.
  public static let muted = Self(rawValue: "muted")
  /// No meaning.
  public static let neutral = Self(rawValue: "neutral")
  /// Work waiting to finish.
  public static let pending = Self(rawValue: "pending")
  /// Success.
  public static let success = Self(rawValue: "success")
  /// The person's own.
  public static let user = Self(rawValue: "user")
  /// A warning.
  public static let warning = Self(rawValue: "warning")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// Where text that does not fit is cut.
@_spi(Kinds) public struct Truncation: NamedOption {
  /// At the end, keeping the start.
  public static let end = Self(rawValue: "end")
  /// In the middle, keeping both ends.
  public static let middle = Self(rawValue: "middle")
  /// At the start, keeping the end.
  public static let start = Self(rawValue: "start")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The state of a piece of work, such as a card's or a tool's.
@_spi(Kinds) public struct WorkStatus: NamedOption {
  /// Waiting for the person's approval.
  public static let ask = Self(rawValue: "ask")
  /// Cancelled.
  public static let cancelled = Self(rawValue: "cancelled")
  /// Done.
  public static let done = Self(rawValue: "done")
  /// Failed.
  public static let error = Self(rawValue: "error")
  /// Waiting to start.
  public static let pending = Self(rawValue: "pending")
  /// Running.
  public static let running = Self(rawValue: "running")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}
