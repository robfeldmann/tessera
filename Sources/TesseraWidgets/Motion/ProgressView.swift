import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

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
        LabelFirstRow(
          word: label.map { LabelFirstRow.longestWord(in: $0.plainText) } ?? 0
        ) {
          if let label {
            barText(label, in: roles, role: .primary)
              .layoutValue(key: LabelFirstRow.PartKey.self, value: .label)
          }
          BarLeaf(shape: .bar(bar(in: environment)))
            .layoutValue(key: LabelFirstRow.PartKey.self, value: .bar)
          if let value {
            TesseraCore.Text(Self.percent(value)).style(roles[.secondary])
              .layoutValue(key: LabelFirstRow.PartKey.self, value: .percent)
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

/// The row of a progress bar that leads with its label: the label, the bar, then the
/// percent, each one blank cell apart.
///
/// The bar takes the width the label and the percent leave, and never less than its least
/// width. When they do not fit, the label wraps at its words to the width its longest line
/// needs, so the bar is next to it with no blank cells between; if a word still does not
/// fit, the percent drops whole; and only then does the label break inside a word or go
/// altogether, as the drawn row's label does.
///
/// It is a layout of its own because it measures the label again at the width it is
/// allotted to hand the width the wrapped label leaves unused to the bar, which the priority
/// fit, working from the widths the children report, cannot.
private struct LabelFirstRow: Layout {
  /// What a child of the row is.
  enum Part {
    case label
    case bar
    case percent
  }

  /// Which part of the row a child is.
  enum PartKey: LayoutValueKey {
    static let defaultValue = Part.label
  }

  /// The cells each part takes; a part that takes none is not drawn and has no gap.
  private struct Widths {
    var label = 0
    var bar = 0
    var percent = 0
  }

  /// The cells of the longest word of the label.
  let word: Int

  /// The cells of the longest word of `text`.
  static func longestWord(in text: String) -> Int {
    text.split(whereSeparator: \.isWhitespace).map { word in
      word.reduce(0) { $0 + Cell(character: $1).width }
    }.max() ?? 0
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let widths = widths(offered: proposal.width, subviews)
    let rows = labelRows(widths, height: proposal.height, subviews)
    return TerminalSize(columns: proposal.width ?? used(widths), rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let widths = widths(offered: bounds.size.columns, subviews)
    let rows = bounds.size.rows
    var column = 0
    func put(_ part: Part, width: Int, gap: Bool) {
      guard let subview = subviews.first(where: { $0[PartKey.self] == part }) else {
        return
      }
      let origin = TerminalPosition(
        column: bounds.origin.column + column + (gap && width > 0 ? 1 : 0),
        row: bounds.origin.row)
      subview.place(
        at: origin,
        proposal: ProposedSize(width: width, height: rows),
        clip: Rect(
          origin: origin,
          size: TerminalSize(
            columns: min(width, max(bounds.size.columns - column, 0)), rows: rows)))
      if width > 0 {
        column += width + (gap ? 1 : 0)
      }
    }
    put(.label, width: widths.label, gap: false)
    column += widths.label > 0 ? 1 : 0
    put(.bar, width: widths.bar, gap: false)
    put(.percent, width: widths.percent, gap: true)
  }

  /// The cells of the row when it is offered no width: each part's own, the bar its least.
  private func used(_ widths: Widths) -> Int {
    widths.label + widths.bar + widths.percent
      + (widths.label > 0 ? 1 : 0) + (widths.percent > 0 ? 1 : 0)
  }

  private func labelRows(_ widths: Widths, height: Int?, _ subviews: Subviews) -> Int {
    guard widths.label > 0,
      let label = subviews.first(where: { $0[PartKey.self] == .label })
    else {
      return 1
    }
    let size = label.sizeThatFits(ProposedSize(width: widths.label, height: height))
    return max(size.rows, 1)
  }

  /// How `offered` cells are shared, or each part's own width when none is offered.
  private func widths(offered: Int?, _ subviews: Subviews) -> Widths {
    let label = subviews.first { $0[PartKey.self] == .label }
    guard let bar = subviews.first(where: { $0[PartKey.self] == .bar }) else {
      return Widths()
    }
    let percent = subviews.first { $0[PartKey.self] == .percent }
    let floor = bar.sizeThatFits(ProposedSize(width: 0, height: nil)).columns
    let tail = percent.map { $0.sizeThatFits(.unspecified).columns } ?? 0
    let natural = label.map { $0.sizeThatFits(.unspecified).columns } ?? 0
    guard let offered else {
      return Widths(label: natural, bar: floor, percent: tail)
    }
    for percentWidth in tail > 0 ? [tail, 0] : [0] {
      let room = offered - (percentWidth > 0 ? percentWidth + 1 : 0)
      if let (labelWidth, barWidth) = fitted(
        room: room, label: label, natural: natural, floor: floor)
      {
        return Widths(label: labelWidth, bar: barWidth, percent: percentWidth)
      }
    }
    // Not even without the percent: the bar keeps its floor and the label what is left,
    // broken inside its words, and gone when nothing is left.
    let available = offered - 1 - floor
    guard let label, available > 0 else {
      return Widths(bar: max(offered, floor))
    }
    let width = label.sizeThatFits(ProposedSize(width: available, height: nil)).columns
    return Widths(label: width, bar: offered - width - 1)
  }

  /// The label and bar widths in `room` cells, wrapping the label at its words only, or
  /// nothing when the label cannot.
  private func fitted(
    room: Int, label: Subviews.Subview?, natural: Int, floor: Int
  ) -> (label: Int, bar: Int)? {
    guard let label, natural > 0 else {
      return room >= floor ? (0, room) : nil
    }
    if natural + 1 + floor <= room {
      return (natural, room - natural - 1)
    }
    let available = room - 1 - floor
    guard available >= max(word, 1) else {
      return nil
    }
    let width = label.sizeThatFits(ProposedSize(width: available, height: nil)).columns
    return (width, room - width - 1)
  }
}
