import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// How a group shares a row between its two caps and its buttons: a priority row that also
/// knows which buttons it kept, so a joined group draws a divider only between them.
///
/// Like a priority row, it drops whole buttons when the row is too narrow, the lowest
/// layout priority first and, among equals, the trailing one first, and never narrows one.
/// Every button after the group's first draws its divider as the leading cells of its own
/// frame, so a click on a divider is that button's. When the first button is dropped, the
/// first one kept is placed as wide as its cells without the divider, which is how it
/// leaves the divider out, and the fit counts it that wide.
struct ButtonGroupLayout: Equatable, Layout {
  /// What the row keeps of its subviews.
  private struct Fit {
    var widths: [Int?]
    var total: Int

    init(_ resolution: PriorityFitResolution) {
      widths = resolution.widths
      total = resolution.total
    }
  }

  /// The cells a divider takes ahead of a button: a blank, the mark, and a blank.
  static let dividerWidth = 3

  /// Whether the group draws dividers between its buttons.
  var joined: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let fit = fit(in: proposal.width, subviews: subviews)
    var rows = 0
    for index in subviews.indices where fit.widths[index] != nil {
      rows = max(
        rows, subviews[index].sizeThatFits(ProposedSize(width: nil, height: nil)).rows)
    }
    return TerminalSize(columns: fit.total, rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let fit = fit(in: proposal.width, subviews: subviews)
    var column = bounds.origin.column
    for index in subviews.indices {
      guard let width = fit.widths[index] else {
        continue
      }
      subviews[index].place(
        at: TerminalPosition(column: column, row: bounds.origin.row),
        proposal: ProposedSize(width: width, height: proposal.height))
      column += width
    }
  }

  /// The subviews that fit in `available` cells: the leading cap, the buttons, the trailing
  /// cap.
  private func fit(in available: Int?, subviews: Subviews) -> Fit {
    let ideal = subviews.map {
      $0.sizeThatFits(ProposedSize(width: nil, height: nil)).columns
    }
    let buttons = 1..<max(subviews.count - 1, 1)

    func resolve(withdrawing withdrawn: Int?) -> PriorityFitResolution {
      PriorityFit.resolve(
        subviews.indices.map { index in
          PriorityFitItem(
            width: ideal[index] - (index == withdrawn ? Self.dividerWidth : 0),
            priority: subviews[index].priority, rank: 2 * index)
        },
        spacing: 0, available: available)
    }

    func firstKept(_ resolution: PriorityFitResolution) -> Int? {
      buttons.first { resolution.widths[$0] != nil }
    }

    let plain = resolve(withdrawing: nil)
    let first = firstKept(plain)
    guard joined, first != buttons.lowerBound else {
      return Fit(plain)
    }
    // The first button is gone, so the first one kept leaves its divider out and may now
    // leave room for more, even for one when the plain fit kept none; the fit that keeps
    // the most buttons with itself first is right.
    var best: (fit: Fit, kept: Int)?
    for index in buttons.dropFirst() {
      let resolution = resolve(withdrawing: index)
      let kept = resolution.widths.count { $0 != nil }
      guard firstKept(resolution) == index, kept > (best?.kept ?? 0) else {
        continue
      }
      best = (Fit(resolution), kept)
    }
    if let best {
      return best.fit
    }
    // Nothing is kept that stays first once it is narrowed: draw the plain fit with its
    // first kept button narrowed.
    guard let first else {
      return Fit(plain)
    }
    var narrowed = Fit(plain)
    narrowed.widths[first] = ideal[first] - Self.dividerWidth
    narrowed.total -= Self.dividerWidth
    return narrowed
  }
}
