import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a menu bar draws itself from.
struct MenuBarModel: Equatable, Sendable {
  var menus: [MenuBarEntry]
  var variant: MenuBarVariant?
  var icon: IconName?
  /// Whether the strip is pinned to the bottom edge, its menus opening upward.
  var isDocked = false
}

/// How a menu bar lays itself out: a variant, or a strip docked to the bottom edge.
enum MenuBarLayout: Equatable, Sendable {
  /// The bar sits at the foot of the window and its menus pop up above it.
  case dock
  case pill
  case strip
}

extension MenuBarModel {
  /// The layout the variant and the dock make.
  var layout: MenuBarLayout {
    switch variant {
    case .pill: .pill
    case .strip, nil: isDocked ? .dock : .strip
    }
  }

  /// The id of the title `offset` places from the one of the menu that shows, among those
  /// of the menus with rows, wrapping at the ends.
  func title(after shownID: String, offset: Int) -> String? {
    let menus = menus.filter(\.canOpen)
    guard let index = menus.firstIndex(where: { $0.id == shownID }) else {
      return nil
    }
    return menus[(index + offset + menus.count) % menus.count].id
  }
}

// MARK: - Plan

/// Where a menu bar puts its titles, for a width and a charset: the one layout the drawing
/// and the pointer share.
struct MenuBarPlan {
  /// A title as placed: its place in the menus and its cells, padding included.
  struct Title {
    var index: Int
    var label: String
    var columns: Range<Int>
  }

  var variant: MenuBarLayout
  var titles: [Title] = []
  /// The row the titles are on.
  var titleRow = 0
  /// The row of the strip's hairline, `nil` in a pill.
  var hairlineRow: Int?
  /// The open title, among `titles`.
  var openTitle: Title?
  /// The pill's ring width, and the mark's cell.
  var pillWidth = 0
  var markColumn: Int?
  var markGlyph = ""
  var size = TerminalSize(columns: 0, rows: 0)

  /// The cell after the last title.
  private var titleEnd: Int {
    variant == .pill ? pillWidth : (titles.last?.columns.upperBound ?? 0)
  }

  init(
    _ menuBar: MenuBarModel, shownID: String?, width proposed: Int?, charset: Charset
  ) {
    variant = menuBar.layout
    let shownIndex = menuBar.menus.firstIndex { $0.id == shownID }
    placeTitles(menuBar, shownIndex: shownIndex, proposed: proposed, charset: charset)
    placeRows(width: variant == .pill ? titleEnd : proposed ?? titleEnd)
  }

  /// A row's keys as it shows them: `⌘n`, `⌘⇧n` for a capital, or `cmd-n` in ASCII; one
  /// letter draws lower case.
  static func chord(
    _ keys: [String], charset: Charset, wording: Wording
  ) -> String {
    KeyGlyph.keycapLabels(keys, in: charset, wording: wording)
      .joined(separator: charset == .ascii ? "-" : "")
  }

  private mutating func placeTitles(
    _ menuBar: MenuBarModel, shownIndex: Int?, proposed: Int?, charset: Charset
  ) {
    let labels = menuBar.menus.map(\.title)
    var shown = Array(labels.indices)
    var start = 0
    if variant == .pill {
      let glyph = menuBar.icon?.glyph(in: charset) ?? .none
      if !glyph.isNone {
        markGlyph = glyph.text
        markColumn = 2
        start = 2 + glyph.cells
      } else {
        start = 1
      }
      func total() -> Int {
        start + shown.reduce(0) { $0 + cellWidth(of: labels[$1]) + 2 } + 1
      }
      while let proposed, total() > proposed,
        let drop = shown.last(where: { $0 != shownIndex })
      {
        shown.removeAll { $0 == drop }
      }
      pillWidth = total()
    }
    var column = start
    for index in shown {
      let width = cellWidth(of: labels[index]) + 2
      titles.append(
        Title(index: index, label: labels[index], columns: column..<column + width))
      column += width
    }
    openTitle = titles.first { $0.index == shownIndex }
  }

  private mutating func placeRows(width: Int) {
    switch variant {
    case .pill:
      titleRow = 1
      size = TerminalSize(columns: width, rows: 3)
    case .dock:
      hairlineRow = 0
      titleRow = 1
      size = TerminalSize(columns: width, rows: 2)
    case .strip:
      titleRow = 0
      hairlineRow = 1
      size = TerminalSize(columns: width, rows: 2)
    }
  }
}

// MARK: - Hits

extension MenuBarPlan {
  /// The title whose cells hold `column`, `row`.
  func title(column: Int, row: Int) -> Title? {
    row == titleRow ? titles.first { $0.columns.contains(column) } : nil
  }
}

// MARK: - Cells

extension MenuBarPlan {
  /// The canvas of the plan: the titles, the pointer on that of the menu at `hovered`, and
  /// the hairline or the pill's ring.
  func canvas(
    hovered: Int?, roles: StyleRoles, charset: Charset, looks: KindLooks
  ) -> CellCanvas {
    var canvas = CellCanvas(columns: size.columns, rows: size.rows)
    let border = roles[.border]
    // The bar row covers what lies under it, so a bar over content hides the content.
    if variant == .pill {
      canvas.blank(1..<max(pillWidth - 1, 1), row: titleRow, style: Style())
    } else {
      canvas.blank(0..<size.columns, row: titleRow, style: Style())
    }
    let hairline = GlyphMark.hairline.glyph(in: charset).text
    if let hairlineRow {
      canvas.put(
        String(repeating: hairline, count: size.columns), column: 0, row: hairlineRow,
        style: border)
    }
    if variant == .pill {
      drawPillRing(in: &canvas, style: border, charset: charset)
      if let markColumn {
        canvas.put(markGlyph, column: markColumn, row: titleRow, style: roles[.accent])
      }
    }
    drawTitles(
      in: &canvas, hovered: hovered, roles: roles, charset: charset, looks: looks)
    return canvas
  }

  private func drawPillRing(in canvas: inout CellCanvas, style: Style, charset: Charset) {
    let glyphs = BorderStyle.rounded.glyphs(in: charset)
    let rule = String(repeating: String(glyphs.horizontal), count: max(pillWidth - 2, 0))
    canvas.put(
      String(glyphs.topLeading) + rule + String(glyphs.topTrailing), column: 0, row: 0,
      style: style)
    canvas.put(String(glyphs.vertical), column: 0, row: 1, style: style)
    canvas.put(String(glyphs.vertical), column: pillWidth - 1, row: 1, style: style)
    canvas.put(
      String(glyphs.bottomLeading) + rule + String(glyphs.bottomTrailing), column: 0,
      row: 2, style: style)
  }

  private func drawTitles(
    in canvas: inout CellCanvas, hovered: Int?, roles: StyleRoles, charset: Charset,
    looks: KindLooks
  ) {
    let caps = CapShape.squared.caps(in: charset)
    for title in titles {
      let start = title.columns.lowerBound
      guard title.index == openTitle?.index else {
        guard title.index == hovered else {
          canvas.put(
            " " + title.label + " ", column: start, row: titleRow, style: roles[.primary])
          continue
        }
        canvas.blank(title.columns, row: titleRow, style: roles.hovered(roles[.primary]))
        canvas.put(
          title.label, column: start + 1, row: titleRow,
          style: roles.hovered(roles[.primary], isLabel: true))
        continue
      }
      let fill: Style
      let label: Style
      if variant == .pill || looks.menubarOpenTitle == .faintAccent {
        fill = RoleFill.faint(.accent).style(in: roles)
        label = fill.merging(Style(attributes: .bold))
      } else {
        let surface = roles[.surface]
        fill = surface.background == .default ? Style(attributes: .reverse) : surface
        label = roles[.primary].merging(fill).merging(Style(attributes: .bold))
      }
      let capStyle = fill.chipCaps
      canvas.put(
        capStyle == nil ? " " : caps.leading, column: start, row: titleRow,
        style: capStyle ?? Style())
      canvas.put(title.label, column: start + 1, row: titleRow, style: label)
      canvas.put(
        capStyle == nil ? " " : caps.trailing, column: title.columns.upperBound - 1,
        row: titleRow, style: capStyle ?? Style())
    }
  }
}
