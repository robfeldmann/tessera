import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// One cell of a drawn bar, ring or block grid: the text it writes and the role it draws
/// in, none for a blank.
struct BarCell: Equatable {
  /// A blank in the default style.
  static let blank = Self(text: " ", role: nil)

  var text: String
  var role: StyleRole?
}

/// A span of a bar, in the order the parts stack.
struct BarPart: Equatable {
  /// How much of the whole the part takes, from 0 to 1.
  var fraction: Double
  /// The role it draws in.
  var role: StyleRole
  /// Whether it draws the hatch glyph.
  var hatched = false
  /// Whether it is a gap of empty track.
  var gap = false
}

/// A tick or an icon on a bar's track.
struct BarMark: Equatable {
  /// Where on the track, from 0 to 1.
  var at: Double
  /// The role it draws in.
  var role: StyleRole
  /// The icon drawn on the track in place of a tick.
  var icon: IconName?
}

/// What a bar's track holds.
enum BarContent: Equatable {
  /// Parts, left to right, that fill the track.
  case parts([BarPart])
  /// A level the meter does not know: a dashed track.
  case unknown
}

/// A bar: one row or more of fill and track that takes the width it is given.
struct Bar: Equatable {
  /// The least cells of the track.
  var minimum: Int
  /// Whether the fill and the track are the slim glyphs.
  var slim = false
  /// How many rows the bar takes.
  var rows = 1
  var content: BarContent
  var marks: [BarMark] = []

  /// The rows of the bar at `columns` cells.
  func cells(columns: Int, in charset: Charset) -> [[BarCell]] {
    let row = row(columns: columns, in: charset)
    return Array(repeating: row, count: rows)
  }

  private func row(columns: Int, in charset: Charset) -> [BarCell] {
    guard columns > 0 else {
      return []
    }
    let track = BarCell(
      text: (slim ? BarGlyph.trackSmall : BarGlyph.track).glyph(in: charset).text,
      role: .border)
    let parts: [BarPart]
    switch content {
    case .unknown:
      let dash = BarCell(
        text: BarGlyph.unknownTrack.glyph(in: charset).text, role: .border)
      return Array(repeating: dash, count: columns)
    case .parts(let content):
      parts = content
    }
    var cells = Array(repeating: track, count: columns)
    let filled = (slim ? BarGlyph.fillSmall : BarGlyph.fill).glyph(in: charset).text
    let hatched = BarGlyph.hatched.glyph(in: charset).text
    for (part, range) in zip(parts, partRanges(parts, of: columns)) where !part.gap {
      for index in range {
        cells[index] = BarCell(text: part.hatched ? hatched : filled, role: part.role)
      }
    }
    for mark in marks {
      place(mark, in: &cells, charset: charset)
    }
    return cells
  }

  /// A mark: the tick of its cell, or its icon with a blank cell either side.
  private func place(_ mark: BarMark, in cells: inout [BarCell], charset: Charset) {
    let index = markIndex(mark.at, of: cells.count)
    let icon = mark.icon.map { $0.glyph(in: charset) }
    guard let icon, !icon.isNone else {
      cells[index] = BarCell(
        text: BarGlyph.tick.glyph(in: charset).text, role: mark.role)
      return
    }
    let characters = icon.text.map(String.init)
    for (offset, character) in characters.enumerated() where index + offset < cells.count
    {
      cells[index + offset] = BarCell(text: character, role: mark.role)
    }
    if index > 0 {
      cells[index - 1] = .blank
    }
    if index + characters.count < cells.count {
      cells[index + characters.count] = .blank
    }
  }
}

/// The cell range each of `parts` takes of `cells`: the parts' sum rounded cell by cell
/// from the first, so the parts always add up to the rounded total, and a part past the
/// whole is cut.
func partRanges(_ parts: [BarPart], of cells: Int) -> [Range<Int>] {
  var sum = 0.0
  var start = 0
  return parts.map { part in
    sum = min(sum + clamped(part.fraction), 1)
    let end = max(start, Int((sum * Double(cells)).rounded()))
    defer { start = end }
    return start..<end
  }
}

/// The cell of a mark at `fraction` along a track of `cells`: its floor, the last cell
/// at most.
func markIndex(_ fraction: Double, of cells: Int) -> Int {
  min(max(Int((clamped(fraction) * Double(cells)).rounded(.down)), 0), cells - 1)
}

/// `value` held to 0 through 1; a value that is not a number is 0.
func clamped(_ value: Double) -> Double {
  value.isNaN ? 0 : min(max(value, 0), 1)
}

/// A grid of blocks, or one row of steps, lit from the top left.
struct BlockGrid: Equatable {
  /// The cells in a row; ten of a grid, the step count of a row of steps.
  var columns: Int
  var rows: Int
  /// Whether the cells are slim steps, side by side.
  var steps = false
  var parts: [BarPart]

  /// The cells of one row: a block, a blank, the next block.
  func cells(in charset: Charset) -> [[BarCell]] {
    let lit = (steps ? BarGlyph.stepLit : BarGlyph.blockLit).glyph(in: charset).text
    let unlit = (steps ? BarGlyph.stepUnlit : BarGlyph.blockUnlit).glyph(in: charset).text
    let hatched = (steps ? BarGlyph.hatched : BarGlyph.blockHatched).glyph(in: charset)
      .text
    var all = Array(repeating: BarCell(text: unlit, role: .border), count: columns * rows)
    for (part, range) in zip(parts, partRanges(parts, of: all.count)) where !part.gap {
      for index in range {
        all[index] = BarCell(text: part.hatched ? hatched : lit, role: part.role)
      }
    }
    return (0..<rows).map { row in
      let line = Array(all[row * columns..<(row + 1) * columns])
      guard !steps else {
        return line
      }
      return line.enumerated().flatMap { index, cell in
        index == 0 ? [cell] : [.blank, cell]
      }
    }
  }
}

/// What a leaf of the bars draws.
enum BarShape: Equatable {
  case bar(Bar)
  case grid(BlockGrid)
  /// A ring at a fraction of its turn, in a role; no fraction is an unknown level.
  case ring(fraction: Double?, role: StyleRole)
}

/// A bar, a ring or a block grid, drawn in the cells it is given.
///
/// A bar takes the width it is proposed and at least its own least width; a ring and a
/// grid take their own size.
struct BarLeaf: Equatable, LeafView {
  typealias Body = Never

  let shape: BarShape

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    switch shape {
    case .bar(let bar):
      return TerminalSize(columns: max(proposal.width ?? 0, bar.minimum), rows: bar.rows)
    case .grid(let grid):
      let width = grid.steps ? grid.columns : grid.columns * 2 - 1
      return TerminalSize(columns: width, rows: grid.rows)
    case .ring:
      return TerminalSize(columns: 1, rows: 1)
    }
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let rows: [[BarCell]]
    switch shape {
    case .bar(let bar):
      rows = bar.cells(columns: region.bounds.size.columns, in: environment.charset)
    case .grid(let grid):
      rows = grid.cells(in: environment.charset)
    case .ring(let fraction, let role):
      let glyph = Ramp.ring.step(fraction ?? 0, in: environment.charset).text
      rows = [[BarCell(text: glyph, role: fraction == nil ? .border : role)]]
    }
    let roles = environment.styleRoles
    for (row, cells) in rows.enumerated() {
      var column = 0
      while column < cells.count {
        var end = column + 1
        while end < cells.count, cells[end].role == cells[column].role {
          end += 1
        }
        let text = cells[column..<end].map(\.text).joined()
        let style = cells[column].role.map { roles[$0] } ?? Style()
        region.write(text, at: TerminalPosition(column: column, row: row), style: style)
        column = end
      }
    }
  }
}

/// The label or total after a bar: drawn as a text draws it, in `secondary`, each span keeping
/// the look its tokens gave.
func barText(_ spans: Spans, in environment: EnvironmentValues) -> some View {
  let roles = environment.styleRoles
  return TextLeaf(
    spans: spans.runs.map { run in
      var run = run
      if run.look == nil {
        run.style = roles[.secondary].merging(run.style)
      }
      return run
    }, wrap: nil, truncation: nil, lineLimit: nil, measure: nil)
}

/// A bar or another shape with its texts after it, each one blank cell apart: a bar takes
/// the width the texts leave, and a text wraps before the bar goes below its least width.
func barRow<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
  KindStack(
    .horizontal, spacing: .xs, alignment: .start, justification: nil, wraps: false,
    content: content())
}

extension BarLeaf {
  /// This leaf as a child of ``barRow(_:)``: a bar grows into the free width, a ring and a
  /// grid keep their size.
  var inRow: some View {
    let grows: Bool
    if case .bar = shape {
      grows = true
    } else {
      grows = false
    }
    return layoutValue(
      key: KindFlex.self, value: KindFlex(grow: grows ? 1 : 0, shrink: grows ? 1 : 0))
  }
}
