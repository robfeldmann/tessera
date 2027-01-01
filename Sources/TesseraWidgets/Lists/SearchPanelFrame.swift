import TesseraTerminalCore

/// The columns and rows of one part of a ``SearchPanelControl``'s sheet.
struct SearchPanelArea: Equatable {
  var columns: Range<Int>
  var rows: Range<Int>
}

/// How a ``SearchPanelFace`` divides a sheet of one size among its parts.
///
/// It needs no style and no glyph, so the layout that places the preview, the plan that
/// places what is drawn and the keys that move focus all read the same one.
struct SearchPanelFrame: Equatable {
  /// A rule from one column to another, both of which it meets.
  struct Rule: Equatable {
    var row: Int
    var columns: ClosedRange<Int>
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
  private(set) var list: SearchPanelArea
  /// The column of scopes, `nil` when they stand in the head or there are none.
  private(set) var scopes: SearchPanelArea?
  /// The parts a short sheet has no row for.
  private(set) var dropped: Dropped = []
  /// Whether the scope chosen stands in the head and opens the others as a menu.
  private(set) var hasScopesInHead = false
  private(set) var preview: SearchPanelArea?
  private(set) var rules: [Rule] = []
  /// The columns with a line from ``dividerRows``' first row to its last.
  private(set) var dividers: [Int] = []
  /// The rows of ``dividers``, those of the edges they meet included.
  private(set) var dividerRows: ClosedRange<Int> = 0...0

  /// The parts there are, in the order Tab goes through them.
  private(set) var parts: [SearchPanelFocus] = [.list]

  /// Whether a control in the head opens a menu: of the scopes with no column, and of
  /// the parts with no row.
  var hasControl: Bool { hasScopesInHead || !dropped.isEmpty }

  /// The part that is the control in the head.
  var controlPart: SearchPanelFocus { hasScopesInHead ? .scopes : .menu }

  init(_ face: SearchPanelFace, size: TerminalSize) {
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
        scopes = SearchPanelArea(columns: columns, rows: top..<bottom)
        dividers.append(columns.upperBound)
        start = columns.upperBound + 1
      } else {
        hasScopesInHead = true
      }
    }
    if place == .side {
      let columns = end - (end - start - 1) / 2..<end
      preview = SearchPanelArea(columns: columns, rows: top..<bottom)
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
      preview = SearchPanelArea(columns: start..<end, rows: rows)
      bottom = rows.lowerBound - 1
      rules.append(Rule(row: bottom, columns: start - 1...end))
    }
    list = SearchPanelArea(columns: start..<max(end, start), rows: top..<max(bottom, top))
    dropped = needs.dropped

    if hasScopesInHead || scopes != nil {
      parts.append(.scopes)
    }
    if hasControl, !hasScopesInHead {
      parts.append(.menu)
    }
    if tabsRow != nil {
      parts.append(.tabs)
    }
    if stripRow != nil {
      parts.append(.strip)
    }
    // A preview that shows all it holds has nothing for a key to do.
    if preview != nil, face.previewScrolls {
      parts.append(.preview)
    }
  }

  /// The rows a sheet of `columns` takes that is as high as what it holds.
  static func rows(of face: SearchPanelFace, columns: Int) -> Int {
    let needs = Needs(
      face, hasPreviewUnder: previewPlacement(face, columns: columns) == .below)
    return 2 + (face.query == nil ? 0 : 2) + (face.heldLines ?? lines(of: face))
      + needs.rows
  }

  /// The rows a sheet with only its query and its list needs for ``fewestRows(of:)``, the
  /// lines the list holds counted, so that no query moves the sheet.
  static func leastRows(of face: SearchPanelFace) -> Int {
    2 + (face.query == nil ? 0 : 2)
      + max(fewestRows(of: face), min(enoughLines(for: face), face.heldLines ?? 0))
  }

  /// The rows the list keeps while anything else can make room, its heads not counted.
  static func fewestRows(of face: SearchPanelFace) -> Int {
    min(
      enoughLines(for: face),
      face.showsRows ? face.listing.lines.count : lines(of: face))
  }

  /// The lines that are enough of a longer list.
  private static func enoughLines(for face: SearchPanelFace) -> Int {
    max(fewestLines, 2 * face.listing.linesPerRow)
  }

  /// The lines of the list as it is now.
  static func lines(of face: SearchPanelFace) -> Int {
    switch face.state {
    case .loading: SearchPanelPlan.skeletonColumns.count
    case .failed: fewestLines
    case .ready:
      face.listing.rows.isEmpty
        ? 2
        : face.listing.lines.count
          + (face.listing.startsWithGroup || face.listing.catalog.hasHeads ? 1 : 0)
    }
  }

  /// Where the preview stands in a sheet of `columns`.
  private static func previewPlacement(
    _ face: SearchPanelFace, columns: Int
  ) -> SearchPanelPreview {
    guard let place = face.preview, place != .none, columns >= narrowColumns else {
      return .none
    }
    return place == .side && columns >= sideColumns ? .side : .below
  }
}

extension SearchPanelFrame {
  /// The parts around the list that a short sheet can leave without a row, but for the
  /// preview, which it only leaves out.
  struct Dropped: OptionSet {
    static let bar = Self(rawValue: 1)
    static let strip = Self(rawValue: 2)
    static let tabs = Self(rawValue: 4)

    let rawValue: Int
  }

  /// The parts around the list that take rows of their own.
  private struct Needs {
    var hasTabs: Bool
    var hasStrip: Bool
    var hasBar: Bool
    var hasPreviewUnder: Bool
    /// The rows the list keeps, its heads included.
    let least: Int
    /// The parts ``fit(_:)`` left out.
    private(set) var dropped: Dropped = []

    var rows: Int {
      (hasTabs ? 1 : 0) + (hasStrip ? 2 : 0) + (hasBar ? 2 : 0)
        + (hasPreviewUnder ? SearchPanelFrame.previewRows + 1 : 0)
    }

    init(_ face: SearchPanelFace, hasPreviewUnder: Bool) {
      hasTabs = !face.tabs.isEmpty
      hasStrip = face.strip?.items.isEmpty == false
      hasBar = !face.actions.isEmpty
      self.hasPreviewUnder = hasPreviewUnder
      let hasHeads =
        face.showsRows
        && (face.listing.startsWithGroup || face.listing.catalog.hasHeads)
      least = SearchPanelFrame.fewestRows(of: face) + (hasHeads ? 1 : 0)
    }

    /// Leaves out parts until the list has its least rows of `room`: the preview first,
    /// since a row can be chosen without it, then the bar, the strip and the tabs.
    mutating func fit(_ room: Int) {
      let had = (bar: hasBar, strip: hasStrip, tabs: hasTabs)
      for part in [\Self.hasPreviewUnder, \.hasBar, \.hasStrip, \.hasTabs]
      where room - rows < least {
        self[keyPath: part] = false
      }
      dropped = []
      if had.bar, !hasBar {
        dropped.insert(.bar)
      }
      if had.strip, !hasStrip {
        dropped.insert(.strip)
      }
      if had.tabs, !hasTabs {
        dropped.insert(.tabs)
      }
    }
  }
}

extension SearchPanelFocus {
  /// The part `step` places on in `parts`, round from the last to the first.
  func following(by step: Int, in parts: [Self]) -> Self {
    let place = parts.firstIndex(of: self) ?? 0
    return parts[(place + step + parts.count) % parts.count]
  }
}
