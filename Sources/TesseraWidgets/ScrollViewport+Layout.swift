import TesseraCore
import TesseraLayout
import TesseraTerminalCore

extension ScrollViewport: _RowTakingView {
  func _takesRows(in environment: EnvironmentValues) -> Bool {
    axes.contains(.vertical)
  }
}

/// What a scroll view scrolls is offered no length to fill.
extension ScrollViewport: _FillingView {
  var _fillingIndex: Int? { nil }

  func _filledAxes(holding content: _FilledAxes) -> _FilledAxes { [] }
}

extension ScrollViewport {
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
    offset ?? nodeOffset?.wrappedValue.offset ?? TerminalPosition(column: 0, row: 0)
  }

  package func _layoutValue(for key: ObjectIdentifier) -> Any? {
    guard axes.contains(.vertical) else {
      return nil
    }
    return key == ObjectIdentifier(ScrollsRowsKey.self) ? true : nil
  }

  package func _hasSameLayoutValues(as other: any View) -> Bool {
    (other as? Self)?.axes.contains(.vertical) == axes.contains(.vertical)
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return axes == other.axes && offset == other.offset && pane == other.pane
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    // A box holds the content only through this view, so a scroll view inside the
    // content rides no box beyond this one, unless this one leaves it to scroll.
    var contentEnvironment = environment
    if contentEnvironment.hasScrollEdgeHost, pane?.fillsOffer != true {
      contentEnvironment.hasScrollEdgeHost = false
    }
    // A builder may give any number of views, under modifiers that do not say how many,
    // so one node stacks them. It keeps what it measures, so a move of the view does not
    // stack them again. Content given whole to keep a place in is one view already.
    if keepsPlace {
      _visitLayoutChildren(
        content,
        in: contentEnvironment,
        environmentOverrides: environmentOverrides,
        visit
      )
    } else {
      // A `Divider` or a `Spacer` among them follows the column, not a stack around the
      // view.
      contentEnvironment._stackAxis = .vertical
      _visitLayoutChildren(
        _Stacked(holding: content),
        in: contentEnvironment,
        environmentOverrides: environmentOverrides + [.named("stackAxis")],
        visit
      )
    }
    if environment.scrollIndicatorVisibility != .hidden {
      visitMarks(in: environment, environmentOverrides: environmentOverrides, visit)
    }
    if let pane {
      visitParts(
        of: pane, in: environment, environmentOverrides: environmentOverrides, visit)
    }
  }

  private func visitMarks(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    let reader = nodePort ?? { nil }
    let placement =
      environment.askedScrollIndicatorPlacement ?? (pane == nil ? .reserved : .border)
    if axes.contains(.vertical), environment.hasScrollEdgeHost, placement == .border {
      visit(
        _ViewChild(
          slot: .explicit("scroll.mark.edge"),
          view: ScrollEdgeMark(port: reader),
          environment: environment,
          environmentOverrides: environmentOverrides
        ))
    } else if axes.contains(.vertical) {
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

  /// Visits what `pane` draws over the rows in sight: the edges first, which recolour the
  /// row the pill or the chip then lies on.
  private func visitParts(
    of pane: ScrollPane,
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    if pane.fades {
      for part in [ScrollPane.Part.top, .bottom] {
        visit(
          _ViewChild(
            slot: .explicit(part == .top ? "scroll.edge.top" : "scroll.edge.bottom"),
            view: ScrollFade(part: part),
            environment: environment,
            environmentOverrides: environmentOverrides
          ))
      }
    }
    if pane.follows {
      visit(
        _ViewChild(
          slot: .explicit("scroll.tag.gap"), view: ScrollTagGap(),
          environment: environment,
          environmentOverrides: environmentOverrides))
    }
    if pane.follows || pane.fades {
      let reader = nodePort ?? { nil }
      visit(
        _ViewChild(
          slot: .explicit("scroll.tag"),
          view: ScrollTagButton(pane: pane, port: reader) { event in
            // The port this view was visited with is as old as its last update.
            var view = self
            view.port = reader()
            return view.receive(event)
          },
          environment: environment,
          environmentOverrides: environmentOverrides
        ))
    }
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let mostRows = pane?.mostRows ?? .max
    let offered = proposal.height.map { min($0, mostRows) }
    // With no height on offer, a cap still decides what the content scrolls in.
    let proposal = proposal.with(height: offered ?? pane?.mostRows)
    let measured = resolved(Subviews(subviews), proposal: proposal, viewport: nil)
    let rows = measured.content.rows + measured.marks.rows
    // A view takes more rows than its content only if it scrolls them, under no greatest
    // height of its own, or is the pane of a split.
    let fills =
      pane?.fillsOffer == true || axes.contains(.vertical) && pane?.isLimited != true
    return TerminalSize(
      columns: proposal.width ?? measured.content.columns + measured.marks.columns,
      rows: fills ? offered ?? rows : min(rows, offered ?? mostRows)
    )
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    let all = Subviews(subviews)
    let content = all.filter(\.isContent)
    let measured = resolved(all, proposal: proposal, viewport: bounds.size)
    let port = port(of: measured, in: bounds, subviews: all)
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
      if let part = subview[ScrollPane.PartKey.self] {
        // Left unplaced, a part draws nothing and takes no press.
        if let frame = pane?.frame(of: part, over: port) {
          subview.place(
            at: TerminalPosition(
              column: bounds.origin.column + frame.origin.column,
              row: bounds.origin.row + frame.origin.row),
            proposal: ProposedSize(
              width: frame.size.columns, height: frame.size.rows))
        }
        continue
      }
      if subview[ScrollEdgeMarkKey.self] {
        // Riding the box's edge, the mark takes no columns and the viewport's rows while
        // the content overflows them, so the box draws the thumb beside those rows. When
        // another scroll view holds the edge, it draws in the column it keeps.
        let keepsColumn = measured.marks.columns > 0
        let overflows =
          port.viewportSize.rows > 0 && port.contentSize.rows > port.viewportSize.rows
        subview.place(
          at: TerminalPosition(
            column: bounds.origin.column + (keepsColumn ? port.viewportSize.columns : 0),
            row: bounds.origin.row),
          proposal: ProposedSize(
            width: measured.marks.columns,
            height: overflows || keepsColumn ? port.viewportSize.rows : 0))
        continue
      }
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
    let all = Subviews(subviews)
    return port(
      of: resolved(all, proposal: proposal, viewport: bounds.size), in: bounds,
      subviews: all)
  }

  private func port(
    of measured: Measured, in bounds: Rect, subviews: Subviews
  ) -> ScrollPort {
    var port = ScrollPort(
      offset: TerminalPosition(column: 0, row: 0),
      contentSize: measured.content,
      viewportSize: TerminalSize(
        columns: max(bounds.size.columns - measured.marks.columns, 0),
        rows: max(bounds.size.rows - measured.marks.rows, 0)),
      scrollsRows: axes.contains(.vertical),
      scrollsColumns: axes.contains(.horizontal)
    )
    if keepsPlace, port.scrollsRows, let content = content as? any _ScrollAnchoring,
      content.scrollPin != nil || self.port?.anchor != nil
    {
      let pin = content.scrollPin
      port.keepPlace(
        after: self.port,
        pin: pin,
        children: pin == nil ? [] : content._scrollChildren(at: measured.proposal),
        asked: askedOffset,
        kept: nodeOffset?.wrappedValue ?? KeptScrollOffset())
    } else {
      port.offset = port.held(askedOffset)
    }
    if let pane, pane.fades, !pane.follows, let content = content as? any _ScrollAnchoring
    {
      let children = content._scrollChildren(at: measured.proposal)
      port.childrenBelow =
        children.count - children.count(above: port.offset.row + port.viewportSize.rows)
    }
    // A mark that keeps a column of its own stands between the rows and any ring.
    port.isBesideRing =
      pane?.follows == true && measured.marks.columns == 0
      && subviews.contains {
        $0[ScrollEdgeMarkKey.self] && $0[_ScrollEdgeBesideRingKey.self]
      }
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
    let content = subviews.filter(\.isContent)
    // A scroll view whose box edge another holds keeps a column as a reserved one does.
    let marksRows = subviews.contains {
      $0[ScrollMarkAxisKey.self] == .vertical
        || ($0[ScrollEdgeMarkKey.self] && $0[_ScrollEdgeTakenKey.self])
    }
    let marksColumns = subviews.contains { $0[ScrollMarkAxisKey.self] == .horizontal }
    var marks = TerminalSize(columns: 0, rows: 0)
    var measured = Measured(
      content: TerminalSize(columns: 0, rows: 0), marks: marks, proposal: proposal)
    for _ in 0..<3 {
      let childProposal = contentProposal(for: proposal, marks: marks)
      let size = measuredContentSize(content, proposal: childProposal)
      measured = Measured(content: size, marks: marks, proposal: childProposal)
      guard marksRows || marksColumns else {
        break
      }
      let frame =
        viewport
        ?? TerminalSize(
          columns: proposal.width ?? size.columns + marks.columns,
          rows: proposal.height ?? size.rows + marks.rows)
      var nextColumns = marks.columns
      var nextRows = marks.rows
      if marksRows, frame.columns > 1 || (viewport == nil && proposal.width == nil),
        frame.rows > 0,
        size.rows > frame.rows - marks.rows
      {
        nextColumns = 1
      }
      if marksColumns, frame.rows > 1 || (viewport == nil && proposal.height == nil),
        frame.columns > 0,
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
    func columns(of offered: Int?) -> Int? {
      axes.contains(.horizontal) ? nil : offered.map { max($0 - marks.columns, 0) }
    }
    func rows(of offered: Int?) -> Int? {
      offered.map { max($0 - marks.rows, 0) }
    }
    let scrollsRows = axes.contains(.vertical)
    let isPane = pane?.fillsOffer == true
    var offer = ProposedSize(
      width: columns(of: proposal.width),
      height: scrollsRows ? nil : rows(of: proposal.height))
    // The content of a pane may have more rows than the pane, so it is told the pane's
    // height, not offered it.
    if scrollsRows, isPane {
      offer.givenHeight = rows(of: proposal.height).map {
        GivenHeight(rows: $0, by: .pane)
      }
    } else if !scrollsRows {
      // Rows that do not scroll are laid out as if the view were not there.
      offer.givenHeight = proposal.givenHeight?.inset(rows: marks.rows)
        .capped(to: offer.height)
    }
    offer.fractionBase = FractionBase(
      width: columns(of: proposal.fractionBase.width),
      height: scrollsRows && !isPane ? nil : rows(of: proposal.fractionBase.height))
    return offer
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

extension Subviews.Subview {
  /// Whether the subview is the scroll view's content rather than one of its marks or a
  /// part of its pane.
  fileprivate var isContent: Bool {
    self[ScrollMarkAxisKey.self] == nil && !self[ScrollEdgeMarkKey.self]
      && self[ScrollPane.PartKey.self] == nil
  }
}
