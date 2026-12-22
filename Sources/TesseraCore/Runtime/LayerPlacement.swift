import TesseraTerminalCore

/// The side of its anchor a layer is on.
package enum LayerSide: Hashable, Sendable { case above, below }

/// The edge of its anchor a layer above or below it is level with.
package enum LayerAlignment: Hashable, Sendable { case leading, trailing }

/// The place on the surface of a layer that follows no control.
package enum LayerEdge: Hashable, Sendable { case bottom, center, leading, top, trailing }

/// Where a layer opens.
package enum LayerPlacement: Hashable, Sendable {
  /// Beside the caret of the view of this name, trying this side first.
  case atCaret(anchor: String, LayerSide)
  /// Beside the view of this name, trying this side first.
  case beside(anchor: String, LayerSide)
  /// Beside the view that owns the layer, or one named part of it, trying this side first
  /// and level with this edge of it.
  case besideOwner(part: String? = nil, LayerSide, alignment: LayerAlignment = .leading)
  case screen(LayerEdge)
}

/// The cells a placed layer gets.
package struct LayerFrame: Equatable, Sendable {
  /// With fewer rows than the layer asked for, its head and foot stay and its body
  /// scrolls.
  package let rect: Rect
  /// The side of the anchor the layer is on; nil on the surface's edge or over the anchor.
  package let side: LayerSide?

  package init(rect: Rect, side: LayerSide?) {
    self.rect = rect
    self.side = side
  }
}

extension LayerPlacement {
  private static func frame(
    size: TerminalSize, at edge: LayerEdge, of surface: Rect, avoiding: Rect?
  ) -> LayerFrame {
    var column = surface.origin.column + (surface.size.columns - size.columns) / 2
    var row = surface.origin.row + (surface.size.rows - size.rows) / 2
    switch edge {
    case .bottom:
      row = surface.maxRow - size.rows
      let atBottom = Rect(
        column: column, row: row, columns: size.columns, rows: size.rows)
      if let avoiding, atBottom.intersection(avoiding) != nil {
        row = surface.origin.row
      }
    case .center:
      break
    case .leading:
      column = surface.origin.column
    case .top:
      row = surface.origin.row
    case .trailing:
      column = surface.maxColumn - size.columns
    }
    return LayerFrame(
      rect: Rect(origin: TerminalPosition(column: column, row: row), size: size),
      side: nil
    )
  }

  /// Places a layer, or answers nil when none of it can be drawn.
  ///
  /// - Parameters:
  ///   - size: The size the layer asks for. It gets at most the surface's.
  ///   - anchor: The control or caret cell the layer follows, of which only the part on the
  ///     surface counts; nil when there is none. A `screen` placement ignores it.
  ///   - surface: The cells layers may cover. A `screen` layer that stays clear of an edge
  ///     or of a dock is given the surface without those rows.
  ///   - coversAnchorWhenShort: When neither side of the anchor has the rows, the layer
  ///     keeps its height and lies over the anchor instead of getting shorter.
  ///   - avoiding: Cells that a layer on the bottom edge must not cover; it goes to the top
  ///     edge instead.
  package func frame(
    size: TerminalSize,
    anchor: Rect?,
    surface: Rect,
    coversAnchorWhenShort: Bool = false,
    avoiding: Rect? = nil
  ) -> LayerFrame? {
    let size = TerminalSize(
      columns: min(size.columns, surface.size.columns),
      rows: min(size.rows, surface.size.rows)
    )
    guard size.columns > 0, size.rows > 0 else {
      return nil
    }

    let alignment: LayerAlignment
    let first: LayerSide
    switch self {
    case .atCaret(_, let side), .beside(_, let side):
      alignment = .leading
      first = side
    case .besideOwner(_, let side, let edge):
      alignment = edge
      first = side
    case .screen(let edge):
      return Self.frame(size: size, at: edge, of: surface, avoiding: avoiding)
    }

    guard let anchor = anchor?.intersection(surface) else {
      return nil
    }
    // Level with one edge of the anchor, moved left or right as far as it takes to fit.
    let level =
      switch alignment {
      case .leading: anchor.origin.column
      case .trailing: anchor.maxColumn - size.columns
      }
    let column = max(
      surface.origin.column, min(level, surface.maxColumn - size.columns))
    let below = surface.maxRow - anchor.maxRow
    let above = anchor.origin.row - surface.origin.row

    if coversAnchorWhenShort, size.rows > max(below, above) {
      // Under the anchor, moved up until the last row is on the surface.
      let row = min(anchor.maxRow, surface.maxRow - size.rows)
      return LayerFrame(
        rect: Rect(origin: TerminalPosition(column: column, row: row), size: size),
        side: nil
      )
    }

    let room = first == .below ? below : above
    let otherRoom = first == .below ? above : below
    let side: LayerSide =
      size.rows <= room || room >= otherRoom ? first : first == .below ? .above : .below
    let rows = min(size.rows, side == .below ? below : above)
    guard rows > 0 else {
      return nil
    }

    return LayerFrame(
      rect: Rect(
        column: column,
        row: side == .below ? anchor.maxRow : anchor.origin.row - rows,
        columns: size.columns,
        rows: rows
      ),
      side: side
    )
  }
}
