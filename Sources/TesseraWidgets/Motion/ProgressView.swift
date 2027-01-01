import TesseraCore

/// How far a task has got, as a bar across the row with its title, if any, to the right.
///
/// ```swift
/// ProgressView(value: 0.4)
/// ProgressView("3 of 12 pods", value: 3, total: 12)
/// ProgressView("Looking for otters")
/// ```
///
/// With a value the bar is that share of `total` full, in the role of the
/// ``TesseraCore/View/tone(_:)`` set on it, or `accent`. Without one, or with a `nil` value,
/// the end is unknown: a glyph that turns takes the bar's place, in the frames that
/// ``TesseraCore/View/spinnerStyle(_:)`` sets. Where motion is reduced the glyph stands still.
///
/// The bar takes the width it is offered and has at least four cells. Where that leaves the
/// title no room, at five columns or fewer beside a bar and two or fewer beside a turning
/// glyph, the title is left out with no mark. It takes no focus and no input.
public struct ProgressView: KindView {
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

  /// The fraction done, from 0 to 1; `nil` when the end is unknown.
  package var value: Double?

  /// The title after the bar.
  package var label: Spans?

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
        let glyph = _SpinnerLeaf(
          frames: environment.spinnerStyle.frames, role: role(in: environment))
        if let label {
          SpinnerLayout {
            glyph
            barText(label, in: environment)
          }
        } else {
          glyph
        }
      }
    }
  }

  /// A task whose end is unknown.
  public init() {}

  /// A task named `title` whose end is unknown.
  public init(_ title: some SpansConvertible) {
    label = title.spans
  }

  /// A task that is `value` of `total` done; its end is unknown while `value` is `nil`.
  public init(value: Double?, total: Double = 1) {
    self.value = Self.fraction(value, of: total)
  }

  /// A task named `title` that is `value` of `total` done; its end is unknown while `value` is
  /// `nil`.
  public init(_ title: some SpansConvertible, value: Double?, total: Double = 1) {
    self.init(value: value, total: total)
    label = title.spans
  }

  /// `value` as a share of `total`; nothing is done of a total that is not above zero.
  private static func fraction(_ value: Double?, of total: Double) -> Double? {
    value.map { total > 0 ? $0 / total : 0 }
  }

  /// The colour of the fill and of the turning glyph: the tone's role, or `accent`.
  private func role(in environment: EnvironmentValues) -> StyleRole {
    switch environment.commonProps.tone {
    case nil, .neutral: .accent
    case .some(let tone): tone.role
    }
  }

  /// The bar: the fill from the left edge, `value` of the track.
  private func bar(_ value: Double, in environment: EnvironmentValues) -> Bar {
    Bar(
      minimum: Self.minimumTrack,
      content: .parts([BarPart(fraction: clamped(value), role: role(in: environment))]))
  }
}
