import TesseraCore
import TesseraLayout

/// How an attachment's upload stands: at rest, on its way, being read, arrived or failed.
///
/// ```swift
/// Attachment("harbour-map.pdf", size: 2_400_000)
///   .state(.uploading(sent))
/// ```
public struct AttachmentState: Hashable, Sendable {
  /// At rest, as an attachment with no state is: it shows its size.
  public static let idle = Self(.idle)

  /// On its way, with nothing to say how far it has got: a spinner turns.
  public static let uploading = Self(.uploading)

  /// Here, and being read before it can be used: a spinner turns.
  public static let processing = Self(.processing)

  /// Arrived and ready: a tick stands before its size.
  public static let done = Self(.done)

  /// Failed, with no reason given: it says that the upload failed.
  public static let failed = Self(.error)

  package var phase: AttachmentPhase
  /// How far a busy file has got, from 0 to 1.
  package var progress: Double?
  /// Why a failed file failed.
  package var reason: String?

  private init(_ phase: AttachmentPhase, progress: Double? = nil, reason: String? = nil) {
    self.phase = phase
    self.progress = progress
    self.reason = reason
  }

  /// On its way, `share` of it sent.
  ///
  /// - Parameter share: From 0, nothing sent, to 1, all of it; values outside are held to
  ///   that range. With `nil`, or a value that is not a number, a spinner turns in place
  ///   of the bar.
  public static func uploading(_ share: Double?) -> Self {
    Self(.uploading, progress: share)
  }

  /// Here, and being read, `share` of it done.
  ///
  /// - Parameter share: From 0 to 1; with `nil`, or a value that is not a number, a
  ///   spinner turns in place of the bar.
  public static func processing(_ share: Double?) -> Self {
    Self(.processing, progress: share)
  }

  /// Failed, because of `reason`.
  ///
  /// - Parameter reason: What to tell the reader, such as `Too large`; with `nil` or no
  ///   words, the upload is said to have failed.
  public static func failed(_ reason: String?) -> Self {
    Self(.error, reason: reason)
  }
}

/// Where an ``AttachmentState`` stands, by the names it is described with.
package enum AttachmentPhase: NamedOption {
  case done
  case error
  case idle
  case processing
  case uploading
}

/// The look an attachment is drawn and sent as.
package enum AttachmentVariant: NamedOption {
  /// The type, the name, what is happening and the actions, on a row where they fit.
  case chip
  /// The name and its actions in a capsule, for a composer's tray.
  case pill
  /// A small picture with the file name under it, for files gathered side by side.
  case tile
}

/// The look an avatar's tile is drawn and sent as.
package enum AvatarVariant: NamedOption {
  /// Meant for a person or a model vendor: the initials in capitals and bold.
  case circle
  /// Meant for a bot, an organization or a repository: the initials as written.
  case square
}

/// The picture an image shows when it is not a blob.
@_spi(Kinds) public enum BuiltinImage: NamedOption {
  /// The animated gradient mark the surface ships.
  case omp
}

/// The look a carousel is drawn and sent as.
package enum CarouselVariant: NamedOption {
  /// Previous and next buttons laid on the sides of the slide, with one dot per slide
  /// below.
  case arrows
  /// Part of the following slide shows at the side; a count and a caption go with it.
  case peek
  /// Small versions of all slides line up below the current one.
  case strip
}

/// The direction a table is sorted in.
@_spi(Kinds) public enum TableControlSortDirection: NamedOption {
  /// Smallest first, the arrow pointing up.
  case ascending
  /// Largest first, the arrow pointing down.
  case descending
}

/// The look of picks and sort a table is sent as.
package enum TableVariant: NamedOption {
  /// Picked rows in the accent color with no checkboxes, the sorted column's header in
  /// a pill, for tables the keyboard drives.
  case bar
  /// Every row gets a box to tick, and the heading has one that can also show a partial
  /// choice.
  case check
}

/// The layout a key and value list is sent as.
package enum KeyValueViewVariant: NamedOption {
  /// Names on the left and what they stand for on the right.
  case grid
  /// One wrapping line of pairs.
  case inline
}

/// The height of a carousel's slides.
@_spi(Kinds) public enum CarouselHeight: Hashable, PropValue, Sendable {
  /// This many character cells.
  case characters(Int)
  /// This many lines of text.
  case lines(Int)
  /// This many pixels.
  case pixels(Int)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["characters", "lines", "pixels"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .characters(let count): .record(["characters": .cells(count)])
    case .lines(let count): .record(["lines": .cells(count)])
    case .pixels(let count): .record(["pixels": .integer(count)])
    }
  }
}

/// One pair of a ``KeyValueView``: a key and its value.
public struct KeyValueItem: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["icon", "key", "tone", "value"] }

  /// The key, in the muted key color.
  package var key: Spans
  /// The value.
  package var value: Spans
  /// The icon before the value. A value that wraps keeps the icon with its first word when
  /// the two fit the column; when they cannot fit a row, the icon ends its row and the word
  /// starts the next.
  package var icon: IconName?
  /// The tone of the icon, or of the value when there is no icon to draw.
  package var tone: Tone?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "key": key.descriptionValue, "value": value.descriptionValue,
    ]
    fields["icon"] = icon?.descriptionValue
    fields["tone"] = tone?.descriptionValue
    return .record(fields)
  }

  /// A pair showing `key`, in the muted key color, and `value`, after `icon` when there is
  /// one. `tone` colours the icon; a pair with no icon to draw, because it has none or the
  /// charset has no glyph for it, shows the value in `tone` instead. The value's own
  /// colours and the key are never changed.
  public init(
    _ key: some SpansConvertible,
    _ value: some SpansConvertible,
    icon: IconName? = nil,
    tone: Tone? = nil
  ) {
    self.key = key.spans
    self.value = value.spans
    self.icon = icon
    self.tone = tone
  }
}

/// A single figure among the ``Stats``: its name, the number, and a remark below.
public struct StatsItem: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "sub", "tone", "value"] }

  /// What the number is.
  package var label: Spans
  /// The number with its unit.
  package var value: Spans
  /// The line under the value.
  package var sub: Spans?
  /// The tone of the value.
  package var tone: Tone?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "label": label.descriptionValue, "value": value.descriptionValue,
    ]
    fields["sub"] = sub?.descriptionValue
    fields["tone"] = tone?.descriptionValue
    return .record(fields)
  }

  /// A tile that shows `value` under the name `label`. `sub` adds context, such as the
  /// period covered or a change since earlier. `tone` colors a value that calls for
  /// notice, which also takes the tone's mark in a terminal without color.
  public init(
    _ label: some SpansConvertible,
    value: some SpansConvertible,
    sub: (any SpansConvertible)? = nil,
    tone: Tone? = nil
  ) {
    self.label = label.spans
    self.value = value.spans
    self.sub = sub?.spans
    self.tone = tone
  }
}

/// One avatar of a stack: the props of an avatar but its size.
@_spi(Kinds) public struct AvatarsItem: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["blob", "help", "icon", "seed", "status", "text", "variant"]
  }

  /// Whose or what avatar it is.
  public var text: String?
  /// The stable id it stands for; it draws nothing, since every tile has the same fill.
  public var seed: String?
  /// A symbol or a provider's mark that replaces the initials.
  public var icon: IconName?
  /// The blob id of its picture.
  public var blob: String?
  /// Whether it stands for a bot, an organization or a repository, rather than a person
  /// or a model vendor.
  public var isSquare = false
  /// The tone of its status dot, which a stack does not draw.
  public var status: Tone?
  /// Its tooltip and accessible name.
  public var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [:]
    fields["text"] = text.map(DescriptionValue.string)
    fields["seed"] = seed.map(DescriptionValue.string)
    fields["icon"] = icon?.descriptionValue
    fields["blob"] = blob.map(DescriptionValue.string)
    fields["variant"] = isSquare ? AvatarVariant.square.descriptionValue : nil
    fields["status"] = status?.descriptionValue
    fields["help"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// An avatar for `text`. `icon` replaces the initials, `square` is for a bot, an
  /// organization or a repository as in ``Avatar/square(_:)``, and `help` is both the
  /// tooltip and the name read aloud. `seed`, `blob` and `status` change nothing a stack
  /// draws.
  public init(
    _ text: String? = nil,
    seed: String? = nil,
    icon: IconName? = nil,
    blob: String? = nil,
    square: Bool = false,
    status: Tone? = nil,
    help: String? = nil
  ) {
    self.text = text
    self.seed = seed
    self.icon = icon
    self.blob = blob
    self.isSquare = square
    self.status = status
    self.help = help
  }
}

/// An item of a tree, with the items nested under it.
@_spi(Kinds) public struct TreeNode: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["children", "icon", "id", "label", "open", "tone"]
  }

  /// The item's identity, which a fold names.
  public let id: String
  /// The row's text.
  public let label: Spans
  /// A symbol that leads the label.
  public let icon: IconName?
  /// The tone of the icon, or of the label when there is no icon to draw.
  public let tone: Tone?
  /// The items nested under it.
  public let children: [Self]

  /// Whether `children` is described even when it is empty.
  private let sendsChildren: Bool
  // swiftlint:disable discouraged_optional_boolean
  /// Whether its children show, as it was asked; by default a parent shows them folded.
  package private(set) var isOpen: Bool?
  // swiftlint:enable discouraged_optional_boolean

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "id": .string(id), "label": label.descriptionValue,
    ]
    fields["icon"] = icon?.descriptionValue
    fields["tone"] = tone?.descriptionValue
    fields["open"] = isOpen.map(DescriptionValue.bool)
    if sendsChildren || !children.isEmpty {
      fields["children"] = children.descriptionValue
    }
    return .record(fields)
  }

  /// An item labeled `label` whose id is `id`, drawn after `icon`, with no children. Ids
  /// are unique across the whole tree.
  ///
  /// `tone` colours the icon; an item with no icon to draw, because it has none or the
  /// charset has no glyph for it, shows its label in `tone` instead. The label's own
  /// colours are never changed.
  public init(
    _ label: some SpansConvertible, id: String, icon: IconName? = nil, tone: Tone? = nil
  ) {
    self.id = id
    self.label = label.spans
    self.icon = icon
    self.tone = tone
    children = []
    sendsChildren = false
  }

  /// An item labeled `label` whose id is `id`, drawn after `icon`, with the items
  /// `children` nested under it, even an empty list, though only a non-empty one makes it a
  /// branch. `tone` colours the icon or the label as in ``init(_:id:icon:tone:)``.
  public init(
    _ label: some SpansConvertible,
    id: String,
    icon: IconName? = nil,
    tone: Tone? = nil,
    children: [Self]
  ) {
    self.id = id
    self.label = label.spans
    self.icon = icon
    self.tone = tone
    self.children = children
    sendsChildren = true
  }

  /// This item showing its children when `open` is true, and folded when it is false; by
  /// default a parent shows them folded.
  public func open(_ open: Bool = true) -> Self {
    var copy = self
    copy.isOpen = open
    return copy
  }
}

/// The column a table is sorted by, and the direction.
@_spi(Kinds) public struct TableControlSort: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["column", "direction"] }

  /// The column's id.
  public var column: String
  /// The direction.
  public var direction: TableControlSortDirection

  package var descriptionValue: DescriptionValue {
    .record(["column": .string(column), "direction": direction.descriptionValue])
  }

  /// The sort by the column whose id is `column`, in `direction`.
  public init(_ column: String, _ direction: TableControlSortDirection = .ascending) {
    self.column = column
    self.direction = direction
  }
}

/// A column of a table.
@_spi(Kinds) public struct TableControlColumn: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    [
      "alignment", "grow", "head", "id", "monospaced", "priority", "sortable",
      "truncation",
    ]
  }

  /// Names the column: a row's cell for it is stored under this key.
  public var id: String
  /// The header text.
  public var head: Spans?
  /// Where the heading and the cells sit across the column.
  public var alignment: HorizontalAlignment?
  /// Which part of a cell too wide for the column is left out.
  public var truncation: TruncationMode?
  /// Which columns a cramped table gives up first: the ones with the smallest numbers.
  public var priority: Int?
  /// How large a part of any leftover width it takes.
  public var grow: Double?
  /// Whether the column's content is set in fixed-width type.
  public var monospaced: Bool
  /// Whether its header sorts.
  public var sortable: Bool

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["id": .string(id)]
    fields["head"] = head?.descriptionValue
    fields["alignment"] = alignment.map { .name(String(describing: $0)) }
    fields["truncation"] = truncation?.descriptionValue
    fields["priority"] = priority.map(DescriptionValue.integer)
    fields["grow"] = grow.map(DescriptionValue.number)
    if monospaced {
      fields["monospaced"] = .bool(true)
    }
    if sortable {
      fields["sortable"] = .bool(true)
    }
    return .record(fields)
  }

  /// A column that shows, in each row, the cell stored under `id`, below `head`. A table
  /// none of whose columns is headed draws no header row. `alignment` places the heading
  /// and the cells, and `truncation` says what a cell that is too wide loses.
  ///
  /// A narrow table drops columns, starting with the smallest `priority`. Columns whose
  /// `grow` is positive divide up any leftover width in proportion to it. `monospaced`
  /// suits identifiers, hashes and byte counts. With `sortable`, a click on the heading
  /// asks for the table to be sorted by this column.
  public init(
    _ id: String,
    head: (any SpansConvertible)? = nil,
    alignment: HorizontalAlignment? = nil,
    truncation: TruncationMode? = nil,
    priority: Int? = nil,
    grow: Double? = nil,
    monospaced: Bool = false,
    sortable: Bool = false
  ) {
    self.id = id
    self.head = head?.spans
    self.alignment = alignment
    self.truncation = truncation
    self.priority = priority
    self.grow = grow
    self.monospaced = monospaced
    self.sortable = sortable
  }
}

/// A small button of a table: a button cell, or an action of its selection bar.
@_spi(Kinds) public struct TableControlButton: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["act", "disabled", "help", "icon", "keys", "text", "variant"]
  }

  /// The label.
  public var text: String?
  /// The act a click runs.
  public var action: ActionName?
  /// A symbol that leads the label.
  public var icon: IconName?
  /// The keycaps after the label.
  public var keys: [String]
  /// Whether ``keys`` are those of one chord, as a ``Button``'s are, and not keys that each
  /// press the button.
  private(set) var isChord = false
  /// What the button is for, which decides its look whatever its style.
  public var role: ButtonRole?
  /// The button's style, or `nil` for the one around the table.
  public var style: ButtonStyle?
  /// Whether it is dimmed and inert.
  public var disabled = false
  /// The tooltip: read in the selection bar, not in a cell.
  public var help: String?

  package var descriptionValue: DescriptionValue {
    .record(described)
  }

  /// The fields this button describes itself with.
  fileprivate var described: [String: DescriptionValue] {
    var fields: [String: DescriptionValue] = [:]
    fields["text"] = text.map(DescriptionValue.string)
    fields["act"] = action?.descriptionValue
    fields["icon"] = icon?.descriptionValue
    if !keys.isEmpty {
      fields["keys"] =
        (isChord ? [keys.joined(separator: "+")] : keys).descriptionValue
    }
    fields["variant"] = variant(in: .automatic)?.descriptionValue
    if disabled {
      fields["disabled"] = .bool(true)
    }
    fields["help"] = help.map(DescriptionValue.string)
    return fields
  }

  /// A button for `role` labeled `text` after `icon`, whose click runs `action` (`click`
  /// without one). A bar action may leave out `text`. Without a `style` it takes the one
  /// ``TesseraCore/View/buttonStyle(_:)`` sets around the table.
  public init(
    _ text: String? = nil, action: ActionName? = nil, icon: IconName? = nil,
    role: ButtonRole? = nil, style: ButtonStyle? = nil
  ) {
    self.text = text
    self.action = action
    self.icon = icon
    self.role = role
    self.style = style
    keys = []
  }

  /// The button a program wrote as `button`, which is sent and answered as `act`. A busy
  /// one is inert.
  init(_ button: Button, act: ActionName) {
    self.init(
      button.title, action: act, icon: button.icon, role: button.role,
      style: button.ownStyle)
    keys = button.keys
    isChord = true
    disabled = button.disabled != nil || button.isBusy
    help = button.ownHelp
    if case .reason(let reason)? = button.disabled, !reason.isEmpty {
      help = reason
    }
  }

  /// The look the button is drawn and sent as where buttons draw in `style`, `nil` for an
  /// ordinary button.
  func variant(in style: ButtonStyle) -> ButtonVariant? {
    ButtonVariant(role: role, style: self.style ?? style)
  }

  /// This button in `style` where it names no style of its own.
  func styled(_ style: ButtonStyle) -> Self {
    self.style == nil ? changing { $0.style = style } : self
  }

  /// This button showing `key` as a keycap after its label. The table binds
  /// it while the button can be pressed.
  public func keyboardShortcut(_ key: String) -> Self {
    changing { $0.keys = [key] }
  }

  /// This button showing `keys` as keycaps after its label. The table
  /// binds each while the button can be pressed.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    changing { $0.keys = keys }
  }

  /// This button showing the keys `first`, `second` and `more` as keycaps after its
  /// label. The table binds each while the button can be pressed.
  public func keyboardShortcut(_ first: String, _ second: String, _ more: String...)
    -> Self
  {
    changing { $0.keys = [first, second] + more }
  }

  /// This button dimmed and inert, running nothing, when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    changing { $0.disabled = disabled }
  }

  /// This button with `text` as its tooltip. A button in a cell has none.
  public func help(_ text: String) -> Self {
    changing { $0.help = text }
  }

  private func changing(_ change: (inout Self) -> Void) -> Self {
    var copy = self
    change(&copy)
    return copy
  }
}

/// What a cell of a ``Table`` shows: text, a badge, a small chart, a gauge or a button.
///
/// ```swift
/// TableColumn("Keeper") { $0.keeper ?? "nobody" }
/// TableColumn("Mood") { .badge($0.mood, tone: .success) }
/// ```
///
/// A string literal, a string interpolation and an array literal of `TextSpan` are cells as
/// they stand. A `String` that a program holds goes in ``init(_:)``, and text with a dot, an
/// icon or a color in ``text(_:dot:icon:tone:)``.
public struct TableCell: Equatable, ExpressibleByArrayLiteral,
  ExpressibleByStringInterpolation, PropValue, Sendable
{
  /// What the cell holds.
  enum Content: Equatable, Sendable {
    case badge(String, tone: Tone?, help: String?)
    case button(TableControlButton)
    case meter(
      Double?, parts: [GaugePart], tone: Tone?, thresholds: Thresholds?, help: String?)
    case plain(Spans)
    case spark([Double], tone: Tone?, min: Double?, max: Double?, help: String?)
    case text(Spans, dot: Tone?, icon: IconName?, tone: Tone?, help: String?)
  }

  /// What a button a program wrote does, which tells no two cells apart.
  private struct Press: Equatable, @unchecked Sendable {
    let run: (() -> Void)?

    static func == (_: Self, _: Self) -> Bool { true }
  }

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["badge", "button", "meter", "plain", "spark", "text"]
  }

  private(set) var content: Content
  private var action = Press(run: nil)

  /// What the button of this cell does, `nil` in a cell without one a person can press.
  var press: (() -> Void)? {
    guard case .button(let button) = content, !button.disabled else {
      return nil
    }
    return action.run
  }

  package var descriptionValue: DescriptionValue {
    switch content {
    case .badge(let text, let tone, let help):
      var fields: [String: DescriptionValue] = ["text": .string(text)]
      fields["tone"] = tone?.descriptionValue
      fields["help"] = help.map(DescriptionValue.string)
      return .record(["badge": .record(fields)])
    case .button(let button):
      var fields = button.described
      fields["help"] = nil
      return .record(["button": .record(fields)])
    case .meter(let value, let parts, let tone, let thresholds, let help):
      var fields: [String: DescriptionValue] = [:]
      fields["value"] = value.map(DescriptionValue.number)
      if !parts.isEmpty {
        fields["parts"] = parts.descriptionValue
      }
      fields["thresholds"] = thresholds?.descriptionValue
      fields["tone"] = tone?.descriptionValue
      fields["help"] = help.map(DescriptionValue.string)
      return .record(["meter": .record(fields)])
    case .plain(let spans):
      return .record(["plain": spans.descriptionValue])
    case .spark(let values, let tone, let min, let max, let help):
      var fields: [String: DescriptionValue] = ["values": values.descriptionValue]
      fields["tone"] = tone?.descriptionValue
      fields["min"] = min.map(DescriptionValue.number)
      fields["max"] = max.map(DescriptionValue.number)
      fields["help"] = help.map(DescriptionValue.string)
      return .record(["spark": .record(fields)])
    case .text(let spans, let dot, let icon, let tone, let help):
      var fields: [String: DescriptionValue] = ["text": spans.descriptionValue]
      fields["dot"] = dot?.descriptionValue
      fields["icon"] = icon?.descriptionValue
      fields["tone"] = tone?.descriptionValue
      fields["help"] = help.map(DescriptionValue.string)
      return .record(["text": .record(fields)])
    }
  }

  private init(content: Content) {
    self.content = content
  }

  /// A cell showing `text`.
  public init(_ text: some SpansConvertible) {
    self.init(content: .plain(text.spans))
  }

  /// A cell showing the text `value`.
  public init(stringLiteral value: String) {
    self.init(content: .plain(value.spans))
  }

  /// A cell showing the text an interpolation makes.
  public init(stringInterpolation: DefaultStringInterpolation) {
    self.init(content: .plain(stringInterpolation.description.spans))
  }

  /// A cell showing the runs `elements`, each in its own look.
  public init(arrayLiteral elements: TextSpan...) {
    self.init(content: .plain(Spans(elements)))
  }

  /// A cell showing `text` in the color of `tone`, after a dot in the color of `dot` and
  /// after `icon`.
  public static func text(
    _ text: some SpansConvertible, dot: Tone? = nil, icon: IconName? = nil,
    tone: Tone? = nil
  ) -> Self {
    .text(text, dot: dot, icon: icon, tone: tone, help: nil)
  }

  /// A cell of `text`, with `help` as its tooltip.
  @_spi(Kinds) public static func text(
    _ text: some SpansConvertible, dot: Tone? = nil, icon: IconName? = nil,
    tone: Tone? = nil, help: String?
  ) -> Self {
    Self(content: .text(text.spans, dot: dot, icon: icon, tone: tone, help: help))
  }

  /// A cell showing `text` in a badge, in the color of `tone`.
  public static func badge(_ text: String, tone: Tone? = nil) -> Self {
    .badge(text, tone: tone, help: nil)
  }

  /// A cell with a badge that has `help` as its tooltip.
  @_spi(Kinds) public static func badge(
    _ text: String, tone: Tone? = nil, help: String?
  ) -> Self {
    Self(content: .badge(text, tone: tone, help: help))
  }

  /// A cell holding `button`.
  ///
  /// A click on it does what the button does and leaves the selection alone. The key it shows
  /// presses it while its row is the current one and the table has the focus. A busy button
  /// cannot be pressed.
  public static func button(_ button: Button) -> Self {
    var cell = Self.button(TableControlButton(button, act: ActionName("click")))
    cell.action = Press(run: button.action)
    return cell
  }

  /// A cell holding the small button `button`; its click runs its act with the row, and
  /// does not select the row. Its tooltip is not read.
  @_spi(Kinds) public static func button(_ button: TableControlButton) -> Self {
    Self(content: .button(button))
  }

  /// A cell with a bar for each of `values`, oldest first, in the color of `tone` or else the
  /// accent.
  ///
  /// The bars stand between `min` and `max`, and without them between the lowest and the
  /// highest of `values`. Give both, so that the charts of two rows can be compared.
  public static func spark(
    _ values: [Double], tone: Tone? = nil, min: Double? = nil, max: Double? = nil
  ) -> Self {
    .spark(values, tone: tone, min: min, max: max, help: nil)
  }

  /// A cell with a small chart that has `help` as its tooltip.
  @_spi(Kinds) public static func spark(
    _ values: [Double], tone: Tone? = nil, min: Double? = nil, max: Double? = nil,
    help: String?
  ) -> Self {
    Self(content: .spark(values, tone: tone, min: min, max: max, help: help))
  }

  /// A cell with a small bar of how full something is: `value` in `bounds`, which is 0
  /// to 1 unless given.
  ///
  /// ```swift
  /// TableColumn("Fed") { .gauge($0.fed) }
  /// TableColumn("Guests") {
  ///   .gauge($0.guests, in: 0...20, thresholds: Thresholds(warn: 12, bad: 16))
  /// }
  /// ```
  ///
  /// It reads as a ``Gauge`` does. A level below the range draws empty, one above it
  /// full, and a level that is not a number empty; without one the bar is dashed. The
  /// `thresholds` are in the units of the range, and a level that reaches one turns to
  /// the warning or the error color and adds that tone's mark. `tone` colors the bar
  /// instead, with no mark.
  ///
  /// The bar is 8 cells, and in a column that grows it fills the column.
  public static func gauge(
    _ value: Double?, in bounds: ClosedRange<Double> = 0...1,
    thresholds: Thresholds? = nil, tone: Tone? = nil
  ) -> Self {
    Self(
      content: .meter(
        value.map(bounds.fraction(at:)), parts: [], tone: tone,
        thresholds: thresholds?.fractions(of: bounds), help: nil))
  }

  /// A cell with a slim bar. It is filled up to `value`, between 0 and 1, which defaults to
  /// what `parts` add up to; given parts, they are drawn one after another. `tone` colors
  /// it; without one, `thresholds` do once the level reaches them. `help` is the tooltip.
  /// Without a value and without parts, the cell shows that the level is not known.
  @_spi(Kinds) public static func meter(
    _ value: Double? = nil,
    parts: [GaugePart] = [],
    tone: Tone? = nil,
    thresholds: Thresholds? = nil,
    help: String? = nil
  ) -> Self {
    Self(
      content: .meter(value, parts: parts, tone: tone, thresholds: thresholds, help: help)
    )
  }

  /// This cell with its button, when it has one, sent and answered as `act`.
  func answering(to act: ActionName) -> Self {
    guard case .button(var button) = content else {
      return self
    }
    var copy = self
    button.action = act
    copy.content = .button(button)
    return copy
  }
}

/// A row of a table.
@_spi(Kinds) public struct TableControlRow: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["cells", "disabled", "help", "id", "menu"] }

  /// The row's identity, which its events name.
  public let id: String
  /// One cell per column id.
  public internal(set) var cells: [String: TableCell]
  /// The row's tooltip.
  public let help: String?
  /// The right-click actions.
  public let menu: [ActionName]
  /// Whether the row is dimmed and inert, and why; a reason shows as its tooltip in place
  /// of `help`.
  public private(set) var disabled: Disabling?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["id": .string(id)]
    if !cells.isEmpty {
      fields["cells"] = .record(cells.mapValues(\.descriptionValue))
    }
    fields["help"] = help.map(DescriptionValue.string)
    if !menu.isEmpty {
      fields["menu"] = menu.descriptionValue
    }
    fields["disabled"] = disabled?.descriptionValue
    return .record(fields)
  }

  /// A row whose id is `id` (unique in the table) holding `cells`, each keyed by the id
  /// of its column (a column with no cell is empty; a key that matches no column is
  /// ignored). `help` is its tooltip, and `menu` its right-click actions, which Copy row
  /// follows. A key given twice keeps its last cell.
  public init(
    _ id: String,
    cells: KeyValuePairs<String, TableCell> = [:],
    help: String? = nil,
    menu: [ActionName] = []
  ) {
    self.init(id, cellPairs: cells.map { ($0.key, $0.value) }, help: help, menu: menu)
  }

  /// A row as `init(_:cells:help:menu:)` builds it, with its cells as an array of pairs,
  /// for a caller whose number of cells is known only when it runs. A key given twice keeps
  /// its last cell.
  @_spi(Kinds) public init(
    _ id: String,
    cellPairs: [(key: String, value: TableCell)],
    help: String? = nil,
    menu: [ActionName] = []
  ) {
    self.id = id
    self.cells = Dictionary(cellPairs.map { ($0.key, $0.value) }) { _, last in last }
    self.help = help
    self.menu = menu
  }

  /// This row dimmed to the faintest color, running nothing and offering no menu, when
  /// `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    var copy = self
    copy.disabled = disabled ? .yes : nil
    return copy
  }

  /// This row disabled, with `reason` as its tooltip in place of its `help`.
  public func disabled(reason: String) -> Self {
    var copy = self
    copy.disabled = .reason(reason)
    return copy
  }
}
