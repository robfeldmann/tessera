import TesseraCore

/// How far a task has got (`progress`), as a bar across the row with its label, if any, to
/// the right.
///
/// `value` sets how much of the bar is filled. With no value the end is unknown: a spinner
/// glyph takes the bar's place, showing the frame that belongs to the moment of drawing.
@_spi(Kinds) public struct ProgressView: KindView {
  package static var role: String { "progressView" }

  package static var cells: KindCells { .drawn }

  /// The least cells of the track.
  private static let minimumTrack = 4

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("label", \.label),
    ]
  }

  /// The fraction done, from 0 to 1; `nil` is indeterminate.
  public var value: Double?
  /// The text after the bar.
  public var label: Spans?

  public var body: some View {
    EnvironmentReader { environment in
      if let value {
        barRow {
          BarLeaf(shape: .bar(bar(value, in: environment))).inRow
          if let label {
            barText(label, in: environment)
          }
        }
      } else {
        barRow {
          _SpinnerLeaf(frames: .braille, role: .accent)
          if let label {
            barText(label, in: environment)
          }
        }
      }
    }
  }

  /// A bar `value` of the way full, followed by `label`.
  public init(_ value: Double? = nil, label: (any SpansConvertible)? = nil) {
    self.value = value
    self.label = label?.spans
  }

  /// The bar: the fill from the left edge, `value` of the track, in the tone's role or
  /// `accent`.
  private func bar(_ value: Double, in environment: EnvironmentValues) -> Bar {
    let role: StyleRole =
      switch environment.commonProps.tone {
      case nil, .neutral: .accent
      case .some(let tone): tone.role
      }
    return Bar(
      minimum: Self.minimumTrack,
      content: .parts([BarPart(fraction: clamped(value), role: role)]))
  }
}
