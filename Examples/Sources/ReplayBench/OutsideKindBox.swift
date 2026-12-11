import Tessera

/// The box a node of a kind the registry does not hold is drawn as: a dashed frame with
/// the kind's wire name in its top edge and the node's children stacked inside.
///
/// ```
/// ┌╌ gizmo ╌╌╌╌╌╌╌╌┐
/// ╎ls              ╎
/// └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
/// ```
///
/// The box is as wide as its content or its heading and no larger than its proposal.
struct OutsideKindBox<Content: View>: View {
  private let name: String
  private let content: Content

  var body: some View {
    _OutsideKindLayout {
      _OutsideKindFrame(heading: "╌ \(name) ")
      VStack(alignment: .leading, spacing: 0) {
        content
      }
    }
  }

  /// A box headed by `name`, around `content`.
  init(_ name: String, @ViewBuilder content: () -> Content) {
    self.name = name
    self.content = content()
  }
}

private struct _OutsideKindLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let inner = ProposedSize(width: proposal.width.map { max($0 - 2, 0) }, height: nil)
    let content = subviews[1].sizeThatFits(inner)
    let heading = subviews[0].sizeThatFits(.unspecified)
    let columns = max(content.columns + 2, heading.columns + 3)
    let rows = content.rows + 2
    return TerminalSize(
      columns: proposal.width.map { min(columns, $0) } ?? columns,
      rows: proposal.height.map { min(rows, $0) } ?? rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let size = bounds.size
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: size.columns, height: size.rows)
    )
    let inside = TerminalSize(
      columns: max(size.columns - 2, 0), rows: max(size.rows - 2, 0))
    subviews[1].place(
      at: TerminalPosition(column: bounds.origin.column + 1, row: bounds.origin.row + 1),
      proposal: ProposedSize(width: inside.columns, height: inside.rows)
    )
  }
}

/// The frame of an ``OutsideKindBox``, filling what it is proposed.
private struct _OutsideKindFrame: Equatable, LeafView {
  typealias Body = Never

  let heading: String

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(
      columns: proposal.width ?? heading.count + 3,
      rows: proposal.height ?? 2
    )
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let rows = region.bounds.size.rows
    guard columns > 1, rows > 1 else {
      return
    }
    let dashes = columns - 2
    let top = String((heading + String(repeating: "╌", count: dashes)).prefix(dashes))
    region.write("┌" + top + "┐", at: TerminalPosition(column: 0, row: 0))
    region.write(
      "└" + String(repeating: "╌", count: dashes) + "┘",
      at: TerminalPosition(column: 0, row: rows - 1)
    )
    for row in 1..<(rows - 1) {
      region.write("╎", at: TerminalPosition(column: 0, row: row))
      region.write("╎", at: TerminalPosition(column: columns - 1, row: row))
    }
  }
}
