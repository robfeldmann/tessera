import TesseraCore
import TesseraLayout

/// A horizontal bar with an optional label after it (`progress`).
///
/// With a value the fill shows that fraction; without one the bar is indeterminate, a short
/// fill sliding across the track.
@_spi(Kinds) public struct ProgressView: KindView {
  package static var role: String { "progressView" }

  package static var cells: KindCells { .drawn }

  /// The least cells of the track.
  private static let minimumTrack = 4
  /// The share of the track the fill of an indeterminate bar takes.
  private static let indeterminateShare = 0.3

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
      let roles = environment.styleRoles
      let looks = environment.kindLooks
      if value == nil, looks.progressIndeterminate == .spinner {
        spinnerRow(in: environment)
      } else if looks.progressOrder == .labelFirst {
        barRow {
          if let label {
            barText(label, in: roles, role: .primary)
          }
          BarLeaf(shape: .bar(bar(in: environment))).inRow
          if let value {
            TesseraCore.Text(Self.percent(value)).style(roles[.secondary])
              .layoutValue(key: KindFlex.self, value: KindFlex(grow: 0, shrink: 0))
          }
        }
      } else {
        barRow {
          BarLeaf(shape: .bar(bar(in: environment))).inRow
          if let label {
            barText(label, in: roles)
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

  /// A fraction as a whole percent, held to 0 through 100.
  private static func percent(_ value: Double) -> String {
    "\(Int((clamped(value) * 100).rounded()))%"
  }

  /// The first frame of a spinner in `accent`, one cell before the label.
  private func spinnerRow(in environment: EnvironmentValues) -> some View {
    let glyph = SpinnerFrames.braille.frame(0, in: environment.charset)
    let mark = glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text
    return barRow {
      TesseraCore.Text(mark).style(environment.styleRoles[.accent])
      if let label {
        barText(label, in: environment.styleRoles)
      }
    }
  }

  /// The bar: the fill from the left edge, in the tone's role or `accent`, on the track.
  private func bar(in environment: EnvironmentValues) -> Bar {
    let tone = environment.commonProps.tone
    let role: StyleRole =
      switch tone {
      case nil: .accent
      case .neutral: environment.kindLooks.progressNeutral == .accent ? .accent : .primary
      case .some(let tone): tone.role
      }
    let fraction = value.map(clamped) ?? Self.indeterminateShare
    return Bar(
      minimum: Self.minimumTrack,
      content: .parts([BarPart(fraction: fraction, role: role)]))
  }
}
