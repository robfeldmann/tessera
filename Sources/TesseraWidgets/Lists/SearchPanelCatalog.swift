@_spi(Kinds) import TesseraCore

// MARK: - Catalog

/// The rows a ``SearchPanelControl`` was sent, in the order shown, with what every line of the list has
/// in common: the widths of its columns and of its labels.
///
/// It is built when the rows change and never by a key, so its measures over all rows are
/// taken once. Two values are equal when they are the same catalog.
final class SearchPanelCatalog: Equatable, Sendable {
  /// A place in the order shown.
  enum Entry: Equatable, Sendable {
    case group(label: String, count: Int?)
    case row(Int)

    var isGroup: Bool {
      if case .group = self { true } else { false }
    }
  }

  static let empty = SearchPanelCatalog(
    [], order: [], columns: [], wording: Wording())

  let rows: [SearchPanelRow]
  let entries: [Entry]
  let columns: [SearchPanelColumnRecord]
  /// The words the facts of the rows are written with.
  let wording: Wording
  /// The cells each column takes: its head, its least width and its widest fact.
  let columnWidths: [Int]
  /// The cells of the widest label.
  let labelWidth: Int
  /// The cells of the widest group header, its count included.
  let groupWidth: Int
  /// Whether a row has a dot, which stands before its label.
  let hasDots: Bool
  /// The icons of the rows, each once.
  private let icons: Set<IconName>
  /// Whether a row has initials or a logo of its own, which a card draws as a tile.
  let hasTiles: Bool
  /// Whether a row says who acted in it.
  let hasNodes: Bool
  /// Whether a row says what a search matched in it.
  let hasHits: Bool
  /// The lines the groups take, all but one that starts the list.
  private let groupLines: Int
  /// Whether the list starts with a group, whose header stands over the lines that scroll.
  private let startsWithGroup: Bool

  var hasHeads: Bool {
    columns.contains { $0.head?.isEmpty == false }
  }

  init(
    _ rows: [SearchPanelRow], order: [SearchPanelOrder],
    columns: [SearchPanelColumnRecord],
    wording: Wording
  ) {
    self.rows = rows
    self.columns = columns
    self.wording = wording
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
        if case .text(let spans) = fact {
          return max(widest, Self.widest(spans, wording: wording))
        }
        return max(widest, cellWidth(of: fact.text(as: column.format, wording: wording)))
      }
    }
    labelWidth = rows.reduce(0) {
      max($0, 2 * $1.level + Self.widest($1.label, wording: wording))
    }
    groupWidth = entries.reduce(0) { widest, entry in
      guard case .group(let label, let count) = entry else {
        return widest
      }
      return max(
        widest,
        cellWidth(of: "\(label) \(wording.searchPanel.count(count ?? rows.count))"))
    }
    hasDots = rows.contains { $0.dot != nil }
    icons = Set(rows.lazy.compactMap(\.icon))
    hasTiles = rows.contains { $0.mark != nil }
    hasNodes = rows.contains { $0.node != nil }
    hasHits = rows.contains { !$0.hits.isEmpty }
    startsWithGroup = entries.first?.isGroup == true
    groupLines = entries.count(where: \.isGroup)
  }

  /// The most cells `spans` are drawn in. A span with a form, such as a mark or a
  /// keycap, is drawn otherwise by charset than its text is written; the catalog, built
  /// without one, takes the wider of the two ends.
  private static func widest(_ spans: Spans, wording: Wording) -> Int {
    guard spans.runs.contains(where: { $0.form != nil }) else {
      return cellWidth(of: spans.plainText)
    }
    return max(
      cellWidth(of: spans.drawnText(in: .ascii, wording: wording)),
      cellWidth(of: spans.drawnText(in: .nerdFont, wording: wording)))
  }

  static func == (left: SearchPanelCatalog, right: SearchPanelCatalog) -> Bool {
    left === right
  }

  /// Whether the measures hold in `wording` too: it writes a fact, a keycap and a count as the
  /// catalog's own does.
  func isMeasured(in wording: Wording) -> Bool {
    self.wording.keys == wording.keys && self.wording.units == wording.units
      && self.wording.decimalSeparator == wording.decimalSeparator
      && self.wording.groupingSeparator == wording.groupingSeparator
      && self.wording.searchPanel.free == wording.searchPanel.free
      && self.wording.searchPanel.countsRows(as: wording.searchPanel)
  }

  /// Whether a row has an icon that shows or a dot, for which every row keeps the lead
  /// column.
  func hasMarks(in charset: Charset) -> Bool {
    charset != .ascii
      && (hasDots
        || PopoverRow.hasIcons(icons.lazy.map(Optional.some), charset: charset))
  }

  /// The lines all its rows take with their groups and their heads.
  func lineCount(linesPerRow: Int) -> Int {
    groupLines + (entries.count - groupLines) * linesPerRow
      + (hasHeads && !startsWithGroup ? 1 : 0)
  }
}

// MARK: - Listing

/// How a ``SearchPanelListing`` lays its rows out.
struct SearchPanelShape: Equatable {
  var layout = SearchPanelControlLayout.rows
  /// The folders a person opened or closed, against what the program said of them.
  var folds: [String: Bool] = [:]
  /// Whether every folder shows what it holds, as the matches of a search do.
  var isAllOpen = false

  /// The lines each row takes.
  var linesPerRow: Int { layout == .cards ? 2 : 1 }

  /// Whether the folder `item` shows what it holds, `nil` when it is no folder.
  func isOpen(
    _ item: SearchPanelRow
  ) -> Bool? {  // swiftlint:disable:this discouraged_optional_boolean
    guard layout == .tree, let isOpen = item.isOpen else {
      return nil
    }
    return isAllOpen || folds[item.id] ?? isOpen
  }
}

/// The lines a ``SearchPanelControl`` lists: the groups and rows of a ``SearchPanelCatalog`` that a query
/// and the closed folders leave, with the lines each row takes.
final class SearchPanelListing: Equatable, Sendable {
  struct Line: Equatable, Sendable {
    enum Content: Equatable, Sendable {
      case group(Int)
      /// The place in ``SearchPanelListing/rows`` and which of its lines this is.
      case row(Int, part: Int)
    }

    var content: Content
    /// The group the line stands in, a place in ``SearchPanelListing/groups``.
    var group: Int?
  }

  struct Group: Equatable, Sendable {
    var label: String
    var count: Int
  }

  static let empty = SearchPanelListing(.empty, matching: nil, shape: SearchPanelShape())

  let catalog: SearchPanelCatalog
  /// The places in the catalog of the rows listed.
  let rows: [Int]
  let groups: [Group]
  /// The lines that scroll: all but the header of a group that starts the list, which
  /// stands over them.
  let lines: [Line]
  /// Whether the list starts with a group, whose header stands over ``lines``.
  let startsWithGroup: Bool
  let shape: SearchPanelShape
  /// The matches of the query in each row listed, by place in the catalog, when the sheet
  /// does the matching.
  let matches: [Int: Range<Int>]
  /// Whether the sheet does the matching: no match in ``matches`` then means there is none.
  let hasOwnMatches: Bool
  /// The place of the folder each row listed stands in, empty but for a tree.
  private let parents: [Int?]
  private let places: [String: Int]
  private let firstLines: [Int]

  var linesPerRow: Int { shape.linesPerRow }

  /// The rows a query left: those of the catalog when there is none, whether or not a
  /// closed folder hides them.
  var matchCount: Int {
    hasOwnMatches ? matches.count : catalog.rows.count
  }

  /// The place of the first row the query matched, or of the first one listed.
  var firstMatch: Int? {
    guard hasOwnMatches, shape.layout == .tree else {
      return rows.isEmpty ? nil : 0
    }
    return rows.firstIndex { matches[$0] != nil }
  }

  /// The rows of `catalog` in `shape` whose label holds the letters `sought`, and of a tree
  /// the folders they stand in; every row when `sought` is `nil`, but for those in a closed
  /// folder. A group with no row left goes, unless nothing was sought.
  init(
    _ catalog: SearchPanelCatalog,
    matching sought: (query: [String], labels: [[String]])?,
    shape: SearchPanelShape
  ) {
    self.catalog = catalog
    self.shape = shape
    let matches = Self.matches(of: sought, in: catalog)
    let kept = shape.layout == .tree ? Self.folders(over: matches, in: catalog) : []
    var rows: [Int] = []
    var groups: [Group] = []
    var lines: [Line] = []
    var firstLines: [Int] = []
    var parents: [Int?] = []
    // The folders the row at hand stands in, and the level of a closed one over it.
    var folders: [(place: Int, level: Int)] = []
    var closed: Int?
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
        folders = []
        closed = nil
      case .row(let index):
        if sought != nil, matches[index] == nil, !kept.contains(index) {
          continue
        }
        if shape.layout == .tree {
          let item = catalog.rows[index]
          if let level = closed, item.level > level {
            continue
          }
          closed = sought == nil && shape.isOpen(item) == false ? item.level : nil
          while let last = folders.last, last.level >= item.level {
            folders.removeLast()
          }
          parents.append(folders.last?.place)
          folders.append((rows.count, item.level))
        }
        open()
        firstLines.append(lines.count)
        let group = groups.isEmpty ? nil : groups.count - 1
        for part in 0..<shape.linesPerRow {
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
    self.parents = parents
    hasOwnMatches = sought != nil
    places = Dictionary(
      rows.enumerated().map { (catalog.rows[$1].id, $0) }
    ) { first, _ in first }
  }

  static func == (left: SearchPanelListing, right: SearchPanelListing) -> Bool {
    left === right
  }

  /// Where the label of each row of `catalog` that holds the letters `sought` has them.
  private static func matches(
    of sought: (query: [String], labels: [[String]])?, in catalog: SearchPanelCatalog
  ) -> [Int: Range<Int>] {
    guard let sought else {
      return [:]
    }
    var matches: [Int: Range<Int>] = [:]
    for index in catalog.rows.indices {
      matches[index] = PickerMenuList.match(of: sought.query, in: sought.labels[index])
    }
    return matches
  }

  /// The rows of `catalog` that the rows in `matches` stand in.
  private static func folders(
    over matches: [Int: Range<Int>], in catalog: SearchPanelCatalog
  ) -> Set<Int> {
    guard !matches.isEmpty else {
      return []
    }
    var kept: Set<Int> = []
    var folders: [Int] = []
    for entry in catalog.entries {
      guard case .row(let index) = entry else {
        folders = []
        continue
      }
      let level = catalog.rows[index].level
      while let last = folders.last, catalog.rows[last].level >= level {
        folders.removeLast()
      }
      if matches[index] != nil {
        kept.formUnion(folders)
      }
      folders.append(index)
    }
    return kept
  }

  /// The place of the folder the row at `place` stands in.
  func parent(of place: Int) -> Int? {
    parents.isEmpty ? nil : parents[place]
  }

  /// Whether the folder at `place` shows what it holds, `nil` when the row is no folder. A
  /// query shows what it found in every folder.
  func isOpen(
    at place: Int
  ) -> Bool? {  // swiftlint:disable:this discouraged_optional_boolean
    let isOpen = shape.isOpen(row(at: place))
    return hasOwnMatches && isOpen != nil ? true : isOpen
  }

  /// The place of the row `id`, or of the nearest folder over it that is listed.
  func nearest(to id: String) -> Int? {
    if let place = places[id] {
      return place
    }
    guard shape.layout == .tree,
      var index = catalog.rows.firstIndex(where: { $0.id == id })
    else {
      return nil
    }
    var level = catalog.rows[index].level
    while index > 0, level > 0 {
      index -= 1
      let row = catalog.rows[index]
      if row.level < level {
        level = row.level
        if let place = places[row.id] {
          return place
        }
      }
    }
    return nil
  }

  /// The place among the rows listed of the row `id`.
  func place(of id: String?) -> Int? {
    id.flatMap { places[$0] }
  }

  /// Whether these rows answer another query than `last` did, and are not only its rows
  /// with some added: one went, another is the first, or one matched elsewhere.
  func hasOtherMatches(than last: SearchPanelListing) -> Bool {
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

  func row(at place: Int) -> SearchPanelRow {
    catalog.rows[rows[place]]
  }

  /// The row `id`, when it is listed.
  func row(_ id: String?) -> SearchPanelRow? {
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

extension SearchPanelRow {
  /// How many folders of a tree the row stands in.
  var level: Int { max(depth ?? 0, 0) }

  /// Why the row is disabled, `nil` when it is not or says nothing.
  var reason: String? {
    ControlNote(disabled: disabled)?.text
  }
}

extension SearchPanelFact {
  /// The cells of a meter.
  static let barColumns = 6

  /// `number` in at most five cells or so: `8.2k`, `200k`, `1M`.
  private static func compact(_ number: Double, point: String) -> String {
    let size = abs(number)
    for (unit, suffix) in [(1e9, "G"), (1e6, "M"), (1e3, "k")] where size >= unit {
      let count = number / unit
      return decimal(count, places: abs(count) < 100 ? 1 : 0, point: point) + suffix
    }
    return decimal(number, places: 1, point: point)
  }

  /// `number` rounded to `places` decimals, without the zeros at its end.
  private static func decimal(_ number: Double, places: Int, point: String) -> String {
    guard number.isFinite, abs(number) < 1e15 else {
      return "\(number)"
    }
    let scale = places == 0 ? 1 : places == 1 ? 10 : 100
    let scaled = Int((abs(number) * Double(scale)).rounded())
    var fraction = ""
    var rest = scaled % scale
    if rest > 0 {
      var digits = places
      while rest.isMultiple(of: 10) {
        rest /= 10
        digits -= 1
      }
      let ending = "\(rest)"
      fraction = String(repeating: "0", count: digits - ending.count) + ending
    }
    let text = Wording.number(String(scaled / scale), fraction: fraction, point: point)
    return number < 0 && scaled > 0 ? "-" + text : text
  }

  /// A time in its two largest units: `45s`, `12m34s`, `1h30m`, `2d4h`.
  private static func elapsed(
    milliseconds: Double, units words: Wording.Units
  ) -> String {
    guard milliseconds.isFinite, abs(milliseconds) < 1e15 else {
      return "\(milliseconds)"
    }
    let seconds = max(Int(milliseconds / 1_000), 0)
    let units = [
      (86_400, words.day), (3_600, words.hour), (60, words.minute), (1, words.second),
    ]
    guard let first = units.firstIndex(where: { seconds >= $0.0 }) else {
      return "0\(words.second)"
    }
    var text = "\(seconds / units[first].0)\(units[first].1)"
    if first + 1 < units.count {
      let rest = seconds % units[first].0 / units[first + 1].0
      text += rest > 0 ? "\(rest)\(units[first + 1].1)" : ""
    }
    return text
  }

  /// The fact as a column of `format` writes it.
  func text(as format: SearchPanelFormat?, wording: Wording) -> String {
    switch self {
    case .text(let spans):
      return spans.plainText
    case .number(let number):
      switch format {
      case .bar: return String(repeating: "█", count: Self.barColumns)
      case .elapsed: return Self.elapsed(milliseconds: number, units: wording.units)
      case .num: return Self.compact(number, point: wording.decimalSeparator)
      case .price:
        return number == 0
          ? wording.searchPanel.free
          : "$" + Self.decimal(number, places: 2, point: wording.decimalSeparator)
      case .dim, .text, .time, nil:
        return Self.decimal(number, places: 2, point: wording.decimalSeparator)
      }
    }
  }
}
