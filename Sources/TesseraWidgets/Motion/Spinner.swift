import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// A small animated glyph that says something is going on (`spinner`), with a label next to
/// it if you give one.
///
/// The glyph turns in the colour of its tone or `accent`, in the frames that
/// ``TesseraCore/View/spinnerStyle(_:)`` sets, one blank cell before the label. A spinner
/// takes its content's size in every frame, the label wrapping under itself; the glyph
/// never gives way to it.
@_spi(Kinds) public struct Spinner: KindView, StyledView {
  package static var role: String { "spinner" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("style", \.variant),
      KindProp("label", \.label),
    ]
  }

  /// The text after the indicator.
  public var label: Spans?
  private var style = SpinnerStyle.automatic

  /// The look the spinner is sent as, `nil` under no style.
  package var variant: SpinnerVariant? {
    switch style.look {
    case .automatic: nil
    case .braille: .braille
    case .dots: .dots
    case .orbit: .orbit
    case .starburst: .starburst
    }
  }

  public var body: some View {
    EnvironmentReader { environment in
      let glyph = _SpinnerLeaf(
        frames: (variant ?? .braille).frames,
        role: environment.commonProps.tone?.role ?? .accent)
      if let label {
        SpinnerLayout {
          glyph
          TextLeaf(
            spans: label.runs, wrap: nil, truncation: nil, lineLimit: nil, measure: nil)
        }
      } else {
        glyph
      }
    }
  }

  /// A spinner followed by `label`.
  public init(_ label: (any SpansConvertible)? = nil) {
    self.label = label?.spans
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.spinnerStyle
  }
}

extension SpinnerVariant {
  /// The set of frames this look turns through.
  fileprivate var frames: SpinnerFrames {
    switch self {
    case .braille: .braille
    case .dots: .dots
    case .orbit: .orbit
    case .starburst: .starburst
    }
  }
}

/// The glyph, then the label in the columns after it and one blank. Where no column is left
/// for the label, the glyph stands alone.
private struct SpinnerLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let glyph = subviews[0].sizeThatFits(proposal)
    let room = room(after: glyph, in: proposal.width)
    guard room != 0 else {
      return glyph
    }
    let label = subviews[1].sizeThatFits(
      ProposedSize(width: room, height: proposal.height))
    return TerminalSize(
      columns: glyph.columns + 1 + label.columns, rows: max(glyph.rows, label.rows))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let glyph = subviews[0].sizeThatFits(
      ProposedSize(width: bounds.size.columns, height: bounds.size.rows))
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: glyph.columns, height: glyph.rows))
    let room = room(after: glyph, in: bounds.size.columns) ?? 0
    subviews[1].place(
      at: TerminalPosition(
        column: bounds.origin.column + min(glyph.columns + 1, bounds.size.columns),
        row: bounds.origin.row),
      proposal: ProposedSize(width: room, height: room == 0 ? 0 : bounds.size.rows))
  }

  /// The columns left for the label of a spinner offered `width`, `nil` without a limit.
  private func room(after glyph: TerminalSize, in width: Int?) -> Int? {
    width.map { max($0 - glyph.columns - 1, 0) }
  }
}
