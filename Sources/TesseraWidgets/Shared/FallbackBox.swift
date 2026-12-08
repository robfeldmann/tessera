import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// The cells of a kind with no drawing of its own: a dashed box with the kind's name and
/// its title in the top edge, and its slots' content stacked inside.
///
/// ```
/// ┌╌ card · Deploys ╌╌╌╌╌╌╌┐
/// ╎prod is live            ╎
/// └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
/// ```
///
/// The box is as wide and as tall as its content or its heading, and no larger than its
/// proposal; a heading that does not fit ends in `…`. Its content stacks from the top, one
/// row per view, and is cut at the box's edges: content too tall for the box gives its last
/// row inside to a `…`, so the bottom edge always shows.
package struct FallbackBox<Content: View>: View {
  private let heading: String
  private let content: Content

  package var body: some View {
    _FallbackLayout {
      _DashedFrame()
      TesseraCore.Text(" \(heading) ").lineLimit(1)
      _InnerFrame {
        VStack(alignment: .leading, spacing: 0) {
          content
        }
      }
      TesseraCore.Text("…")
    }
  }

  /// A box for the kind `role`, headed by `title` when it has one, around `content`.
  package init(
    _ role: String,
    title: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    if let title, !title.isEmpty {
      heading = "\(role) · \(title)"
    } else {
      heading = role
    }
    self.content = content()
  }
}

/// Places a fallback box's four parts: the frame over the whole box, the heading in the top
/// edge two columns in, the content inside the frame, and, when the content is taller than
/// the inside, the mark of the cut on the inside's last row.
private struct _FallbackLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let inner = ProposedSize(
      width: proposal.width.map { max($0 - 2, 0) },
      height: proposal.height.map { max($0 - 2, 0) }
    )
    let content = subviews[2].sizeThatFits(inner)
    let heading = subviews[1].sizeThatFits(ProposedSize(width: nil, height: 1))
    let columns = max(content.columns + 2, heading.columns + 4)
    let rows = content.rows + 2
    return TerminalSize(
      columns: proposal.width.map { min(columns, $0) } ?? columns,
      rows: proposal.height.map { min(rows, $0) } ?? rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let origin = bounds.origin
    let size = bounds.size
    let columns = max(size.columns - 2, 0)
    let rows = max(size.rows - 2, 0)
    subviews[0].place(
      at: origin,
      proposal: ProposedSize(width: size.columns, height: size.rows)
    )
    subviews[1].place(
      at: TerminalPosition(column: origin.column + 2, row: origin.row),
      proposal: ProposedSize(width: max(size.columns - 4, 0), height: min(size.rows, 1))
    )
    let content = subviews[2].sizeThatFits(ProposedSize(width: columns, height: nil))
    let isCut = content.rows > rows && rows > 0
    let shown = isCut ? rows - 1 : rows
    subviews[2].place(
      at: TerminalPosition(column: origin.column + 1, row: origin.row + 1),
      proposal: ProposedSize(width: columns, height: shown)
    )
    if isCut {
      subviews[3].place(
        at: TerminalPosition(column: origin.column + 1, row: origin.row + 1 + shown),
        proposal: ProposedSize(width: columns, height: 1)
      )
    }
  }
}

/// The inside of a fallback box: its content, cut to the size the box gives it.
///
/// Its frame is never larger than its proposal, so the content, whose frame may be, is
/// clipped to the inside of the box.
private struct _InnerFrame: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let content =
      subviews.first?.sizeThatFits(proposal) ?? TerminalSize(columns: 0, rows: 0)
    return TerminalSize(
      columns: proposal.width.map { min(content.columns, $0) } ?? content.columns,
      rows: proposal.height.map { min(content.rows, $0) } ?? content.rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows)
    )
  }
}

/// The dashed edge of a fallback box, filling the size it is proposed.
private struct _DashedFrame: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let rows = region.bounds.size.rows
    guard columns > 0, rows > 0 else {
      return
    }
    region.write(
      edge("┌", "┐", columns: columns), at: TerminalPosition(column: 0, row: 0))
    if rows > 1 {
      region.write(
        edge("└", "┘", columns: columns),
        at: TerminalPosition(column: 0, row: rows - 1)
      )
    }
    for row in 1..<max(rows - 1, 1) {
      region.write("╎", at: TerminalPosition(column: 0, row: row))
      if columns > 1 {
        region.write("╎", at: TerminalPosition(column: columns - 1, row: row))
      }
    }
  }

  private func edge(_ leading: String, _ trailing: String, columns: Int) -> String {
    guard columns > 1 else {
      return leading
    }
    return leading + String(repeating: "╌", count: columns - 2) + trailing
  }
}
