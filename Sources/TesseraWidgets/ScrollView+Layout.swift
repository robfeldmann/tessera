import TesseraCore
import TesseraLayout
import TesseraTerminalCore

extension ScrollView {
  /// The offset asked for: the binding's value when the program gave one, and otherwise
  /// the node's own.
  private var askedOffset: TerminalPosition {
    offset ?? nodeOffset?.wrappedValue ?? TerminalPosition(column: 0, row: 0)
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return axes == other.axes && offset == other.offset
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides,
      visit
    )
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let childProposal = contentProposal(for: proposal)
    let contentSize = measuredContentSize(subviews, proposal: childProposal)
    return TerminalSize(
      columns: proposal.width ?? contentSize.columns,
      rows: proposal.height ?? contentSize.rows
    )
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    let childProposal = contentProposal(for: proposal)
    let translation = _port(in: bounds, proposal: proposal, subviews: subviews).offset
    let origin = TerminalPosition(
      column: translated(bounds.origin.column, by: translation.column),
      row: translated(bounds.origin.row, by: translation.row)
    )

    for subview in Subviews(subviews) {
      subview.place(at: origin, proposal: childProposal)
    }
  }

  package func _port(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> ScrollPort {
    var port = ScrollPort(
      offset: TerminalPosition(column: 0, row: 0),
      contentSize: measuredContentSize(
        subviews, proposal: contentProposal(for: proposal)),
      viewportSize: bounds.size,
      scrollsRows: axes.contains(.vertical),
      scrollsColumns: axes.contains(.horizontal)
    )
    port.offset = port.held(askedOffset)
    return port
  }

  private func contentProposal(for proposal: ProposedSize) -> ProposedSize {
    ProposedSize(
      width: axes.contains(.horizontal) ? nil : proposal.width,
      height: axes.contains(.vertical) ? nil : proposal.height
    )
  }

  private func measuredContentSize(
    _ subviews: _LayoutSubviewsProxy,
    proposal: ProposedSize
  ) -> TerminalSize {
    var columns = 0
    var rows = 0
    for subview in Subviews(subviews) {
      let size = subview.sizeThatFits(proposal)
      columns = max(columns, size.columns)
      rows = max(rows, size.rows)
    }
    return TerminalSize(columns: columns, rows: rows)
  }

  private func translated(_ origin: Int, by offset: Int) -> Int {
    let result = origin.subtractingReportingOverflow(offset)
    guard result.overflow else {
      return result.partialValue
    }

    return Int.min
  }
}
