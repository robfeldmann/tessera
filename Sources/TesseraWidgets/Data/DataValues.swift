import TesseraCore
import TesseraLayout

/// How an attachment's upload stands.
@_spi(Kinds) public enum AttachmentState: NamedOption {
  /// Uploaded: the settled look.
  case done
  /// Failed: the attachment is ringed red and its meta line is its error.
  case error
  /// At rest.
  case idle
  /// Busy after the upload, before it is usable.
  case processing
  /// Busy uploading, drawing its progress.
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

/// The size of an avatar or of the avatars in a stack.
@_spi(Kinds) public enum AvatarSize: NamedOption {
  /// Large, 36 pixels.
  case lg
  /// Medium, 28 pixels.
  case md
  /// Small, 20 pixels.
  case sm
  /// Extra small, 16 pixels.
  case xs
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
@_spi(Kinds) public enum TableSortDirection: NamedOption {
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

/// How a key and value list lays its pairs out.
@_spi(Kinds) public enum KVLayout: NamedOption {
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

/// One pair of a key and value list: a key and its value.
@_spi(Kinds) public struct KeyValueItem: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["icon", "key", "tone", "value"] }

  /// The key, in the muted key color.
  public var key: Spans
  /// The value.
  public var value: Spans
  /// The icon before the value. A value that wraps keeps the icon with its first word when
  /// the two fit the column; when they cannot fit a row, the icon ends its row and the word
  /// starts the next.
  public var icon: IconName?
  /// The tone of the icon, or of the value when there is no icon to draw.
  public var tone: Tone?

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
@_spi(Kinds) public struct StatsItem: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["help", "label", "sub", "tone", "value"] }

  /// What the number is.
  public var label: Spans
  /// The number with its unit.
  public var value: Spans
  /// The line under the value.
  public var sub: Spans?
  /// The tone of the value.
  public var tone: Tone?
  /// The tile's tooltip.
  public var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "label": label.descriptionValue, "value": value.descriptionValue,
    ]
    fields["sub"] = sub?.descriptionValue
    fields["tone"] = tone?.descriptionValue
    fields["help"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A tile that shows `value` under the name `label`. `sub` adds context, such as the
  /// period covered or a change since earlier. `tone` colors a value that calls for notice,
  /// and `help` is the tooltip.
  public init(
    _ label: some SpansConvertible,
    value: some SpansConvertible,
    sub: (any SpansConvertible)? = nil,
    tone: Tone? = nil,
    help: String? = nil
  ) {
    self.label = label.spans
    self.value = value.spans
    self.sub = sub?.spans
    self.tone = tone
    self.help = help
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
@_spi(Kinds) public struct TableSort: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["column", "direction"] }

  /// The column's id.
  public var column: String
  /// The direction.
  public var direction: TableSortDirection

  package var descriptionValue: DescriptionValue {
    .record(["column": .string(column), "direction": direction.descriptionValue])
  }

  /// The sort by the column whose id is `column`, in `direction`.
  public init(_ column: String, _ direction: TableSortDirection = .ascending) {
    self.column = column
    self.direction = direction
  }
}

/// A column of a table.
@_spi(Kinds) public struct TableColumn: Equatable, PropValue, Sendable {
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
@_spi(Kinds) public struct TableButton: Equatable, PropValue, Sendable {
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
      fields["keys"] = keys.descriptionValue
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

  /// The look the button is drawn and sent as where buttons draw in `style`, `nil` for an
  /// ordinary button.
  func variant(in style: ButtonStyle) -> ButtonVariant? {
    ButtonVariant(role: role, style: self.style ?? style)
  }

  /// This button in `style` where it names no style of its own.
  func styled(_ style: ButtonStyle) -> Self {
    self.style == nil ? changing { $0.style = style } : self
  }

  /// This button showing `key` as a keycap after its label. Display only: the program
  /// handles the key.
  public func keyboardShortcut(_ key: String) -> Self {
    changing { $0.keys = [key] }
  }

  /// This button showing `keys` as keycaps after its label. Display only: the program
  /// handles the keys.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    changing { $0.keys = keys }
  }

  /// This button showing the keys `first`, `second` and `more` as keycaps after its
  /// label. Display only: the program handles the keys.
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

/// A cell of a table row: text, a badge, a button, a sparkline or a meter.
///
/// A string literal, a string interpolation and an array literal of `TextSpan` go in a
/// row's `cells:` bare; a `String` variable, a single `TextSpan` and ``Spans`` are
/// wrapped, as `TableCell(name)` or `.text(name)`.
@_spi(Kinds)
public struct TableCell: Equatable, ExpressibleByArrayLiteral,
  ExpressibleByStringInterpolation, PropValue, Sendable
{
  /// What the cell holds.
  enum Content: Equatable, Sendable {
    case badge(String, tone: Tone?, help: String?)
    case button(TableButton)
    case meter(
      Double?, parts: [MeterPart], tone: Tone?, thresholds: Thresholds?, help: String?)
    case plain(Spans)
    case spark([Double], tone: Tone?, min: Double?, max: Double?, help: String?)
    case text(Spans, dot: Tone?, icon: IconName?, tone: Tone?, help: String?)
  }

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["badge", "button", "meter", "plain", "spark", "text"]
  }

  let content: Content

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

  /// A cell of the text `text`, as written: a string, or spans.
  public init(_ text: some SpansConvertible) {
    self.init(content: .plain(text.spans))
  }

  /// A cell of the plain text `value`.
  public init(stringLiteral value: String) {
    self.init(content: .plain(value.spans))
  }

  /// A cell of the plain text an interpolation makes.
  public init(stringInterpolation: DefaultStringInterpolation) {
    self.init(content: .plain(stringInterpolation.description.spans))
  }

  /// A cell of the styled runs `elements`.
  public init(arrayLiteral elements: TextSpan...) {
    self.init(content: .plain(Spans(elements)))
  }

  /// A cell of `text` after a status dot in `dot`'s color, or after `icon` in `tone`'s
  /// color (the icon's own color is the muted one without a tone), with `help` as its
  /// tooltip.
  public static func text(
    _ text: some SpansConvertible,
    dot: Tone? = nil,
    icon: IconName? = nil,
    tone: Tone? = nil,
    help: String? = nil
  ) -> Self {
    Self(content: .text(text.spans, dot: dot, icon: icon, tone: tone, help: help))
  }

  /// A cell holding a badge reading `text` in `tone`, with `help` as its tooltip.
  public static func badge(_ text: String, tone: Tone? = nil, help: String? = nil) -> Self
  {
    Self(content: .badge(text, tone: tone, help: help))
  }

  /// A cell holding the small button `button`; its click runs its act with the row, and
  /// does not select the row. Its tooltip is not read.
  public static func button(_ button: TableButton) -> Self {
    Self(content: .button(button))
  }

  /// A cell holding a sparkline of `values`, oldest first, in `tone` (by default the
  /// accent), over the domain `min` to `max` (by default the values' range, so give both
  /// to make rows share a scale), with `help` as its tooltip.
  public static func spark(
    _ values: [Double],
    tone: Tone? = nil,
    min: Double? = nil,
    max: Double? = nil,
    help: String? = nil
  ) -> Self {
    Self(content: .spark(values, tone: tone, min: min, max: max, help: help))
  }

  /// A cell with a slim bar. It is filled up to `value`, between 0 and 1, which defaults to
  /// what `parts` add up to; given parts, they are drawn one after another. `tone` colors
  /// it; without one, `thresholds` do once the level reaches them. `help` is the tooltip.
  /// Without a value and without parts, the cell shows that the level is not known.
  public static func meter(
    _ value: Double? = nil,
    parts: [MeterPart] = [],
    tone: Tone? = nil,
    thresholds: Thresholds? = nil,
    help: String? = nil
  ) -> Self {
    Self(
      content: .meter(value, parts: parts, tone: tone, thresholds: thresholds, help: help)
    )
  }
}

/// A row of a table.
@_spi(Kinds) public struct TableRow: Equatable, PropValue, Sendable {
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
