import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The panes of a ``Split``, the dividers between them, and the lines around them.
///
/// Its children are the panes, then the dividers between them, then the edges, which are
/// drawn over the panes in that order. The views the content holds are a pane each, as are
/// the elements of a list among them; a hidden view is none.
struct SplitPanes<Content: View>: View, _LayoutView, _LayoutValueProvider,
  _PaneStackView
{
  typealias Body = Never

  let variant: SplitVariant
  let axis: Axis
  let minimum: SplitMinimum?
  let height: Extent?
  let activeHandle: Int?
  /// Whether the panes' content is flush with their edges.
  let isInset: Bool
  let props: CommonProps
  let context: KindStackContext?
  let notes: SplitNotes
  let sizes: () -> [Double]
  /// Tells the program the shares as a divider moves; `nil` keeps them in ``notes``.
  let writes: (([Double]) -> Void)?
  /// Tells the program the shares once a divider stands elsewhere.
  let changed: (([Double]) -> Void)?
  let content: Content

  private var layout: SplitLayout {
    SplitLayout(
      hasRing: variant == .hairline, axis: axis, minimum: minimum, height: height,
      fillsHeight: fillsHeight)
  }

  /// Whether the split takes the height it is offered: as a pane, where it grows in a
  /// column, and where a row stretches it.
  private var fillsHeight: Bool {
    switch context {
    case .column: (props.grow ?? 0) > 0
    case .pane, .row(stretches: true): true
    case .row, nil: false
    }
  }

  /// A height that is a fraction, which a column offers its own height for.
  private var fractions: KindFrameFractions {
    var fractions = KindFrameFractions()
    fractions.height = KindFrameFractions.Axis(least: nil, greatest: height)
    return fractions
  }

  func _hasSameLayout(as other: any View) -> Bool {
    // The shares are not compared: what they were last laid out from is the notes' own.
    guard let other = other as? Self else {
      return false
    }
    return layout == other.layout && notes.follows(sizes())
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    switch key {
    case ObjectIdentifier(SplitPaneFillKey.self):
      variant == .hairline ? SplitPaneFill.joined(notes) : nil
    case ObjectIdentifier(KindFrameFractions.self): fractions
    case ObjectIdentifier(TakesRowsKey.self): true
    case ObjectIdentifier(ScrollsRowsKey.self): height == nil ? true : nil
    default: nil
    }
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return variant == other.variant && (height == nil) == (other.height == nil)
      && fractions == other.fractions
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var panes: [(index: Int, child: _ViewChild)] = []
    var count = 0
    visitEachChild(
      of: content, in: environment, environmentOverrides: environmentOverrides
    ) { child in
      if child.view.modifierProps.hidden != true {
        panes.append((count, child))
      }
      count += 1
    }
    let places = panes.map { SplitPanePlace(index: $0.index, count: count) }
    var environment = environment
    environment._stackAxis = axis
    let overrides: [EnvironmentOverride] = [
      .keyPath(\EnvironmentValues.kindStackContext), .named("stackAxis"),
    ]
    for (index, (_, pane)) in panes.enumerated() {
      var inPane = pane.environment
      inPane._stackAxis = axis
      inPane.kindStackContext = .pane
      visit(
        _ViewChild(
          slot: pane.slot, view: framed(pane.view, at: index, in: places),
          environment: inPane,
          environmentOverrides: pane.environmentOverrides + overrides))
    }
    for (leading, trailing) in zip(places, places.dropFirst()) {
      let pair = (leading.index, trailing.index)
      visit(
        _ViewChild(
          slot: .explicit(
            AnyHashable(
              _SplitViewDividerID(axis: axis, leading: pair.0, trailing: pair.1))),
          view: divider(between: pair, in: places),
          environment: environment,
          environmentOverrides: environmentOverrides + [.named("stackAxis")]))
    }
    visit(
      _ViewChild(
        slot: .explicit(AnyHashable(SplitEdgesID())),
        view: SplitEdges(hasRing: variant == .hairline, notes: notes),
        environment: environment,
        environmentOverrides: environmentOverrides + [.named("stackAxis")]))
  }

  private func framed(
    _ content: any View, at index: Int, in places: [SplitPanePlace]
  ) -> any View {
    func open<Pane: View>(_ content: Pane) -> any View {
      SplitPane(
        isCard: variant != .hairline, isInset: isInset, index: index,
        isLast: index == places.count - 1, place: places[index], minimum: minimum,
        notes: notes, content: content)
    }
    return open(content)
  }

  private func divider(
    between pair: (leading: Int, trailing: Int), in places: [SplitPanePlace]
  ) -> _SplitViewDivider {
    let (notes, sizes, writes, changed) = (notes, sizes, writes, changed)
    let panes: Binding<[SplitViewPane]> =
      writes == nil && changed == nil
      ? .constant(notes.panes)
      : Binding(
        get: { notes.panes },
        set: { notes.move(to: $0.map(\.sizing.ideal), writes: writes) })
    var divider = _SplitViewDivider(
      axis: axis, leading: pair.leading, trailing: pair.trailing, panes: panes)
    divider.variant = variant
    divider.isActive = activeHandle == pair.leading
    divider.settled = changed.map { changed in
      {
        notes.adopt(sizes(), places: places)
        changed(notes.change)
      }
    }
    return divider
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let subviews = Subviews(subviews)
    notes.adopt(sizes(), places: subviews.places)
    return layout.sizeThatFits(proposal, subviews: subviews, notes: notes)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    let subviews = Subviews(subviews)
    notes.adopt(sizes(), places: subviews.places)
    layout.place(in: bounds, subviews: subviews, notes: notes)
  }
}

private struct SplitEdgesID: Hashable {}

/// Where a pane of a split stands among the split's children, the hidden ones counted.
struct SplitPanePlace: Equatable {
  let index: Int
  /// How many children the split has.
  let count: Int
}

/// The layout value that says which of its split's children a pane is.
private enum SplitPanePlaceKey: LayoutValueKey {
  static var defaultValue: SplitPanePlace? { nil }
}

extension Subviews {
  /// The places of a split's panes, the first of its subviews.
  fileprivate var places: [SplitPanePlace] {
    prefix(count / 2).compactMap { $0[SplitPanePlaceKey.self] }
  }
}

/// How a ``Split`` shares its cells among `n` panes, given `2n` subviews: the panes, the
/// dividers between them, and the edges.
private struct SplitLayout: Equatable {
  /// The most cells a minimum asks for: past any screen, and few enough to add up and to
  /// lay a pane out in.
  private static let widestFloor = Int(UInt16.max)

  /// The rows of a stacked split that is given no height.
  private static let stackedRows = 12

  /// Whether one ring stands around all the panes, rather than one around each.
  let hasRing: Bool
  let axis: Axis
  let minimum: SplitMinimum?
  let height: Extent?
  let fillsHeight: Bool

  /// The cells of the ring along either axis.
  private var ring: Int { hasRing ? 2 : 0 }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews, notes: SplitNotes)
    -> TerminalSize
  {
    let count = subviews.count / 2
    guard count > 0 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let panes = subviews.prefix(count)
    let columns =
      proposal.width.map { max($0, 0) } ?? ring
      + panes.map { $0.sizeThatFits(.unspecified).columns }
      .reduce(axis == .horizontal ? count - 1 : 0) {
        axis == .horizontal ? $0 + $1 : max($0, $1)
      }
    let rows = rows(
      offered: proposal.height, columns: columns, subviews: subviews, notes: notes)
    return TerminalSize(columns: columns, rows: rows)
  }

  private func rows(
    offered: Int?, columns: Int, subviews: Subviews, notes: SplitNotes
  ) -> Int {
    let offered = offered.map { max($0, 0) }
    if fillsHeight, let offered {
      return offered
    }
    let rows: Int
    if let height = height?.cells(of: offered) {
      rows = height
    } else if axis == .vertical {
      rows = Self.stackedRows
    } else {
      let panes = subviews.prefix(subviews.count / 2)
      let cells = notes.cells(
        of: room(in: columns, count: panes.count),
        floors: floors(of: subviews.places, in: columns))
      rows =
        zip(panes, cells).map { pane, cells in
          pane.sizeThatFits(ProposedSize(width: cells, height: nil)).rows
        }.reduce(0, max) + ring
    }
    return min(rows, offered ?? rows)
  }

  func place(in bounds: Rect, subviews: Subviews, notes: SplitNotes) {
    let count = subviews.count / 2
    guard count > 0 else {
      return
    }
    let isUpright = axis == .horizontal
    let inset = ring / 2
    let inside = Rect(
      column: bounds.origin.column + inset, row: bounds.origin.row + inset,
      columns: max(bounds.size.columns - ring, 0), rows: max(bounds.size.rows - ring, 0))
    let main = isUpright ? bounds.size.columns : bounds.size.rows
    let insideMain = isUpright ? inside.size.columns : inside.size.rows
    let floors = floors(of: subviews.places, in: main)
    let cells = notes.cells(of: room(in: main, count: count), floors: floors)

    /// The cells of `inside` from `start`, `length` of them or as many as are left.
    func part(from start: Int, length: Int) -> Rect {
      let start = min(start, insideMain)
      let length = min(length, insideMain - start)
      return isUpright
        ? Rect(
          column: inside.origin.column + start, row: inside.origin.row, columns: length,
          rows: inside.size.rows)
        : Rect(
          column: inside.origin.column, row: inside.origin.row + start,
          columns: inside.size.columns, rows: length)
    }

    var starts: [Int] = []
    var start = 0
    for cells in cells {
      starts.append(start)
      start += cells + 1
    }
    let parts = zip(starts, cells).map { part(from: $0, length: $1) }
    notes.place(
      cells: cells,
      cuts: zip(cells, parts).map {
        $0 - (isUpright ? $1.size.columns : $1.size.rows)
      },
      isUpright: isUpright)

    for index in 0..<count {
      let shown = parts[index]
      // A card is cut as it stands; the ring stands around what is in sight.
      let offered =
        hasRing
        ? shown.size
        : TerminalSize(
          columns: isUpright ? cells[index] : shown.size.columns,
          rows: isUpright ? shown.size.rows : cells[index])
      subviews[index].place(
        at: shown.origin,
        proposal: ProposedSize(width: offered.columns, height: offered.rows), clip: shown)
    }

    let items = zip(cells, floors).flatMap { cells, floor -> [_FlexResolverItem] in
      [.range(minimum: floor, ideal: cells, maximum: nil, priority: 0), .fixed(1)]
    }.dropLast()
    let total = cells.reduce(0, +)
    for index in 0..<(count - 1) {
      let divider = subviews[count + index]
      divider[_SplitDividerGeometryKey.self]?.adopt(
        available: total + count - 1, items: Array(items), pair: index,
        leading: cells[index], trailing: cells[index + 1], total: total)
      let line = part(from: starts[index + 1] - 1, length: 1)
      divider.place(
        at: line.origin,
        proposal: ProposedSize(width: line.size.columns, height: line.size.rows),
        clip: line)
    }
    subviews[2 * count - 1].place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows),
      clip: bounds)
  }

  /// The cells `count` panes share of `length` cells along the split.
  private func room(in length: Int, count: Int) -> Int {
    max(length - ring - (count - 1), 0)
  }

  /// The least cells of the pane at each of `places`: its minimum, and never less than a
  /// cell, or a card's ring and a cell inside it.
  private func floors(of places: [SplitPanePlace], in length: Int) -> [Int] {
    let room = room(in: length, count: places.count)
    return places.map(\.index).map { index in
      let least: Extent? =
        switch minimum {
        case .each(let minimums): index < minimums.count ? minimums[index] : nil
        case .every(let minimum): minimum
        case nil: nil
        }
      return min(max(least?.cells(of: room) ?? 0, hasRing ? 1 : 3), Self.widestFloor)
    }
  }
}

// MARK: - A pane

/// How the content of a split's pane stands in it.
enum SplitPaneFill: Equatable {
  /// Beside the pane's edges, as rows whose selection runs from edge to edge do.
  case flush
  /// Over the lines around the pane, which a split without a ring of its own joins.
  case joined(SplitNotes)
  /// A blank column from the edges at either side.
  case padded
}

/// The layout value that says how a view stands in the pane it is.
enum SplitPaneFillKey: LayoutValueKey {
  static var defaultValue: SplitPaneFill { .padded }
}

/// One pane of a ``Split``: a card, or the cells between the lines around it. It scrolls
/// content taller than itself.
///
/// The thumb of a scroll view in a card is on the card's ring. In a pane without one it is
/// on the ring around the split where that is the pane's right edge, and in the blank
/// column before the divider in any other, which content that is flush with the pane's
/// edges leaves free while it overflows.
private struct SplitPane<Content: View>: View, _FocusRingHost, _LayoutView, _PaneView,
  _ScrollEdgeHost, _LayoutValueProvider
{
  typealias Body = Never

  let isCard: Bool
  let isInset: Bool
  /// Which of the panes in sight it is.
  let index: Int
  /// Whether it is the last of them, which ends where the split does.
  let isLast: Bool
  let place: SplitPanePlace
  let minimum: SplitMinimum?
  let notes: SplitNotes
  let content: Content
  var edgeRide: (() -> _ScrollEdgeRide?)?

  var isCollapsed: Bool { false }

  var takesFocusWithinTint: Bool { true }

  func edgeInset(columns: Int, surfaceColumns: Int) -> Int {
    1
  }

  // The ring around the split stands past the pane's last column, not on it.
  func ringColumn(columns: Int) -> Int? {
    notes.meetsRing(isLast: isLast) ? columns : nil
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(SplitPanePlaceKey.self) ? place : nil
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    (other as? Self)?.place == place
  }

  func _hasSameLayout(as other: any View) -> Bool {
    other is Self
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    func add(_ index: Int, _ view: any View) {
      visit(
        _ViewChild(
          slot: .index(index), view: view, environment: environment,
          environmentOverrides: environmentOverrides))
    }
    // The pane holds its content in the same views in every look, so the content keeps its
    // state and its focus as the look changes.
    add(0, Box { rows(in: environment) }.unpadded().frameless(!isCard))
    if !isCard {
      add(1, SplitPaneMark(isLast: isLast, notes: notes, ride: edgeRide))
    }
  }

  private func rows(in environment: EnvironmentValues) -> some View {
    ScrollViewport(
      pane: ScrollPane(
        fades: false, sticks: false, noun: nil, mostRows: nil, fillsOffer: true)
    ) {
      SplitPaneColumn(
        isCard: isCard, isInset: isInset, index: index, isLast: isLast, minimum: minimum,
        notes: notes
      ) {
        Slot(content)
      }
      .environment(
        \.askedScrollIndicatorPlacement, environment.askedScrollIndicatorPlacement)
    }
    .environment(\.askedScrollIndicatorPlacement, .border)
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let content = Subviews(subviews)[0].sizeThatFits(proposal)
    return TerminalSize(
      columns: proposal.width ?? content.columns, rows: proposal.height ?? content.rows)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    for subview in Subviews(subviews) {
      subview.place(
        at: bounds.origin,
        proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows),
        clip: bounds)
    }
  }
}

/// The content of a pane as its scroll view holds it: a blank column in from either side,
/// and as tall as it is, or as the pane where it shares out or scrolls its own rows.
private struct SplitPaneColumn: Equatable, Layout {
  let isCard: Bool
  let isInset: Bool
  let index: Int
  let isLast: Bool
  /// What decides, with the room, whether the pane is cut at the split's edge.
  let minimum: SplitMinimum?
  let notes: SplitNotes

  /// The columns between the pane's edge and its content.
  private func inset(of content: Subviews.Element) -> Int {
    switch content[SplitPaneFillKey.self] {
    case .flush: 0
    case .joined: isCard ? 1 : -1
    case .padded: isInset ? 0 : 1
    }
  }

  /// The proposal for `content` in a pane that is offered `proposal`, or that its content
  /// takes where it is offered none.
  private func offer(_ proposal: ProposedSize, to content: Subviews.Element)
    -> ProposedSize
  {
    let inset = inset(of: content)
    if case .joined(let inner) = content[SplitPaneFillKey.self] {
      inner.place = isCard ? nil : SplitNotes.Place(split: notes, isLast: isLast)
    }
    let cut = notes.isUpright && index < notes.cuts.count ? notes.cuts[index] : 0
    let takesRows =
      content[TakesRowsKey.self] || content[ScrollsRowsKey.self]
      || content[KindFlex.self].grow > 0
    var offer = ProposedSize(
      width: proposal.width.map { max($0 + cut - 2 * inset, 0) },
      height: takesRows ? proposal.height.map { $0 - 2 * min(inset, 0) } : nil)
    if let width = offer.width, width > 1,
      needsColumn(for: content, offered: offer, in: proposal.height)
    {
      offer.width = width - 1
    }
    return offer
  }

  /// Whether the thumb of the pane has no cell but the last column of `content`, which has
  /// more rows than the pane's `rows` or scrolls them itself.
  private func needsColumn(
    for content: Subviews.Element, offered offer: ProposedSize, in rows: Int?
  ) -> Bool {
    guard isInset, !isCard, content[SplitPaneFillKey.self] == .padded,
      !notes.meetsRing(isLast: isLast)
    else {
      return false
    }
    return content[ScrollsRowsKey.self]
      || rows.map { content.sizeThatFits(offer).rows > $0 } ?? false
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let content = subviews.first else {
      return TerminalSize(columns: proposal.width ?? 0, rows: 0)
    }
    let inset = inset(of: content)
    let size = content.sizeThatFits(offer(proposal, to: content))
    return TerminalSize(
      columns: proposal.width ?? size.columns + 2 * inset,
      rows: size.rows + 2 * min(inset, 0))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let content = subviews.first else {
      return
    }
    let inset = inset(of: content)
    let origin = TerminalPosition(
      column: bounds.origin.column + inset, row: bounds.origin.row + min(inset, 0))
    content.place(
      at: origin, proposal: offer(proposal, to: content),
      clip: Rect(
        column: origin.column, row: origin.row,
        columns: max(bounds.size.columns - 2 * inset, 0),
        rows: bounds.size.rows - 2 * min(inset, 0)))
  }
}

// MARK: - Lines

/// The thumb of the scroll view in a pane without a ring, drawn in the pane's last column,
/// or handed to the ring where that is the pane's right edge.
private struct SplitPaneMark: _BlankLeafView, _LineLeaf {
  typealias Body = Never

  let isLast: Bool
  let notes: SplitNotes
  let ride: (() -> _ScrollEdgeRide?)?

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine? {
    guard notes.meetsRing(isLast: isLast), let ride = ride?() else {
      return nil
    }
    return _DrawnLine(
      cells: cells, isUpright: true, ink: .rest, joins: false,
      thumb: _DrawnLine.Thumb(ride: ride, top: origin.row))
  }

  func render(
    in region: inout RenderRegion, environment: EnvironmentValues,
    at origin: TerminalPosition, around: _LinesAround
  ) {
    guard !notes.meetsRing(isLast: isLast), let ride = ride?() else {
      return
    }
    let size = region.bounds.size
    ride.rider.drawEdge(
      in: &region, column: size.columns - 1, track: ride.rows.clamped(to: 0..<size.rows),
      environment: environment, riderEnvironment: ride.environment)
  }
}

/// The lines around the panes of a split, drawn after the dividers: the ring with its
/// joints, the thumb of the scroll view that ends at it, and the tips of the dividers, which
/// stand on the ring or on the cards' top edges.
private struct SplitEdges: _BlankLeafView, _LineLeaf {
  typealias Body = Never

  let hasRing: Bool
  let notes: SplitNotes

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine? {
    nil
  }

  func render(
    in region: inout RenderRegion, environment: EnvironmentValues,
    at origin: TerminalPosition, around: _LinesAround
  ) {
    let size = region.bounds.size
    let pen = SplitLinePen(environment: environment, origin: origin, around: around)
    guard hasRing else {
      pen.drawTips(in: &region, row: 0, columns: 0..<size.columns, gap: 1) {
        !$0.joins && $0.cells.origin.row == origin.row
      }
      return
    }
    // A split in the pane of another draws its lines into that one's ring.
    guard notes.place == nil, size.columns >= 2, size.rows >= 2 else {
      return
    }
    drawRing(in: &region, size: size, with: pen, environment: environment)
    pen.drawTips(in: &region, row: 0, columns: 1..<(size.columns - 1), gap: 0) {
      $0.joins && $0.cells.origin.row == origin.row + 1
    }
    let right = origin.column + size.columns - 1
    for line in around.lines {
      guard let thumb = line.thumb,
        line.cells.origin.column + line.cells.size.columns == right
      else {
        continue
      }
      let top = thumb.top - origin.row
      let rows = (thumb.ride.rows.lowerBound + top)..<(thumb.ride.rows.upperBound + top)
      thumb.ride.rider.drawEdge(
        in: &region, column: size.columns - 1,
        track: rows.clamped(to: 1..<(size.rows - 1)), environment: environment,
        riderEnvironment: thumb.ride.environment)
    }
  }

  private func drawRing(
    in region: inout RenderRegion, size: TerminalSize, with pen: SplitLinePen,
    environment: EnvironmentValues
  ) {
    let (right, bottom) = (size.columns - 1, size.rows - 1)
    for row in [0, bottom] {
      pen.draw(
        in: &region, from: TerminalPosition(column: 1, row: row), length: right - 1,
        isUpright: false, ink: .rest)
    }
    for column in [0, right] {
      pen.draw(
        in: &region, from: TerminalPosition(column: column, row: 1), length: bottom - 1,
        isUpright: true, ink: .rest)
    }
    let corners = [(0, 0, "╭"), (right, 0, "╮"), (0, bottom, "╰"), (right, bottom, "╯")]
    for (column, row, glyph) in corners {
      let cell = TerminalPosition(column: column, row: row)
      region.write(
        environment.charset == .ascii ? "+" : glyph, at: cell,
        style: pen.style(pen.ink(.rest, at: cell)))
    }
  }
}
