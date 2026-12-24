import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// Slides, one shown at a time: images, or any other view (`carousel`).
///
/// Every slide is ``slideHeight(_:)`` rows tall, 11 without one, so a move never shifts
/// what is under it. A slide stands in a ring, but a picture fills its slide and a card
/// keeps its own. The row under the slides says where the user is, and each
/// ``CarouselVariant`` says it its own way: `peek` shows the near edge of the next slide,
/// faded, over the slide's name, a count and two arrows; `arrows` stands an arrow on each
/// side of the slide, over a dot a slide; `strip` draws a row of named tiles.
///
/// A carousel moves when something reads the move, with ``onChange(_:)``: it then takes
/// focus, ←, →, Home and End move it, as do a press on an arrow, a dot, a tile or the slide
/// that peeks in, and one horizontal swipe moves it one slide. Without the action it shows
/// the slide at its `index` and draws no arrows.
@_spi(Kinds) public struct Carousel<Content: View>: InteractiveKind, StatefulView {
  package static var role: String { "carousel" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("index", \.index),
      KindProp("loop", \.isLooping),
      KindProp("variant", \.variant),
      KindProp("slideHeight", \.slideHeight),
    ]
  }

  /// The slide shown, from 0.
  public var index: Int?
  /// Whether moving past either end wraps around.
  public var isLooping = false
  /// The carousel's look.
  public var variant: CarouselVariant?
  /// The height of every slide.
  public var slideHeight: CarouselHeight?

  private let content: Content
  private var changeAction: ((Int) -> Void)?

  package var viewState = CarouselState()

  /// The carousel as it draws: the slides ``reconcile(_:isFocused:)`` found, and the one
  /// its state shows.
  private var figures: CarouselFigures {
    CarouselFigures(
      variant: variant ?? .peek, slides: viewState.slides, position: viewState.position,
      isLooping: isLooping, height: CarouselFigures.rows(of: slideHeight),
      isListened: changeAction != nil)
  }

  package var takesFocus: Bool {
    changeAction != nil && viewState.slides.count > 1
  }

  package var pointerEvents: PointerInterest {
    changeAction == nil ? [] : [.hover, .presses, .wheel]
  }

  public var body: some View {
    EnvironmentReader { environment in
      let figures = figures
      CarouselTrack(figures: figures, hoveredPart: environment.hoveredPart) {
        CarouselChrome(figures: figures)
        CarouselSlides(content: content, current: figures.position)
        Recolor(.disabled)
      }
    }
  }

  /// A carousel of the slides `content`, showing the one at `index`: the position the
  /// user moved to is replaced when `index` changes.
  public init(index: Int? = nil, @ViewBuilder content: () -> Content) {
    self.index = index
    self.content = content()
  }

  /// This carousel's look.
  public func variant(_ variant: CarouselVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This carousel wrapping around past either end when `loop` is true; off, the ends
  /// stop.
  public func loop(_ loop: Bool = true) -> Self {
    setting(\.isLooping, loop)
  }

  /// This carousel's slides as tall as `height`: a picture covers it, any other slide sits
  /// inside it with a margin and is clipped.
  public func slideHeight(_ height: CarouselHeight) -> Self {
    setting(\.slideHeight, height)
  }

  /// This carousel moving as the user asks, and telling `action` the slide it moved to.
  public func onChange(_ action: @escaping (Int) -> Void) -> Self {
    setting(\.changeAction, action)
  }
}

// MARK: - State

/// What a carousel remembers: its slides, the one shown, and the swipe under way.
package struct CarouselState: Equatable, Sendable {
  /// The `index` the carousel last saw, so that only a change of it moves the carousel.
  var seenIndex: Int?

  /// The slide shown, from 0.
  package var position = 0

  /// The slides the content holds, hidden views left out.
  var slides: [CarouselSlide] = []

  /// The last turn of the wheel that moved the carousel or was swallowed.
  var swipe: CarouselSwipe?
}

/// A turn of the wheel: the way it went, one slide back or on, and when.
struct CarouselSwipe: Equatable, Sendable {
  /// The quiet after which the next turn begins another swipe.
  static let pause = Duration.milliseconds(150)

  var step: Int
  var last: Duration
}

/// One slide, as the carousel around it draws and names it.
struct CarouselSlide: Equatable, Sendable {
  /// What the carousel draws round a slide.
  enum Edge: Equatable, Sendable {
    /// Nothing, for a view that has a ring of its own.
    case own
    /// Nothing: a picture fills its slide. One that peeks in draws as a shaded field.
    case picture
    /// A ring in `border` with a blank column inside it.
    case ring
  }

  var name: String?
  var edge = Edge.ring
}

extension Carousel {
  package var stateDescription: [String: DescriptionValue] {
    ["position": .integer(viewState.position)]
  }

  package var keyBindings: [KeyDeclaration] {
    guard takesFocus else {
      return []
    }
    let figures = figures
    func move(
      _ code: KeyCode, _ label: String, to destination: Int?, isListed: Bool = true
    ) -> KeyDeclaration? {
      destination.map {
        KeyDeclaration(
          KeyPattern(code), label: label,
          event: DescribedEvent(name: "change", value: .integer($0)), priority: 4,
          isListed: isListed)
      }
    }
    let last = figures.count - 1
    return [
      move(.left, "previous", to: figures.previous),
      move(.right, "next", to: figures.following),
      move(.home, "first", to: figures.position > 0 ? 0 : nil, isListed: false),
      move(.end, "last", to: figures.position < last ? last : nil, isListed: false),
    ].compactMap(\.self)
  }

  package func reconcile(_ state: inout CarouselState, isFocused: Bool) {
    state.slides = CarouselSlide.slides(of: content)
    // Slides that are not there yet lose neither the index nor the place.
    guard !state.slides.isEmpty else {
      return
    }
    if state.seenIndex != index {
      state.seenIndex = index
      state.position = index ?? state.position
    }
    state.position = min(max(state.position, 0), state.slides.count - 1)
  }

  package func hoverPart(at pointer: PointerEvent) -> Int? {
    guard changeAction != nil else {
      return nil
    }
    return figures.targets(in: pointer.size, charset: pointer.charset).firstIndex {
      $0.destination != nil && $0.rect.contains(pointer.position)
    }
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    guard changeAction != nil else {
      return []
    }
    let figures = figures
    return figures.targets(in: size, charset: charset).map(figures.part)
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      let target = figures.targets(in: pointer.size, charset: pointer.charset).first {
        $0.destination != nil && $0.rect.contains(pointer.position)
      }
      return target?.destination.map {
        DescribedEvent(name: "change", value: .integer($0))
      }
    case .scroll(.left), .scroll(.right):
      let now = pointer.environment.now.components
      let milliseconds =
        now.seconds * 1_000 + now.attoseconds / 1_000_000_000_000_000
      return DescribedEvent(
        name: "swipe",
        value: .list([
          .integer(pointer.kind == .scroll(.left) ? -1 : 1),
          .integer(Int(milliseconds)),
        ]))
    default:
      return nil
    }
  }

  package func receive(_ event: DescribedEvent, state: inout CarouselState)
    -> EventDisposition
  {
    guard let changeAction else {
      return .ignored
    }
    var figures = figures
    figures.position = state.position
    switch (event.name, event.value) {
    case ("change", .integer(let destination)?):
      guard state.slides.indices.contains(destination), destination != state.position
      else {
        return .ignored
      }
      state.position = destination
      changeAction(destination)
      return .handled
    case ("swipe", .list(let values)?):
      guard values.count == 2, case .integer(let step) = values[0],
        case .integer(let milliseconds) = values[1]
      else {
        return .ignored
      }
      let now = Duration.milliseconds(milliseconds)
      if let swipe = state.swipe, swipe.step == step,
        now - swipe.last < CarouselSwipe.pause
      {
        state.swipe?.last = now
        return .handled
      }
      guard let destination = step < 0 ? figures.previous : figures.following else {
        state.swipe = nil
        return .ignored
      }
      state.swipe = CarouselSwipe(step: step, last: now)
      state.position = destination
      changeAction(destination)
      return .handled
    default:
      return .ignored
    }
  }
}

// MARK: - Slides

/// A kind a carousel asks for the name of its slide and for what to draw round it.
private protocol _CarouselSlideKind {
  var slideEdge: CarouselSlide.Edge { get }
  var slideName: String? { get }
}

extension _CarouselSlideKind {
  var slideEdge: CarouselSlide.Edge { .ring }
}

extension Button: _CarouselSlideKind {
  fileprivate var slideName: String? { title }
}

extension Card: _CarouselSlideKind {
  fileprivate var slideEdge: CarouselSlide.Edge { variant == .bare ? .ring : .own }
  fileprivate var slideName: String? { title?.labelText }
}

extension Empty: _CarouselSlideKind {
  fileprivate var slideName: String? { title?.labelText }
}

extension Image: _CarouselSlideKind {
  fileprivate var slideEdge: CarouselSlide.Edge { .picture }
  fileprivate var slideName: String? { alt }
}

extension Menu: _CarouselSlideKind {
  fileprivate var slideName: String? { title }
}

extension Picker: _CarouselSlideKind {
  fileprivate var slideName: String? { title?.labelText }
}

extension Prefs: _CarouselSlideKind {
  fileprivate var slideName: String? { title }
}

extension Tool: _CarouselSlideKind {
  fileprivate var slideName: String? { title?.labelText }
}

extension Trace: _CarouselSlideKind {
  fileprivate var slideName: String? { title?.labelText }
}

extension CarouselSlide {
  /// The slide `view` is, `nil` for a hidden one, which is no slide.
  ///
  /// Its name is the `help` set on it, else the kind's own title, else a picture's `alt`.
  fileprivate init?(_ view: any View) {
    let props = view.modifierProps
    guard props.hidden != true else {
      return nil
    }
    let kind = view.heldKind as? any _CarouselSlideKind
    self.init(name: props.help ?? kind?.slideName, edge: kind?.slideEdge ?? .ring)
    if name?.isEmpty == true {
      name = nil
    }
  }

  /// The slides `content` holds, in order.
  fileprivate static func slides<Content: View>(of content: Content) -> [Self] {
    var slides: [Self] = []
    visitSlides(of: content, in: EnvironmentValues(), environmentOverrides: []) {
      if let slide = Self($0.view) {
        slides.append(slide)
      }
    }
    return slides
  }
}

/// The place of a slide inside a list among the slides.
private struct CarouselNestedSlot: Hashable {
  var outer: _ViewSlot
  var inner: _ViewSlot
}

/// Visits the views `content` holds, one for each of them that a list among them holds, so
/// that a `ForEach` is as many slides as it has elements.
private func visitSlides<Content: View>(
  of content: Content,
  in environment: EnvironmentValues,
  environmentOverrides: [EnvironmentOverride],
  _ visit: (_ViewChild) -> Void
) {
  func emit(_ child: _ViewChild, slot: _ViewSlot) {
    guard let list = child.view as? any _ViewList else {
      visit(
        _ViewChild(
          slot: slot, view: child.view, environment: child.environment,
          environmentOverrides: child.environmentOverrides))
      return
    }
    list._visitChildren(
      in: child.environment, environmentOverrides: child.environmentOverrides
    ) { inner in
      emit(
        inner, slot: .id(AnyHashable(CarouselNestedSlot(outer: slot, inner: inner.slot))))
    }
  }

  _visitLayoutChildren(
    content, in: environment, environmentOverrides: environmentOverrides
  ) { child in
    emit(child, slot: child.slot)
  }
}

/// The place a slide holds among the slides, for the track; `-1` for a hidden view.
private enum CarouselSlideKey: LayoutValueKey {
  static let defaultValue = -1
}

/// The slides of a carousel: each marked with its place, and every one but the shown one
/// inert, so only that one takes focus, keys and presses.
private struct CarouselSlides<Content: View>: View, _SlotMarker, _ViewList {
  typealias Body = Never

  var content: Content
  var current: Int

  var name: String? { nil }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var number = 0
    visitSlides(of: content, in: environment, environmentOverrides: environmentOverrides)
    { child in
      let isHidden = child.view.modifierProps.hidden == true
      let place = isHidden ? -1 : number
      number += isHidden ? 0 : 1
      var slide = _ViewChild(
        slot: child.slot, view: marked(child.view, at: place),
        environment: child.environment, environmentOverrides: child.environmentOverrides)
      // A focused carousel is not a focused slide.
      slide.environment.isFocused = false
      slide.environmentOverrides.append(.keyPath(\EnvironmentValues.isFocused))
      if (child.view.heldKind as? any _CarouselSlideKind)?.slideEdge == .own {
        slide.environment.fillsSlide = true
        slide.environmentOverrides.append(.keyPath(\EnvironmentValues.fillsSlide))
      }
      visit(slide)
    }
  }

  private func marked<Slide: View>(_ slide: Slide, at place: Int) -> any View {
    slide.inert(place != current).layoutValue(key: CarouselSlideKey.self, value: place)
  }
}

private enum FillsSlideKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether the view is a card that is a carousel's slide, so its ring takes the slide's
  /// height.
  var fillsSlide: Bool {
    get { self[FillsSlideKey.self] }
    set { self[FillsSlideKey.self] = newValue }
  }
}

// MARK: - Figures

/// Where everything in a carousel stands, worked out from its slides, the one shown, and
/// the size it has.
struct CarouselFigures: Equatable {
  /// Something a press moves the carousel with.
  struct Target: Equatable {
    enum Kind: Equatable {
      case dot(Int)
      case next
      case peek(Int)
      case previous
      case tile(Int)
    }

    var kind: Kind
    var rect: Rect
    /// The slide a press shows, `nil` for one that would move nothing.
    var destination: Int?
  }

  /// The tiles of a strip.
  struct Tiles: Equatable {
    /// The slides that have a tile.
    var slides: Range<Int>
    /// The columns of one tile, its two cap cells among them.
    var width: Int
    /// Whether the tiles show numbers in place of names.
    var isNumbered: Bool

    /// The column the tile of `slide` starts at.
    func column(of slide: Int) -> Int {
      (slides.lowerBound > 0 ? 2 : 0) + (slide - slides.lowerBound) * (width + 1)
    }
  }

  /// The fewest columns at which `peek` shows the next slide.
  private static let narrowestPeek = 24

  var variant: CarouselVariant
  var slides: [CarouselSlide]
  var position: Int
  var isLooping: Bool
  /// The rows of a slide that is offered all it asks for.
  var height: Int
  /// Whether something reads a move, without which nothing moves the carousel.
  var isListened: Bool

  var count: Int { slides.count }

  /// The slide before the one shown, `nil` when there is none to go to.
  var previous: Int? {
    guard count > 1 else {
      return nil
    }
    return position > 0 ? position - 1 : isLooping ? count - 1 : nil
  }

  /// The slide after the one shown, `nil` when there is none to go to.
  var following: Int? {
    guard count > 1 else {
      return nil
    }
    return position < count - 1 ? position + 1 : isLooping ? 0 : nil
  }

  /// The name of the slide shown.
  var caption: String? {
    slides.indices.contains(position) ? slides[position].name : nil
  }

  /// The rows under the slides: the one that says where the user is, when there is
  /// somewhere else to be, or a name to show.
  var rowsUnder: Int {
    count > 1 || (count == 1 && variant == .peek && caption != nil) ? 1 : 0
  }

  /// The rows `height` names: its characters are twice as tall as wide, and a line of the
  /// reference is 18 pixels.
  static func rows(of height: CarouselHeight?) -> Int {
    let rows =
      switch height {
      case .characters(let count): (count + 1) / 2
      case .lines(let count): count
      case .pixels(let count): (count + 9) / 18
      case nil: 11
      }
    return max(rows, 3)
  }

  /// The rows of a slide in a carousel `rows` tall: the row under the slides stays.
  func slideRows(in rows: Int) -> Int {
    max(min(height, rows - rowsUnder), 0)
  }

  /// Whether the slide next to the one shown peeks in at `columns`.
  func isPeeking(in columns: Int) -> Bool {
    variant == .peek && count > 1 && columns >= Self.narrowestPeek
  }

  /// The slide that peeks in: the next, or on the last slide the one before.
  func peeked(in columns: Int) -> Int? {
    guard isPeeking(in: columns) else {
      return nil
    }
    return position == count - 1 ? position - 1 : position + 1
  }

  /// The columns of a slide in a carousel `columns` wide.
  func slideColumns(in columns: Int) -> Int {
    switch variant {
    case .arrows:
      count > 1 ? max(columns - 4, 0) : columns
    case .peek:
      isPeeking(in: columns) ? (columns * 84 + 50) / 100 : columns
    case .strip:
      columns
    }
  }

  /// The fewest columns that show a slide `widest` columns wide whole.
  func columns(showing widest: Int) -> Int {
    guard count > 1 else {
      return widest
    }
    switch variant {
    case .arrows:
      return widest + 4
    case .peek:
      let columns = (widest * 100 - 50 + 83) / 84
      return columns < Self.narrowestPeek ? widest : columns
    case .strip:
      return widest
    }
  }

  /// The cells of `slide`, which may reach past either side of the carousel, `nil` for a
  /// slide that is not on the page.
  func frame(of slide: Int, columns: Int, rows: Int) -> Rect? {
    let width = slideColumns(in: columns)
    let isLast = position == count - 1
    let column: Int
    if slide == position {
      if isPeeking(in: columns) {
        column = isLast ? columns - width : 0
      } else {
        column = variant == .arrows && count > 1 ? 2 : 0
      }
    } else if slide == peeked(in: columns) {
      column = isLast ? columns - width * 2 - 2 : width + 2
    } else {
      return nil
    }
    return Rect(column: column, row: 0, columns: width, rows: rows)
  }

  /// The cells of the peeking slide that are in sight.
  func peekRect(columns: Int, rows: Int) -> Rect? {
    peeked(in: columns).flatMap { frame(of: $0, columns: columns, rows: rows) }?
      .intersection(Rect(column: 0, row: 0, columns: columns, rows: rows))
  }

  /// The column of the first dot, `nil` when the dots do not fit and a count stands for
  /// them.
  func dotsColumn(in columns: Int) -> Int? {
    let dots = count * 2 - 1
    return dots <= columns - 4 ? (columns - dots) / 2 : nil
  }

  /// What the tile of `slide` says.
  func tileText(_ slide: Int, isNumbered: Bool, charset: Charset) -> String {
    let name = isNumbered ? nil : slides[slide].name?.withoutPrivateUse(in: charset)
    return name ?? String(slide + 1)
  }

  /// The tiles a strip `columns` wide shows: every name, else every number, else the
  /// numbers around the slide shown.
  func tiles(in columns: Int, charset: Charset) -> Tiles {
    func fit(_ space: Int, _ width: Int) -> Int {
      max((space + 1) / (width + 1), 1)
    }
    var longest = 0
    for slide in slides.indices {
      longest = max(
        longest, cellWidth(of: tileText(slide, isNumbered: false, charset: charset)))
    }
    if count <= fit(columns, longest + 2) {
      return Tiles(slides: 0..<count, width: longest + 2, isNumbered: false)
    }
    let width = String(count).count + 2
    if count <= fit(columns, width) {
      return Tiles(slides: 0..<count, width: width, isNumbered: true)
    }
    // A window has `…` and a blank at each end where more follow.
    var shown = min(fit(columns - 4, width), count)
    var first = min(max(position - shown / 2, 0), count - shown)
    if first == 0 || first == count - shown {
      let wider = min(fit(columns - 2, width), count)
      first = first == 0 ? 0 : count - wider
      shown = wider
    }
    return Tiles(slides: first..<first + shown, width: width, isNumbered: true)
  }

  /// What a press moves the carousel with, in a carousel of `size`: the peeking slide
  /// first, then the arrows, dots or tiles.
  func targets(in size: TerminalSize, charset: Charset) -> [Target] {
    let columns = size.columns
    let rows = slideRows(in: size.rows)
    guard count > 1 else {
      return []
    }
    var targets: [Target] = []
    let under = rows < size.rows
    switch variant {
    case .arrows:
      if rows > 0, columns >= 4 {
        if let previous {
          targets.append(
            Target(
              kind: .previous, rect: Rect(column: 0, row: 0, columns: 2, rows: rows),
              destination: previous))
        }
        if let following {
          targets.append(
            Target(
              kind: .next,
              rect: Rect(column: columns - 2, row: 0, columns: 2, rows: rows),
              destination: following))
        }
      }
      if under, let start = dotsColumn(in: columns) {
        for slide in slides.indices {
          targets.append(
            Target(
              kind: .dot(slide),
              rect: Rect(column: start + slide * 2, row: rows, columns: 2, rows: 1),
              destination: slide == position ? nil : slide))
        }
      }
    case .peek:
      if let peeked = peeked(in: columns),
        let rect = peekRect(columns: columns, rows: rows), !rect.isEmpty
      {
        targets.append(Target(kind: .peek(peeked), rect: rect, destination: peeked))
      }
      if under, columns >= 4 {
        targets.append(
          Target(
            kind: .previous,
            rect: Rect(column: columns - 4, row: rows, columns: 2, rows: 1),
            destination: previous))
        targets.append(
          Target(
            kind: .next, rect: Rect(column: columns - 2, row: rows, columns: 2, rows: 1),
            destination: following))
      }
    case .strip:
      if under {
        let tiles = tiles(in: columns, charset: charset)
        for slide in tiles.slides {
          targets.append(
            Target(
              kind: .tile(slide),
              rect: Rect(
                column: tiles.column(of: slide), row: rows, columns: tiles.width, rows: 1),
              destination: slide == position ? nil : slide))
        }
      }
    }
    return targets
  }

  /// `target` as a tool addresses it.
  func part(for target: Target) -> DescribedPart {
    func named(_ role: String, _ slide: Int) -> DescribedPart {
      let label = slides[slide].name.map { "Slide \(slide + 1), \($0)" }
      return DescribedPart(
        role: role, label: label ?? "Slide \(slide + 1)", rect: target.rect,
        props: ["current": .bool(slide == position)])
    }
    func arrow(_ label: String) -> DescribedPart {
      DescribedPart(
        role: "slideArrow", label: label, rect: target.rect,
        props: ["disabled": .bool(target.destination == nil)])
    }
    return switch target.kind {
    case .dot(let slide): named("slideDot", slide)
    case .next: arrow("next")
    case .peek(let slide): named("slidePeek", slide)
    case .previous: arrow("previous")
    case .tile(let slide): named("slideTile", slide)
    }
  }
}

// MARK: - Track

/// Lays out a carousel: its chrome over all of it, the slides where the figures put them,
/// the ones not on the page clipped away, and the fading over the slide that peeks in.
private struct CarouselTrack: Equatable, Layout {
  var figures: CarouselFigures
  var hoveredPart: Int?

  /// The cells of a slide's content inside the frame `frame` the slide has.
  private func interior(of frame: Rect, edge: CarouselSlide.Edge) -> Rect {
    guard edge == .ring else {
      return frame
    }
    return Rect(
      column: frame.origin.column + 2, row: frame.origin.row + 1,
      columns: max(frame.size.columns - 4, 0), rows: max(frame.size.rows - 2, 0))
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard !figures.slides.isEmpty else {
      return TerminalSize(columns: proposal.width ?? 0, rows: 0)
    }
    let total = figures.height + figures.rowsUnder
    let rows = proposal.height.map { min(total, $0) } ?? total
    if let width = proposal.width {
      return TerminalSize(columns: width, rows: rows)
    }
    var widest = 0
    for subview in subviews.dropFirst().dropLast() {
      let slide = subview[CarouselSlideKey.self]
      guard figures.slides.indices.contains(slide) else {
        continue
      }
      let isRinged = figures.slides[slide].edge == .ring
      let height = max(figures.slideRows(in: rows) - (isRinged ? 2 : 0), 0)
      let fitted = subview.sizeThatFits(ProposedSize(width: nil, height: height))
      widest = max(widest, fitted.columns + (isRinged ? 4 : 0))
    }
    return TerminalSize(columns: figures.columns(showing: widest), rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let chrome = subviews.first, subviews.count > 1 else {
      return
    }
    let columns = bounds.size.columns
    let rows = figures.slideRows(in: bounds.size.rows)
    let origin = bounds.origin
    let nowhere = Rect(column: origin.column, row: origin.row, columns: 0, rows: 0)
    func placed(_ rect: Rect) -> Rect {
      Rect(
        column: origin.column + rect.origin.column, row: origin.row + rect.origin.row,
        columns: rect.size.columns, rows: rect.size.rows)
    }
    chrome.place(
      at: origin, proposal: ProposedSize(width: columns, height: bounds.size.rows))

    let peeked = figures.peeked(in: columns)
    for subview in subviews.dropFirst().dropLast() {
      let slide = subview[CarouselSlideKey.self]
      let edge =
        figures.slides.indices.contains(slide) ? figures.slides[slide].edge : .ring
      let onPage =
        figures.slides.indices.contains(slide)
        ? figures.frame(of: slide, columns: columns, rows: rows) : nil
      // A slide off the page is offered what the one shown has, so it stays as it was
      // left.
      let frame =
        onPage
        ?? Rect(column: 0, row: 0, columns: figures.slideColumns(in: columns), rows: rows)
      let content = placed(interior(of: frame, edge: edge))
      let isDrawn = onPage != nil && !(edge == .picture && slide == peeked)
      var offer = ProposedSize(width: content.size.columns, height: content.size.rows)
      // Content larger than the ring is offered what it needs and cut off, as in a
      // scroll view. A card or a picture fits its own edge to what it is offered.
      if edge == .ring {
        let needed = subview.sizeThatFits(offer)
        offer = ProposedSize(
          width: max(content.size.columns, needed.columns),
          height: max(content.size.rows, needed.rows))
      }
      subview.place(
        at: content.origin, proposal: offer,
        clip: isDrawn ? content.intersection(bounds) ?? nowhere : nowhere)
    }

    // The fading is the last subview: it covers the peeking slide, and nothing while that
    // slide is under the pointer, which shows it in its own colors. A picture draws its
    // own shade.
    var faded = nowhere
    if let peeked, figures.slides[peeked].edge != .picture,
      !(figures.isListened && hoveredPart == 0),
      let rect = figures.peekRect(columns: columns, rows: rows)
    {
      faded = placed(rect)
    }
    subviews[subviews.index(before: subviews.endIndex)].place(
      at: faded.origin,
      proposal: ProposedSize(width: faded.size.columns, height: faded.size.rows))
  }
}

// MARK: - Chrome

/// What a carousel draws of its own: the rings, the shade of a picture that peeks in, and
/// the row under the slides or the arrows beside them.
private struct CarouselChrome: Equatable, LeafView {
  var figures: CarouselFigures

  /// The columns of ``drawCount(at:in:environment:)``.
  private var countColumns: Int {
    String(figures.position + 1).count + String(figures.count).count + 3
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    guard !figures.slides.isEmpty, size.columns > 0, size.rows > 0 else {
      return
    }
    let columns = size.columns
    let rows = figures.slideRows(in: size.rows)
    let peeked = figures.peeked(in: columns)
    for slide in [figures.position, peeked] {
      guard let slide, let frame = figures.frame(of: slide, columns: columns, rows: rows)
      else {
        continue
      }
      switch figures.slides[slide].edge {
      case .own:
        break
      case .picture:
        if slide == peeked {
          shade(frame, in: &region, environment: environment)
        }
      case .ring:
        ring(frame, in: &region, environment: environment)
      }
    }

    // The part under the pointer, which may have gone since it was found.
    var hovered: CarouselFigures.Target.Kind?
    if figures.isListened, let part = environment.hoveredPart {
      let targets = figures.targets(in: size, charset: environment.charset)
      hovered = targets.indices.contains(part) ? targets[part].kind : nil
    }
    let under = rows < size.rows && figures.rowsUnder > 0
    switch figures.variant {
    case .arrows:
      if figures.isListened, rows > 0 {
        drawSideArrows(
          at: rows / 2, hovered: hovered, in: &region, environment: environment)
      }
      if under {
        drawDots(at: rows, hovered: hovered, in: &region, environment: environment)
      }
    case .peek:
      if under {
        drawCaption(at: rows, hovered: hovered, in: &region, environment: environment)
      }
    case .strip:
      if under {
        drawTiles(at: rows, hovered: hovered, in: &region, environment: environment)
      }
    }
  }

  private func ring(
    _ frame: Rect, in region: inout RenderRegion, environment: EnvironmentValues
  ) {
    let width = frame.size.columns
    let height = frame.size.rows
    guard width > 1, height > 1 else {
      return
    }
    let glyphs = BorderStyle.rounded.glyphs(in: environment.charset)
    let style = environment.styleRoles[.border]
    let column = frame.origin.column
    let row = frame.origin.row
    let dashes = String(repeating: glyphs.horizontal, count: width - 2)
    region.write(
      "\(glyphs.topLeading)\(dashes)\(glyphs.topTrailing)",
      at: TerminalPosition(column: column, row: row), style: style)
    region.write(
      "\(glyphs.bottomLeading)\(dashes)\(glyphs.bottomTrailing)",
      at: TerminalPosition(column: column, row: row + height - 1), style: style)
    let side = String(glyphs.vertical)
    for line in (row + 1)..<(row + height - 1) {
      region.write(side, at: TerminalPosition(column: column, row: line), style: style)
      region.write(
        side, at: TerminalPosition(column: column + width - 1, row: line), style: style)
    }
  }

  private func shade(
    _ frame: Rect, in region: inout RenderRegion, environment: EnvironmentValues
  ) {
    let line = String(
      repeating: environment.charset == .ascii ? "." : "░", count: frame.size.columns)
    let style = environment.styleRoles[.border]
    for row in frame.rowRange {
      region.write(
        line, at: TerminalPosition(column: frame.origin.column, row: row), style: style)
    }
  }

  /// The style of the part that says where the user is: `style`, or `focus`, bold and
  /// underlined, while the carousel has focus.
  private func positionStyle(_ style: Style, environment: EnvironmentValues) -> Style {
    guard environment.isFocused else {
      return style
    }
    var focus = environment.styleRoles[.focus]
    focus.attributes.insert(.bold)
    focus.underlineStyle = .single
    return focus
  }

  private func drawSideArrows(
    at row: Int, hovered: CarouselFigures.Target.Kind?, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let roles = environment.styleRoles
    let isASCII = environment.charset == .ascii
    if figures.previous != nil {
      region.write(
        isASCII ? "<" : "‹", at: TerminalPosition(column: 0, row: row),
        style: roles[hovered == .previous ? .accent : .primary])
    }
    if figures.following != nil {
      region.write(
        isASCII ? ">" : "›", at: TerminalPosition(column: columns - 1, row: row),
        style: roles[hovered == .next ? .accent : .primary])
    }
  }

  private func drawDots(
    at row: Int, hovered: CarouselFigures.Target.Kind?, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let roles = environment.styleRoles
    let isASCII = environment.charset == .ascii
    guard let start = figures.dotsColumn(in: columns) else {
      let column = max((columns - countColumns) / 2, 0)
      drawCount(
        at: TerminalPosition(column: column, row: row), in: &region,
        environment: environment)
      return
    }
    for slide in 0..<figures.count {
      let isCurrent = slide == figures.position
      let glyph =
        switch (isCurrent, isASCII) {
        case (true, false): "●"
        case (true, true): "*"
        case (false, false): "○"
        case (false, true): "o"
        }
      let style =
        isCurrent
        ? positionStyle(roles[.accent], environment: environment)
        : roles[hovered == .dot(slide) ? .accent : .secondary]
      region.write(
        glyph, at: TerminalPosition(column: start + slide * 2, row: row), style: style)
    }
  }

  /// Writes the slide shown out of all of them, `2 / 3`: underlined as a whole while the
  /// carousel has focus, and otherwise with nothing on its spaces.
  private func drawCount(
    at start: TerminalPosition, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let shown = String(figures.position + 1)
    let style = positionStyle(
      environment.styleRoles[.secondary], environment: environment)
    guard !environment.isFocused else {
      region.write("\(shown) / \(figures.count)", at: start, style: style)
      return
    }
    region.write(shown, at: start, style: style)
    region.write(
      "/", at: TerminalPosition(column: start.column + shown.count + 1, row: start.row),
      style: style)
    region.write(
      String(figures.count),
      at: TerminalPosition(column: start.column + shown.count + 3, row: start.row),
      style: style)
  }

  private func drawCaption(
    at row: Int, hovered: CarouselFigures.Target.Kind?, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let roles = environment.styleRoles
    let charset = environment.charset
    // The columns the name has, which ends two before whatever follows it.
    var room = columns
    if figures.count > 1 {
      if figures.isListened {
        let arrows = [
          (charset == .ascii ? "<" : "‹", figures.previous, columns - 3, 0),
          (charset == .ascii ? ">" : "›", figures.following, columns - 1, 1),
        ]
        for (glyph, destination, column, side) in arrows {
          let kind: CarouselFigures.Target.Kind = side == 0 ? .previous : .next
          let role: StyleRole =
            destination == nil ? .disabled : hovered == kind ? .accent : .primary
          region.write(
            glyph, at: TerminalPosition(column: column, row: row), style: roles[role])
        }
      }
      // Under 12 columns the count goes, and the name before the arrows do.
      let end = columns - 5
      if columns >= 12 {
        let start = end - countColumns
        drawCount(
          at: TerminalPosition(column: start, row: row), in: &region,
          environment: environment)
        room = start - 2
      } else {
        room = columns - 5
      }
    }
    guard let name = figures.caption, room > 0 else {
      return
    }
    region.write(
      CellText.cut(
        name.withoutPrivateUse(in: charset), to: room,
        mark: charset == .ascii ? "~" : "…"),
      at: TerminalPosition(column: 0, row: row), style: roles[.primary])
  }

  private func drawTiles(
    at row: Int, hovered: CarouselFigures.Target.Kind?, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let roles = environment.styleRoles
    let charset = environment.charset
    let caps = CapShape.squared.caps(in: charset)
    let solid = RoleFill.solid(.accent).style(in: roles)
    var capStyle = caps.inFill ? solid.chipCaps : roles[.accent]
    if environment.isFocused {
      capStyle = roles[.focus].merging(Style(attributes: .bold))
    }
    let tiles = figures.tiles(in: columns, charset: charset)
    let mark = charset == .ascii ? "~" : "…"
    if tiles.slides.lowerBound > 0 {
      region.write(
        mark, at: TerminalPosition(column: 0, row: row), style: roles[.secondary])
    }
    if tiles.slides.upperBound < figures.count {
      region.write(
        mark, at: TerminalPosition(column: columns - 1, row: row),
        style: roles[.secondary])
    }
    for slide in tiles.slides {
      let column = tiles.column(of: slide)
      let text = figures.tileText(slide, isNumbered: tiles.isNumbered, charset: charset)
      guard slide == figures.position else {
        region.write(
          text, at: TerminalPosition(column: column + 1, row: row),
          style: roles[hovered == .tile(slide) ? .accent : .secondary])
        continue
      }
      region.write(
        String(repeating: " ", count: tiles.width),
        at: TerminalPosition(column: column, row: row), style: solid)
      region.write(
        capText(caps.leading, style: capStyle).content,
        at: TerminalPosition(column: column, row: row),
        style: capStyle?.ending(.openingBracket) ?? solid)
      region.write(
        capText(caps.trailing, style: capStyle).content,
        at: TerminalPosition(column: column + tiles.width - 1, row: row),
        style: capStyle?.ending(.closingBracket) ?? solid)
      region.write(text, at: TerminalPosition(column: column + 1, row: row), style: solid)
    }
  }
}
