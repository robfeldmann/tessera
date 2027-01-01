import TesseraCore
@_spi(Kinds) import TesseraLayout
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
  /// A level the gauge does not know: a dashed track.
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
    var cells: [BarCell]
    switch content {
    case .unknown:
      let dash = BarCell(
        text: BarGlyph.unknownTrack.glyph(in: charset).text, role: .border)
      cells = Array(repeating: dash, count: columns)
    case .parts(let parts):
      cells = Array(repeating: track, count: columns)
      let filled = (slim ? BarGlyph.fillSmall : BarGlyph.fill).glyph(in: charset).text
      let hatched = BarGlyph.hatched.glyph(in: charset).text
      for (part, range) in zip(parts, partRanges(parts, of: columns)) where !part.gap {
        for index in range {
          cells[index] = BarCell(text: part.hatched ? hatched : filled, role: part.role)
        }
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

/// `value` limited to the range 0...1, taking NaN for 0.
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

  /// The cells a row takes: steps stand side by side, blocks a blank apart.
  var width: Int { steps ? columns : columns * 2 - 1 }

  /// The grid without the columns and rows that do not fit, at least one of each.
  func fitted(columns width: Int?, rows height: Int?) -> Self {
    var grid = self
    if let width {
      grid.columns = max(min(columns, steps ? width : (width + 1) / 2), 1)
    }
    if let height {
      grid.rows = max(min(rows, height), 1)
    }
    return grid
  }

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

/// What a shape with too few cells to show a share draws instead: one ring.
struct BarRing: Equatable {
  /// The level, from 0 to 1, `nil` when unknown.
  var fraction: Double?
  var role: StyleRole
}

/// A bar, a ring or a block grid, drawn in the cells it is given.
///
/// A bar takes the width it is proposed and at least its own least width; a ring and a
/// grid take their own size.
///
/// A leaf with a `ring` fits what it is given instead, as ``GaugeLayout`` places it: a
/// bar takes exactly that width, a grid drops the columns and rows that do not fit, and
/// either one left fewer than four cells to show a level draws the ring, so that no share
/// is cut off.
struct BarLeaf: Equatable, LeafView {
  typealias Body = Never

  /// The fewest cells a bar or a grid shows a level in.
  static let fewestCells = 4

  let shape: BarShape
  var ring: BarRing?

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    switch shape {
    case .bar(let bar):
      guard ring != nil else {
        return TerminalSize(
          columns: max(proposal.width ?? 0, bar.minimum), rows: bar.rows)
      }
      return TerminalSize(
        columns: proposal.width ?? bar.minimum,
        rows: min(proposal.height ?? bar.rows, bar.rows))
    case .grid(var grid):
      if ring != nil {
        grid = grid.fitted(columns: proposal.width, rows: proposal.height)
      }
      return TerminalSize(columns: grid.width, rows: grid.rows)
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
    let size = region.bounds.size
    switch shape {
    case .bar(let bar):
      if case .parts = bar.content, let ring, size.columns < Self.fewestCells {
        rows = cells(of: ring, in: environment.charset)
      } else {
        rows = bar.cells(columns: size.columns, in: environment.charset)
      }
    case .grid(let grid):
      guard let ring else {
        rows = grid.cells(in: environment.charset)
        break
      }
      let fitted = grid.fitted(columns: size.columns, rows: size.rows)
      if fitted != grid, fitted.columns * fitted.rows < Self.fewestCells {
        rows = cells(of: ring, in: environment.charset)
      } else {
        rows = fitted.cells(in: environment.charset)
      }
    case .ring(let fraction, let role):
      rows = cells(of: BarRing(fraction: fraction, role: role), in: environment.charset)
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

  private func cells(of ring: BarRing, in charset: Charset) -> [[BarCell]] {
    let glyph = Ramp.ring.step(ring.fraction ?? 0, in: charset).text
    return [[BarCell(text: glyph, role: ring.fraction == nil ? .border : ring.role)]]
  }
}

/// The texts after a bar, a blank apart: drawn as a text draws them, in `secondary`, each
/// span keeping the look its tokens gave.
func barText(_ texts: Spans..., in environment: EnvironmentValues) -> InnerText {
  barText(texts, in: environment)
}

func barText(_ texts: [Spans], in environment: EnvironmentValues) -> InnerText {
  let roles = environment.styleRoles
  var runs: [TextSpan] = []
  for spans in texts {
    if !runs.isEmpty {
      runs.append(TextSpan(" "))
    }
    for var run in spans.runs {
      if run.look == nil {
        run.style = roles[.secondary].merging(run.style)
      }
      runs.append(run)
    }
  }
  return InnerText(Text(runs))
}

/// A bar or another shape with its texts after it, each one blank cell apart: a bar takes
/// the width the texts leave, and a text wraps before the bar goes below its least width.
func barRow<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
  HStack(alignment: .top, spacing: .xs) { content() }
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
      key: StackShare.self, value: StackShare(grow: grows ? 1 : 0, shrink: grows ? 1 : 0))
  }
}
