import TesseraCore
import TesseraLayout
import TesseraTerminalCore

extension ScrollView {
  /// What the content measures, and the cells at the last column and the last row the
  /// marks take from the frame.
  private struct Measured {
    var content: TerminalSize
    var marks: TerminalSize
    var proposal: ProposedSize
  }

  /// The offset asked for: the binding's value when the program gave one, and otherwise
  /// the node's own.
  private var askedOffset: TerminalPosition {
    offset ?? nodeOffset?.wrappedValue ?? TerminalPosition(column: 0, row: 0)
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    // A view that starts or stops reporting its geometry lays out again, so the walk after
    // layout tells the program the geometry it now asks for.
    return axes == other.axes && offset == other.offset
      && reportsPort == other.reportsPort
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
    guard environment.scrollIndicatorVisibility == .automatic else {
      return
    }
    let reader = nodePort ?? { nil }
    if axes.contains(.vertical) {
      visit(
        _ViewChild(
          slot: .explicit("scroll.mark.rows"),
          view: ScrollMark(axis: .vertical, port: reader),
          environment: environment,
          environmentOverrides: environmentOverrides
        ))
    }
    if axes.contains(.horizontal) {
      visit(
        _ViewChild(
          slot: .explicit("scroll.mark.columns"),
          view: ScrollMark(axis: .horizontal, port: reader),
          environment: environment,
          environmentOverrides: environmentOverrides
        ))
    }
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let measured = resolved(Subviews(subviews), proposal: proposal, viewport: nil)
    return TerminalSize(
      columns: proposal.width ?? measured.content.columns + measured.marks.columns,
      rows: proposal.height ?? measured.content.rows + measured.marks.rows
    )
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    let all = Subviews(subviews)
    let content = all.filter { $0[ScrollMarkAxisKey.self] == nil }
    let measured = resolved(all, proposal: proposal, viewport: bounds.size)
    let port = port(of: measured, in: bounds)
    let translation = port.offset
    let origin = TerminalPosition(
      column: translated(bounds.origin.column, by: translation.column),
      row: translated(bounds.origin.row, by: translation.row)
    )
    let viewport = Rect(origin: bounds.origin, size: port.viewportSize)
    let reserved = measured.marks != TerminalSize(columns: 0, rows: 0)

    for subview in content {
      if reserved {
        subview.place(at: origin, proposal: measured.proposal, clip: viewport)
      } else {
        subview.place(at: origin, proposal: measured.proposal)
      }
    }
    for subview in all {
      guard let axis = subview[ScrollMarkAxisKey.self] else {
        continue
      }
      switch axis {
      case .vertical:
        subview.place(
          at: TerminalPosition(
            column: bounds.origin.column + port.viewportSize.columns,
            row: bounds.origin.row),
          proposal: ProposedSize(
            width: measured.marks.columns, height: port.viewportSize.rows)
        )
      case .horizontal:
        subview.place(
          at: TerminalPosition(
            column: bounds.origin.column,
            row: bounds.origin.row + port.viewportSize.rows),
          proposal: ProposedSize(
            width: port.viewportSize.columns, height: measured.marks.rows)
        )
      }
    }
  }

  package func _port(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> ScrollPort {
    port(
      of: resolved(Subviews(subviews), proposal: proposal, viewport: bounds.size),
      in: bounds)
  }

  private func port(of measured: Measured, in bounds: Rect) -> ScrollPort {
    var port = ScrollPort(
      offset: TerminalPosition(column: 0, row: 0),
      contentSize: measured.content,
      viewportSize: TerminalSize(
        columns: max(bounds.size.columns - measured.marks.columns, 0),
        rows: max(bounds.size.rows - measured.marks.rows, 0)),
      scrollsRows: axes.contains(.vertical),
      scrollsColumns: axes.contains(.horizontal)
    )
    port.offset = port.held(askedOffset)
    return port
  }

  /// The content measured at the whole frame first; where it overflows an axis the view
  /// scrolls, measured again with that axis's mark taken from the frame, until the marks
  /// no longer change. A mark is never taken back, so each pass settles on one answer
  /// whatever the content wraps to.
  ///
  /// `viewport` is the frame the view is laid out in, or `nil` while it is measured, when
  /// an axis nothing proposes a length for is as long as its content.
  private func resolved(
    _ subviews: Subviews,
    proposal: ProposedSize,
    viewport: TerminalSize?
  ) -> Measured {
    let content = subviews.filter { $0[ScrollMarkAxisKey.self] == nil }
    let showsMarks = content.count < subviews.count
    var marks = TerminalSize(columns: 0, rows: 0)
    var measured = Measured(
      content: TerminalSize(columns: 0, rows: 0), marks: marks, proposal: proposal)
    for _ in 0..<3 {
      let childProposal = contentProposal(for: proposal, marks: marks)
      let size = measuredContentSize(content, proposal: childProposal)
      measured = Measured(content: size, marks: marks, proposal: childProposal)
      guard showsMarks else {
        break
      }
      let frame =
        viewport
        ?? TerminalSize(
          columns: proposal.width ?? size.columns + marks.columns,
          rows: proposal.height ?? size.rows + marks.rows)
      var nextColumns = marks.columns
      var nextRows = marks.rows
      if axes.contains(.vertical), frame.columns > 1, frame.rows > 0,
        size.rows > frame.rows - marks.rows
      {
        nextColumns = 1
      }
      if axes.contains(.horizontal), frame.rows > 1, frame.columns > 0,
        size.columns > frame.columns - marks.columns
      {
        nextRows = 1
      }
      let next = TerminalSize(columns: nextColumns, rows: nextRows)
      guard next != marks else {
        break
      }
      marks = next
    }
    return measured
  }

  private func contentProposal(
    for proposal: ProposedSize, marks: TerminalSize
  ) -> ProposedSize {
    ProposedSize(
      width: axes.contains(.horizontal)
        ? nil : proposal.width.map { max($0 - marks.columns, 0) },
      height: axes.contains(.vertical)
        ? nil : proposal.height.map { max($0 - marks.rows, 0) }
    )
  }

  private func measuredContentSize(
    _ content: [Subviews.Subview],
    proposal: ProposedSize
  ) -> TerminalSize {
    var columns = 0
    var rows = 0
    for subview in content {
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
