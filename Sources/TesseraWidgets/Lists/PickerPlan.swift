import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - Face

/// All a ``Picker``'s sheet draws, whatever its size: a value the sheet makes from what the
/// program says and from its own state.
struct PickerFace: Equatable {
  var size = PickerSize.md
  var title: Spans?
  var subtitle: Spans?
  var icon: IconName?
  var state = PickerState.ready
  /// The text of the error, or of a list with no rows.
  var message: Spans?
  /// Whether the query is what left the list without rows.
  var offersClear = false
  var query: SelectQueryField?
  var focus = PickerFocus.list
  var listing = PickerListing.empty
  /// The row drawn as selected.
  var selected: String?
  var current: Set<String> = []
  /// The parts of the labels a search matched, by row.
  var hits: [String: [PickerHit]] = [:]
  /// The keys that moved the selection, after each of which its row comes into view.
  var keyMoves = 0
  var scroll = ListScroll()
  /// The lines the list keeps while the query changes.
  var heldLines: Int?
  /// The question that stands in the row ``questioned``.
  var confirm: PickerConfirm?
  var questioned: String?
  var actions: [PickerAction] = []
}

/// A place in a sheet that takes the pointer.
enum PickerTarget: Hashable {
  case action(String)
  case clear
  case confirm(isOK: Bool)
  case escape
  case query
  case row(Int)

  /// The part's number, by which the graph tells one hovered part from another.
  func hoverPart(in face: PickerFace) -> Int? {
    switch self {
    case .row(let place): place
    case .clear: -1
    case .confirm(let isOK): isOK ? -2 : -3
    case .action(let id):
      face.actions.firstIndex { $0.id == id }.map { -4 - $0 }
    case .escape, .query: nil
    }
  }
}

// MARK: - Plan

/// Where each part of a ``PickerFace`` stands in a sheet of one size.
///
/// Drawing, the pointer and the description all read this one plan, so a press lands on
/// what was drawn. It looks at the lines in sight only.
struct PickerPlan {
  struct PlacedButton {
    var target: PickerTarget
    var button: Button
    var columns: Range<Int>
    var row: Int
    var isEnabled: Bool
    var hidesKeys: Bool
  }

  struct Fact {
    var index: Int
    var columns: Range<Int>
  }

  /// The columns under which the sheet leaves out its subtitle and its preview.
  static let narrowColumns = 60
  /// The columns a large sheet takes at most.
  static let wideColumns = 120
  /// The cells a label keeps before a column of facts is left out.
  static let labelColumns = 16
  static let skeletonColumns = [14, 21, 15, 22, 16, 23, 17, 24]

  /// The lines a list keeps before the parts around it make room.
  static let fewestLines = 3

  let face: PickerFace
  let size: TerminalSize
  let environment: EnvironmentValues

  /// The columns and rows inside the ring in which the list stands, its heads included.
  private(set) var list: (columns: Range<Int>, rows: Range<Int>)
  private(set) var queryRow: Int?
  /// The rows with a rule from side to side.
  private(set) var rules: [Int] = []
  private(set) var barRow: Int?
  /// Why the selected row is disabled, when the row itself has no room to say it.
  private(set) var barReason: String?
  private(set) var buttons: [PlacedButton] = []
  private(set) var facts: [Fact] = []
  /// Whether a line with the first group and the heads stands over the rows.
  private(set) var hasHeadLine = false
  /// The columns of `esc` in the ring's top edge.
  private(set) var escape: Range<Int>?

  var charset: Charset { environment.charset }

  /// The rows that scroll.
  var lineRows: Range<Int> {
    min(
      list.rows.lowerBound + (hasHeadLine ? 1 : 0), list.rows.upperBound)..<list.rows
      .upperBound
  }

  /// The lines of the listing in sight.
  var linesInSight: Range<Int> {
    RowRing.view(
      of: face.listing.lines.count, at: face.scroll, visible: lineRows.count)
  }

  var showsRows: Bool {
    face.state == .ready && !face.listing.rows.isEmpty
  }

  private var hasLead: Bool {
    !face.current.isEmpty || (charset != .ascii && face.listing.catalog.hasMarks)
  }

  /// The first column of a label.
  var labelStart: Int {
    list.columns.lowerBound + (hasLead ? 4 : 2)
  }

  /// The column after the last one a label and what follows it may take.
  var labelEnd: Int {
    facts.first.map { $0.columns.lowerBound - 2 } ?? list.columns.upperBound - 1
  }

  init(_ face: PickerFace, size: TerminalSize, environment: EnvironmentValues) {
    self.face = face
    self.size = size
    self.environment = environment
    let inner = 1..<max(size.columns - 1, 1)
    var top = min(1, size.rows)
    var bottom = max(size.rows - 1, top)
    if face.query != nil, bottom - top > 2 {
      queryRow = top
      rules.append(top + 1)
      top += 2
    }
    if !face.actions.isEmpty,
      bottom - top - 2 >= min(Self.fewestLines, Self.lines(of: face))
    {
      bottom -= 2
      rules.append(bottom)
      barRow = bottom + 1
    }
    list = (inner, top..<bottom)
    placeFacts()
    placeBar()
    placeListButtons()
    placeEscape()
  }

  /// The rows a sheet of `columns` takes that is as high as what it holds.
  static func rows(of face: PickerFace) -> Int {
    2 + (face.query == nil ? 0 : 2) + (face.heldLines ?? lines(of: face))
      + (face.actions.isEmpty ? 0 : 2)
  }

  /// The lines of the list as it is now.
  static func lines(of face: PickerFace) -> Int {
    switch face.state {
    case .loading: skeletonColumns.count
    case .error: fewestLines
    case .ready:
      face.listing.rows.isEmpty
        ? 2
        : face.listing.lines.count
          + (face.listing.startsWithGroup || face.listing.catalog.hasHeads ? 1 : 0)
    }
  }
}

// MARK: - Placing

extension PickerPlan {
  /// The row the question stands in, when it is in sight.
  var confirmRow: Int? {
    guard face.confirm != nil, showsRows,
      let place = face.listing.place(of: face.questioned)
    else {
      return nil
    }
    let line = face.listing.line(of: place)
    return linesInSight.contains(line)
      ? lineRows.lowerBound + line - linesInSight.lowerBound : nil
  }

  private static func button(for action: PickerAction) -> Button {
    let button = Button(action.label ?? action.id).keyboardShortcut(action.keys)
      .pressed(action.isOn)
    guard action.disabled == nil else {
      return button.variant(action.isPrimary ? .primary : .default).disabled()
    }
    let variant: ButtonVariant =
      action.isPrimary
      ? .primary : action.isDanger ? .danger : action.isOn ? .default : .quiet
    return button.variant(variant)
  }

  private mutating func placeFacts() {
    guard showsRows else {
      return
    }
    let catalog = face.listing.catalog
    let end = list.columns.upperBound - 1
    var shown = Array(catalog.columns.indices)
    func width() -> Int {
      shown.reduce(0) { $0 + catalog.columnWidths[$1] + 2 }
    }
    let room = end - labelStart - min(catalog.labelWidth, Self.labelColumns)
    while !shown.isEmpty, width() > room {
      let least = shown.min { left, right in
        let (first, second) =
          (
            catalog.columns[left].priority ?? .max,
            catalog.columns[right].priority ?? .max
          )
        return first == second ? left > right : first < second
      }
      shown.removeAll { $0 == least }
    }
    var column = end
    for index in shown.reversed() {
      let start = column - catalog.columnWidths[index]
      facts.insert(Fact(index: index, columns: start..<column), at: 0)
      column = start - 2
    }
    hasHeadLine =
      face.listing.startsWithGroup
      || facts.contains { catalog.columns[$0.index].head?.isEmpty == false }
  }

  private mutating func placeBar() {
    guard let barRow else {
      return
    }
    barReason = reasonForBar()
    var room = list.columns.count - 2
    if let barReason {
      room -= cellWidth(of: barReason) + 2
    }
    var actions = face.actions
    var hidesKeys = false
    func placed() -> [PlacedButton] {
      place(
        actions.map { (.action($0.id), Self.button(for: $0), $0.disabled == nil) },
        row: barRow, hidesKeys: hidesKeys)
    }
    func isTooWide(_ buttons: [PlacedButton]) -> Bool {
      buttons.first.map { $0.columns.lowerBound < list.columns.upperBound - 1 - room }
        ?? false
    }
    buttons = placed()
    if isTooWide(buttons) {
      actions.removeAll(where: \.closes)
      buttons = placed()
    }
    if barReason != nil {
      // A reason is cut before the buttons lose their keys.
      room = list.columns.count - 2
    }
    if isTooWide(buttons) {
      hidesKeys = true
      buttons = placed()
    }
    // With no room left the buttons go from the left, the main one last.
    while isTooWide(buttons), actions.count > 1 {
      actions.remove(at: actions.firstIndex { !$0.isPrimary } ?? 0)
      buttons = placed()
    }
  }

  private func reasonForBar() -> String? {
    guard showsRows, face.confirm == nil,
      let place = face.listing.place(of: face.selected),
      let reason = face.listing.row(at: place).reason,
      !PickerPainter(self).rowLine(at: place, part: 0).showsReason
    else {
      return nil
    }
    return reason
  }

  /// The buttons `row` ends in, two cells from one to the next.
  private func place(
    _ buttons: [(target: PickerTarget, button: Button, isEnabled: Bool)], row: Int,
    hidesKeys: Bool
  ) -> [PlacedButton] {
    var end = list.columns.upperBound
    var gap = 1
    var placed: [PlacedButton] = []
    for entry in buttons.reversed() {
      end -= gap
      let button = hidesKeys ? entry.button.setting(\.keys, []) : entry.button
      let start = end - button.width(in: environment)
      placed.insert(
        PlacedButton(
          target: entry.target, button: button, columns: start..<end, row: row,
          isEnabled: entry.isEnabled, hidesKeys: hidesKeys), at: 0)
      end = start
      gap = 2
    }
    return placed
  }

  /// The button under the message of an empty list, and those of a question in its row.
  private mutating func placeListButtons() {
    if face.offersClear, face.state == .ready, face.listing.rows.isEmpty,
      list.rows.count > 1
    {
      let button = Button("Clear search")
      let start = list.columns.lowerBound + 1
      buttons.append(
        PlacedButton(
          target: .clear, button: button,
          columns: start..<start + button.width(in: environment),
          row: list.rows.lowerBound + 1, isEnabled: true, hidesKeys: true))
    }
    guard let confirm = face.confirm, let row = confirmRow else {
      return
    }
    let act = confirm.label ?? "Remove"
    let entries: [(PickerTarget, Button, Bool)] = [
      (
        .confirm(isOK: false),
        Button("Keep").variant(.quiet).keyboardShortcut("esc"), true
      ),
      (
        .confirm(isOK: true),
        Button(act).variant(.danger).keyboardShortcut("enter"), true
      ),
    ]
    let textEnd = list.columns.lowerBound + 2 + cellWidth(of: confirm.text) + 1
    var placed = place(entries, row: row, hidesKeys: false)
    if placed[0].columns.lowerBound < textEnd {
      placed = place(entries, row: row, hidesKeys: true)
    }
    buttons += placed
  }

  private mutating func placeEscape() {
    let isShown = buttons.contains { button in
      face.actions.contains { $0.closes && button.target == .action($0.id) }
    }
    // The label, a blank on both sides of it and the corner.
    let end = size.columns - 2
    if !isShown, end - 3 > 3 {
      escape = end - 3..<end
    }
  }
}

extension PickerAction {
  /// Whether its key is Escape, so that it closes the sheet.
  var closes: Bool {
    KeyPattern(chord: keys) == KeyPattern(.escape)
  }
}

// MARK: - Pointer

extension PickerPlan {
  /// The columns of the text of the query line, from its first cell.
  var queryColumns: Range<Int> {
    let start = list.columns.lowerBound + 1
    return start..<max(list.columns.upperBound - 1, start)
  }

  /// What stands at `position`, `nil` where nothing takes a press.
  func target(at position: TerminalPosition) -> PickerTarget? {
    let (column, row) = (position.column, position.row)
    if row == 0 {
      return escape.map { ($0.lowerBound - 1..<$0.upperBound + 1).contains(column) }
        == true
        ? .escape : nil
    }
    if let button = buttons.first(where: { $0.row == row && $0.columns.contains(column) })
    {
      return button.isEnabled ? button.target : nil
    }
    guard list.columns.contains(column) else {
      return nil
    }
    if row == queryRow {
      return .query
    }
    // The rows wait for the answer to a question.
    guard showsRows, lineRows.contains(row), face.confirm == nil else {
      return nil
    }
    let line = linesInSight.lowerBound + row - lineRows.lowerBound
    guard linesInSight.contains(line),
      case .row(let place, _) = face.listing.lines[line].content
    else {
      return nil
    }
    return .row(place)
  }
}
