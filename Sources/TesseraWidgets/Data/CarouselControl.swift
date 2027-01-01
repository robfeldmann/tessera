@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// The kind `carousel`: what a ``Carousel`` draws and answers, and what it remembers.
package struct CarouselControl<Content: View>: InteractiveKind, StatefulView, StyledView {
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

  /// Which slide is up, counting from 0.
  package var index: Int?
  /// Whether the slides form a circle, the first following the last.
  package var isLooping = false
  /// The height of every slide.
  package var slideHeight: CarouselHeight?

  private var style = CarouselStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look the carousel is sent as.
  package var variant: CarouselVariant? {
    style.variant
  }

  /// Whether `index` is a binding's value, which the slide shown then always is.
  private let isBound: Bool
  private let content: Content
  private var changeAction: ((Int) -> Void)?

  package var viewState = CarouselState()

  /// The carousel as it draws: the slides ``reconcile(_:isFocused:)`` found, and the one
  /// its state shows.
  private var figures: CarouselFigures {
    CarouselFigures(
      variant: variant ?? .peek, names: viewState.names, position: viewState.position,
      isLooping: isLooping, height: CarouselFigures.rows(of: slideHeight),
      isListened: changeAction != nil)
  }

  package var takesFocus: Bool {
    changeAction != nil && viewState.names.count > 1
  }

  package var pointerEvents: PointerInterest {
    changeAction == nil ? [] : [.hover, .presses, .wheel]
  }

  package var body: some View {
    EnvironmentReader { environment in
      let figures = figures
      CarouselTrack(figures: figures) {
        CarouselChrome(figures: figures)
        CarouselSlides(
          content: content, figures: figures,
          hovered: figures.peekSide(ofPart: environment.hoveredPart))
      }
    }
  }

  /// A carousel over the views in `content`, opening at `index`. The user can move away from
  /// there; a new `index` from the program moves the carousel to it.
  package init(
    index: Int? = nil, isBound: Bool = false, @ViewBuilder content: () -> Content
  ) {
    self.init(index: index, isBound: isBound, slides: content())
  }

  /// The control over slides already built, which keeps their identity: passing them through
  /// a view builder again would nest every slide one level deeper.
  package init(index: Int?, isBound: Bool, slides: Content) {
    self.index = index
    self.isBound = isBound
    content = slides
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.carouselStyle
    wording = environment.wording
  }

  /// This carousel wrapping around past either end when `loop` is true; off, the ends
  /// stop.
  package func loop(_ loop: Bool = true) -> Self {
    setting(\.isLooping, loop)
  }

  /// This carousel with every slide `height` rows high. A picture, or a view that draws its
  /// own ring, fills that height; the carousel frames anything else, leaving space around
  /// it, and cuts off what does not fit.
  package func slideHeight(_ height: CarouselHeight) -> Self {
    setting(\.slideHeight, height)
  }

  /// This carousel moving as the user asks, and telling `action` the slide it moved to.
  package func onChange(_ action: @escaping (Int) -> Void) -> Self {
    setting(\.changeAction, action)
  }
}

// MARK: - State

/// What a carousel remembers: its slides, the one shown, and the swipe under way.
package struct CarouselState: Equatable, Sendable {
  /// The `index` the carousel last saw, so that a change of it replaces the user's move.
  var seenIndex: Int?

  /// Whether the user moved the carousel since `index` last changed. Until then the slide
  /// shown follows `index`, also as the slides it names arrive.
  var hasMoved = false

  /// Which slide is up, counting from 0.
  package var position = 0

  /// The name of each slide the content holds, hidden views left out.
  var names: [String?] = []
  /// What tells each slide from the others, in the order of `names`.
  var ids: [ValueKey] = []
  /// The slide at `position`, so that the carousel can follow it.
  var shown: ValueKey?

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

extension CarouselControl {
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
    ) -> [KeyDeclaration] {
      guard let destination else {
        return []
      }
      return RowKeys.declarations(
        code, label: label,
        event: DescribedEvent(name: "change", value: .integer(destination)),
        priority: 540,
        isListed: isListed)
    }
    let last = figures.count - 1
    return [
      move(.left, wording.legend.previous, to: figures.previous),
      move(.right, wording.legend.next, to: figures.following),
      move(.home, "first", to: figures.position > 0 ? 0 : nil, isListed: false),
      move(.end, "last", to: figures.position < last ? last : nil, isListed: false),
    ].flatMap(\.self)
  }

  package func reconcile(_ state: inout CarouselState, isFocused: Bool) {
    let slides = slides(of: content)
    state.names = slides.map(\.name)
    state.ids = slides.map(\.id)
    // Slides that are not there yet lose neither the index nor the place.
    guard !state.names.isEmpty else {
      return
    }
    if state.seenIndex != index {
      state.seenIndex = index
      // An `index` taken away leaves the place where it is.
      state.hasMoved = state.hasMoved && index == nil
    }
    if isBound || !state.hasMoved, let index {
      state.position = index
    } else if let shown = state.shown,
      !state.ids.indices.contains(state.position) || state.ids[state.position] != shown,
      let place = state.ids.firstIndex(of: shown)
    {
      // Without an index the slide is what stays, wherever the others put it.
      state.position = place
    }
    state.position = min(max(state.position, 0), state.names.count - 1)
    state.shown = state.ids[state.position]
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
    return figures.targets(in: size, charset: charset).map {
      figures.part(for: $0, words: wording.carousel)
    }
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
      guard state.names.indices.contains(destination), destination != state.position
      else {
        return .ignored
      }
      state.hasMoved = true
      state.position = destination
      state.shown = state.ids[destination]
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
      state.hasMoved = true
      state.position = destination
      state.shown = state.ids[destination]
      changeAction(destination)
      return .handled
    default:
      return .ignored
    }
  }
}

// MARK: - Slides

/// What a carousel draws round a slide, as the slide reports it from the built tree: any
/// view around it that holds nothing else passes the report on.
enum CarouselSlideEdge: Sendable {
  /// Nothing, for a view that has a ring of its own.
  case own
  /// Nothing: a picture fills its slide. One that peeks in draws as a shaded field.
  case picture
  /// A ring in `border` with a blank column inside it.
  case ring
}

/// The ``CarouselSlideEdge`` of a slide.
enum CarouselSlideEdgeKey: LayoutValueKey {
  static let defaultValue = CarouselSlideEdge.ring
}

/// A kind that has a title to name its slide with.
private protocol _CarouselSlideNaming {
  var slideName: String? { get }
}

extension Button: _CarouselSlideNaming {
  fileprivate var slideName: String? { title }
}

extension Card: _CarouselSlideNaming {
  fileprivate var slideName: String? { title?.labelText }
}

extension Empty: _CarouselSlideNaming {
  fileprivate var slideName: String? { title?.labelText }
}

extension Image: _CarouselSlideNaming {
  fileprivate var slideName: String? { alt }
}

extension Menu: _CarouselSlideNaming {
  fileprivate var slideName: String? { title }
}

extension SearchPanelControl: _CarouselSlideNaming {
  fileprivate var slideName: String? { title?.labelText }
}

/// The name of the slide `view` is: the `help` set on it, else its kind's own title, else a
/// picture's `alt`, looked for through the views around it that hold nothing else. A view
/// of the app's own is not looked into, so only `help` names it.
private func slideName(of view: any View, in environment: EnvironmentValues) -> String? {
  if let help = view.modifierProps.help {
    return help.isEmpty ? nil : help
  }
  if let kind = view.heldKind {
    let name = (kind as? any _CarouselSlideNaming)?.slideName
    return name?.isEmpty == true ? nil : name
  }
  guard let wrapper = view as? any _StructuralView else {
    return nil
  }
  var only: _ViewChild?
  var count = 0
  wrapper._visitChildren(in: environment, environmentOverrides: []) {
    only = $0
    count += 1
  }
  guard count == 1, let only else {
    return nil
  }
  return slideName(of: only.view, in: only.environment)
}

/// The slides `content` holds, in order, a hidden view being no slide: what each is called,
/// and what tells it from the others as they come and go.
private func slides<Content: View>(
  of content: Content
) -> [(name: String?, id: ValueKey)] {
  var slides: [(name: String?, id: ValueKey)] = []
  visitEachChild(of: content, in: EnvironmentValues(), environmentOverrides: []) {
    if $0.view.modifierProps.hidden != true {
      slides.append(
        (slideName(of: $0.view, in: $0.environment), ValueKey(value: $0.slot)))
    }
  }
  return slides
}

/// The place a slide holds among the slides, for the track; `-1` for a hidden view.
private enum CarouselSlideKey: LayoutValueKey {
  static let defaultValue = -1
}

/// The slides of a carousel: each in its frame, marked with its place, and every one but
/// the shown one inert, so only that one takes focus, keys and presses.
private struct CarouselSlides<Content: View>: View, _SlotMarker, _ViewList {
  typealias Body = Never

  var content: Content
  var figures: CarouselFigures
  /// The side whose peek is under the pointer.
  var hovered: CarouselSide?

  var name: String? { nil }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var number = 0
    visitEachChild(
      of: content, in: environment, environmentOverrides: environmentOverrides
    ) { child in
      let isHidden = child.view.modifierProps.hidden == true
      let place = isHidden ? -1 : number
      number += isHidden ? 0 : 1
      var slide = _ViewChild(
        slot: child.slot, view: framed(child.view, at: place),
        environment: child.environment,
        environmentOverrides: child.environmentOverrides)
      // A focused carousel is not a focused slide.
      slide.environment.isFocused = false
      // A slide stands in no row or column of the page around the carousel.
      slide.environment._stackAxis = nil
      slide.environment.isCarouselSlide = true
      slide.environmentOverrides += [
        .keyPath(\EnvironmentValues.isCarouselSlide),
        .keyPath(\EnvironmentValues.isFocused),
        .named("stackAxis"),
      ]
      visit(slide)
    }
  }

  private func framed<Slide: View>(_ slide: Slide, at place: Int) -> any View {
    let isAside = place != figures.position
    let isPeekHovered = hovered != nil && figures.side(of: place) == hovered
    return CarouselSlideFrame(isAside: isAside, isPeekHovered: isPeekHovered) {
      // The ring is under the slide, so that what is in the slide takes the pointer.
      CarouselRing()
      slide.inert(isAside)
      // A slide beside the one shown is in sight only as one that peeks in.
      if isAside {
        CarouselShade()
        Recolor(.disabled)
      }
    }
    .layoutValue(key: CarouselSlideKey.self, value: place)
  }
}

private enum IsCarouselSlideKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether the view is a carousel's slide: a card that is one reports its ring, and
  /// takes the slide's height where no row or column holds it.
  var isCarouselSlide: Bool {
    get { self[IsCarouselSlideKey.self] }
    set { self[IsCarouselSlideKey.self] = newValue }
  }
}

// MARK: - Slide frame

/// One slide in the cells it has: the ring round a view that has none, and what stands in
/// for or covers a slide that peeks in.
///
/// Its subviews are the ring, the slide, and for a slide beside the one shown the shade of
/// a picture and the fading of anything else.
private struct CarouselSlideFrame: Equatable, Layout {
  var isAside: Bool
  var isPeekHovered: Bool

  /// The cells of the slide's content inside `frame`.
  private func interior(of frame: Rect, edge: CarouselSlideEdge) -> Rect {
    guard edge == .ring else {
      return frame
    }
    return Rect(
      column: frame.origin.column + 2, row: frame.origin.row + 1,
      columns: max(frame.size.columns - 4, 0), rows: max(frame.size.rows - 2, 0))
  }

  /// What is offered, else what the slide asks for with its ring.
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    if let width = proposal.width, let height = proposal.height {
      return TerminalSize(columns: width, rows: height)
    }
    guard subviews.count > 1 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let content = subviews[subviews.index(after: subviews.startIndex)]
    let isRinged = content[CarouselSlideEdgeKey.self] == .ring
    let fitted = content.sizeThatFits(
      ProposedSize(
        width: proposal.width.map { max($0 - (isRinged ? 4 : 0), 0) },
        height: proposal.height.map { max($0 - (isRinged ? 2 : 0), 0) }))
    return TerminalSize(
      columns: proposal.width ?? fitted.columns + (isRinged ? 4 : 0),
      rows: proposal.height ?? fitted.rows + (isRinged ? 2 : 0))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count > 1 else {
      return
    }
    let content = subviews[subviews.index(after: subviews.startIndex)]
    let edge = content[CarouselSlideEdgeKey.self]
    let inside = interior(of: bounds, edge: edge)
    let nowhere = Rect(
      column: bounds.origin.column, row: bounds.origin.row, columns: 0, rows: 0)
    // The slide under the pointer shows itself in its own colors.
    let isCovered = isAside && !isPeekHovered
    // The slide has this height whatever its content is, so the content may share it out.
    func offered(columns: Int, rows: Int) -> ProposedSize {
      ProposedSize(
        width: columns, height: rows, givenHeight: GivenHeight(rows: rows, by: .frame),
        base: nil)
    }
    var offer = offered(columns: inside.size.columns, rows: inside.size.rows)
    // Content larger than the ring is offered what it needs and cut off, as in a scroll
    // view. A card or a picture fits its own edge to what it is offered.
    if edge == .ring {
      let needed = content.sizeThatFits(offer)
      offer = offered(
        columns: max(inside.size.columns, needed.columns),
        rows: max(inside.size.rows, needed.rows))
    }
    content.place(
      at: inside.origin, proposal: offer,
      clip: isCovered && edge == .picture ? nowhere : inside)

    func cover(_ index: Int, _ isThere: Bool) {
      let rect = isThere ? bounds : nowhere
      subviews[subviews.index(subviews.startIndex, offsetBy: index)].place(
        at: rect.origin,
        proposal: ProposedSize(width: rect.size.columns, height: rect.size.rows))
    }
    cover(0, edge == .ring)
    if subviews.count > 3 {
      cover(2, isCovered && edge == .picture)
      cover(3, isCovered && edge != .picture)
    }
  }
}

/// The ring round a slide that has none of its own.
private struct CarouselRing: Equatable, LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let width = region.bounds.size.columns
    let height = region.bounds.size.rows
    guard width > 1, height > 1 else {
      return
    }
    let glyphs = BorderStyle.rounded.glyphs(in: environment.charset)
    let style = environment.styleRoles[.border]
    let dashes = String(repeating: glyphs.horizontal, count: width - 2)
    region.write(
      "\(glyphs.topLeading)\(dashes)\(glyphs.topTrailing)",
      at: TerminalPosition(column: 0, row: 0), style: style)
    region.write(
      "\(glyphs.bottomLeading)\(dashes)\(glyphs.bottomTrailing)",
      at: TerminalPosition(column: 0, row: height - 1), style: style)
    let side = String(glyphs.vertical)
    for row in 1..<(height - 1) {
      region.write(side, at: TerminalPosition(column: 0, row: row), style: style)
      region.write(side, at: TerminalPosition(column: width - 1, row: row), style: style)
    }
  }
}

/// The field a picture that peeks in draws as.
private struct CarouselShade: Equatable, LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let line = String(
      repeating: environment.charset == .ascii ? "." : "░",
      count: region.bounds.size.columns)
    let style = environment.styleRoles[.border]
    for row in 0..<region.bounds.size.rows {
      region.write(line, at: TerminalPosition(column: 0, row: row), style: style)
    }
  }
}

// MARK: - Figures

/// A side of the slide shown, where another one peeks in.
enum CarouselSide: CaseIterable, Sendable {
  case leading
  case trailing
}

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

  /// The fewest columns at which `peek` shows another slide.
  private static let narrowestPeek = 24
  /// The columns a slide leaves on each side of itself when it stands in the middle: the
  /// blank, and at least two of the peek.
  private static let narrowestSide = 3

  var variant: CarouselVariant
  /// The name of each slide.
  var names: [String?]
  var position: Int
  var isLooping: Bool
  /// The rows of a slide that is offered all it asks for.
  var height: Int
  /// Whether something reads a move, without which nothing moves the carousel.
  var isListened: Bool

  var count: Int { names.count }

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
    names.indices.contains(position) ? names[position] : nil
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

  /// Whether the slides beside the one shown peek in at `columns`.
  func isPeeking(in columns: Int) -> Bool {
    variant == .peek && count > 1 && columns >= Self.narrowestPeek
  }

  /// The slide that peeks in on `side` of the one shown. Two that loop peek as two that
  /// do not, so no slide stands on both sides.
  func peeked(on side: CarouselSide) -> Int? {
    if count == 2, side == (position == 0 ? .leading : .trailing) {
      return nil
    }
    return side == .leading ? previous : following
  }

  /// The side `slide` peeks in on, `nil` for one that does not.
  func side(of slide: Int) -> CarouselSide? {
    CarouselSide.allCases.first { peeked(on: $0) == slide }
  }

  /// The side of the peek that is part `part` of the carousel. The peeks are its first
  /// parts, from the leading one.
  func peekSide(ofPart part: Int?) -> CarouselSide? {
    guard isListened, let part else {
      return nil
    }
    let sides = CarouselSide.allCases.filter { peeked(on: $0) != nil }
    return sides.indices.contains(part) ? sides[part] : nil
  }

  /// The columns of a slide in a carousel `columns` wide: the same for every slide, so a
  /// move resizes nothing.
  func slideColumns(in columns: Int) -> Int {
    switch variant {
    case .arrows:
      count > 1 ? max(columns - 4, 0) : columns
    case .peek:
      isPeeking(in: columns)
        ? min((columns * 84 + 50) / 100, columns - Self.narrowestSide * 2) : columns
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
      let columns = max((widest * 100 - 50 + 83) / 84, widest + Self.narrowestSide * 2)
      return columns < Self.narrowestPeek ? widest : columns
    case .strip:
      return widest
    }
  }

  /// The column the slide shown starts at. Where slides peek in, it stands against the
  /// left with nothing before it, against the right with nothing after it, and otherwise
  /// in the middle.
  private func shownColumn(in columns: Int) -> Int {
    guard isPeeking(in: columns) else {
      return variant == .arrows && count > 1 ? 2 : 0
    }
    guard peeked(on: .leading) != nil else {
      return 0
    }
    let rest = columns - slideColumns(in: columns)
    return peeked(on: .trailing) == nil ? rest : rest / 2
  }

  /// The cells of `slide`, which may reach past either side of the carousel, `nil` for
  /// one that is not on the page.
  func frame(of slide: Int, columns: Int, rows: Int) -> Rect? {
    let width = slideColumns(in: columns)
    var column = shownColumn(in: columns)
    if slide != position {
      guard isPeeking(in: columns), let side = side(of: slide) else {
        return nil
      }
      // A blank column stands between two slides.
      column += side == .leading ? -(width + 1) : width + 1
    }
    return Rect(column: column, row: 0, columns: width, rows: rows)
  }

  /// The cells in sight of the slide that peeks in on `side`.
  private func peekRect(on side: CarouselSide, columns: Int, rows: Int) -> Rect? {
    guard isPeeking(in: columns), let slide = peeked(on: side) else {
      return nil
    }
    return frame(of: slide, columns: columns, rows: rows)?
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
    let name = isNumbered ? nil : names[slide]?.withoutPrivateUse(in: charset)
    return name ?? String(slide + 1)
  }

  /// The tiles a strip `columns` wide shows: every name, else every number, else the
  /// numbers around the slide shown.
  func tiles(in columns: Int, charset: Charset) -> Tiles {
    func fit(_ space: Int, _ width: Int) -> Int {
      max((space + 1) / (width + 1), 1)
    }
    var longest = 0
    for slide in names.indices {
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

  /// What a press moves the carousel with, in a carousel of `size`: the peeking slides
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
        for slide in names.indices {
          targets.append(
            Target(
              kind: .dot(slide),
              rect: Rect(column: start + slide * 2, row: rows, columns: 2, rows: 1),
              destination: slide == position ? nil : slide))
        }
      }
    case .peek:
      for side in CarouselSide.allCases {
        if let slide = peeked(on: side),
          let rect = peekRect(on: side, columns: columns, rows: rows), !rect.isEmpty
        {
          targets.append(Target(kind: .peek(slide), rect: rect, destination: slide))
        }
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
  func part(for target: Target, words: Wording.Carousel) -> DescribedPart {
    func named(_ role: String, _ slide: Int) -> DescribedPart {
      DescribedPart(
        role: role, label: words.slide(slide + 1, names[slide]), rect: target.rect,
        props: ["current": .bool(slide == position)])
    }
    func arrow(_ label: String) -> DescribedPart {
      DescribedPart(
        role: "slideArrow", label: label, rect: target.rect,
        props: ["disabled": .bool(target.destination == nil)])
    }
    return switch target.kind {
    case .dot(let slide): named("slideDot", slide)
    case .next: arrow(words.next)
    case .peek(let slide): named("slidePeek", slide)
    case .previous: arrow(words.previous)
    case .tile(let slide): named("slideTile", slide)
    }
  }
}

// MARK: - Track

/// Lays out a carousel: its chrome over all of it and the slides where the figures put
/// them, the ones not on the page clipped away.
private struct CarouselTrack: Equatable, Layout {
  var figures: CarouselFigures

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard !figures.names.isEmpty else {
      return TerminalSize(columns: proposal.width ?? 0, rows: 0)
    }
    let total = figures.height + figures.rowsUnder
    let rows = proposal.height.map { min(total, $0) } ?? total
    if let width = proposal.width {
      return TerminalSize(columns: width, rows: rows)
    }
    var widest = 0
    for subview in subviews.dropFirst() where subview[CarouselSlideKey.self] >= 0 {
      let fitted = subview.sizeThatFits(
        ProposedSize(width: nil, height: figures.slideRows(in: rows)))
      widest = max(widest, fitted.columns)
    }
    return TerminalSize(columns: figures.columns(showing: widest), rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let chrome = subviews.first else {
      return
    }
    let columns = bounds.size.columns
    let rows = figures.slideRows(in: bounds.size.rows)
    let origin = bounds.origin
    let nowhere = Rect(column: origin.column, row: origin.row, columns: 0, rows: 0)
    chrome.place(
      at: origin, proposal: ProposedSize(width: columns, height: bounds.size.rows))

    for subview in subviews.dropFirst() {
      let slide = subview[CarouselSlideKey.self]
      let onPage =
        figures.names.indices.contains(slide)
        ? figures.frame(of: slide, columns: columns, rows: rows) : nil
      // A slide off the page is offered what the one shown has, so it stays as it was
      // left.
      let frame =
        onPage
        ?? Rect(column: 0, row: 0, columns: figures.slideColumns(in: columns), rows: rows)
      let placed = Rect(
        column: origin.column + frame.origin.column, row: origin.row + frame.origin.row,
        columns: frame.size.columns, rows: frame.size.rows)
      subview.place(
        at: placed.origin,
        proposal: ProposedSize(width: placed.size.columns, height: placed.size.rows),
        clip: onPage == nil ? nowhere : placed.intersection(bounds) ?? nowhere)
    }
  }
}

// MARK: - Chrome

/// What a carousel draws of its own beside its slides: the row under them, or the arrows
/// beside them.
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
    guard !figures.names.isEmpty, size.columns > 0, size.rows > 0 else {
      return
    }
    let rows = figures.slideRows(in: size.rows)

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
      // A count cut short would be another number.
      if countColumns <= columns {
        drawCount(
          at: TerminalPosition(column: (columns - countColumns) / 2, row: row),
          in: &region, environment: environment)
      }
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
      // Under 12 columns, or where it does not fit, the count goes, and the name before
      // the arrows do.
      let end = columns - 5
      if columns >= 12, countColumns <= end {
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
