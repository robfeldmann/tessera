import TesseraTerminalCore

/// Where a scroll view that keeps its place in its content opens.
package enum ScrollPin: Equatable, Sendable {
  /// At the last row, which it follows as rows come in.
  case end
  /// At the offset it is given, the first row unless a program says another, let go of the
  /// end.
  case start
}

/// A child of a scroll view's content and the rows of the content it covers.
package struct ScrollChild: Equatable, Sendable {
  /// What tells the child from its siblings, and stays the child's while others come and
  /// go.
  package let id: _LayoutSubviewID
  /// The rows the child covers, counted from the content's first row.
  package let rows: Range<Int>

  package init(id: _LayoutSubviewID, rows: Range<Int>) {
    self.id = id
    self.rows = rows
  }
}

/// The content of a scroll view that keeps its place as rows come in below and are dropped
/// above: at the last row while it follows the end, and otherwise at the child at its top
/// edge.
///
/// A scroll view made to keep its place in the content asks it once it has measured it and
/// before it places it, so what is in sight stays in sight in the frame that brings the
/// change. Any other scroll view draws its content at the offset asked for.
///
/// The two states and what moves a view between them:
///
/// - It opens as ``scrollPin`` says, and a value that changes wins over whatever moved the
///   view: ``ScrollPin/end`` follows, ``ScrollPin/start`` lets go where the view stands.
/// - A move to the last row follows, and a move to any other row lets go, whether the wheel,
///   a key, a view brought into sight, or the program's binding makes it.
/// - It follows while all its content fits.
///
/// Nothing else moves it, so a taller viewport or a child removed below that brings the
/// last row into sight leaves a view that let go as it is. Where too few rows are left
/// below its child to fill the viewport, it draws the last row at the bottom edge and the
/// child further down, and the child is back at the top edge once the viewport is short
/// enough again. Rows that come in below meanwhile move nothing: the view then holds the
/// child it draws at its top edge instead.
package protocol _ScrollAnchoring: _LayoutView {
  /// Where the scroll view opens, or `nil` to be drawn at the offset asked for, as content
  /// that does not adopt the protocol is. A view whose pin is taken away stays at the
  /// offset it is drawn at.
  ///
  /// ``_LayoutView/_hasSameLayout(as:)`` compares it, so a new value lays the scroll view
  /// out again.
  var scrollPin: ScrollPin? { get }

  /// The children of the content from top to bottom, as its last measurement at `proposal`
  /// arranged them, with no two over the same row.
  ///
  /// The scroll view asks after it measures the content at `proposal`. That measurement may
  /// be one the graph kept, taken by an earlier value of this view, so the view notes the
  /// children as it measures in an object that outlives it, by proposal. It answers the
  /// array it noted: the scroll view compares it with the last one, which costs nothing
  /// while both share their storage.
  func _scrollChildren(at proposal: ProposedSize) -> [ScrollChild]
}

/// The offset a scroll view's node keeps, and how many moves the view has made.
package struct KeptScrollOffset: Equatable {
  package var offset = TerminalPosition(column: 0, row: 0)
  /// How many times ``_ScrollPortView/scroll(to:)`` moved a view whose content is a
  /// ``_ScrollAnchoring``. The offset drawn leaves the one asked for behind as rows come
  /// and go, so a move can ask for the offset last asked for, and this tells it from none.
  package var moves = 0
  /// Whether the last of those moves was made to the end by name, as the End key does,
  /// which follows the last row even if only the column had to change.
  package var isToEnd = false

  package init() {}
}

/// The place in its content that a scroll view which let go of the end keeps at its top
/// edge.
private enum ScrollPlace: Equatable {
  /// The child at `index`, with `rowsAbove` of its rows above the edge. The count is kept
  /// while the child has fewer rows than that, and is negative on a row between two
  /// children, which the lower one is held to.
  case child(index: Int, rowsAbove: Int)
  /// A row that no child ends below: any row of content that names no children.
  case row(Int)
}

/// How a scroll view whose content is a ``_ScrollAnchoring`` held its place at a layout,
/// which its next layout goes on from.
package struct ScrollAnchor: Equatable {
  /// The content's ``_ScrollAnchoring/scrollPin``.
  package let pin: ScrollPin?
  /// The children the layout placed, from top to bottom.
  package let children: [ScrollChild]
  /// The offset asked for, which the content was drawn away from if rows came or went
  /// since.
  let asked: TerminalPosition
  /// The ``KeptScrollOffset/moves`` the layout answered.
  let moves: Int
  /// The index in ``children`` of the lowest child that was ever in sight, the last child
  /// while the view follows; -1 when no child was.
  let furthest: Int
  /// The place the view holds among ``children``, which it is drawn away from where too
  /// few rows are left below it; `nil` while it follows.
  fileprivate let place: ScrollPlace?

  /// Whether the view follows the last row of its content.
  package var isFollowing: Bool { place == nil }

  /// How many children came in below the lowest one that was ever in sight.
  package var newBelow: Int { children.count - 1 - furthest }

  fileprivate init(
    pin: ScrollPin?, children: [ScrollChild], asked: TerminalPosition, moves: Int,
    furthest: Int, place: ScrollPlace?
  ) {
    self.pin = pin
    self.children = children
    self.asked = asked
    self.moves = moves
    self.furthest = furthest
    self.place = place
  }
}

extension ScrollPort {
  /// Sets the offset and ``anchor`` of this port, laid out after `last`, so the view keeps
  /// its place.
  ///
  /// A move is read against `last`, whose content the one who made it saw. An offset the
  /// program asked for without a move is read against this port's content, which the program
  /// has already changed.
  ///
  /// Where `last` could not draw the held place at the top edge, most often because too few
  /// rows were left below it, the place stays held until a change of the content would move
  /// the rows in sight. The row drawn at the top edge is the place from then on. A
  /// viewport resized in the same layout counts as resized before the content changed.
  package mutating func keepPlace(
    after last: ScrollPort?,
    pin: ScrollPin?,
    children: [ScrollChild],
    asked: TerminalPosition,
    kept: KeptScrollOffset
  ) {
    let end = maximumOffset.row
    let wanted = held(asked)
    var place: ScrollPlace?
    if let last, let anchor = last.anchor {
      let target = last.held(asked)
      let isMoved = anchor.moves != kept.moves
      let isSideways =
        !kept.isToEnd && target.row == last.offset.row
        && target.column != last.offset.column
      let movesRows = isMoved && !isSideways
      let isPlaced = !isMoved && anchor.asked.row != asked.row
      let follows: Bool
      if pin != anchor.pin || pin == nil {
        follows = pin == .end
      } else if isPlaced {
        follows = wanted.row == end
      } else if movesRows {
        follows = target.row == last.maximumOffset.row
      } else {
        follows = anchor.isFollowing
      }
      if follows {
        place = nil
      } else if isPlaced {
        place = ScrollPlace(row: max(asked.row, 0), in: children)
      } else {
        let lastPlace: ScrollPlace
        if !movesRows, let kept = anchor.place {
          lastPlace = kept
        } else {
          // A pin that lets go does so where the view stands.
          let row = movesRows ? target.row : last.offset.row
          lastPlace = ScrollPlace(row: row, in: anchor.children)
        }
        place = lastPlace.moved(from: anchor.children, to: children)
        // The top row the last content has at this size. Another width lays the rows out
        // anew, and none of them stays the row it was.
        let heldRow = lastPlace.row(in: anchor.children)
        let top = max(min(heldRow, last.contentSize.rows - viewportSize.rows), 0)
        if top != heldRow, last.viewportSize.columns == viewportSize.columns {
          let drawn = ScrollPlace(row: top, in: anchor.children)
            .moved(from: anchor.children, to: children)
          if row(drawnAt: drawn, in: children) != row(drawnAt: place, in: children) {
            place = drawn
          }
        }
      }
    } else if pin != .end {
      place = ScrollPlace(row: max(asked.row, 0), in: children)
    }
    if pin != nil {
      if end == 0 {
        place = nil
      } else if case .row(let row) = place {
        // Past the last child, where rows that came in below would move the view.
        place = ScrollPlace(row: min(row, end), in: children)
      }
    }
    offset = TerminalPosition(
      column: wanted.column, row: row(drawnAt: place, in: children))
    let inSight = children.count(above: offset.row + viewportSize.rows) - 1
    let furthest =
      place == nil
      ? children.count - 1
      : max(last?.anchor?.furthest(in: children) ?? -1, inSight)
    anchor = ScrollAnchor(
      pin: pin, children: children, asked: asked, moves: kept.moves,
      furthest: furthest, place: place)
  }

  /// The row of this port's content drawn at the top edge by a view that holds `place`, or
  /// that follows the last row when it is `nil`.
  private func row(drawnAt place: ScrollPlace?, in children: [ScrollChild]) -> Int {
    let end = maximumOffset.row
    return place.map { min(max($0.row(in: children), 0), end) } ?? end
  }
}

extension ScrollAnchor {
  /// The index among `current` of the child at ``furthest``, or of the nearest one above it
  /// that is still there; -1 when none is.
  fileprivate func furthest(in current: [ScrollChild]) -> Int {
    guard furthest >= 0, children != current else {
      return furthest
    }
    if let index = current.index(of: children[furthest].id, near: furthest) {
      return index
    }
    let indices = current.indicesByID()
    return children[..<furthest].reversed().lazy.compactMap { indices[$0.id] }.first ?? -1
  }
}

extension [ScrollChild] {
  /// How many children start above `row`.
  package func count(above row: Int) -> Int {
    var low = 0
    var high = count
    while low < high {
      let middle = low + (high - low) / 2
      if self[middle].rows.lowerBound < row {
        low = middle + 1
      } else {
        high = middle
      }
    }
    return low
  }

  /// The index of the child of `id`, looked for outward from `index`, where it was: rows
  /// dropped above a long content move it by few places.
  fileprivate func index(of id: _LayoutSubviewID, near index: Int) -> Int? {
    var before = Swift.min(index, count - 1)
    var after = before + 1
    while before >= 0 || after < count {
      if before >= 0 {
        if self[before].id == id {
          return before
        }
        before -= 1
      }
      if after < count {
        if self[after].id == id {
          return after
        }
        after += 1
      }
    }
    return nil
  }

  /// The index of every child, by its id.
  fileprivate func indicesByID() -> [_LayoutSubviewID: Int] {
    Dictionary(indices.lazy.map { (self[$0].id, $0) }) { first, _ in first }
  }
}

extension ScrollPlace {
  /// The place of `row` in content made of `children`.
  init(row: Int, in children: [ScrollChild]) {
    var low = 0
    var high = children.count
    while low < high {
      let middle = low + (high - low) / 2
      if children[middle].rows.upperBound > row {
        high = middle
      } else {
        low = middle + 1
      }
    }
    self =
      low < children.count
      ? .child(index: low, rowsAbove: row - children[low].rows.lowerBound) : .row(row)
  }

  /// The row of content made of `children` that is at the place: the child's last row while
  /// it has too few.
  func row(in children: [ScrollChild]) -> Int {
    switch self {
    case .child(let index, let rowsAbove):
      let rows = children[index].rows
      return rows.lowerBound + min(rowsAbove, max(rows.count - 1, 0))
    case .row(let row): return row
    }
  }

  /// This place among `old`, among `current`: the same child, with the same rows above the
  /// edge. When the child is gone, the next child that is still there takes the edge.
  func moved(from old: [ScrollChild], to current: [ScrollChild]) -> Self {
    guard old != current else {
      return self
    }
    guard case .child(let index, let rowsAbove) = self, !current.isEmpty else {
      return Self(row: row(in: old), in: current)
    }
    if let index = current.index(of: old[index].id, near: index) {
      return .child(index: index, rowsAbove: rowsAbove)
    }
    let indices = current.indicesByID()
    for later in old[(index + 1)...] {
      if let index = indices[later.id] {
        return .child(index: index, rowsAbove: 0)
      }
    }
    for earlier in old[..<index].reversed() {
      if let index = indices[earlier.id] {
        return Self(row: current[index].rows.upperBound, in: current)
      }
    }
    return Self(row: row(in: old), in: current)
  }
}
