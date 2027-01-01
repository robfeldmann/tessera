@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// How a ``Pagination`` marks the current page of a page strip.
@_spi(Looks) public enum PaginationCurrentLook: KindLook {
  /// A solid accent fill between caps, the look of a selected segment, as the design page
  /// draws.
  case solid
  /// The accent tint, quieter beside a table's selection.
  case tint
}

/// The kind `pager`: what a ``Pagination`` draws and answers.
package struct PaginationControl: InteractiveKind, StatefulView, StyledView {
  package static var role: String { "pager" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("page", \.page),
      KindProp("pages", \.pages),
      KindProp("total", \.total),
      KindProp("size", \.size),
      KindProp("loading", \.isLoading),
      KindProp("label", \.label),
    ]
  }

  /// Whether the pagination asks for the next page of a list and never for a page by number.
  package var isMore = false
  /// The current page, counted from 1.
  package var page: Int?
  /// The number of pages.
  package var pages: Int?
  /// The number of items in all.
  package var total: Int?
  /// The number of items a page.
  package var size: Int?
  /// Whether the next page is on its way.
  package var isLoading = false
  /// What the items are called: the word after a range, and after the count a chip asks for.
  package var label: String?

  private var style = PaginationStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look the pagination is sent as: `more` in every style when it asks for that.
  package var variant: PaginationVariant? {
    isMore ? .more : style.variant
  }

  private var changeAction: ((Int) -> Void)?
  private var moreAction: (() -> Void)?

  package var figures: PaginationFigures {
    PaginationFigures(
      variant: variant ?? .range, page: page, pages: pages, total: total, size: size,
      label: label, isLoading: isLoading, words: wording.pagination)
  }

  /// Whether the program hears what the pagination has to ask: the next page of its chip,
  /// or a page by number. Without that it takes no focus, key or press.
  private var isListened: Bool {
    figures.variant == .more ? moreAction != nil : changeAction != nil
  }

  package var pointerEvents: PointerInterest {
    isListened ? [.hover, .presses] : []
  }

  /// Whether the pagination has focus. One with nothing left to press stays a stop while
  /// it does, so loading the last items does not move the reader elsewhere.
  package var viewState = false

  package var takesFocus: Bool { isListened && (figures.hasPress || viewState) }

  package var keyBindings: [KeyDeclaration] {
    let figures = figures
    guard isListened, figures.hasPress else {
      return []
    }
    let legend = wording.legend
    func key(
      _ code: KeyCode, _ event: DescribedEvent, _ label: String, isListed: Bool = true
    ) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(code), label: label, event: event, priority: 545, isListed: isListed)
    }
    guard figures.variant != .more else {
      let more = DescribedEvent(name: "action", value: .string("more"))
      return [
        key(.enter, more, legend.moreItems),
        key(.character(" "), more, legend.moreItems, isListed: false),
      ]
    }
    // A key with nowhere to go is left out, so the legend lists only a turn it can make.
    var keys: [KeyDeclaration] = []
    if figures.canGoBack {
      keys += RowKeys.declarations(
        .left, label: legend.page, event: figures.change(to: figures.current - 1),
        priority: 545)
    }
    if figures.canGoForward {
      keys += RowKeys.declarations(
        .right, label: legend.page, event: figures.change(to: figures.current + 1),
        priority: 545)
    }
    if figures.current != 1, figures.accepts(page: 1) {
      keys += RowKeys.declarations(
        .home, label: legend.page, event: figures.change(to: 1), priority: 545,
        isListed: false)
    }
    if let last = figures.pageCount, figures.current != last, figures.accepts(page: last)
    {
      keys += RowKeys.declarations(
        .end, label: legend.page, event: figures.change(to: last), priority: 545,
        isListed: false)
    }
    return keys
  }

  package var body: some View {
    PaginationLeaf(figures: figures)
  }

  /// A pagination at `page` of `pages` over `total` items, `size` a page, its items called
  /// `label`.
  package init(
    page: Int? = nil,
    pages: Int? = nil,
    total: Int? = nil,
    size: Int? = nil,
    label: String? = nil
  ) {
    self.page = page
    self.pages = pages
    self.total = total.map { max($0, 0) }
    self.size = size.flatMap { $0 > 0 ? $0 : nil }
    self.label = label
  }

  /// This pagination at the foot of a long list when `more` is true: a chip that asks for the
  /// next page, which ``onMore(_:)`` hears. It never asks for a page by number, so it
  /// draws the same in every ``PaginationStyle``.
  package func more(_ more: Bool = true) -> Self {
    setting(\.isMore, more)
  }

  package func reconcile(_ state: inout Bool, isFocused: Bool) {
    state = isFocused
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.paginationStyle
    wording = environment.wording
  }

  /// This pagination showing that the next page is on its way, when `loading` is true.
  package func loading(_ loading: Bool = true) -> Self {
    setting(\.isLoading, loading)
  }

  /// This pagination calling `action` with the number of the page a click asks to see.
  package func onChange(_ action: @escaping (Int) -> Void) -> Self {
    var pagination = self
    pagination.changeAction = action
    return pagination
  }

  /// This pagination doing `action` when a click on its chip asks for the next page.
  package func onMore(_ action: @escaping () -> Void) -> Self {
    var pagination = self
    pagination.moreAction = action
    return pagination
  }
}

extension PaginationControl {
  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    figures.parts(within: size.columns, charset: charset)
  }

  /// The index, among the pagination's parts, of the arrow, page or chip under the pointer that
  /// a click acts on.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let columns = pointer.size.columns
    guard isListened, figures.click(at: pointer.position, within: columns) != nil else {
      return nil
    }
    return figures.parts(within: columns, charset: pointer.charset)
      .firstIndex { $0.rect.contains(pointer.position) }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard pointer.kind == .press(.left) else {
      return nil
    }
    return figures.click(
      at: pointer.position, within: pointer.size.columns)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    if event.action?.name == "more" {
      guard figures.variant == .more, figures.hasPress, !isLoading, let moreAction else {
        return .ignored
      }
      moreAction()
      return .handled
    }
    switch (event.name, event.value) {
    case ("change", .integer(let page)?):
      // A key at a bound asks for the page shown, or one past it: it goes on.
      guard let changeAction, figures.accepts(page: page), page != figures.current else {
        return .ignored
      }
      changeAction(page)
      return .handled
    default:
      return .ignored
    }
  }
}

// MARK: - Figures

/// What a pagination says, worked out from the numbers it holds: the range, the slots of a strip,
/// the line of a more row, and where a click lands.
package struct PaginationFigures: Equatable {
  /// A slot of a page strip.
  package enum Slot: Equatable {
    /// The page with this number.
    case page(Int)
    /// The pages left out.
    case gap
  }

  /// The text of a more row.
  package enum MoreRow: Equatable {
    /// The chip that asks for the next page: its words, and what is left after it.
    case chip(words: String, left: String?)
    /// What is left to say once every item is shown.
    case done(String)
  }

  /// The marks that stand inside a count: those between its digits, and that of a range.
  private static let countMarks: Set<Character> = [
    "'", ",", "-", ".", "–", "’", "\u{A0}", "\u{202F}",
  ]

  package var variant: PaginationVariant
  package var page: Int?
  package var pages: Int?
  package var total: Int?
  package var size: Int?
  package var label: String?
  package var isLoading: Bool
  package var words: Wording.Pagination

  /// The pages in all: the number given, or the total over the page size.
  package var pageCount: Int? {
    if let pages {
      return max(pages, 0)
    }
    guard let total, let size else {
      return nil
    }
    return total / size + (total.isMultiple(of: size) ? 0 : 1)
  }

  /// The current page, the first when none is given. A number outside the pages is read as
  /// the nearest of them, so a list that lost its last pages says it is at its last.
  package var current: Int {
    min(max(page ?? 1, 1), max(pageCount ?? .max, 1))
  }

  /// Whether a page comes before the current one.
  package var canGoBack: Bool {
    current > 1 && pageCount != 0
  }

  /// Whether a page comes after the current one; with no count, one may.
  package var canGoForward: Bool {
    current < pageCount ?? .max
  }

  /// The width of a slot: the widest page number and a blank cell on each side.
  package var slotWidth: Int {
    String(max(pageCount ?? current, current)).count + 2
  }

  /// The slots of a strip: every page for seven or fewer, else seven slots.
  package var slots: [Slot] {
    let count = max(pageCount ?? current, 0)
    guard count > 7 else {
      return (0..<count).map { .page($0 + 1) }
    }
    let at = min(max(current, 1), count)
    if at <= 4 {
      return (1...5).map { .page($0) } + [.gap, .page(count)]
    }
    if at >= count - 3 {
      return [.page(1), .gap] + ((count - 4)...count).map { .page($0) }
    }
    return [.page(1), .gap, .page(at - 1), .page(at), .page(at + 1), .gap, .page(count)]
  }

  /// The column of the arrow after the slots.
  package var forwardArrowColumn: Int {
    2 + slots.count * slotWidth + 1
  }

  /// The pages that remain after the current one, when the pagination counts pages.
  private var pagesLeft: Int? {
    pageCount.map { $0 - current }
  }

  /// The items that remain after those the pages so far hold.
  private var itemsLeft: Int? {
    guard let total, let size else {
      return nil
    }
    return total - items(through: current, of: size)
  }

  /// Whether a more row has every item or page shown, so it asks for no more.
  private var isAllShown: Bool {
    (total == nil ? pagesLeft : itemsLeft).map { $0 <= 0 } == true
  }

  /// Whether a loading pagination has a place for its spinner: a range always does, a page strip
  /// while it has a page, and a more row while it has its chip.
  package var drawsSpinner: Bool {
    guard isLoading else {
      return false
    }
    switch variant {
    case .range: return true
    case .pages: return pageCount != 0
    case .more: return !isAllShown
    }
  }

  /// Whether there is anything to press: a page to turn to, or the chip of a more row.
  package var hasPress: Bool {
    switch variant {
    case .range, .pages: canGoBack || canGoForward
    case .more: !isAllShown
    }
  }

  /// The first column of the more row's line and the columns of its chip, in a row `columns`
  /// wide, given the cells the chip and what follows it take.
  package static func moreColumns(
    chip: Int, rest: Int, within columns: Int
  ) -> (start: Int, chipEnd: Int) {
    let start = max((columns - chip - rest) / 2, 0)
    return (start, start + chip)
  }

  /// Whether `page` is a page the pagination can ask for.
  package func accepts(page: Int) -> Bool {
    page >= 1 && page <= (pageCount ?? .max)
  }

  // MARK: Range

  /// The items the first `page` pages hold, which stops at `Int.max` rather than
  /// overflowing.
  private func items(through page: Int, of size: Int) -> Int {
    let (items, overflows) = page.multipliedReportingOverflow(by: size)
    return overflows ? .max : items
  }

  /// What a range row says, as `charset` spells it.
  package func rangeText(in charset: Charset) -> String {
    guard let total, let size else {
      return charset.spelled(
        pageCount.map { words.pageOf(current, $0) } ?? words.page(current))
    }
    guard total > 0 else {
      return charset.spelled(words.range(0, 0, 0, label))
    }
    let before = items(through: current - 1, of: size)
    return charset.spelled(
      words.range(
        before < total ? before + 1 : total,
        min(items(through: current, of: size), total),
        total, label))
  }

  /// The words of a range row, each with whether it is a count: digits, and the marks between
  /// them, that stand apart from letters and are not in the program's name for the items.
  package func rangeRuns(in charset: Charset) -> [(text: String, isCount: Bool)] {
    let text = rangeText(in: charset)
    let noun = label.flatMap {
      $0.isEmpty ? nil : text.firstRange(of: charset.spelled($0))
    }
    var runs: [(text: String, isCount: Bool)] = []
    var start = text.startIndex
    var index = start
    while index < text.endIndex {
      if index == noun?.lowerBound {
        index = noun?.upperBound ?? index
        continue
      }
      guard text[index].isNumber || text[index].isLetter else {
        text.formIndex(after: &index)
        continue
      }
      // To the end of the word or the count: a mark goes on with it between two digits.
      let first = index
      var end = index
      var isCount = true
      while index < text.endIndex, index != noun?.lowerBound {
        let character = text[index]
        guard
          character.isNumber || character.isLetter
            || isCount && Self.countMarks.contains(character)
        else {
          break
        }
        text.formIndex(after: &index)
        if character.isLetter {
          isCount = false
        }
        if character.isNumber || character.isLetter {
          end = index
        }
      }
      index = end
      if isCount {
        if start < first {
          runs.append((String(text[start..<first]), false))
        }
        runs.append((String(text[first..<end]), true))
        start = end
      }
    }
    if start < text.endIndex {
      runs.append((String(text[start...]), false))
    }
    return runs
  }

  /// The columns of the two arrows of a range row `columns` wide.
  package func rangeArrows(within columns: Int) -> (back: Int, forward: Int) {
    (columns - 3, columns - 1)
  }

  // MARK: More row

  /// What the more row says.
  package func moreRow() -> MoreRow {
    if isAllShown {
      return .done(
        total.map { words.allShown($0, label) } ?? words.allPagesShown(pageCount ?? 0))
    }
    if let itemsLeft, let size {
      return .chip(
        words: words.showMore(min(size, itemsLeft), label),
        left: words.itemsLeft(itemsLeft))
    }
    return .chip(
      words: words.showMore(size, label), left: pagesLeft.map { words.pagesLeft($0) })
  }

  // MARK: Pointer

  /// The event a press at `position` in a pagination `columns` wide asks for, or `nil`.
  package func click(at position: TerminalPosition, within columns: Int)
    -> DescribedEvent?
  {
    switch variant {
    case .range:
      guard position.row == 0 else {
        return nil
      }
      let arrows = rangeArrows(within: columns)
      if position.column == arrows.back {
        return canGoBack ? change(to: current - 1) : nil
      }
      if position.column == arrows.forward {
        return canGoForward ? change(to: current + 1) : nil
      }
      return nil
    case .pages:
      guard position.row == 0 else {
        return nil
      }
      if position.column == 0 {
        return canGoBack ? change(to: current - 1) : nil
      }
      if position.column == forwardArrowColumn {
        return canGoForward ? change(to: current + 1) : nil
      }
      let index = (position.column - 2) / slotWidth
      guard position.column >= 2, index < slots.count,
        case .page(let number) = slots[index],
        number != current
      else {
        return nil
      }
      return change(to: number)
    case .more:
      guard position.row == 1, !isLoading,
        case .chip(let words, let left) = moreRow()
      else {
        return nil
      }
      let chip = cellWidth(of: words) + 4
      let rest = left.map { cellWidth(of: $0) + 3 } ?? 0
      let span = Self.moreColumns(chip: chip, rest: rest, within: columns)
      guard (span.start..<span.chipEnd).contains(position.column) else {
        return nil
      }
      return DescribedEvent(name: "action", value: .string("more"))
    }
  }

  /// The arrows, the page slots, and the more chip of a pagination `columns` wide, where a press
  /// on each lands.
  package func parts(within columns: Int, charset: Charset) -> [DescribedPart] {
    func arrow(_ label: String, column: Int, isEnabled: Bool) -> DescribedPart {
      DescribedPart(
        role: "pagerArrow", label: label,
        rect: Rect(column: column, row: 0, columns: 1, rows: 1),
        props: ["disabled": .bool(!isEnabled)])
    }
    switch variant {
    case .range:
      let arrows = rangeArrows(within: columns)
      return [
        arrow(words.previous, column: arrows.back, isEnabled: canGoBack),
        arrow(words.next, column: arrows.forward, isEnabled: canGoForward),
      ]
    case .pages:
      var parts = [arrow(words.previous, column: 0, isEnabled: canGoBack)]
      for (index, slot) in slots.enumerated() {
        guard case .page(let number) = slot else {
          continue
        }
        parts.append(
          DescribedPart(
            role: "pageSlot", label: String(number),
            rect: Rect(
              column: 2 + index * slotWidth, row: 0, columns: slotWidth, rows: 1),
            props: ["current": .bool(number == current)]))
      }
      parts.append(arrow(words.next, column: forwardArrowColumn, isEnabled: canGoForward))
      return parts
    case .more:
      guard case .chip(let ask, let left) = moreRow() else {
        return []
      }
      let label = isLoading ? charset.spelled(words.loading) : ask
      let chip = cellWidth(of: label) + 4
      let rest = left.map { cellWidth(of: $0) + 3 } ?? 0
      let span = Self.moreColumns(chip: chip, rest: rest, within: columns)
      return [
        DescribedPart(
          role: "moreChip", label: label,
          rect: Rect(
            column: span.start, row: 1, columns: span.chipEnd - span.start, rows: 1),
          props: ["disabled": .bool(isLoading)])
      ]
    }
  }

  /// The event that asks for `page`.
  func change(to page: Int) -> DescribedEvent {
    DescribedEvent(name: "change", value: .integer(page))
  }
}

// MARK: - The leaf

/// The row or rows drawn by ``Pagination``.
private struct PaginationLeaf: Equatable, _TickingLeaf {
  var figures: PaginationFigures

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    switch figures.variant {
    case .range:
      let natural =
        cellWidth(of: figures.rangeText(in: environment.charset)) + 4
      return TerminalSize(columns: proposal.width ?? natural, rows: 1)
    case .pages:
      let natural = figures.forwardArrowColumn + 1
      return TerminalSize(columns: min(natural, proposal.width ?? natural), rows: 1)
    case .more:
      return TerminalSize(columns: proposal.width ?? 40, rows: 2)
    }
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    // The columns of the part under the pointer, which may have gone since it was found.
    var hovered: Range<Int>?
    if let part = environment.hoveredPart {
      let parts = figures.parts(
        within: region.bounds.size.columns, charset: environment.charset)
      if parts.indices.contains(part) {
        let rect = parts[part].rect
        hovered = rect.columnRange
      }
    }
    switch figures.variant {
    case .range: drawRange(in: &region, hovered: hovered, environment: environment)
    case .pages: drawPages(in: &region, hovered: hovered, environment: environment)
    case .more: drawMore(in: &region, hovered: hovered, environment: environment)
    }
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    figures.drawsSpinner
      ? SpinnerFrames.braille.tickRequirement(in: environment) : .none
  }

  /// The frame a loading pagination's spinner draws now.
  private func spinner(in environment: EnvironmentValues) -> String {
    SpinnerFrames.braille.currentFrame(in: environment).text
  }

  private func arrow(
    _ glyph: String, isOn: Bool, at column: Int, isFocused: Bool = false,
    hovered: Range<Int>?, roles: StyleRoles, in region: inout RenderRegion
  ) {
    let style =
      isOn ? isFocused ? roles.solid(.focus) : roles[.primary] : roles[.disabled]
    region.write(
      glyph, at: TerminalPosition(column: column, row: 0),
      style: isOn && hovered?.lowerBound == column
        ? roles.hovered(style, isLabel: true) : style)
  }

  private func drawRange(
    in region: inout RenderRegion, hovered: Range<Int>?, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let columns = region.bounds.size.columns
    let count = roles[.primary].merging(Style(attributes: .bold))
    // With focus and nothing to press, the words take the fill the arrows would.
    let held = environment.isFocused && !figures.hasPress ? roles.solid(.focus) : nil
    var column = 0
    for run in figures.rangeRuns(in: charset) {
      region.write(
        run.text, at: TerminalPosition(column: column, row: 0),
        style: held ?? (run.isCount ? count : roles[.secondary]))
      column += cellWidth(of: run.text)
    }
    if figures.isLoading {
      region.write(
        spinner(in: environment), at: TerminalPosition(column: column + 1, row: 0),
        style: roles[.accent])
    }
    let arrows = figures.rangeArrows(within: columns)
    let glyphs = charset == .ascii ? ("<", ">") : ("‹", "›")
    arrow(
      glyphs.0, isOn: figures.canGoBack, at: arrows.back,
      isFocused: environment.isFocused, hovered: hovered, roles: roles, in: &region)
    arrow(
      glyphs.1, isOn: figures.canGoForward, at: arrows.forward,
      isFocused: environment.isFocused, hovered: hovered, roles: roles, in: &region)
  }

  private func drawPages(
    in region: inout RenderRegion, hovered: Range<Int>?, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let caps = CapShape.squared.caps(in: charset)
    let isTint = environment.kindLooks.pagerCurrent == .tint
    let isFocused = environment.isFocused
    let fill = isTint ? RoleFill.faint(.accent) : RoleFill.solid(.accent)
    let solid = isFocused ? roles.solid(.focus) : fill.style(in: roles)
    var quiet = solid
    quiet.attributes.remove(.bold)
    let capStyle = caps.inFill ? solid.chipCaps : roles[isFocused ? .focus : .accent]
    // Without colour the focus chip and the accent chip are both reverse video.
    let currentStyle =
      isFocused ? solid.merging(Style(underlineStyle: .single)) : solid
    let width = figures.slotWidth
    let digits = width - 2
    let glyphs = charset == .ascii ? ("<", ">") : ("‹", "›")
    arrow(
      glyphs.0, isOn: figures.canGoBack, at: 0, hovered: hovered, roles: roles,
      in: &region)
    arrow(
      glyphs.1, isOn: figures.canGoForward, at: figures.forwardArrowColumn,
      hovered: hovered, roles: roles, in: &region)
    for (index, slot) in figures.slots.enumerated() {
      let start = 2 + index * width
      switch slot {
      case .gap:
        region.write(
          charset == .ascii ? "~" : "…",
          at: TerminalPosition(column: start + digits, row: 0), style: roles[.secondary])
      case .page(let number):
        let text = String(number)
        let column = start + 1 + digits - text.count
        guard number == figures.current else {
          let isHovered = hovered?.lowerBound == start
          if isHovered {
            region.write(
              String(repeating: " ", count: width),
              at: TerminalPosition(column: start, row: 0), style: roles.hovered(Style()))
          }
          region.write(
            text, at: TerminalPosition(column: column, row: 0),
            style: isHovered
              ? roles.hovered(roles[.secondary], isLabel: true) : roles[.secondary])
          continue
        }
        region.write(
          String(repeating: " ", count: width),
          at: TerminalPosition(column: start, row: 0), style: solid)
        region.write(
          capText(caps.leading, style: capStyle).content,
          at: TerminalPosition(column: start, row: 0),
          style: capStyle?.ending(.openingBracket) ?? solid)
        region.write(
          capText(caps.trailing, style: capStyle).content,
          at: TerminalPosition(column: start + width - 1, row: 0),
          style: capStyle?.ending(.closingBracket) ?? solid)
        if figures.isLoading {
          region.write(
            spinner(in: environment),
            at: TerminalPosition(column: start + digits, row: 0), style: quiet)
        } else {
          region.write(
            text, at: TerminalPosition(column: column, row: 0), style: currentStyle)
        }
      }
    }
  }

  private func drawMore(
    in region: inout RenderRegion, hovered: Range<Int>?, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let columns = region.bounds.size.columns
    region.write(
      String(repeating: charset == .ascii ? "-" : "─", count: columns),
      at: TerminalPosition(column: 0, row: 0), style: roles[.border])
    switch figures.moreRow() {
    case .done(let line):
      // With focus the note takes the focus chip's fill and caps.
      let caps = CapShape.squared.caps(in: charset)
      let isFocused = environment.isFocused
      let fill = roles.solid(.focus)
      let capStyle = caps.inFill ? fill.chipCaps : (fill.chipCaps ?? fill)
      let leading = isFocused ? capText(caps.leading, style: capStyle).content : ""
      let trailing = isFocused ? capText(caps.trailing, style: capStyle).content : ""
      var column = max(
        (columns - cellWidth(of: leading + line + trailing)) / 2, 0)
      func put(_ text: String, _ style: Style) {
        region.write(text, at: TerminalPosition(column: column, row: 1), style: style)
        column += cellWidth(of: text)
      }
      put(leading, capStyle ?? fill)
      put(line, isFocused ? fill : roles[.secondary])
      put(trailing, capStyle ?? fill)
    case .chip(let ask, let left):
      let caps = CapShape.squared.caps(in: charset)
      let isHovered = hovered != nil && !figures.isLoading
      let isFocused = environment.isFocused
      let rest =
        isFocused ? roles.solid(.focus) : roles[.primary].merging(roles[.surface])
      // The focus chip keeps its fill under the pointer.
      let chip = isHovered && !isFocused ? roles.hovered(rest) : rest
      let wordStyle = isHovered ? roles.hovered(rest, isLabel: true) : rest
      let capStyle = caps.inFill ? chip.chipCaps : (chip.chipCaps ?? chip)
      let separator = charset == .ascii ? "|" : "·"
      let words = figures.isLoading ? charset.spelled(figures.words.loading) : ask
      let glyph =
        figures.isLoading ? spinner(in: environment) : (charset == .ascii ? "v" : "˅")
      let remainder = left.map { " \(separator) \($0)" } ?? ""
      let chipWidth = cellWidth(of: words) + 4
      let span = PaginationFigures.moreColumns(
        chip: chipWidth, rest: cellWidth(of: remainder), within: columns)
      var column = span.start
      func put(_ text: String, _ style: Style) {
        region.write(text, at: TerminalPosition(column: column, row: 1), style: style)
        column += cellWidth(of: text)
      }
      put(capText(caps.leading, style: capStyle).content, capStyle ?? chip)
      put(words, wordStyle)
      put(" ", chip)
      put(
        glyph,
        figures.isLoading && !isFocused
          ? roles[.accent].merging(roles[.surface]) : chip)
      put(capText(caps.trailing, style: capStyle).content, capStyle ?? chip)
      put(remainder, roles[.secondary])
    }
  }
}
