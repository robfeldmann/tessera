import TesseraCore
import TesseraLayout

/// How full something is: a level in a range, as a bar, a ring or a grid of blocks, or
/// several parts of a total side by side.
///
/// ```swift
/// Gauge("Memory", value: 5.2, in: 0...8)
///   .thresholds(Thresholds(warn: 6, bad: 7))
/// ```
///
/// The level, the parts, the thresholds and the marks are all in the units of the range,
/// which is 0 to 1 unless `in:` gives another. A level below the range draws empty, one
/// above it full, and a level that is not a number empty. Without a level and without parts
/// the level is unknown, and a bar draws its track dashed.
///
/// The title names the gauge. ``currentValueLabel(_:)`` adds the amount and ``total(_:)``
/// what it is measured against; the three are written after the shape in that order, or
/// under it where the row is too narrow, and end in an ellipsis where they do not fit.
///
/// `gaugeStyle(_:)` sets the shape. Without a tone of its own, a gauge that reaches a
/// threshold turns to the warning or the error color and adds that tone's mark, so the
/// level reads without color.
public struct Gauge: KindView, StyledView {
  package static var role: String { "gauge" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("parts", \.parts),
      KindProp("thresholds", \.thresholds),
      KindProp("style", \.variant),
      KindProp("controlSize", \.controlSize),
      KindProp("steps", \.steps),
      KindProp("marks", \.marks),
      KindProp("label", \.label),
      KindProp("total", \.total),
    ]
  }

  /// The range the level, the parts, the thresholds and the marks are measured in.
  private let bounds: ClosedRange<Double>
  /// The level, the parts, the thresholds and the marks as they were given, in the units
  /// of `bounds`.
  private let level: Double?
  private let segments: [GaugePart]
  private var limits: Thresholds?
  private var ticks: [GaugeMark] = []

  /// How many cells a block grid has in its one row, from 1 to 20.
  package var steps: Int?
  /// The gauge's name, written after it.
  private var title: Spans?
  /// The current amount, written after the title.
  private var amount: Spans?
  /// Follows the amount, commonly what the gauge measures against.
  package var total: Spans?
  /// The size, `nil` for the standard one.
  package var controlSize: ControlSize?
  private var style = GaugeStyle.automatic

  /// The level as a fraction of the range, which is how it is drawn and sent.
  package var value: Double? { level.map(bounds.fraction(at:)) }

  /// The parts, each value a fraction of the range.
  package var parts: [GaugePart] {
    segments.map { part in
      var part = part
      part.value = bounds.share(part.value)
      return part
    }
  }

  /// The title and the current amount, which a host is sent as one text.
  package var label: Spans? { Self.joined(title, amount) }

  /// The thresholds as fractions of the range.
  package var thresholds: Thresholds? { limits?.fractions(of: bounds) }

  /// The marks, each placed at a fraction of the range.
  package var marks: [GaugeMark] {
    ticks.map { mark in
      var mark = mark
      mark.at = bounds.fraction(at: mark.at)
      return mark
    }
  }

  /// The look the gauge is sent as, `nil` under no style.
  package var variant: GaugeVariant? {
    switch style.look {
    case .automatic: nil
    case .bar: .bar
    case .blocks: .blocks
    case .ring: .ring
    }
  }

  public var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      let tone = environment.commonProps.tone
      let reached = tone == nil ? reachedTone : nil
      let shape = shape(tone: tone, reached: reached)
      let texts = [title, amount, total].compactMap(\.self)

      GaugeLayout(shape: shape.shape, hasMark: reached != nil, hasText: !texts.isEmpty) {
        shape
        if let reached {
          TextRows(levelMark(reached, in: environment.charset)).style(roles[reached.role])
        }
        if !texts.isEmpty {
          barText(texts, in: environment)
        }
      }
    }
  }

  /// A gauge at `value` in `bounds`, or of an unknown level when `value` is `nil`.
  public init(value: Double?, in bounds: ClosedRange<Double> = 0...1) {
    self.bounds = bounds
    level = value
    segments = []
  }

  /// A gauge at `value` in `bounds`, with `title` written after it.
  public init(
    _ title: some SpansConvertible,
    value: Double?,
    in bounds: ClosedRange<Double> = 0...1
  ) {
    self.init(value: value, in: bounds)
    self.title = title.spans
  }

  /// A gauge of stacked `parts`, left to right, in `bounds`. The thresholds read `value`,
  /// or without one the parts added up.
  public init(
    parts: [GaugePart],
    value: Double? = nil,
    in bounds: ClosedRange<Double> = 0...1
  ) {
    self.bounds = bounds
    level = value
    segments = parts.map { part in
      // A part that is negative or not a number takes nothing.
      var part = part
      part.value = part.value > 0 ? part.value : 0
      return part
    }
  }

  /// A gauge of stacked `parts`, with `title` written after it.
  public init(
    _ title: some SpansConvertible,
    parts: [GaugePart],
    value: Double? = nil,
    in bounds: ClosedRange<Double> = 0...1
  ) {
    self.init(parts: parts, value: value, in: bounds)
    self.title = title.spans
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.gaugeStyle
  }

  /// This gauge at `size`: `.sm` draws a slim bar or a short grid, `.lg` a bar of two
  /// rows or a tall grid, and `.xs` is the same as `.sm`. A ring is one cell at every size.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size.raisedToCompact)
  }

  /// This block grid as one row of exactly `count` cells, from 1 to 20. A bar and a ring
  /// have no steps.
  public func steps(_ count: Int) -> Self {
    setting(\.steps, count)
  }

  /// This gauge turning to the warning and error colors at `thresholds`.
  public func thresholds(_ thresholds: Thresholds) -> Self {
    setting(\.limits, thresholds)
  }

  /// This gauge with `marks` on its bar.
  public func marks(_ marks: [GaugeMark]) -> Self {
    setting(\.ticks, marks)
  }

  /// This gauge with `label`, the current amount, after its title.
  public func currentValueLabel(_ label: some SpansConvertible) -> Self {
    setting(\.amount, label.spans)
  }

  /// This gauge with `total` after its current amount.
  public func total(_ total: some SpansConvertible) -> Self {
    setting(\.total, total.spans)
  }
}

// MARK: - Levels in a range

extension ClosedRange<Double> {
  /// `length`, in the units of the range, as a fraction of it. What is not a finite
  /// fraction, of an empty range or of an infinite length, becomes 0 or 1.
  func share(_ length: Double) -> Double {
    share(half: length / 2)
  }

  /// Where `position` lies along the range, from 0 at its start to 1 at its end; a
  /// position outside the range gives a number outside 0 to 1.
  func fraction(at position: Double) -> Double {
    share(half: position / 2 - lowerBound / 2)
  }

  /// The share of the range in twice `half`. Halves are divided, so that a range wider
  /// than a `Double` holds keeps its shares.
  private func share(half: Double) -> Double {
    let share = half / (upperBound / 2 - lowerBound / 2)
    return share.isFinite ? share : TesseraWidgets.clamped(share)
  }
}

extension Thresholds {
  /// These thresholds as fractions of `bounds`, which is how a gauge draws and sends
  /// them. One that is not a finite number is never reached, so it is left out.
  func fractions(of bounds: ClosedRange<Double>) -> Thresholds {
    Thresholds(
      warn: warn.flatMap { $0.isFinite ? bounds.fraction(at: $0) : nil },
      bad: bad.flatMap { $0.isFinite ? bounds.fraction(at: $0) : nil })
  }
}

// MARK: - Drawing

extension GaugePart {
  /// Whether the part is a gap in the fill rather than a share of it.
  fileprivate var isTrack: Bool { token?.name == "track" }
}

extension Gauge {
  /// The least cells of a bar's track.
  private static let minimumTrack = 8
  /// The cells in a row of a block grid.
  private static let gridColumns = 10

  /// What the thresholds make of the level: `warning` or `error`, or none. They are read
  /// against the level, or without one against the parts added up.
  private var reachedTone: Tone? {
    guard let limits else {
      return nil
    }
    var current = level
    if current == nil, !segments.isEmpty {
      current = segments.reduce(bounds.lowerBound) { $0 + ($1.isTrack ? 0 : $1.value) }
    }
    guard let current else {
      return nil
    }
    if let bad = limits.bad, bad.isFinite, current >= bad {
      return .error
    }
    if let warn = limits.warn, warn.isFinite, current >= warn {
      return .warning
    }
    return nil
  }

  /// The texts that are there, a blank apart; `nil` when there is none.
  private static func joined(_ first: Spans?, _ second: Spans?) -> Spans? {
    guard let first else {
      return second
    }
    guard let second else {
      return first
    }
    return Spans(first.runs + [TextSpan(" ")] + second.runs)
  }

  /// The glyph of a level's mark, without the blank cell a Nerd Font glyph ends in.
  private func levelMark(_ reached: Tone, in charset: Charset) -> String {
    let glyph = reached.mark(in: charset)
    return glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text
  }

  /// The shape the gauge's look asks for.
  private func shape(tone: Tone?, reached: Tone?) -> BarLeaf {
    let fill = tone?.role ?? reached?.role ?? .accent
    let segments = parts
    let value = value
    let drawn = barParts(segments, value: value, fill: fill)
    let filled = segments.filter { !$0.isTrack }
    let sum = segments.isEmpty ? nil : filled.reduce(0) { $0 + $1.value }
    let largest = filled.max { $0.value < $1.value }
    // What the ring shows: the look `ring`, and any look left too few cells for a share.
    let ring = BarRing(
      fraction: (value ?? sum).map(clamped),
      role: largest.flatMap { $0.token?.role } ?? fill)
    switch variant ?? .bar {
    case .bar:
      let bar = bar(parts: drawn, isUnknown: value == nil && segments.isEmpty)
      return BarLeaf(shape: .bar(bar), ring: ring)
    case .blocks:
      return BarLeaf(shape: .grid(grid(parts: drawn)), ring: ring)
    case .ring:
      return BarLeaf(shape: .ring(fraction: ring.fraction, role: ring.role), ring: ring)
    }
  }

  /// The parts of the track, each drawn in its token's role, or in `fill` without one; a
  /// single value is one part. Nothing when the level is unknown.
  private func barParts(_ segments: [GaugePart], value: Double?, fill: StyleRole)
    -> [BarPart]
  {
    guard !segments.isEmpty else {
      return value.map { [BarPart(fraction: $0, role: fill)] } ?? []
    }
    return segments.map { part in
      var drawn = BarPart(fraction: part.value, role: fill, hatched: part.hatch)
      if part.isTrack {
        drawn.gap = true
      } else if let role = part.token?.role {
        drawn.role = role
      }
      return drawn
    }
  }

  private func bar(parts: [BarPart], isUnknown: Bool) -> Bar {
    var bar = Bar(
      minimum: Self.minimumTrack,
      content: isUnknown ? .unknown : .parts(parts),
      marks: marks.map {
        BarMark(at: $0.at, role: $0.tone?.role ?? .secondary, icon: $0.icon)
      })
    switch controlSize ?? .md {
    case .sm, .xs: bar.slim = true
    case .md: break
    case .lg: bar.rows = 2
    }
    return bar
  }

  private func grid(parts: [BarPart]) -> BlockGrid {
    if let steps {
      return BlockGrid(
        columns: min(max(steps, 1), 20), rows: 1, steps: true, parts: parts)
    }
    let rows =
      switch controlSize ?? .md {
      case .sm, .xs: 2
      case .md: 5
      case .lg: 10
      }
    return BlockGrid(columns: Self.gridColumns, rows: rows, parts: parts)
  }
}
