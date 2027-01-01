import TesseraTerminalCore

/// The side of its anchor a layer is on.
package enum LayerSide: Hashable, Sendable { case above, below }

/// The edge of its anchor a layer above or below it is level with.
package enum LayerAlignment: Hashable, Sendable { case leading, trailing }

/// The place on the surface of a layer that follows no control.
package enum LayerEdge: Hashable, Sendable { case bottom, center, leading, top, trailing }

/// Where a layer opens.
package enum LayerPlacement: Hashable, Sendable {
  /// Level with one part of the view that owns the layer: past its trailing side,
  /// else past its leading side, else above or below it, whichever has more room, so the
  /// part stays in sight.
  ///
  /// - Parameters:
  ///   - id: The `id` prop the part is described with, so two parts of one label stay
  ///     apart. While the owner describes no part with it, the layer is not drawn and the
  ///     owner is asked to close it, its anchor hidden; of two parts with it, the first
  ///     places the layer.
  ///   - clearance: The cells left between the part and a layer beside it.
  ///   - raised: The rows by which a layer beside the part starts above the part's first
  ///     row. It moves up further when its last row would be off the surface.
  ///   - inset: The cells by which a layer above or below the part ends short of the
  ///     part's trailing edge.
  case alongsideOwner(id: String, clearance: Int = 0, raised: Int = 0, inset: Int = 0)
  /// Beside the row of the caret in the view of this name, at that view's leading edge,
  /// trying this side first. With no view of the name, or none of its cells showing a
  /// caret, the layer is not drawn.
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
  /// The side of the anchor the layer is above or below; nil when it is on neither.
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

  /// The place of a layer of `size`, which fits the surface, level with `part`.
  private static func frame(
    size: TerminalSize, alongside part: Rect, of surface: Rect, clearance: Int,
    raised: Int, inset: Int
  ) -> LayerFrame? {
    let trailing = part.maxColumn + clearance
    let leading = part.origin.column - clearance - size.columns
    let fitsTrailing = trailing + size.columns <= surface.maxColumn
    if fitsTrailing || leading >= surface.origin.column {
      let row = max(
        surface.origin.row,
        min(part.origin.row - raised, surface.maxRow - size.rows))
      return LayerFrame(
        rect: Rect(
          origin: TerminalPosition(column: fitsTrailing ? trailing : leading, row: row),
          size: size),
        side: nil
      )
    }

    let below = surface.maxRow - part.maxRow
    let above = part.origin.row - surface.origin.row
    let side: LayerSide = below >= above ? .below : .above
    let rows = min(size.rows, side == .below ? below : above)
    guard rows > 0 else {
      return nil
    }
    let column = max(
      surface.origin.column,
      min(part.maxColumn - inset - size.columns, surface.maxColumn - size.columns))
    return LayerFrame(
      rect: Rect(
        column: column,
        row: side == .below ? part.maxRow : part.origin.row - rows,
        columns: size.columns,
        rows: rows
      ),
      side: side
    )
  }

  /// Places a layer, or answers nil when none of it can be drawn.
  ///
  /// - Parameters:
  ///   - size: The size the layer asks for. It gets at most the surface's.
  ///   - anchor: The control or caret cell the layer follows, of which only the part on the
  ///     surface counts; nil when there is none. A `screen` placement ignores it.
  ///   - surface: The cells layers may cover. A `screen` layer that stays clear of an edge
  ///     or of the window's insets is given the surface without those rows.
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
    case .alongsideOwner(_, let clearance, let raised, let inset):
      guard let part = anchor?.intersection(surface) else {
        return nil
      }
      return Self.frame(
        size: size, alongside: part, of: surface, clearance: clearance, raised: raised,
        inset: inset)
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
