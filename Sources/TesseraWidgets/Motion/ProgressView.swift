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
      barRow {
        BarLeaf(shape: .bar(bar(in: environment))).inRow
        if let label {
          barText(label, in: roles)
        }
      }
    }
  }

  /// A bar `value` of the way full, followed by `label`.
  public init(_ value: Double? = nil, label: (any SpansConvertible)? = nil) {
    self.value = value
    self.label = label?.spans
  }

  /// The bar: the fill from the left edge, in the tone's role or `accent`, on the track.
  private func bar(in environment: EnvironmentValues) -> Bar {
    let tone = environment.commonProps.tone
    let role = tone.flatMap { $0 == .neutral ? nil : $0.role } ?? .accent
    let fraction = value.map(clamped) ?? Self.indeterminateShare
    return Bar(
      minimum: Self.minimumTrack,
      content: .parts([BarPart(fraction: fraction, role: role)]))
  }
}
