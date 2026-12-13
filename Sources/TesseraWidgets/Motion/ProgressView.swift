import TesseraCore

/// A horizontal bar with an optional label after it (`progress`).
///
/// With a value the fill shows that fraction; without one it is indeterminate, a spinner
/// glyph in place of the bar, showing the first frame of its set.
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
            barText(label, in: environment.styleRoles)
          }
        }
      } else {
        spinnerRow(in: environment)
      }
    }
  }

  /// A bar `value` of the way full, followed by `label`.
  public init(_ value: Double? = nil, label: (any SpansConvertible)? = nil) {
    self.value = value
    self.label = label?.spans
  }

  /// The first frame of a spinner in `accent`, one cell before the label; a row short of
  /// room never shrinks the glyph.
  private func spinnerRow(in environment: EnvironmentValues) -> some View {
    let glyph = SpinnerFrames.braille.frame(0, in: environment.charset)
    let mark = glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text
    return barRow {
      TesseraCore.Text(mark).style(environment.styleRoles[.accent])
        .frame(minWidth: .characters(glyph.endsInGap ? glyph.cells - 1 : glyph.cells))
      if let label {
        barText(label, in: environment.styleRoles)
      }
    }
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
