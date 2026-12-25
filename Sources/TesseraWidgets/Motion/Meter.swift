import TesseraCore
import TesseraLayout

/// How full something is (`meter`): a horizontal bar, a ring or a grid of blocks, showing
/// one level or several parts of a total side by side. ``TesseraCore/View/meterStyle(_:)``
/// sets which.
///
/// Without a tone of its own, a meter that reaches a threshold turns to the warning or the
/// error color and gets that tone's glyph. `marks` are ticks on the track, for a limit the
/// reader should see. With neither a value nor parts the level is unknown, and a bar draws
/// its track dashed.
@_spi(Kinds) public struct Meter: KindView, StyledView {
  package static var role: String { "meter" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("parts", \.parts),
      KindProp("thresholds", \.thresholds),
      KindProp("style", \.variant),
      KindProp("size", \.size),
      KindProp("steps", \.steps),
      KindProp("marks", \.marks),
      KindProp("label", \.label),
      KindProp("total", \.total),
    ]
  }

  /// The level, from 0 to 1.
  public var value: Double?
  /// The stacked parts, left to right.
  public var parts: [MeterPart] = []
  /// The levels where it reads warn and bad.
  public var thresholds: Thresholds?
  /// The meter's size.
  public var size: MeterSize?
  /// How many cells a block grid has in its one row, from 1 to 20.
  public var steps: Int?
  /// The ticks on its track.
  public var marks: [MeterMark] = []
  /// Written after the meter, commonly the current amount.
  public var label: Spans?
  /// Follows the label, commonly the amount the meter measures against.
  public var total: Spans?
  private var style = MeterStyle.automatic

  /// The look the meter is sent as, `nil` under no style.
  package var variant: MeterVariant? {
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
      let level = tone == nil ? level : nil
      barRow {
        BarLeaf(shape: shape(tone: tone, level: level)).inRow
        if let level {
          TesseraCore.Text(levelMark(level, in: environment.charset))
            .style(roles[level.role])
        }
        if let label {
          barText(label, in: environment)
        }
        if let total {
          barText(total, in: environment)
        }
      }
    }
  }

  /// A meter at `value`, unknown when it is `nil`.
  public init(_ value: Double? = nil) {
    self.value = value
  }

  /// A meter of stacked `parts`, left to right, whose `value` the thresholds read.
  public init(parts: [MeterPart], value: Double? = nil) {
    self.parts = parts
    self.value = value
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.meterStyle
  }

  /// This meter at `size`.
  public func size(_ size: MeterSize) -> Self {
    setting(\.size, size)
  }

  /// This block grid with exactly `count` cells in one row.
  public func steps(_ count: Int) -> Self {
    setting(\.steps, count)
  }

  /// This meter drawn in the warn or bad color from `thresholds` on.
  public func thresholds(_ thresholds: Thresholds) -> Self {
    setting(\.thresholds, thresholds)
  }

  /// This meter with ticks `marks` on its track.
  public func marks(_ marks: [MeterMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This meter with `label` after its shape.
  public func label(_ label: some SpansConvertible) -> Self {
    setting(\.label, label.spans)
  }

  /// This meter with `total` after its label.
  public func total(_ total: some SpansConvertible) -> Self {
    setting(\.total, total.spans)
  }
}

// MARK: - Drawing

extension MeterPart {
  /// Whether the part is a gap in the fill rather than a share of it.
  fileprivate var isTrack: Bool {
    token?.name == "track"
  }
}

extension Meter {
  /// The least cells of a bar's track.
  private static let minimumTrack = 8
  /// The cells in a row of a block grid.
  private static let gridColumns = 10

  /// What the thresholds make of the level: `warning` or `error`, or none.
  private var level: Tone? {
    guard let thresholds, let level = value ?? partsTotal else {
      return nil
    }
    if let bad = thresholds.bad, level >= bad {
      return .error
    }
    if let warn = thresholds.warn, level >= warn {
      return .warning
    }
    return nil
  }

  /// The sum of the parts that fill the track, none without parts: a `track` part is a gap
  /// and adds nothing.
  private var partsTotal: Double? {
    parts.isEmpty ? nil : parts.reduce(0) { $0 + ($1.isTrack ? 0 : $1.value) }
  }

  /// The glyph of a level's mark, without the blank cell a Nerd Font glyph ends in.
  private func levelMark(_ level: Tone, in charset: Charset) -> String {
    let glyph = level.mark(in: charset)
    return glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text
  }

  /// The shape the meter's look asks for.
  private func shape(tone: Tone?, level: Tone?) -> BarShape {
    let fill = tone?.role ?? level?.role ?? .accent
    let parts = barParts(fill: fill)
    switch variant ?? .bar {
    case .bar:
      return .bar(bar(parts: parts))
    case .blocks:
      return .grid(grid(parts: parts))
    case .ring:
      let largest = self.parts.indices.filter { !self.parts[$0].isTrack }
        .max { self.parts[$0].value < self.parts[$1].value }
      return .ring(
        fraction: (value ?? partsTotal).map(clamped),
        role: largest.map { parts[$0].role } ?? fill)
    }
  }

  /// The parts of the track, each drawn in its token's role, or in `fill` without one; a
  /// single value is one part. Nothing when the level is unknown.
  private func barParts(fill: StyleRole) -> [BarPart] {
    guard !parts.isEmpty else {
      return value.map { [BarPart(fraction: $0, role: fill)] } ?? []
    }
    return parts.map { part in
      var drawn = BarPart(fraction: part.value, role: fill, hatched: part.hatch)
      guard let token = part.token else {
        return drawn
      }
      if part.isTrack {
        drawn.gap = true
      } else if let role = token.role {
        drawn.role = role
      }
      return drawn
    }
  }

  private func bar(parts: [BarPart]) -> Bar {
    var bar = Bar(
      minimum: Self.minimumTrack,
      content: value == nil && self.parts.isEmpty ? .unknown : .parts(parts),
      marks: marks.map {
        BarMark(at: $0.at, role: $0.tone?.role ?? .secondary, icon: $0.icon)
      })
    switch size ?? .md {
    case .sm: bar.slim = true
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
      switch size ?? .md {
      case .sm: 2
      case .md: 5
      case .lg: 10
      }
    return BlockGrid(columns: Self.gridColumns, rows: rows, parts: parts)
  }
}
