import TesseraCore

/// A name a handler answers: the act a pointer action or a menu row runs. `copy` and `open`
/// are the surface's own; an app names its own acts with a string literal, and an act
/// describes as its name.
@_spi(Kinds)
public struct ActionName: ExpressibleByStringLiteral, Hashable, PropValue, Sendable {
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
  /// The one of `acts` this event runs, `nil` for an event that is not an act. A described
  /// surface sends what follows the `=` of an act written `name=value` apart, as the act's
  /// data: an act written that way is taken before one of the bare name.
  package func action(among acts: [ActionName]) -> ActionName? {
    guard let action else {
      return nil
    }
    if case .string(let data)? = action.data {
      let written = "\(action.name)=\(data)"
      if let action = acts.first(where: { $0.name == written }) {
        return action
      }
    }
    return acts.first { $0.name == action.name }
  }
}

/// The look a button is sent as.
package enum ButtonVariant: NamedOption {
  /// The plain button.
  case `default`
  /// In the error color, for an action that destroys.
  case danger
  /// Filled in the accent color, for the main action.
  case primary
  /// Without a frame.
  case quiet
}

/// The size of a control, such as an ``Avatar``, a ``Gauge`` or a ``Picker``'s trigger.
public enum ControlSize: NamedOption {
  /// The large size, which an ``Avatar`` and a ``Gauge`` have. A control without one,
  /// such as a button or a picker, takes the standard size instead.
  case lg
  /// The standard size.
  case md
  /// The compact size.
  case sm
  /// The smallest size, which an ``Avatar`` has. Every other control takes the compact
  /// size instead.
  case xs

  /// The size a control with no extra small form takes.
  package var raisedToCompact: Self { self == .xs ? .sm : self }

  /// The size a control with only the compact and the standard form takes.
  package var cappedAtStandard: Self { self == .lg ? .md : raisedToCompact }
}

/// A mark drawn on a view for a drag in progress.
public enum Mark: NamedOption {
  /// Where a drop would land.
  case drop
  /// What the drag picked up.
  case pick
}

/// A style token of a run of text, such as `muted` or `inserted`. A theme or an app names
/// its own tokens with a string literal.
public struct SpanToken: ExpressibleByStringLiteral, Hashable, PropValue, Sendable {
  /// The accent color.
  public static let accent = Self("accent")
  /// Inline code.
  public static let code = Self("code")
  /// Deleted text: the error color, struck through.
  public static let deleted = Self("deleted")
  /// Dimmed.
  public static let dim = Self("dim")
  /// Emphasis: italic.
  public static let emphasis = Self("emphasis")
  /// The error color.
  public static let error = Self("error")
  /// Hidden: the run draws nothing.
  public static let hide = Self("hide")
  /// A Nerd Font codepoint, drawn as the icon it names.
  @_spi(Kinds) public static let icon = Self("icon")
  /// The info color.
  public static let info = Self("info")
  /// Inserted text: the success color.
  public static let inserted = Self("inserted")
  /// A keycap.
  public static let key = Self("key")
  /// A link.
  public static let link = Self("link")
  /// Highlighted.
  public static let mark = Self("mark")
  /// Monospaced, as every cell of a terminal is.
  @_spi(Kinds) public static let monospaced = Self("monospaced")
  /// Muted.
  public static let muted = Self("muted")
  /// A number.
  public static let number = Self("number")
  /// A path.
  public static let path = Self("path")
  /// The pending color.
  public static let pending = Self("pending")
  /// Strong: bold.
  public static let strong = Self("strong")
  /// The success color.
  public static let success = Self("success")
  /// A title.
  public static let title = Self("title")
  /// A misspelling, underlined.
  public static let typo = Self("typo")
  /// The warning color.
  public static let warning = Self("warning")

  package static var propKinds: PropKinds { .name }

  package static var names: Set<String> {
    [
      "accent", "code", "deleted", "dim", "emphasis", "error", "hide", "icon", "info",
      "inserted", "key", "link", "mark", "monospaced", "muted", "number", "path",
      "pending", "strong", "success", "title", "typo", "warning",
    ]
  }

  /// The name.
  public let name: String
  /// The name of the token this one draws as: its own, unless it is another's by a second
  /// name.
  let drawnName: String

  package var descriptionValue: DescriptionValue { .name(name) }

  /// The token named `name`.
  public init(_ name: String) {
    self.name = name
    drawnName = name
  }

  /// A token named `name` that draws as `token` does.
  @_spi(Kinds) public init(_ name: String, drawnAs token: Self) {
    self.name = name
    drawnName = token.drawnName
  }

  /// The token named `value`.
  public init(stringLiteral value: String) {
    self.init(value)
  }
}

/// The meaning a view's color carries.
public enum Tone: NamedOption {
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

extension TruncationMode: PropValue {
  package static var propKinds: PropKinds { .name }
  package static var names: Set<String> { ["clip", "head", "middle", "tail"] }
  package var descriptionValue: DescriptionValue { .name(String(describing: self)) }
}

/// How a piece of work stands, such as a card's.
public enum WorkStatus: NamedOption {
  /// Waiting for the person's approval.
  case ask
  /// Cancelled.
  case cancelled
  /// Done.
  case done
  /// Failed.
  case failed
  /// Waiting to start.
  case pending
  /// Running.
  case running
}
