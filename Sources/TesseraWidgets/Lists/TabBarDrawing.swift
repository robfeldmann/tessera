@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where a tab bar puts its entries, for a width and a charset: the one layout the drawing
/// and the pointer share.
struct TabBarPlan {
  /// A part of an entry's cells.
  struct Part: Equatable {
    enum Kind: Equatable {
      case chevron
      case count
      case gap
      case icon(IconName)
      /// A run of the label, with the look it gives itself.
      case label(TextSpan)
    }

    var kind: Kind
    var text: String

    var isLabel: Bool {
      if case .label = kind {
        return true
      }
      return false
    }

    /// Whether the part is text of the label, not an icon the label holds.
    var isName: Bool {
      if case .label(let run) = kind {
        return run.form != .icon
      }
      return false
    }
  }

  /// An entry as placed: its place in the bar, `nil` for `More`, the cells it takes, a
  /// blank on each side included, and what it draws between the blanks.
  struct Entry {
    var index: Int?
    var columns: Range<Int>
    var parts: [Part]
    var isActive: Bool
    var isMenuOpen: Bool
  }

  private let isFilled: Bool
  private let mark: TabBarMark
  private let chip: TabBarChip
  private(set) var entries: [Entry] = []
  /// The indices of the entries with no cells, in order, which `More` counts, or would if
  /// it had room; empty when every entry shows.
  private(set) var hidden: [Int] = []
  private(set) var size = TerminalSize(columns: 0, rows: 0)

  init(
    _ contents: TabBarContents, state: OwnedMenuState, width proposed: Int?,
    mark: TabBarMark, chip: TabBarChip = .drawn, charset: Charset, wording: Wording
  ) {
    isFilled = contents.isFilled
    self.mark = mark
    self.chip = chip
    let openGroup = contents.menu.openGroup(state)
    let isMoreOpen = openGroup?.isMore == true
    let openID = isMoreOpen ? nil : openGroup?.id
    let parts = contents.entries.map { entry in
      Self.parts(
        of: entry, isOpen: entry.id == openID, charset: charset, wording: wording)
    }
    let widths = parts.map(Self.width(of:))
    let more = wording.tabBar.more
    let fit: OverflowFit
    if let openGroup, isMoreOpen {
      // An open `More` keeps the entries it opened on, so its menu and its keys stay what
      // the person pressed whatever the width does until it closes.
      let indices = contents.entryIndices
      let held = openGroup.rows.compactMap { indices[$0] }
      let isHeld = Set(held)
      fit = OverflowFit(
        shown: contents.entries.indices.filter { !isHeld.contains($0) }, hidden: held)
    } else {
      // The current entry shows, and the one with the open menu while it has cells, so what
      // the menu hangs from is drawn.
      fit = OverflowFit.fitting(
        widths: widths,
        kept: contents.entries.indices.filter { index in
          contents.isActive(contents.entries[index])
            || contents.entries[index].id == openID
        },
        within: proposed
      ) { OverflowItem.width(count: $0, label: more) }
    }
    let first =
      fit.shown.first { contents.isActive(contents.entries[$0]) }
      ?? fit.shown.first { contents.entries[$0].id == openID }
    var shown = fit.shown
    hidden = fit.hidden
    var moreParts: [Part] = []
    var placement: (shown: [(index: Int, width: Int)], more: Int?)
    // An entry with no cells is one more that `More` counts, and a longer count can leave
    // another with none.
    while true {
      moreParts = Self.moreParts(
        count: hidden.count, label: more, isOpen: isMoreOpen, charset: charset)
      placement = Self.placement(
        of: shown, first: first, parts: parts,
        moreWidth: hidden.isEmpty ? 0 : Self.width(of: moreParts),
        within: proposed ?? .max, mark: charset.cutMark)
      let drawn = placement.shown.map(\.index)
      guard drawn.count < shown.count else {
        break
      }
      shown = drawn
      let isDrawn = Set(drawn)
      hidden = contents.entries.indices.filter { !isDrawn.contains($0) }
    }
    var content = 0
    for (index, width) in placement.shown {
      entries.append(
        Entry(
          index: index, columns: content..<content + width,
          parts: Self.cut(parts[index], to: width - 2, mark: charset.cutMark),
          isActive: contents.isActive(contents.entries[index]),
          isMenuOpen: contents.entries[index].id == openID))
      content += width
    }
    if let start = placement.more {
      content = start + Self.width(of: moreParts)
      entries.append(
        Entry(
          index: nil, columns: start..<content, parts: moreParts, isActive: false,
          isMenuOpen: isMoreOpen))
    }
    let width = isFilled ? min(content, proposed ?? content) : proposed ?? content
    size = TerminalSize(columns: width, rows: contents.rows(marked: mark))
  }

  /// The width of each of the entries `shown`, in order, and the column `More` starts at,
  /// `nil` when it does not show.
  ///
  /// When they do not all fit in `available`, `More` takes the last cells, whole, the
  /// entry `first` takes what it needs of the others, and the rest go to the others from
  /// the left. An entry with no room for a cut mark is left out. Where `first` cannot show
  /// a character of its name beside `More`, it is alone, and no narrower than one character
  /// and the mark: past that the frame cuts it.
  private static func placement(
    of shown: [Int], first: Int?, parts: [[Part]], moreWidth: Int, within available: Int,
    mark: String
  ) -> (shown: [(index: Int, width: Int)], more: Int?) {
    let widths = shown.map { (index: $0, width: width(of: parts[$0])) }
    let total = widths.reduce(0) { $0 + $1.width }
    var room = max(available - moreWidth, 0)
    let more = moreWidth > 0 ? min(total, room) : nil
    guard total > room else {
      return (widths, more)
    }
    var firstWidth = 0
    if let first {
      let whole = width(of: parts[first])
      guard room >= leastWidth(of: parts[first], mark: mark) else {
        let least = leastWidthAlone(of: parts[first], mark: mark)
        return ([(first, max(min(whole, available), least))], nil)
      }
      firstWidth = min(whole, room)
      room -= firstWidth
    }
    let placed = widths.compactMap { index, width -> (index: Int, width: Int)? in
      guard index != first else {
        return (index, firstWidth)
      }
      guard room >= 2 + cellWidth(of: mark) else {
        return nil
      }
      let given = min(width, room)
      room -= given
      return (index, given)
    }
    return (placed, more)
  }

  /// The cells an entry of `parts` takes cut to its icon, one character of its name and
  /// `mark`, or to its icon and `mark` when it has no name; whole when that is no wider.
  private static func leastWidth(of parts: [Part], mark: String) -> Int {
    var kept = 0
    for part in parts {
      if part.isName, let character = part.text.first {
        kept += cellWidth(of: String(character))
        return min(width(of: parts), 2 + kept + cellWidth(of: mark))
      }
      kept += cellWidth(of: part.text)
    }
    let icon = parts.first.map { cellWidth(of: $0.text) } ?? 0
    return min(width(of: parts), 2 + icon + cellWidth(of: mark))
  }

  /// The cells an entry of `parts` takes cut to one character and `mark`, or whole when
  /// that is no wider.
  private static func leastWidthAlone(of parts: [Part], mark: String) -> Int {
    let character = parts.lazy.compactMap(\.text.first).first
    let cut = 2 + cellWidth(of: character.map(String.init) ?? "") + cellWidth(of: mark)
    return min(width(of: parts), cut)
  }

  /// The cells an entry takes: a blank, its parts, and a blank.
  private static func width(of parts: [Part]) -> Int {
    2 + parts.reduce(0) { $0 + cellWidth(of: $1.text) }
  }

  private static func parts(
    of entry: TabBarEntry, isOpen: Bool, charset: Charset, wording: Wording
  ) -> [Part] {
    var parts: [Part] = []
    if let icon = entry.icon {
      let glyph = icon.glyph(in: charset)
      if !glyph.isNone {
        parts.append(Part(kind: .icon(icon), text: glyph.text))
        if !glyph.endsInGap {
          parts.append(Part(kind: .gap, text: " "))
        }
      }
    }
    parts += entry.label.runs.drawnAsText(in: charset, wording: wording).map {
      Part(kind: .label($0), text: $0.content)
    }
    if !entry.items.isEmpty {
      parts.append(Part(kind: .gap, text: " "))
      let chevron = OverflowItem.chevron(isOpen: isOpen, charset: charset)
      parts.append(Part(kind: .chevron, text: chevron))
    }
    if let count = entry.count {
      parts.append(Part(kind: .count, text: " " + count.drawnText))
    }
    return parts
  }

  /// The parts of the `More` that holds `count` entries: `label`, the count, and its
  /// chevron.
  private static func moreParts(
    count: Int, label: String, isOpen: Bool, charset: Charset
  ) -> [Part] {
    [
      Part(kind: .label(TextSpan(label)), text: label),
      Part(kind: .count, text: " " + String(count)),
      Part(kind: .gap, text: " "),
      Part(
        kind: .chevron, text: OverflowItem.chevron(isOpen: isOpen, charset: charset)),
    ]
  }

  /// `parts` in `room` cells, ending in `mark` when they do not fit.
  private static func cut(_ parts: [Part], to room: Int, mark: String) -> [Part] {
    guard width(of: parts) - 2 > room else {
      return parts
    }
    var room = room - cellWidth(of: mark)
    var kept: [Part] = []
    for var part in parts {
      let width = cellWidth(of: part.text)
      guard width > room else {
        kept.append(part)
        room -= width
        continue
      }
      guard room >= 0 else {
        return []
      }
      part.text = CellText.cut(part.text, to: room, mark: "") + mark
      return kept + [part]
    }
    return kept
  }
}

// MARK: - Cells

extension TabBarPlan {
  /// The canvas of the plan. `hovered` holds the index of the entry the pointer rests on,
  /// `nil` inside it for `More`.
  func canvas(hovered: Int??, roles: StyleRoles, charset: Charset) -> CellCanvas {
    var canvas = CellCanvas(columns: size.columns, rows: size.rows)
    if size.rows > 1 {
      canvas.put(
        String(
          repeating: GlyphMark.hairline.glyph(in: charset).text, count: size.columns),
        column: 0, row: 1, style: roles[.border])
      if let active = entries.first(where: \.isActive) {
        canvas.put(
          String(
            repeating: BarGlyph.fillSmall.glyph(in: charset).text,
            count: active.columns.count),
          column: active.columns.lowerBound, row: 1, style: roles[.accent])
      }
    }
    for entry in entries {
      let isHovered = hovered.map { $0 == entry.index } ?? false
      switch (isFilled, entry.isActive) {
      case (true, true): drawChip(entry, in: &canvas, roles: roles, charset: charset)
      case (false, true) where mark == .solidChip:
        let fill = RoleFill.solid(.accent).style(in: roles)
        draw(entry, blank: fill, in: &canvas) { _ in fill }
      case (true, false), (false, _):
        drawPlain(entry, isHovered: isHovered, in: &canvas, roles: roles)
      }
    }
    return canvas
  }

  /// The current entry of a filled bar. It keeps its fill under the pointer, as a selected
  /// row does.
  private func drawChip(
    _ entry: Entry, in canvas: inout CellCanvas, roles: StyleRoles, charset: Charset
  ) {
    let fill: Style
    switch chip {
    case .solidAccent:
      fill = RoleFill.solid(.accent).style(in: roles)
    case .neutralRaised:
      fill = roles[.primary].merging(roles[.hover]).merging(Style(attributes: .bold))
    }
    draw(entry, blank: fill, in: &canvas) { _ in fill }
    let caps = CapShape.squared.caps(in: charset)
    let capStyle = fill.chipCaps
    canvas.put(
      capStyle == nil ? " " : caps.leading, column: entry.columns.lowerBound, row: 0,
      style: (capStyle ?? fill).ending(.openingBracket))
    if entry.columns.count > 1 {
      canvas.put(
        capStyle == nil ? " " : caps.trailing, column: entry.columns.upperBound - 1,
        row: 0,
        style: (capStyle ?? fill).ending(.closingBracket))
    }
  }

  /// An entry with no fill of its own: on the well of a filled bar, and on the ground of an
  /// underlined one, where the current entry is bold and the others recede.
  private func drawPlain(
    _ entry: Entry, isHovered: Bool, in canvas: inout CellCanvas, roles: StyleRoles
  ) {
    let ground = isFilled ? roles[.surface] : Style()
    let quiet = roles[isFilled || entry.isActive || isHovered ? .primary : .secondary]
    let label =
      entry.isActive ? quiet.merging(Style(attributes: .bold)) : quiet.merging(ground)
    let blank = isFilled ? label : Style()
    draw(entry, blank: isHovered ? roles.hovered(blank) : blank, in: &canvas) { part in
      let style: Style
      switch part.kind {
      case .icon(let icon): style = roles[icon.defaultRole].merging(ground)
      case .count: style = roles[.secondary].merging(ground)
      case .chevron: style = isFilled ? label : roles[.secondary]
      case .gap: style = blank
      case .label(let run):
        // A run that styles itself, such as a muted number, leaves out the label's weight.
        let own = run.resolvedStyle(in: roles)
        style = own == Style() ? label : quiet.merging(ground).merging(own)
      }
      return isHovered ? roles.hovered(style, isLabel: part.isLabel) : style
    }
  }

  /// The cells of `entry`, its blanks in the style `blank` and its parts in theirs.
  private func draw(
    _ entry: Entry, blank: Style, in canvas: inout CellCanvas,
    style: (Part) -> Style
  ) {
    canvas.blank(entry.columns, row: 0, style: blank)
    var column = entry.columns.lowerBound + 1
    for part in entry.parts {
      canvas.put(part.text, column: column, row: 0, style: style(part))
      column += cellWidth(of: part.text)
    }
  }
}
