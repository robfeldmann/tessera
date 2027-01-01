import TesseraCore

// MARK: - Looks

/// The look a breadcrumb is sent as.
package enum BreadcrumbVariant: NamedOption {
  /// The steps are separated by chevrons, and each may have a symbol.
  case chevron
  /// Written like a file path in the mono face: `/` separates the names, the last one stands
  /// out from those before it, and icons are left out.
  case path
}

/// The look a menu's popover is sent as.
package enum MenuVariant: NamedOption {
  /// Compact rows.
  case dense
}

/// The edge of its trigger a menu's popover lines up with.
public enum MenuAlign: NamedOption {
  /// The trigger's right edge.
  case end
  /// The trigger's left edge.
  case start
}

/// The look a menu bar is sent as.
package enum MenuBarVariant: NamedOption {
  /// A rounded, translucent bar hovering above the program, with a mark in the accent color.
  case pill
  /// A hairline strip across the width.
  case strip
}

/// The look a pagination is sent as.
package enum PaginationVariant: NamedOption {
  /// The last line of a long list: pressing it fetches more items.
  case more
  /// Page pills a person jumps between.
  case pages
  /// A table's foot: the item range and two arrows.
  case range
}

/// How large a ``SearchPanel`` is.
public enum SearchPanelSize: NamedOption {
  /// A large sheet, for a panel with a preview.
  case lg
  /// A sheet the size of a command palette whose height follows the number of rows. This
  /// applies when nothing else is set.
  case md
  /// The whole screen.
  case screen
}

/// How a ``SearchPanel`` lays out its rows.
public enum SearchPanelLayout: NamedOption {
  /// Two lines for each row: the label, then the detail.
  case cards
  /// One line for each row. This applies when nothing else is set.
  case rows

  /// The layout of this name among those of a ``SearchPanelControl``.
  var controlLayout: SearchPanelControlLayout {
    switch self {
    case .cards: .cards
    case .rows: .rows
    }
  }
}

/// How a ``SearchPanelControl`` lays out its rows: as a ``SearchPanelLayout`` says, or in
/// one of the two layouts that only data describes.
@_spi(Kinds) public enum SearchPanelControlLayout: NamedOption {
  /// Two lines for each row: the label, then the detail.
  case cards
  /// One line for each row. This applies when nothing else is set.
  case rows
  /// A node a row, drawn by the item's node style.
  case timeline
  /// Lines show how deep an entry is nested, and a chevron opens and closes a branch.
  case tree
}

/// Where the preview of a ``SearchPanel`` stands.
public enum SearchPanelPreview: NamedOption {
  /// Under the rows.
  case below
  /// Nowhere: the preview is hidden.
  case none
  /// Beside the rows.
  case side
}

/// The part of a picker the program's keys drive.
@_spi(Kinds) public enum SearchPanelFocus: NamedOption {
  /// The rows, with the search caret.
  case list
  /// The control in the head that opens a menu of the parts with no room, where it holds
  /// no scopes.
  case menu
  /// The preview pane.
  case preview
  /// The scope column.
  case scopes
  /// The strip's chips.
  case strip
  /// The tab row.
  case tabs
}

/// What a ``SearchPanel`` shows in the place of its rows.
public enum SearchPanelState: NamedOption {
  /// The text of ``SearchPanel/message(_:)`` after an error mark, for rows that could not be
  /// loaded.
  case failed
  /// Gray bars, for rows that are still to come.
  case loading
  /// The rows. This applies when nothing else is set.
  case ready
}

/// A picker item's node style in a timeline.
@_spi(Kinds) public enum SearchPanelNode: NamedOption {
  /// The assistant's turn.
  case assistant
  /// A tool call, drawn with its icon.
  case tool
  /// The user's turn.
  case user
}

/// How a picker column draws its facts. It styles the column and gives its width; it does
/// not format values.
@_spi(Kinds) public enum SearchPanelFormat: NamedOption {
  /// A meter, for a number from 0 to 1.
  case bar
  /// Dim text.
  case dim
  /// A timer, for the milliseconds so far.
  case elapsed
  /// A compact number.
  case num
  /// A price, sent as text.
  case price
  /// Words, in a column that widens to hold them.
  case text
  /// A time, sent as text.
  case time
}

// MARK: - Unions

/// A count or a note written as a number or as text.
@_spi(Kinds) public enum TextOrNumber: Hashable, PropValue, Sendable {
  /// A number.
  case number(Int)
  /// Text.
  case text(String)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["number", "text"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .number(let number): .record(["number": .integer(number)])
    case .text(let text): .record(["text": .string(text)])
    }
  }
}

/// A crumb's id: a string, or a number.
@_spi(Kinds)
public enum BreadcrumbID: ExpressibleByIntegerLiteral,
  ExpressibleByStringLiteral, Hashable, PropValue, Sendable
{
  /// An id written as a number.
  case number(Int)
  /// An id written as a string.
  case string(String)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["number", "string"] }

  /// The id as the words a crumb without a label shows.
  package var text: String {
    switch self {
    case .string(let string): string
    case .number(let number): String(number)
    }
  }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .number(let number): .record(["number": .integer(number)])
    case .string(let string): .record(["string": .string(string)])
    }
  }

  /// The id written as the number `value`.
  public init(integerLiteral value: Int) {
    self = .number(value)
  }

  /// The id written as the string `value`.
  public init(stringLiteral value: String) {
    self = .string(value)
  }
}

/// How tall a list may become, counted in lines or as a part of the window's height.
@_spi(Kinds) public enum ListMax: Hashable, PropValue, Sendable {
  /// This fraction of the window's height, where 0.5 is half.
  case fraction(Double)
  /// This many lines of rows.
  case lines(Int)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["fraction", "lines"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .fraction(let fraction): .record(["fraction": .number(fraction)])
    case .lines(let count): .record(["lines": .cells(count)])
    }
  }
}

// MARK: - Breadcrumbs

/// A crumb as a breadcrumb draws and sends it.
package struct BreadcrumbCrumb: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }
  package static var fields: Set<String> { ["href", "icon", "id", "label"] }

  /// The crumb's id, which a selection names.
  package var id: BreadcrumbID
  /// Its label, else its id.
  package var label: String?
  /// An icon for the crumb; the chevron look puts it ahead of the name.
  package var icon: IconName?
  /// The link a modified click opens.
  package var href: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["id": id.descriptionValue]
    fields["label"] = label.map(DescriptionValue.string)
    fields["icon"] = icon?.descriptionValue
    fields["href"] = href.map(DescriptionValue.string)
    return .record(fields)
  }
}

// MARK: - SearchPanel values

/// A range of UTF-16 offsets in a row's label that a search matched, from the first up to
/// but not including the last.
@_spi(Kinds) public struct SearchPanelHit: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["from", "to"] }

  /// The first offset in the range.
  public var from: Int
  /// The offset after the range.
  public var to: Int

  package var descriptionValue: DescriptionValue {
    .record(["from": .integer(from), "to": .integer(to)])
  }

  /// The range from `from` up to, not including, `to`.
  public init(_ from: Int, _ to: Int) {
    self.from = from
    self.to = to
  }
}

/// The ranges of one row's label a search matched, for a picker's table of hits by row.
@_spi(Kinds) public struct SearchPanelRowHits: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["hits", "id"] }

  /// The row's id.
  public var id: String
  /// The ranges of its label that matched.
  public var hits: [SearchPanelHit]

  package var descriptionValue: DescriptionValue {
    .record(["id": .string(id), "hits": hits.descriptionValue])
  }

  /// The ranges `hits` of the label of the row whose id is `id`.
  public init(id: String, hits: [SearchPanelHit]) {
    self.id = id
    self.hits = hits
  }
}

/// An avatar before the label of a ``SearchPanelItem``: an icon, or the initials of a name.
public struct SearchPanelMark: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["icon", "seed", "text"] }

  /// The initials' source.
  public var text: String
  /// The stable id it stands for; it draws nothing.
  @_spi(Kinds) public var seed: String?
  /// The icon, such as `IconName.provider("anthropic")`.
  public var icon: IconName?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["text": .string(text)]
    fields["seed"] = seed.map(DescriptionValue.string)
    fields["icon"] = icon?.descriptionValue
    return .record(fields)
  }

  /// An avatar showing `icon`, or else the initials of `text`, taken as ``Avatar`` takes
  /// them: the first characters of its first and last words, or the first two of one word.
  public init(_ text: String, icon: IconName? = nil) {
    self.init(text, seed: nil, icon: icon)
  }

  /// An avatar showing `icon`, or else the initials of `text`. `seed` has no visible effect.
  @_spi(Kinds) public init(_ text: String, seed: String?, icon: IconName? = nil) {
    self.text = text
    self.seed = seed
    self.icon = icon
  }
}

/// A fact of a picker item: a number, or text.
@_spi(Kinds)
public enum SearchPanelFact: Equatable, ExpressibleByFloatLiteral,
  ExpressibleByIntegerLiteral, ExpressibleByStringLiteral, PropValue, Sendable
{
  /// A number: compact, a meter from 0 to 1 in a bar column, the milliseconds so far in
  /// an elapsed one.
  case number(Double)
  /// Text.
  case text(Spans)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["number", "text"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .number(let number): .record(["number": .number(number)])
    case .text(let spans): .record(["text": spans.descriptionValue])
    }
  }

  /// The number `value`.
  public init(floatLiteral value: Double) {
    self = .number(value)
  }

  /// The number `value`.
  public init(integerLiteral value: Int) {
    self = .number(Double(value))
  }

  /// The text `value`.
  public init(stringLiteral value: String) {
    self = .text(Spans(stringLiteral: value))
  }
}

/// A chip after the badges of a ``SearchPanelItem``, which is on or off.
public struct SearchPanelChip: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["auto", "dot", "on", "text"] }

  /// The chip's text.
  public var text: String
  /// Whether it is on.
  public var isOn = false
  /// Whether it is automatic.
  @_spi(Kinds) public var isAuto = false
  /// The color of its dot.
  @_spi(Kinds) public var dot: SpanToken?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["text": .string(text)]
    if isOn {
      fields["on"] = .bool(true)
    }
    if isAuto {
      fields["auto"] = .bool(true)
    }
    fields["dot"] = dot?.descriptionValue
    return .record(fields)
  }

  /// A chip that reads `text` and is off.
  public init(_ text: String) {
    self.text = text
  }

  /// This chip on, or off when `on` is false.
  public func on(_ on: Bool = true) -> Self {
    var copy = self
    copy.isOn = on
    return copy
  }

  /// This chip marked as automatic.
  @_spi(Kinds) public func auto(_ auto: Bool = true) -> Self {
    var copy = self
    copy.isAuto = auto
    return copy
  }

  /// This chip with a dot colored by the span token `dot`.
  @_spi(Kinds) public func dot(_ dot: SpanToken) -> Self {
    var copy = self
    copy.dot = dot
    return copy
  }
}

/// A row of a picker's catalog.
@_spi(Kinds) public struct SearchPanelRow: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    [
      "badges", "chips", "depth", "detail", "disabled", "dot", "facts", "help", "hits",
      "icon", "id", "label", "mark", "mono", "node", "open", "role", "tone",
    ]
  }

  /// The row's id, which the order, the selection and the events name.
  public var id: String
  /// Its text.
  public var label: Spans
  /// Text after its label, on its own line in the cards layout.
  public var detail: Spans?
  /// Its lead icon.
  public var icon: IconName?
  /// The role whose icon leads the row when it has no icon.
  public var role: String?
  /// Its avatar, which wins over its icon.
  public var mark: SearchPanelMark?
  /// The tone of its status dot.
  public var dot: Tone?
  /// Whether its label is monospaced.
  public var isMono = false
  /// Its values for the picker's columns, by column id.
  public var facts: [String: SearchPanelFact] = [:]
  /// The badges after its label.
  public var badges: [Chip] = []
  /// The role chips after its badges.
  public var chips: [SearchPanelChip] = []
  /// The tone that tints the row.
  public var tone: Tone?
  /// Whether it is dimmed: it selects but never activates.
  public var disabled: Disabling?
  /// The ranges of its label a search matched.
  public var hits: [SearchPanelHit] = []
  /// Its node style in a timeline.
  public var node: SearchPanelNode?
  /// Its indent in a tree.
  public var depth: Int?
  /// Whether it is an open folder of a tree; a row without it is a leaf.
  public var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// Its tooltip.
  public var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "id": .string(id), "label": label.descriptionValue,
    ]
    fields["detail"] = detail?.descriptionValue
    fields["icon"] = icon?.descriptionValue
    fields["role"] = role.map(DescriptionValue.string)
    fields["mark"] = mark?.descriptionValue
    fields["dot"] = dot?.descriptionValue
    if isMono {
      fields["mono"] = .bool(true)
    }
    if !facts.isEmpty {
      fields["facts"] = .record(facts.mapValues(\.descriptionValue))
    }
    if !badges.isEmpty {
      fields["badges"] = badges.descriptionValue
    }
    if !chips.isEmpty {
      fields["chips"] = chips.descriptionValue
    }
    fields["tone"] = tone?.descriptionValue
    fields["disabled"] = disabled?.descriptionValue
    if !hits.isEmpty {
      fields["hits"] = hits.descriptionValue
    }
    fields["node"] = node?.descriptionValue
    fields["depth"] = depth.map(DescriptionValue.integer)
    fields["open"] = isOpen.map(DescriptionValue.bool)
    fields["help"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A row reading `label`, whose id is `id`.
  public init(_ label: some SpansConvertible, id: String) {
    self.id = id
    self.label = label.spans
  }

  /// This row with `detail` after its label, on its own line in the cards layout.
  public func detail(_ detail: some SpansConvertible) -> Self {
    var copy = self
    copy.detail = detail.spans
    return copy
  }

  /// This row led by `icon`.
  public func icon(_ icon: IconName) -> Self {
    var copy = self
    copy.icon = icon
    return copy
  }

  /// This row led by the icon of the role `role`, when it has no icon.
  public func role(_ role: String) -> Self {
    var copy = self
    copy.role = role
    return copy
  }

  /// This row led by the avatar `mark`, which wins over its icon.
  public func mark(_ mark: SearchPanelMark) -> Self {
    var copy = self
    copy.mark = mark
    return copy
  }

  /// This row with a status dot in `tone`: its lead when it has no mark or icon.
  public func dot(_ tone: Tone) -> Self {
    var copy = self
    copy.dot = tone
    return copy
  }

  /// This row's label in a monospace font.
  public func mono(_ mono: Bool = true) -> Self {
    var copy = self
    copy.isMono = mono
    return copy
  }

  /// This row's values for the picker's columns, by column id.
  public func facts(_ facts: [String: SearchPanelFact]) -> Self {
    var copy = self
    copy.facts = facts
    return copy
  }

  /// This row with `badges` after its label.
  public func badges(_ badges: [Chip]) -> Self {
    var copy = self
    copy.badges = badges
    return copy
  }

  /// This row with role `chips` after its badges.
  public func chips(_ chips: [SearchPanelChip]) -> Self {
    var copy = self
    copy.chips = chips
    return copy
  }

  /// This row tinted `tone`.
  public func tone(_ tone: Tone) -> Self {
    var copy = self
    copy.tone = tone
    return copy
  }

  /// This row dimmed: it selects but never activates.
  public func disabled(_ disabled: Bool = true) -> Self {
    var copy = self
    copy.disabled = disabled ? .yes : nil
    return copy
  }

  /// This row dimmed, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    var copy = self
    copy.disabled = .reason(reason)
    return copy
  }

  /// The ranges of this row's label a search matched, drawn bold.
  public func hits(_ hits: [SearchPanelHit]) -> Self {
    var copy = self
    copy.hits = hits
    return copy
  }

  /// This row's node style in a timeline.
  public func node(_ node: SearchPanelNode) -> Self {
    var copy = self
    copy.node = node
    return copy
  }

  /// This row's indent in a tree.
  public func depth(_ depth: Int) -> Self {
    var copy = self
    copy.depth = depth
    return copy
  }

  /// This row as a folder of a tree, open or not; a row without it is a leaf.
  public func open(_ open: Bool = true) -> Self {
    var copy = self
    copy.isOpen = open
    return copy
  }

  /// This row with `text` as its tooltip.
  public func help(_ text: String) -> Self {
    var copy = self
    copy.help = text
    return copy
  }
}

/// An entry of a picker's order: a row's id, or a group header.
@_spi(Kinds)
public enum SearchPanelOrder: ExpressibleByStringLiteral, Hashable, PropValue,
  Sendable
{
  /// A header with an id, a label and an optional count of its rows.
  case group(String, label: String, count: Int? = nil)
  /// The row whose id is this one.
  case item(String)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["group", "item"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .group(let id, let label, let count):
      var fields: [String: DescriptionValue] = [
        "id": .string(id), "label": .string(label),
      ]
      fields["count"] = count.map(DescriptionValue.integer)
      return .record(["group": .record(fields)])
    case .item(let id):
      return .record(["item": .string(id)])
    }
  }

  /// The row whose id is `value`.
  public init(stringLiteral value: String) {
    self = .item(value)
  }
}

/// A fact column of a picker, at most eight.
@_spi(Kinds) public struct SearchPanelColumnRecord: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["format", "head", "id", "min", "priority"] }

  /// The key of the facts it shows.
  public var id: String
  /// Its head label.
  public var head: String?
  /// How it draws its facts.
  public var format: SearchPanelFormat?
  /// Which columns a narrow picker drops first: those with the smallest numbers.
  public var priority: Int?
  /// Its least width in characters.
  public var min: Int?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["id": .string(id)]
    fields["head"] = head.map(DescriptionValue.string)
    fields["format"] = format?.descriptionValue
    fields["priority"] = priority.map(DescriptionValue.integer)
    fields["min"] = min.map(DescriptionValue.integer)
    return .record(fields)
  }

  /// A column headed `head` that shows each row's fact named `id`, formatted as `format`
  /// says. It is never narrower than `min` characters; the lower its `priority`, the sooner
  /// a narrow list drops it.
  public init(
    id: String,
    head: String? = nil,
    format: SearchPanelFormat? = nil,
    priority: Int? = nil,
    min: Int? = nil
  ) {
    self.id = id
    self.head = head
    self.format = format
    self.priority = priority
    self.min = min
  }
}

/// A button of a picker's action bar. Clicking it runs the act its id names.
@_spi(Kinds) public struct SearchPanelButton: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["danger", "disabled", "end", "id", "keys", "label", "on", "primary"]
  }

  /// The action's id, which is the act its click runs.
  public var id: String
  /// Its label, else its id.
  public var label: String?
  /// The keys its tooltip names.
  public var keys: [String] = []
  /// Whether it is the primary action, last in the corner.
  public var isPrimary = false
  /// Whether it sits on the right of the bar.
  public var isEnd = false
  /// Whether it is drawn for what destroys.
  public var isDanger = false
  /// Whether it is drawn as a pressed toggle.
  public var isOn = false
  /// Whether it is dimmed, its clicks running nothing.
  public var disabled: Disabling?
  /// Whether it acts on the selected row, for a program's own panel; `nil` when a host sent
  /// it, whose Enter alone does.
  var needsRow: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["id": .string(id)]
    fields["label"] = label.map(DescriptionValue.string)
    if !keys.isEmpty {
      fields["keys"] = keys.descriptionValue
    }
    if isPrimary {
      fields["primary"] = .bool(true)
    }
    if isEnd {
      fields["end"] = .bool(true)
    }
    if isDanger {
      fields["danger"] = .bool(true)
    }
    if isOn {
      fields["on"] = .bool(true)
    }
    fields["disabled"] = disabled?.descriptionValue
    return .record(fields)
  }

  /// A button labeled `label` (the id when `nil`), whose id is `id`.
  public init(_ label: String?, id: String) {
    self.id = id
    self.label = label
  }

  /// This action naming `key` in its tooltip.
  public func keyboardShortcut(_ key: String) -> Self {
    var copy = self
    copy.keys = [key]
    return copy
  }

  /// This action naming `keys` in its tooltip.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    var copy = self
    copy.keys = keys
    return copy
  }

  /// This action naming the keys `first`, `second` and `more` in its tooltip.
  public func keyboardShortcut(_ first: String, _ second: String, _ more: String...)
    -> Self
  {
    var copy = self
    copy.keys = [first, second] + more
    return copy
  }

  /// This action as the main one: filled, and placed at the far right end of the bar.
  public func primary(_ primary: Bool = true) -> Self {
    var copy = self
    copy.isPrimary = primary
    return copy
  }

  /// This action on the right of the bar.
  public func end(_ end: Bool = true) -> Self {
    var copy = self
    copy.isEnd = end
    return copy
  }

  /// This action drawn for what destroys.
  public func danger(_ danger: Bool = true) -> Self {
    var copy = self
    copy.isDanger = danger
    return copy
  }

  /// This action drawn as a pressed toggle.
  public func on(_ on: Bool = true) -> Self {
    var copy = self
    copy.isOn = on
    return copy
  }

  /// This action dimmed, its clicks running nothing.
  public func disabled(_ disabled: Bool = true) -> Self {
    var copy = self
    copy.disabled = disabled ? .yes : nil
    return copy
  }

  /// This action dimmed, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    var copy = self
    copy.disabled = .reason(reason)
    return copy
  }
}

/// An entry of a picker's scope column. Clicking it runs the scope act with its id, even
/// when it is disabled.
@_spi(Kinds) public struct SearchPanelScopeRecord: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["count", "disabled", "dot", "group", "icon", "id", "label", "mark"]
  }

  /// The scope's id.
  public var id: String
  /// Its label.
  public var label: Spans
  /// The header it shares with the scopes beside it.
  public var group: String?
  /// Its avatar, which wins over its icon.
  public var mark: SearchPanelMark?
  /// Its icon.
  public var icon: IconName?
  /// The tone of its dot.
  public var dot: Tone?
  /// The count after its label.
  public var count: Int?
  /// Whether it is locked.
  public var disabled: Disabling?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "id": .string(id), "label": label.descriptionValue,
    ]
    fields["group"] = group.map(DescriptionValue.string)
    fields["mark"] = mark?.descriptionValue
    fields["icon"] = icon?.descriptionValue
    fields["dot"] = dot?.descriptionValue
    fields["count"] = count.map(DescriptionValue.integer)
    fields["disabled"] = disabled?.descriptionValue
    return .record(fields)
  }

  /// A scope labeled `label`, whose id is `id`.
  public init(_ label: some SpansConvertible, id: String) {
    self.id = id
    self.label = label.spans
  }

  /// This scope under the header `group`, shared with the scopes beside it.
  public func group(_ group: String) -> Self {
    var copy = self
    copy.group = group
    return copy
  }

  /// This scope led by the avatar `mark`, which wins over its icon.
  public func mark(_ mark: SearchPanelMark) -> Self {
    var copy = self
    copy.mark = mark
    return copy
  }

  /// This scope led by `icon`.
  public func icon(_ icon: IconName) -> Self {
    var copy = self
    copy.icon = icon
    return copy
  }

  /// This scope with a dot in `tone`.
  public func dot(_ tone: Tone) -> Self {
    var copy = self
    copy.dot = tone
    return copy
  }

  /// This scope with `count` after its label.
  public func count(_ count: Int) -> Self {
    var copy = self
    copy.count = count
    return copy
  }

  /// This scope locked.
  public func disabled(_ disabled: Bool = true) -> Self {
    var copy = self
    copy.disabled = disabled ? .yes : nil
    return copy
  }

  /// This scope locked, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    var copy = self
    copy.disabled = .reason(reason)
    return copy
  }
}

/// A tab over a picker's rows. Clicking it runs the tab act with its id.
@_spi(Kinds) public struct SearchPanelTabRecord: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["count", "id", "label"] }

  /// The tab's id.
  public var id: String
  /// Its label.
  public var label: Spans
  /// The count after its label.
  public var count: Int?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "id": .string(id), "label": label.descriptionValue,
    ]
    fields["count"] = count.map(DescriptionValue.integer)
    return .record(fields)
  }

  /// A tab labeled `label`, whose id is `id`, with `count` after the label.
  public init(_ label: some SpansConvertible, id: String, count: Int? = nil) {
    self.id = id
    self.label = label.spans
    self.count = count
  }
}

/// A switch chip of a picker's strip. Clicking it runs the strip act with its id.
@_spi(Kinds) public struct SearchPanelStripItem: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["dot", "id", "label", "on"] }

  /// The chip's id.
  public var id: String
  /// Its label.
  public var label: Spans
  /// Whether it is checked.
  public var isOn = false
  /// The tone of its dot.
  public var dot: Tone?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "id": .string(id), "label": label.descriptionValue,
    ]
    if isOn {
      fields["on"] = .bool(true)
    }
    fields["dot"] = dot?.descriptionValue
    return .record(fields)
  }

  /// A chip labeled `label`, whose id is `id`.
  public init(_ label: some SpansConvertible, id: String) {
    self.id = id
    self.label = label.spans
  }

  /// This chip checked.
  public func on(_ on: Bool = true) -> Self {
    var copy = self
    copy.isOn = on
    return copy
  }

  /// This chip with a dot in `tone`.
  public func dot(_ tone: Tone) -> Self {
    var copy = self
    copy.dot = tone
    return copy
  }
}

/// The line of on/off chips that a ``SearchPanelControl`` puts over its buttons.
@_spi(Kinds) public struct SearchPanelStrip: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["items", "label", "selection"] }

  /// What the chips are called.
  public var label: String?
  /// The chips.
  public var items: [SearchPanelStripItem]
  /// The id of the chip outlined.
  public var selection: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["items": items.descriptionValue]
    fields["label"] = label.map(DescriptionValue.string)
    fields["selection"] = selection.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A strip called `label` of `items`, the chip whose id is `selection` outlined.
  public init(
    label: String? = nil, items: [SearchPanelStripItem], selection: String? = nil
  ) {
    self.label = label
    self.items = items
    self.selection = selection
  }
}

/// A confirm strip over a picker's selected row: a question, a danger button and a way to
/// keep the row.
@_spi(Kinds) public struct SearchPanelConfirm: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["act", "label", "text"] }

  /// The question.
  public var text: String
  /// The act the danger button runs.
  public var action: ActionName?
  /// The danger button's label.
  public var label: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["text": .string(text)]
    fields["act"] = action?.descriptionValue
    fields["label"] = label.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A strip asking `text`, whose danger button reads `label` and runs `action`.
  public init(_ text: String, action: ActionName? = nil, label: String? = nil) {
    self.text = text
    self.action = action
    self.label = label
  }
}
