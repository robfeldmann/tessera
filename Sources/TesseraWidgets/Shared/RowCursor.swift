import TesseraCore
import TesseraTerminalInput

/// A move of the current row of a list of rows, some of which cannot be chosen.
package enum RowMove: Equatable, Sendable {
  /// To the first row that can be chosen.
  case first
  /// To the last row that can be chosen.
  case last
  /// To the next row that can be chosen.
  case next
  /// To the row this many rows further down, or the first one that can be chosen after it.
  case pageDown(Int)
  /// To the row this many rows further up, or the first one that can be chosen before it.
  case pageUp(Int)
  /// To the previous row that can be chosen.
  case previous
}

/// Where the current row of a list goes when a person moves it: the rows are told apart
/// only by whether they can be chosen, so the same rule serves a list, a menu or a table.
package enum RowCursor {
  /// The row a click last acted on and where it stood, which a further press of that
  /// click has to find there still.
  struct PressedRow: Equatable, Sendable {
    var place: Int
    var key: ValueKey

    /// Whether `pointer` is a press of the same click after this row left its place, where
    /// `keyAt` says which row stands at a place, `nil` for none. Such a press is the rest
    /// of the click, and ``rest`` is what it sends.
    func hasLeft(_ pointer: PointerEvent, keyAt: (Int) -> ValueKey?) -> Bool {
      guard case .press = pointer.kind, pointer.isNearLastPress else {
        return false
      }
      return keyAt(place) != key
    }
  }

  /// The event a key sends when it moves no row, as ↓ does on the last row.
  ///
  /// The key still stands in the key legend, but a kind answers this event `.ignored`
  /// unless it has rows to bring back to its current row, so the key goes on to the views
  /// around the kind: a scroll view scrolls, and a program's own key handler hears it. A
  /// kind sends it for every key that moves nothing, the page keys, Home and End and the
  /// letters among them, and for a kind with no rows or no current row to move from.
  package static let stay = DescribedEvent(name: "move", value: .name("stay"))

  /// The event a press sends when it is the rest of a click whose row has left: the kind
  /// takes it and does nothing.
  package static let rest = DescribedEvent(name: "consume")

  /// The row `move` goes to from `current` over rows of which `enabled` says which can be
  /// chosen, or `nil` when no row can be reached that way: a move past the first or the
  /// last row, a list with nothing to choose, or a row that is already the one asked for.
  /// With no current row, `next` goes to the first row that can be chosen, a page down goes
  /// where it would from just before the first row (the row `rows - 1`, or the first one
  /// that can be chosen after it, else the last one that can), and `previous` and the pages
  /// up go nowhere.
  package static func target(
    _ move: RowMove, from current: Int?, enabled: [Bool]
  ) -> Int? {
    target(move, from: current, count: enabled.count) { enabled[$0] }
  }

  /// The row `move` goes to from `current` over `count` rows, as
  /// ``target(_:from:enabled:)`` says, asking `isEnabled` only of the rows it comes to.
  package static func target(
    _ move: RowMove, from current: Int?, count: Int, isEnabled: (Int) -> Bool
  ) -> Int? {
    func first(from row: Int) -> Int? {
      row < count ? (row..<count).first(where: isEnabled) : nil
    }
    func last(through row: Int) -> Int? {
      row >= 0 ? (0...row).last(where: isEnabled) : nil
    }
    let target: Int?
    switch move {
    case .first:
      target = first(from: 0)
    case .last:
      target = last(through: count - 1)
    case .next:
      target = first(from: current.map { $0 + 1 } ?? 0)
    case .previous:
      target = current.flatMap { last(through: $0 - 1) }
    case .pageDown(let rows):
      let start = max(min((current ?? -1) + max(rows, 1), count - 1), 0)
      target = first(from: start) ?? last(through: start - 1)
    case .pageUp(let rows):
      guard let current else {
        return nil
      }
      let start = min(max(current - max(rows, 1), 0), count - 1)
      target = last(through: start) ?? first(from: start + 1)
    }
    return target == current ? nil : target
  }
}

/// How far a capped list has scrolled: the index of its first row in view.
///
/// A list holds it as its own state, and each change is a pure step from the value to the
/// next, so the steps can be checked without a terminal. Every step clamps to the rows the
/// list has, so a list that loses rows never shows past its last.
package struct ListScroll: Equatable, Sendable {
  /// How many rows a notch of the wheel scrolls.
  package static let wheelRows = 3

  /// The index of the first row in view.
  package var offset: Int

  /// A list scrolled to its first row, or to `offset`.
  package init(offset: Int = 0) {
    self.offset = offset
  }

  /// This scroll held to the rows of a list of `count` rows with `visible` in view.
  package func clamped(count: Int, visible: Int) -> Self {
    Self(offset: min(max(offset, 0), max(count - visible, 0)))
  }

  /// This scroll moved the least distance that brings row `row` into view.
  package func revealing(_ row: Int, count: Int, visible: Int) -> Self {
    guard visible > 0, (0..<count).contains(row) else {
      return clamped(count: count, visible: visible)
    }
    var moved = self
    if row < offset {
      moved.offset = row
    } else if row >= offset + visible {
      moved.offset = row - visible + 1
    }
    return moved.clamped(count: count, visible: visible)
  }

  /// This scroll moved `rows` rows down, or up when `rows` is negative.
  package func scrolled(by rows: Int, count: Int, visible: Int) -> Self {
    Self(offset: offset + rows).clamped(count: count, visible: visible)
  }
}

/// The rows of a table or a tree that show at a height: the first and how many, and whether
/// the rows overflow the height, so that the view scrolls them and draws its scroll mark.
struct RowWindow: Equatable, Sendable {
  /// The index of the first row in view.
  var first: Int
  /// How many rows are in view.
  var count: Int
  /// Whether some row is out of view.
  var overflows: Bool

  /// Every one of `count` rows in view.
  init(all count: Int) {
    self.init(first: 0, count: count, overflows: false)
  }

  init(first: Int, count: Int, overflows: Bool) {
    self.first = first
    self.count = count
    self.overflows = overflows
  }

  /// The window over `count` rows with `room` rows of height: every row when `room` is `nil`
  /// or the rows fit, else the rows from `scroll`, moved the least distance that shows the
  /// row at `cursor` when `revealsCursor` and held to the rows otherwise.
  init(count: Int, room: Int?, scroll: ListScroll, cursor: Int?, revealsCursor: Bool) {
    guard let room, count > max(room, 0) else {
      self.init(all: count)
      return
    }
    let visible = max(room, 0)
    let held =
      if revealsCursor, let cursor {
        scroll.revealing(cursor, count: count, visible: visible)
      } else {
        scroll.clamped(count: count, visible: visible)
      }
    self.init(first: held.offset, count: visible, overflows: true)
  }
}

/// The thumb of a scroll indicator over a track.
package struct ScrollThumb: Equatable, Sendable {
  /// The cells of track before the thumb.
  package var start: Int
  /// The cells of the thumb.
  package var length: Int

  /// The thumb on a track of `track` cells for a viewport of `viewport` cells over
  /// `content` cells, scrolled to `offset`: it is as long as the share of the content in
  /// view, at least one cell, and touches each end of the track at the first and the last
  /// offset.
  package init(track: Int, content: Int, viewport: Int, offset: Int) {
    let track = max(track, 0)
    guard track > 0 else {
      self.init(start: 0, length: 0)
      return
    }
    let content = max(content, 1)
    let viewport = min(max(viewport, 0), content)
    let span = content - viewport
    let offset = min(max(offset, 0), span)
    let length = min(max(Self.share(of: viewport, in: content, over: track), 1), track)
    self.init(
      start: Self.share(of: offset, in: max(span, 1), over: track - length),
      length: length)
  }

  /// The thumb of `length` cells after `start` cells of track.
  package init(start: Int, length: Int) {
    self.start = start
    self.length = length
  }

  /// `track * part / whole` rounded down, from a product that cannot wrap: `part` is
  /// at most `whole`, so the quotient is at most `track`.
  private static func share(of part: Int, in whole: Int, over track: Int) -> Int {
    let product = track.multipliedFullWidth(by: part)
    return whole.dividingFullWidth(product).quotient
  }
}
