import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A figure that keeps changing, such as a speed in tokens each second (`rate`). Rather than
/// snap to a new value it glides there. The figure is drawn in `primary`, or in the role of
/// the `tone` set on it, right-aligned in a field of four cells, with its unit following in
/// `secondary`.
///
/// Values under 100 keep one decimal place; from 100 they are whole. Rounding goes to the
/// nearest, which makes 99.96 read `100`. A longer number takes the cells it needs. Without
/// a value, or with one that
/// is not finite, it draws a dash, which says that nothing is known, not that nothing
/// arrives.
///
/// A new value is reached from the number shown in 420 ms, fast at first and slow at the
/// end, drawn on the clock's beats of 80 ms, so all rates move together. The first value,
/// a value after none, and every value with motion off show at once. While it glides and is
/// drawn it asks for a tick at each beat; at rest, and on a described surface, for none.
/// The view needs a stable identity to ease: a new one starts at its value.
///
/// With less room it loses the blanks before the number, then the unit, and a number that
/// still does not fit draws as `…`, `~` in ASCII: a cut number is another number. It
/// takes no focus and no input.
@_spi(Kinds) public struct Rate: KindView, StatefulView {
  package static var role: String { "rate" }
  package static var cells: KindCells { .drawn }
  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.number),
      KindProp("unit", \.unit),
    ]
  }

  /// The value the display eases to; one that is not finite counts as none.
  public var value: Double?
  /// The unit written after the value.
  public var unit: String?

  /// The glide to the value, which the node keeps.
  package var viewState: RateGlide?

  public var body: some View {
    let glide = viewState ?? RateGlide(resting: number)
    RateText(glide: glide, unit: unit.flatMap { $0.isEmpty ? nil : $0 })
  }

  /// The value as it is shown and described: `nil` unless it is a finite number.
  private var number: Double? {
    guard let value, value.isFinite else {
      return nil
    }
    return value
  }

  /// A rate easing to `value`, followed by a space and `unit`.
  public init(_ value: Double? = nil, unit: String? = nil) {
    self.value = value
    self.unit = unit
  }

  package func reconcile(
    _ state: inout RateGlide?, isFocused: Bool, in environment: EnvironmentValues
  ) {
    let now = environment.now.wholeMilliseconds
    let beat = now - now % RateGlide.beat
    var glide = state ?? RateGlide(resting: number)
    if number != glide.to {
      // Only a number that follows a number glides, from what is shown of the last one. One
      // written with an exponent does not: the numbers on the way are longer than both ends.
      if let number, let shown = glide.shown(at: now),
        max(abs(number), abs(shown)) < RateGlide.exponent
      {
        glide = RateGlide(from: shown, to: number, start: beat)
      } else {
        glide = RateGlide(resting: number)
      }
    }
    if isStill(in: environment) || now >= glide.end {
      glide = RateGlide(resting: number)
    }
    state = glide
  }

  /// Asks for the body again when a glide from a wider number ends, since the number then
  /// takes fewer cells, which the leaf's own beats, being drawn and not laid out, cannot
  /// change.
  package func tickRequirement(
    state: RateGlide?, in environment: EnvironmentValues
  ) -> TickRequirement {
    guard let state, let to = state.to, state.isMoving(at: environment.now),
      state.widest > RateGlide.text(to).utf8.count
    else {
      return .none
    }
    return TickRequirement.at(.milliseconds(state.end)).decorative(in: environment)
  }

  /// Whether the number goes to its value at once: where nothing moves for looks alone.
  private func isStill(in environment: EnvironmentValues) -> Bool {
    TickRequirement.every(.milliseconds(RateGlide.beat)).decorative(in: environment)
      == .none
  }
}

/// A rate's glide from the number it showed to its value; at rest the two are the same.
/// All times are in milliseconds of the views' clock.
package struct RateGlide: Equatable, Sendable {
  static let beat = 80
  /// The least number written with an exponent, past what an `Int` holds.
  static let exponent = 1e18
  private static let length = 420
  /// The least number without a decimal, in tenths.
  private static let whole = 1_000.0

  /// The number shown when the value arrived, or `nil` when there is none.
  let from: Double?
  /// The value.
  let to: Double?
  /// The beat the value arrived on.
  let start: Int

  /// The beat that shows the value: the first at which the glide's 420 ms have passed.
  var end: Int { start + (Self.length + Self.beat - 1) / Self.beat * Self.beat }

  /// The cells of the widest number the glide shows.
  var widest: Int {
    guard let from, let to else {
      return 1
    }
    // Below zero a number between the two can be longer than both, as `-99.9` is
    // between `-150` and `0.0`.
    let between = min(max(-99.9, min(from, to)), max(from, to))
    return max(
      Self.text(from).utf8.count, Self.text(to).utf8.count, Self.text(between).utf8.count)
  }

  init(resting value: Double?) {
    self.init(from: value, to: value, start: 0)
  }

  init(from: Double?, to: Double?, start: Int) {
    self.from = from
    self.to = to
    self.start = start
  }

  /// `value` as a rate writes it.
  static func text(_ value: Double) -> String {
    let tenths = (value * 10).rounded()
    guard abs(tenths) < whole else {
      let rounded = value.rounded()
      return abs(rounded) < exponent ? "\(Int(rounded))" : "\(rounded)"
    }
    let digits = Int(abs(tenths))
    return "\(tenths < 0 ? "-" : "")\(digits / 10).\(digits % 10)"
  }

  /// Whether a beat after `now` changes the number.
  func isMoving(at now: Duration) -> Bool {
    from != to && now.wholeMilliseconds < end
  }

  /// The number shown at `now`, that of the last beat.
  func shown(at now: Int) -> Double? {
    guard let from, let to else {
      return to
    }
    let elapsed = now - now % Self.beat - start
    guard elapsed < Self.length else {
      return to
    }
    let rest = 1 - Double(max(elapsed, 0)) / Double(Self.length)
    let eased = 1 - rest * rest * rest
    // Written so that two numbers far apart do not overflow their difference.
    return from * (1 - eased) + to * eased
  }
}

// MARK: - Drawing

/// The number of one rate and its unit, drawn again on each beat of a glide.
private struct RateText: Equatable, _TickingLeaf {
  typealias Body = Never

  /// The cells a number takes however short it is, so what stands beside it does not move.
  private static let width = 4

  let glide: RateGlide
  let unit: String?

  /// The cells of the unit and the blank before it.
  private var unitCells: Int {
    unit.map { 1 + $0.reduce(0) { $0 + terminalCellWidth(of: String($1)) } } ?? 0
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let room = proposal.width ?? Int.max
    let widest = glide.widest
    let padded = max(Self.width, widest)
    let unitCells = unitCells
    let columns =
      if room >= padded + unitCells {
        padded + unitCells
      } else if room >= widest + unitCells {
        widest + unitCells
      } else if room >= widest {
        widest
      } else {
        1
      }
    return TerminalSize(columns: columns, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let ascii = environment.charset == .ascii
    let text =
      glide.shown(at: environment.now.wholeMilliseconds).map(RateGlide.text)
      ?? (ascii ? "-" : "–")
    let roles = environment.styleRoles
    let number = roles[environment.commonProps.tone?.role ?? .primary]
    // The unit stays or goes for the whole glide, so it never comes and goes mid-way.
    let unitCells = glide.widest + unitCells <= columns ? unitCells : 0
    // Every number is one cell a character: digits, a sign, a point, or the dash.
    let cells = text.unicodeScalars.count
    let end = min(columns - unitCells, max(Self.width, glide.widest))
    guard cells <= end else {
      region.write(
        environment.charset.truncationMark, at: TerminalPosition(column: 0, row: 0),
        style: number)
      return
    }
    region.write(text, at: TerminalPosition(column: end - cells, row: 0), style: number)
    if unitCells > 0, let unit {
      region.writeWords(
        unit, at: TerminalPosition(column: end + 1, row: 0), style: roles[.secondary])
    }
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    guard glide.isMoving(at: environment.now) else {
      return .none
    }
    return TickRequirement.every(
      .milliseconds(RateGlide.beat), until: .milliseconds(glide.end)
    ).decorative(in: environment)
  }
}
