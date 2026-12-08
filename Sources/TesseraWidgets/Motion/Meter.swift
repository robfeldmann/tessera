import TesseraCore

/// A level drawn as a bar, a ring or a block grid, or stacked parts that split a whole
/// (`meter`).
///
/// Thresholds color it warn or bad, and marks point out a limit on the track. Without a
/// value or parts the track is dashed and the meter unknown.
@_spi(Kinds) public struct Meter: KindView {
  package static var role: String { "meter" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("parts", \.parts),
      KindProp("thresholds", \.thresholds),
      KindProp("style", \.style),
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
  /// The meter's shape.
  public var style: MeterStyle?
  /// The meter's size.
  public var size: MeterSize?
  /// How many cells a block grid has in its one row, from 1 to 20.
  public var steps: Int?
  /// The ticks on its track.
  public var marks: [MeterMark] = []
  /// The text after the shape, usually the value.
  public var label: Spans?
  /// The text after the label, usually the whole.
  public var total: Spans?

  public var body: some View {
    FallbackBox(Self.role) {}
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

  /// This meter drawn as `style`.
  public func style(_ style: MeterStyle) -> Self {
    setting(\.style, style)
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
