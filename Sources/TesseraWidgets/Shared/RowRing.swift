@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A line inside a ring of rows, and the row it is of. A header or a separator is of no
/// row, and a row can take more lines than one.
protocol RowRingLine {
  /// The id of the line's row, `nil` for a header or a separator.
  var rowID: String? { get }
  /// Whether the line is of a row that can be chosen.
  var isEnabled: Bool { get }
  /// Whether the line is the first of its row.
  var isFirst: Bool { get }
}

/// What a ring of rows does with its lines: it scrolls them under its top side, keeps the
/// row at the cursor in sight, pages over the rows that can be chosen, takes the pointer
/// and draws its thumb over the right side.
enum RowRing {
  /// Where a ring is scrolled to.
  struct Position: Equatable, Sendable {
    /// What the scroll last brought into view, and after which key.
    private struct Sight: Equatable {
      var row: String?
      var keyMoves: Int
    }

    var scroll = ListScroll()
    private var revealed: Sight?
    /// The line the row at the cursor started on.
    private var line: Int?
    /// The lines there was room for, so that a smaller window can bring the row back.
    private var visible = 0

    /// Brings the row with id `cursor` into view after a move of the cursor, a key that
    /// moved nothing, a smaller window and a change of the lines that moves a row in view,
    /// and holds the scroll to the lines otherwise. The first row brought into view takes
    /// the middle of the ring when `centersFirst`, and the least scroll shows it when not.
    mutating func reconcile(
      _ lines: [some RowRingLine], cursor: String?, keyMoves: Int, visible: Int,
      centersFirst: Bool = false
    ) {
      let count = lines.count
      let sight = Sight(row: cursor, keyMoves: keyMoves)
      let first = RowRing.line(of: cursor, in: lines)
      let hasShrunk = visible < self.visible
      // Rows above can change their height, which moves this one under a scroll that stays.
      // One the wheel took out of view stays there.
      let hasMoved =
        line.map { line in
          line != first && (scroll.offset..<scroll.offset + self.visible).contains(line)
        } ?? false
      line = first
      self.visible = visible
      guard revealed != sight || hasShrunk || hasMoved, let first else {
        scroll = scroll.clamped(count: count, visible: visible)
        return
      }
      if centersFirst, revealed == nil {
        scroll = ListScroll(offset: first - max(visible - 1, 0) / 2)
      }
      revealed = sight
      // The last line of the row first, so a ring too short for both keeps the first.
      let last = lines.lastIndex { $0.rowID == cursor } ?? first
      scroll =
        scroll
        .revealing(last, count: count, visible: visible)
        .revealing(first, count: count, visible: visible)
    }
  }

  /// The line the row with id `id` starts on.
  static func line(of id: String?, in lines: [some RowRingLine]) -> Int? {
    id.flatMap { id in lines.firstIndex { $0.rowID == id } }
  }

  /// The lines in view when `scroll` shows `visible` of `count` lines.
  static func view(of count: Int, at scroll: ListScroll, visible: Int) -> Range<Int> {
    let offset = scroll.clamped(count: count, visible: visible).offset
    return offset..<min(offset + visible, count)
  }

  /// The lines of each row in `view`, those of one row together.
  static func rows(
    _ lines: [some RowRingLine], in view: Range<Int>
  ) -> some Sequence<Range<Int>> {
    view.lazy.compactMap { index -> Range<Int>? in
      guard index == view.lowerBound || lines[index].isFirst, lines[index].rowID != nil
      else {
        return nil
      }
      var end = index + 1
      while view.contains(end), !lines[end].isFirst {
        end += 1
      }
      return index..<end
    }
  }

  /// The rows a page moves, the enabled rows wholly in view and at least one; `0` while
  /// every line is in view.
  static func page(
    _ lines: [some RowRingLine], at scroll: ListScroll, visible: Int
  ) -> Int {
    guard lines.count > visible else {
      return 0
    }
    let view = view(of: lines.count, at: scroll, visible: visible)
    let rows = view.count { index in
      guard lines[index].isFirst, lines[index].rowID != nil, lines[index].isEnabled
      else {
        return false
      }
      return index + 1 == lines.count || lines[index + 1].isFirst
        || view.contains(index + 1)
    }
    return max(rows, 1)
  }

  /// The page keys of a ring that moves `rows` rows a page, named in `wording`; none when
  /// `rows` is `0`.
  static func pageKeys(_ rows: Int, wording: Wording) -> [KeyDeclaration] {
    guard rows > 0 else {
      return []
    }
    return [
      KeyDeclaration(
        KeyPattern(.pageUp), label: wording.legend.page, event: MenuEvent.page(-rows)),
      KeyDeclaration(
        KeyPattern(.pageDown), label: wording.legend.page, event: MenuEvent.page(rows)),
    ]
  }

  /// What `pointer` does over a ring whose lines start under `head` lines below its top
  /// side: a move points at the enabled row under it, a press chooses that row and is
  /// taken anywhere else, and the wheel scrolls.
  static func describedEvent(
    for pointer: PointerEvent, _ lines: [some RowRingLine], at scroll: ListScroll,
    head: Int = 0
  ) -> DescribedEvent? {
    guard pointer.isInside else {
      return nil
    }
    let visible = max(pointer.size.rows - 2 - head, 0)
    let row = pointer.position.row - 1 - head
    let index = scroll.clamped(count: lines.count, visible: visible).offset + row
    let target =
      (1..<pointer.size.columns - 1).contains(pointer.position.column)
        && (0..<visible).contains(row) && lines.indices.contains(index)
        && lines[index].isEnabled
      ? lines[index].rowID : nil
    switch pointer.kind {
    case .move:
      return target.map { OwnedMenuEvent.point($0).described }
    case .press(.left):
      return (target.map(OwnedMenuEvent.select) ?? .consume).described
    case .scroll(let direction):
      let rows = direction == .down ? ListScroll.wheelRows : -ListScroll.wheelRows
      return direction == .down || direction == .up ? MenuEvent.scroll(rows) : nil
    default:
      return nil
    }
  }

  /// Draws the thumb of a ring of `count` lines that shows `visible` of them from
  /// `offset`, over the right side from `row` down. A ring that shows every line has none.
  static func drawThumb(
    in canvas: inout CellCanvas, column: Int, row: Int, count: Int, visible: Int,
    offset: Int, style: Style, charset: Charset, glyph: String? = nil
  ) {
    guard count > visible else {
      return
    }
    let thumb = ScrollThumb(
      track: visible, content: count, viewport: visible, offset: offset)
    let glyph = glyph ?? (charset == .ascii ? "#" : "█")
    for line in thumb.start..<thumb.start + thumb.length {
      canvas.put(glyph, column: column, row: row + line, style: style)
    }
  }
}
