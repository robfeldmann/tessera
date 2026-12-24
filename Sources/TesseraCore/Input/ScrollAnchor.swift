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
package struct ScrollChild: Equatable {
  /// What tells the child from its siblings, and stays the child's while others come and
  /// go.
  package let id: AnyHashable
  /// The rows the child covers, counted from the content's first row.
  package let rows: Range<Int>

  package init(id: AnyHashable, rows: Range<Int>) {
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
/// last row into sight leaves a view that let go as it is.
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

  package init() {}
}

/// How a scroll view whose content is a ``_ScrollAnchoring`` held its place at a layout,
/// which its next layout goes on from.
package struct ScrollAnchor: Equatable {
  /// Whether the view follows the last row of its content.
  package let isFollowing: Bool
  /// The content's ``_ScrollAnchoring/scrollPin``.
  package let pin: ScrollPin?
  /// The children the layout placed, from top to bottom.
  package let children: [ScrollChild]
  /// The offset asked for, which the content was drawn away from if rows came or went
  /// since.
  let asked: TerminalPosition
  /// The ``KeptScrollOffset/moves`` the layout answered.
  let moves: Int
}

extension ScrollPort {
  /// Sets the offset and ``anchor`` of this port, laid out after `last`, so the view keeps
  /// its place.
  ///
  /// A move is read against `last`, whose content the one who made it saw. An offset the
  /// program asked for without a move is read against this port's content, which the program
  /// has already changed.
  package mutating func keepPlace(
    after last: ScrollPort?,
    pin: ScrollPin?,
    children: [ScrollChild],
    asked: TerminalPosition,
    moves: Int
  ) {
    let end = maximumOffset.row
    let wanted = held(asked)
    var row = wanted.row
    var follows = pin == .end
    if let last, let anchor = last.anchor {
      let isMoved = anchor.moves != moves
      let isPlaced = !isMoved && anchor.asked.row != asked.row
      let target = isMoved ? last.held(asked) : last.offset
      let isSideways =
        target.row == last.offset.row && target.column != last.offset.column
      if pin != nil, anchor.pin == pin {
        if isPlaced {
          follows = wanted.row == end
        } else if isMoved, !isSideways {
          follows = target.row == last.maximumOffset.row
        } else {
          follows = anchor.isFollowing
        }
      }
      if !isPlaced, !follows {
        row = min(max(anchor.row(at: target.row, in: children), 0), end)
      }
    }
    if pin != nil, end == 0 {
      follows = true
    }
    offset = TerminalPosition(column: wanted.column, row: follows ? end : row)
    anchor = ScrollAnchor(
      isFollowing: follows, pin: pin, children: children, asked: asked, moves: moves)
  }
}

extension ScrollAnchor {
  /// The index of the first of `children` that ends below the top of `row`.
  private static func firstIndex(
    endingBelow row: Int, in children: [ScrollChild]
  ) -> Int? {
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
    return low < children.count ? low : nil
  }

  /// The child of `id` in `children`, looked for outward from `index`, where it was: rows
  /// dropped above a long content move it by few places.
  private static func child(
    _ id: AnyHashable, near index: Int, in children: [ScrollChild]
  ) -> ScrollChild? {
    var before = min(index, children.count - 1)
    var after = before + 1
    while before >= 0 || after < children.count {
      if before >= 0 {
        if children[before].id == id {
          return children[before]
        }
        before -= 1
      }
      if after < children.count {
        if children[after].id == id {
          return children[after]
        }
        after += 1
      }
    }
    return nil
  }

  /// The row of content made of `current` that keeps at the top edge what `row` of this
  /// anchor's content has there: the same row of the same child, or the child's last row if
  /// it is shorter now. When the child is gone, the next child that is still there takes the
  /// edge.
  fileprivate func row(at row: Int, in current: [ScrollChild]) -> Int {
    guard children != current, let index = Self.firstIndex(endingBelow: row, in: children)
    else {
      return row
    }
    let held = children[index]
    if let child = Self.child(held.id, near: index, in: current) {
      // Negative on a row between two children, which the lower one is held to.
      let above = row - held.rows.lowerBound
      return child.rows.lowerBound + min(above, max(child.rows.count - 1, 0))
    }
    let currentRows = Dictionary(
      current.lazy.map { ($0.id, $0.rows) }
    ) { first, _ in first }
    for later in children[(index + 1)...] {
      if let rows = currentRows[later.id] {
        return rows.lowerBound
      }
    }
    for earlier in children[..<index].reversed() {
      if let rows = currentRows[earlier.id] {
        return rows.upperBound
      }
    }
    return row
  }
}
