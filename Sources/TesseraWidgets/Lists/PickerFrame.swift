import TesseraTerminalCore

/// The columns and rows of one part of a ``Picker``'s sheet.
struct PickerArea: Equatable {
  var columns: Range<Int>
  var rows: Range<Int>
}

/// How a ``PickerFace`` divides a sheet of one size among its parts.
///
/// It needs no style and no glyph, so the layout that places the preview, the plan that
/// places what is drawn and the keys that move focus all read the same one.
struct PickerFrame: Equatable {
  /// A rule from one column to another, both of which it meets.
  struct Rule: Equatable {
    var row: Int
    var columns: ClosedRange<Int>
    /// Whether it is the edge of the preview, which has focus.
    var isFocused = false
  }

  /// The columns under which the sheet leaves out its subtitle and its preview.
  static let narrowColumns = 60
  /// The columns from which the scopes and the preview stand at the sides.
  static let sideColumns = 96
  /// The columns a large sheet takes at most.
  static let wideColumns = 120
  /// The lines a list keeps before the parts around it make room.
  static let fewestLines = 3
  /// The rows a preview takes under the list, its rule not counted.
  private static let previewRows = 3
  /// The columns between the ring and the divider beside the scopes.
  private static let scopeColumns = 21

  private(set) var queryRow: Int?
  private(set) var tabsRow: Int?
  private(set) var stripRow: Int?
  private(set) var barRow: Int?
  /// The list, its heads included.
  private(set) var list: PickerArea
  /// The column of scopes, `nil` when they stand in the head or there are none.
  private(set) var scopes: PickerArea?
  /// Whether the scope chosen stands in the head and opens the others as a menu.
  private(set) var hasScopeControl = false
  private(set) var preview: PickerArea?
  private(set) var rules: [Rule] = []
  /// The columns with a line from ``dividerRows``' first row to its last.
  private(set) var dividers: [Int] = []
  /// The rows of ``dividers``, those of the edges they meet included.
  private(set) var dividerRows: ClosedRange<Int> = 0...0

  /// The parts there are, in the order Tab goes through them.
  private(set) var parts: [PickerFocus] = [.list]

  init(_ face: PickerFace, size: TerminalSize) {
    let last = max(size.columns - 1, 1)
    var top = min(1, size.rows)
    var bottom = max(size.rows - 1, top)
    if face.query != nil, bottom - top > 2 {
      queryRow = top
      rules.append(Rule(row: top + 1, columns: 0...last))
      top += 2
    }
    let isWide = size.columns >= Self.sideColumns
    let place = Self.previewPlacement(face, columns: size.columns)
    var needs = Needs(face, hasPreviewUnder: place == .below)
    needs.fit(bottom - top)

    if needs.hasBar {
      barRow = bottom - 1
      bottom -= 2
      rules.append(Rule(row: bottom, columns: 0...last))
    }
    if needs.hasStrip {
      stripRow = bottom - 1
      bottom -= 2
      rules.append(Rule(row: bottom, columns: 0...last))
    }

    var start = 1
    var end = last
    if !face.scopes.isEmpty {
      if isWide {
        let columns = start..<start + Self.scopeColumns
        scopes = PickerArea(columns: columns, rows: top..<bottom)
        dividers.append(columns.upperBound)
        start = columns.upperBound + 1
      } else {
        hasScopeControl = true
      }
    }
    if place == .side {
      let columns = end - (end - start - 1) / 2..<end
      preview = PickerArea(columns: columns, rows: top..<bottom)
      dividers.append(columns.lowerBound - 1)
      end = columns.lowerBound - 1
    }
    dividerRows = max(top - 1, 0)...max(bottom, top)
    if needs.hasTabs {
      tabsRow = top
      top += 1
    }
    if needs.hasPreviewUnder {
      let rows = bottom - Self.previewRows..<bottom
      preview = PickerArea(columns: start..<end, rows: rows)
      bottom = rows.lowerBound - 1
      rules.append(
        Rule(
          row: bottom, columns: start - 1...end,
          isFocused: face.focus == .preview && face.confirm == nil))
    }
    list = PickerArea(columns: start..<max(end, start), rows: top..<max(bottom, top))
    let coversRows =
      face.previewCoversRows && size.columns < Self.narrowColumns
      && face.preview.map { $0 != .none } == true
    if coversRows, face.focus == .preview {
      preview = list
      list.rows = top..<top
    }

    if !face.scopes.isEmpty {
      parts.append(.scopes)
    }
    if tabsRow != nil {
      parts.append(.tabs)
    }
    if stripRow != nil {
      parts.append(.strip)
    }
    if preview != nil || coversRows {
      parts.append(.preview)
    }
  }

  /// The rows a sheet of `columns` takes that is as high as what it holds.
  static func rows(of face: PickerFace, columns: Int) -> Int {
    let needs = Needs(
      face, hasPreviewUnder: previewPlacement(face, columns: columns) == .below)
    return 2 + (face.query == nil ? 0 : 2) + (face.heldLines ?? lines(of: face))
      + needs.rows
  }

  /// The rows a sheet with only its query and its list needs for ``fewestRows(of:)``, the
  /// lines the list holds counted, so that no query moves the sheet.
  static func leastRows(of face: PickerFace) -> Int {
    2 + (face.query == nil ? 0 : 2)
      + max(fewestRows(of: face), min(enoughLines(for: face), face.heldLines ?? 0))
  }

  /// The rows the list keeps while anything else can make room, its heads not counted.
  static func fewestRows(of face: PickerFace) -> Int {
    min(
      enoughLines(for: face),
      face.showsRows ? face.listing.lines.count : lines(of: face))
  }

  /// The lines that are enough of a longer list.
  private static func enoughLines(for face: PickerFace) -> Int {
    max(fewestLines, 2 * face.listing.linesPerRow)
  }

  /// The lines of the list as it is now.
  static func lines(of face: PickerFace) -> Int {
    switch face.state {
    case .loading: PickerPlan.skeletonColumns.count
    case .error: fewestLines
    case .ready:
      face.listing.rows.isEmpty
        ? 2
        : face.listing.lines.count
          + (face.listing.startsWithGroup || face.listing.catalog.hasHeads ? 1 : 0)
    }
  }

  /// Where the preview stands in a sheet of `columns`.
  private static func previewPlacement(
    _ face: PickerFace, columns: Int
  ) -> PickerPreview {
    guard let place = face.preview, place != .none, columns >= narrowColumns else {
      return .none
    }
    return place == .side && columns >= sideColumns ? .side : .below
  }
}

extension PickerFrame {
  /// The parts around the list that take rows of their own.
  private struct Needs {
    var hasTabs: Bool
    var hasStrip: Bool
    var hasBar: Bool
    var hasPreviewUnder: Bool
    /// The rows the list keeps, its heads included.
    let least: Int

    var rows: Int {
      (hasTabs ? 1 : 0) + (hasStrip ? 2 : 0) + (hasBar ? 2 : 0)
        + (hasPreviewUnder ? PickerFrame.previewRows + 1 : 0)
    }

    init(_ face: PickerFace, hasPreviewUnder: Bool) {
      hasTabs = !face.tabs.isEmpty
      hasStrip = face.strip?.items.isEmpty == false
      hasBar = !face.actions.isEmpty
      self.hasPreviewUnder = hasPreviewUnder
      let hasHeads =
        face.showsRows
        && (face.listing.startsWithGroup || face.listing.catalog.hasHeads)
      least = PickerFrame.fewestRows(of: face) + (hasHeads ? 1 : 0)
    }

    /// Leaves out parts until the list has its least rows of `room`: the preview first,
    /// since a row can be chosen without it, then the bar, the strip and the tabs.
    mutating func fit(_ room: Int) {
      for part in [\Self.hasPreviewUnder, \.hasBar, \.hasStrip, \.hasTabs]
      where room - rows < least {
        self[keyPath: part] = false
      }
    }
  }
}

extension PickerFocus {
  /// The part `step` places on in `parts`, round from the last to the first.
  func following(by step: Int, in parts: [Self]) -> Self {
    let place = parts.firstIndex(of: self) ?? 0
    return parts[(place + step + parts.count) % parts.count]
  }
}
