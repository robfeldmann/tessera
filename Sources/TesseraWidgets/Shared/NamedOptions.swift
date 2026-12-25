import TesseraCore

/// How the children of a `row` or a `col`, or the cells of a column, line up across the
/// main axis.
@_spi(Kinds) public enum Alignment: NamedOption {
  /// On their first line's text baseline.
  case baseline
  /// Centered.
  case center
  /// At the end.
  case end
  /// At the start.
  case start
  /// Stretched to fill.
  case stretch
}

/// A name a handler answers: the act a pointer action or a menu row runs. `copy` and `open`
/// are the surface's own; an app names its own acts with a string literal, and an act
/// describes as its name.
@_spi(Kinds)
public struct Act: ExpressibleByStringLiteral, Hashable, PropValue, Sendable {
  /// Copies the node's text, or its link.
  public static let copy = Self("copy")
  /// Opens the node's link.
  public static let open = Self("open")

  package static var propKinds: PropKinds { .name }

  package static var names: Set<String> { ["copy", "open"] }

  /// The name.
  public let name: String

  package var descriptionValue: DescriptionValue { .name(name) }

  /// The act named `name`.
  public init(_ name: String) {
    self.name = name
  }

  /// The act named `value`.
  public init(stringLiteral value: String) {
    self.init(value)
  }
}

extension DescribedEvent {
  /// The one of `acts` this event runs. A described surface names an action by its act, and
  /// sends what follows the `=` of an act written `name=value` apart, as the event's value;
  /// a scenario's `action` event carries the act as its value.
  package func act(among acts: [Act]) -> Act? {
    var name = name
    var data: String?
    switch value {
    case .name(let text)? where name == "action",
      .string(let text)? where name == "action":
      name = text
    case .name(let text)?, .string(let text)?:
      data = text
    default:
      break
    }
    return acts.first { act in
      if act.name == name {
        return true
      }
      guard let data, act.name.hasPrefix(name) else {
        return false
      }
      let rest = act.name.dropFirst(name.count)
      return rest.first == "=" && rest.dropFirst() == data[...]
    }
  }
}

/// How a button draws.
@_spi(Kinds) public enum ButtonVariant: NamedOption {
  /// The plain button.
  case `default`
  /// In the error color, for an action that destroys.
  case danger
  /// Filled in the accent color, for the main action.
  case primary
  /// Without a frame.
  case quiet
}

/// The size of a control.
@_spi(Kinds) public enum ControlSize: NamedOption {
  /// The standard size.
  case md
  /// The compact size.
  case sm
}

/// A mark a surface draws on a node for a drag in progress.
@_spi(Kinds) public enum Mark: NamedOption {
  /// Where a drop would land.
  case drop
  /// What the drag picked up.
  case pick
}

/// A style token of a run of text, such as `muted` or `ins`. A theme or an app names its
/// own tokens with a string literal.
@_spi(Kinds)
public struct SpanToken: ExpressibleByStringLiteral, Hashable, PropValue, Sendable {
  /// The accent color.
  public static let accent = Self("accent")
  /// Inline code.
  public static let code = Self("code")
  /// Deleted text.
  public static let del = Self("del")
  /// Dimmed.
  public static let dim = Self("dim")
  /// Emphasis.
  public static let em = Self("em")
  /// The error color.
  public static let error = Self("error")
  /// Hidden.
  public static let hide = Self("hide")
  /// An icon glyph.
  public static let icon = Self("icon")
  /// The info color.
  public static let info = Self("info")
  /// Inserted text.
  public static let ins = Self("ins")
  /// A key cap.
  public static let key = Self("key")
  /// A link.
  public static let link = Self("link")
  /// Highlighted.
  public static let mark = Self("mark")
  /// Monospaced.
  public static let mono = Self("mono")
  /// Muted.
  public static let muted = Self("muted")
  /// A number.
  public static let num = Self("num")
  /// A path.
  public static let path = Self("path")
  /// The pending color.
  public static let pending = Self("pending")
  /// Strong.
  public static let strong = Self("strong")
  /// The success color.
  public static let success = Self("success")
  /// A title.
  public static let title = Self("title")
  /// A typographic mark.
  public static let typo = Self("typo")
  /// The warning color.
  public static let warning = Self("warning")

  package static var propKinds: PropKinds { .name }

  package static var names: Set<String> {
    [
      "accent", "code", "del", "dim", "em", "error", "hide", "icon", "info", "ins",
      "key", "link", "mark", "mono", "muted", "num", "path", "pending", "strong",
      "success", "title", "typo", "warning",
    ]
  }

  /// The name.
  public let name: String

  package var descriptionValue: DescriptionValue { .name(name) }

  /// The token named `name`.
  public init(_ name: String) {
    self.name = name
  }

  /// The token named `value`.
  public init(stringLiteral value: String) {
    self.init(value)
  }
}

/// The meaning a node's color carries.
@_spi(Kinds) public enum Tone: NamedOption {
  /// The accent color.
  case accent
  /// An error.
  case error
  /// Information.
  case info
  /// Muted.
  case muted
  /// No meaning.
  case neutral
  /// Work waiting to finish.
  case pending
  /// Success.
  case success
  /// The person's own.
  case user
  /// A warning.
  case warning
}

/// Where text that does not fit is cut.
@_spi(Kinds) public enum Truncation: NamedOption {
  /// At the end, keeping the start.
  case end
  /// In the middle, keeping both ends.
  case middle
  /// At the start, keeping the end.
  case start
}

/// The state of a piece of work, such as a card's or a tool's.
@_spi(Kinds) public enum WorkStatus: NamedOption {
  /// Waiting for the person's approval.
  case ask
  /// Cancelled.
  case cancelled
  /// Done.
  case done
  /// Failed.
  case error
  /// Waiting to start.
  case pending
  /// Running.
  case running
}
