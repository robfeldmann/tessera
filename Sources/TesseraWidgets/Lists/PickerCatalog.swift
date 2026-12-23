import TesseraCore

// MARK: - Catalog

/// The rows a ``Picker`` was sent, in the order shown, with what every line of the list has
/// in common: the widths of its columns and of its labels.
///
/// It is built when the rows change and never by a key, so its measures over all rows are
/// taken once. Two values are equal when they are the same catalog.
final class PickerCatalog: Equatable, Sendable {
  /// A place in the order shown.
  enum Entry: Equatable, Sendable {
    case group(label: String, count: Int?)
    case row(Int)

    var isGroup: Bool {
      if case .group = self { true } else { false }
    }
  }

  static let empty = PickerCatalog([], order: [], columns: [])

  let rows: [PickerItem]
  let entries: [Entry]
  let columns: [PickerColumn]
  /// The cells each column takes: its head, its least width and its widest fact.
  let columnWidths: [Int]
  /// The cells of the widest label.
  let labelWidth: Int
  /// Whether a row has an icon or a dot, which stands before its label.
  let hasMarks: Bool
  /// Whether a row says what a search matched in it.
  let hasHits: Bool
  /// The lines the groups take, all but one that starts the list.
  private let groupLines: Int
  /// Whether the list starts with a group, whose header stands over the lines that scroll.
  private let startsWithGroup: Bool

  var hasHeads: Bool {
    columns.contains { $0.head?.isEmpty == false }
  }

  init(_ rows: [PickerItem], order: [PickerOrder], columns: [PickerColumn]) {
    self.rows = rows
    self.columns = columns
    if order.isEmpty {
      entries = rows.indices.map(Entry.row)
    } else {
      let places = Dictionary(
        rows.indices.map { (rows[$0].id, $0) }
      ) { first, _ in first }
      entries = order.compactMap { entry in
        switch entry {
        case .group(_, let label, let count):
          return .group(label: label, count: count)
        case .item(let id):
          return places[id].map(Entry.row)
        }
      }
    }
    columnWidths = columns.map { column in
      rows.reduce(max(column.min ?? 0, cellWidth(of: column.head ?? ""))) { widest, row in
        guard let fact = row.facts[column.id] else {
          return widest
        }
        return max(widest, cellWidth(of: fact.text(as: column.format)))
      }
    }
    labelWidth = rows.reduce(0) { max($0, cellWidth(of: $1.label.plainText)) }
    hasMarks = rows.contains { $0.icon != nil || $0.dot != nil }
    hasHits = rows.contains { !$0.hits.isEmpty }
    startsWithGroup = entries.first?.isGroup == true
    groupLines = entries.count(where: \.isGroup)
  }

  static func == (left: PickerCatalog, right: PickerCatalog) -> Bool {
    left === right
  }

  /// The lines all its rows take with their groups and their heads.
  func lineCount(linesPerRow: Int) -> Int {
    groupLines + (entries.count - groupLines) * linesPerRow
      + (hasHeads && !startsWithGroup ? 1 : 0)
  }
}

// MARK: - Listing

/// The lines a ``Picker`` lists: the groups and rows of a ``PickerCatalog`` that a query
/// leaves, with the lines each row takes.
final class PickerListing: Equatable, Sendable {
  struct Line: Equatable, Sendable {
    enum Content: Equatable, Sendable {
      case group(Int)
      /// The place in ``PickerListing/rows`` and which of its lines this is.
      case row(Int, part: Int)
    }

    var content: Content
    /// The group the line stands in, a place in ``PickerListing/groups``.
    var group: Int?
  }

  struct Group: Equatable, Sendable {
    var label: String
    var count: Int
  }

  static let empty = PickerListing(.empty, matching: nil, linesPerRow: 1)

  let catalog: PickerCatalog
  /// The places in the catalog of the rows listed.
  let rows: [Int]
  let groups: [Group]
  /// The lines that scroll: all but the header of a group that starts the list, which
  /// stands over them.
  let lines: [Line]
  /// Whether the list starts with a group, whose header stands over ``lines``.
  let startsWithGroup: Bool
  let linesPerRow: Int
  /// The matches of the query in each row listed, by place in the catalog, when the sheet
  /// does the matching.
  let matches: [Int: Range<Int>]
  /// Whether the sheet does the matching: no match in ``matches`` then means there is none.
  let hasOwnMatches: Bool
  private let places: [String: Int]
  private let firstLines: [Int]

  /// The rows of `catalog` whose label holds the letters `sought`, each row a `linesPerRow`
  /// of lines; every row when `sought` is `nil`. A group with no row left goes, unless
  /// nothing was sought.
  init(
    _ catalog: PickerCatalog, matching sought: (query: [String], labels: [[String]])?,
    linesPerRow: Int
  ) {
    self.catalog = catalog
    self.linesPerRow = linesPerRow
    var rows: [Int] = []
    var groups: [Group] = []
    var lines: [Line] = []
    var firstLines: [Int] = []
    var matches: [Int: Range<Int>] = [:]
    var given: [Int?] = []
    var opened: (label: String, count: Int?)?
    func open() {
      guard let group = opened else {
        return
      }
      lines.append(Line(content: .group(groups.count), group: groups.count))
      groups.append(Group(label: group.label, count: 0))
      given.append(sought == nil ? group.count : nil)
      opened = nil
    }
    for entry in catalog.entries {
      switch entry {
      case .group(let label, let count):
        if sought == nil {
          open()
        }
        opened = (label, count)
      case .row(let index):
        if let sought {
          guard
            let match = SelectList.match(of: sought.query, in: sought.labels[index])
          else {
            continue
          }
          matches[index] = match
        }
        open()
        firstLines.append(lines.count)
        let group = groups.isEmpty ? nil : groups.count - 1
        for part in 0..<linesPerRow {
          lines.append(Line(content: .row(rows.count, part: part), group: group))
        }
        if let group {
          groups[group].count += 1
        }
        rows.append(index)
      }
    }
    if sought == nil {
      open()
    }
    for (index, count) in given.enumerated() {
      groups[index].count = count ?? groups[index].count
    }
    startsWithGroup =
      lines.first.map { if case .group = $0.content { true } else { false } }
      ?? false
    if startsWithGroup {
      lines.removeFirst()
      firstLines = firstLines.map { $0 - 1 }
    }
    self.rows = rows
    self.groups = groups
    self.lines = lines
    self.firstLines = firstLines
    self.matches = matches
    hasOwnMatches = sought != nil
    places = Dictionary(
      rows.enumerated().map { (catalog.rows[$1].id, $0) }
    ) { first, _ in first }
  }

  static func == (left: PickerListing, right: PickerListing) -> Bool {
    left === right
  }

  /// The place among the rows listed of the row `id`.
  func place(of id: String?) -> Int? {
    id.flatMap { places[$0] }
  }

  /// Whether these rows answer another query than `last` did, and are not only its rows
  /// with some added: one went, another is the first, or one matched elsewhere.
  func hasOtherMatches(than last: PickerListing) -> Bool {
    if rows.first.map({ catalog.rows[$0].id })
      != last.rows.first.map({ last.catalog.rows[$0].id })
    {
      return true
    }
    return last.rows.contains { place in
      let before = last.catalog.rows[place]
      return row(before.id).map { $0.hits != before.hits } ?? true
    }
  }

  func row(at place: Int) -> PickerItem {
    catalog.rows[rows[place]]
  }

  /// The row `id`, when it is listed.
  func row(_ id: String?) -> PickerItem? {
    place(of: id).map(row(at:))
  }

  /// The first line of the row at `place`.
  func line(of place: Int) -> Int {
    firstLines[place]
  }

  /// The group whose header stands over the lines from `line` on.
  func group(over line: Int) -> Group? {
    guard startsWithGroup else {
      return nil
    }
    guard lines.indices.contains(line), let group = lines[line].group else {
      return groups.first
    }
    // A header in sight says its own name; over it stands the group it follows.
    if case .group = lines[line].content {
      return groups[max(group - 1, 0)]
    }
    return groups[group]
  }
}

// MARK: - Facts

extension PickerItem {
  /// Why the row is disabled, `nil` when it is not or says nothing.
  var reason: String? {
    ControlNote(disabled: disabled)?.text
  }
}

extension PickerFact {
  /// The cells of a meter.
  static let barColumns = 6

  /// `number` in at most five cells or so: `8.2k`, `200k`, `1M`.
  private static func compact(_ number: Double) -> String {
    let size = abs(number)
    for (unit, suffix) in [(1e9, "G"), (1e6, "M"), (1e3, "k")] where size >= unit {
      let count = number / unit
      return decimal(count, places: abs(count) < 100 ? 1 : 0) + suffix
    }
    return decimal(number, places: 1)
  }

  /// `number` rounded to `places` decimals, without the zeros at its end.
  private static func decimal(_ number: Double, places: Int) -> String {
    guard number.isFinite, abs(number) < 1e15 else {
      return "\(number)"
    }
    let scale = places == 0 ? 1 : places == 1 ? 10 : 100
    let scaled = Int((abs(number) * Double(scale)).rounded())
    var text = "\(scaled / scale)"
    var rest = scaled % scale
    if rest > 0 {
      var digits = places
      while rest.isMultiple(of: 10) {
        rest /= 10
        digits -= 1
      }
      let fraction = "\(rest)"
      text += "." + String(repeating: "0", count: digits - fraction.count) + fraction
    }
    return number < 0 && scaled > 0 ? "-" + text : text
  }

  /// A time in its two largest units: `45s`, `12m34s`, `1h30m`, `2d4h`.
  private static func elapsed(milliseconds: Double) -> String {
    guard milliseconds.isFinite, abs(milliseconds) < 1e15 else {
      return "\(milliseconds)"
    }
    let seconds = max(Int(milliseconds / 1_000), 0)
    let units = [(86_400, "d"), (3_600, "h"), (60, "m"), (1, "s")]
    guard let first = units.firstIndex(where: { seconds >= $0.0 }) else {
      return "0s"
    }
    var text = "\(seconds / units[first].0)\(units[first].1)"
    if first + 1 < units.count {
      let rest = seconds % units[first].0 / units[first + 1].0
      text += rest > 0 ? "\(rest)\(units[first + 1].1)" : ""
    }
    return text
  }

  /// The fact as a column of `format` writes it.
  func text(as format: PickerFormat?) -> String {
    switch self {
    case .text(let spans):
      return spans.plainText
    case .number(let number):
      switch format {
      case .bar: return String(repeating: "█", count: Self.barColumns)
      case .elapsed: return Self.elapsed(milliseconds: number)
      case .num: return Self.compact(number)
      case .price: return number == 0 ? "free" : "$" + Self.decimal(number, places: 2)
      case .dim, .text, .time, nil: return Self.decimal(number, places: 2)
      }
    }
  }
}
