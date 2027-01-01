import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A placeholder shaped like what is being loaded: it puts blocks where the text, portrait,
/// table, figures or chart will appear.
///
/// ```swift
/// Skeleton(.avatar)
/// Skeleton(.rows).rows(3)
/// ```
///
/// ``TesseraCore/View/skeletonStyle(_:)`` sets how it looks. With colours that blend, the
/// blocks are half a cell high in `off.fill`; with sixteen colours, none, or ASCII glyphs they
/// are shades. ``SkeletonStyle/shimmer``, the default, passes a band one step brighter over
/// them every 80 ms, the band a ``Shimmer`` of the same width has; ``SkeletonStyle/pulse``
/// makes every block one step brighter every other second; ``SkeletonStyle/wire`` draws dashes
/// and never moves. Where motion is reduced the blocks are plain. It takes no focus and no
/// input.
public struct Skeleton: KindView, StyledView {
  package static var role: String { "skeleton" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("shape", \.shape),
      KindProp("lines", \.lines),
      KindProp("rows", \.rows),
      KindProp("tiles", \.tiles),
    ]
  }

  /// What the skeleton stands for.
  package var shape: SkeletonShape?
  /// How many lines of text, from 1 to 24.
  package var lines: Int?
  /// How many rows, from 1 to 50.
  package var rows: Int?
  /// How many stat tiles, from 1 to 8.
  package var tiles: Int?
  private var style = SkeletonStyle.automatic

  /// The look the skeleton is sent as, `nil` under no style.
  package var variant: SkeletonVariant? {
    switch style.look {
    case .automatic: nil
    case .pulse: .pulse
    case .shimmer: .shimmer
    case .wire: .wire
    }
  }

  public var body: some View {
    EnvironmentReader { environment in
      let props = environment.commonProps
      let shape = shape ?? .text
      SkeletonBlocks(
        shape: shape,
        variant: variant ?? .shimmer,
        count: count(of: shape),
        // A neutral or muted tone draws as no tone does.
        hue: props.tone.flatMap { $0 == .neutral || $0 == .muted ? nil : $0.role },
        leastRows: props.minHeight,
        mostRows: props.maxHeight
      )
    }
  }

  /// A skeleton standing for `shape`.
  public init(_ shape: SkeletonShape? = nil) {
    self.shape = shape
  }

  /// This skeleton with `count` lines, for a text shape.
  public func lines(_ count: Int) -> Self {
    setting(\.lines, count)
  }

  /// This skeleton with `count` rows, for a rows shape.
  public func rows(_ count: Int) -> Self {
    setting(\.rows, count)
  }

  /// This skeleton with `count` stat tiles, for a card shape.
  public func tiles(_ count: Int) -> Self {
    setting(\.tiles, count)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.skeletonStyle
  }

  /// The lines, rows or tiles of `shape`, within the shape's range.
  private func count(of shape: SkeletonShape) -> Int {
    switch shape {
    case .avatar, .block: 0
    case .card: min(max(tiles ?? 3, 1), 8)
    case .rows: min(max(rows ?? 4, 1), 50)
    case .text: min(max(lines ?? 3, 1), 24)
    }
  }
}

// MARK: - Drawing

/// The blocks of a skeleton. A beat draws them again and nothing more.
private struct SkeletonBlocks: Equatable, _TickingLeaf {
  typealias Body = Never

  /// The width of a skeleton with none to fill, other than one of tiles.
  private static let unboundedWidth = 24
  /// A stat tile's width, and the cells between two tiles, as ``Stats`` lays them out.
  private static let tileWidth = 14
  private static let tileGap = 5
  /// The percentages of the width that lines of text take, in turn, and the last line's.
  private static let lineShares = [96, 88, 100, 92, 84]
  private static let lastLineShare = 56
  /// The percentages of the room between mark and value that the bars of rows take.
  private static let rowShares = [48, 36, 56, 42, 30]

  let shape: SkeletonShape
  let variant: SkeletonVariant
  let count: Int
  let hue: StyleRole?
  let leastRows: Extent?
  let mostRows: Extent?

  /// `percent` hundredths of `width`, rounded down, and never under one cell.
  private static func share(_ percent: Int, of width: Int) -> Int {
    max(width * percent / 100, 1)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let columns =
      proposal.width.map { max($0, 0) }
      ?? (shape == .card
        ? count * (Self.tileWidth + Self.tileGap) - Self.tileGap : Self.unboundedWidth)
    let rows =
      switch shape {
      case .avatar: 2
      case .block: blockRows(in: proposal)
      case .card: tileRows(in: columns) * 4 - 1
      case .rows, .text: count
      }
    return TerminalSize(columns: columns, rows: rows)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let width = region.bounds.size.columns
    let height = region.bounds.size.rows
    guard width > 0, height > 0 else {
      return
    }
    let pen = SkeletonPen(
      variant: variant, hue: hue, width: width, environment: environment)

    switch shape {
    case .avatar:
      // Under 14 columns there is no room for the tile beside the lines.
      let tiled = width >= 14
      if tiled {
        pen.bar(in: &region, row: 0, column: 0, length: 6)
        if variant != .wire {
          pen.fill(in: &region, row: 1, column: 0, length: 6)
        }
      }
      let column = tiled ? 8 : 0
      pen.bar(in: &region, row: 0, column: column, length: 16)
      pen.bar(in: &region, row: 1, column: column, length: 10)
    case .block:
      if variant == .wire, height > 1 {
        pen.frame(in: &region)
      } else {
        pen.bar(in: &region, row: 0, column: 0, length: width)
        for row in 1..<height {
          pen.fill(in: &region, row: row, column: 0, length: width)
        }
      }
    case .card:
      let perRow = tilesPerRow(in: width)
      for tile in 0..<count {
        let row = tile / perRow * 4
        let column = tile % perRow * (Self.tileWidth + Self.tileGap)
        let tileWidth = min(Self.tileWidth, width)
        if column > 0 {
          for line in row..<row + 3 {
            pen.hairline(in: &region, row: line, column: column - 3)
          }
        }
        pen.bar(in: &region, row: row, column: column, length: min(8, tileWidth))
        pen.bar(in: &region, row: row + 1, column: column, length: min(5, tileWidth))
        pen.bar(in: &region, row: row + 2, column: column, length: min(11, tileWidth))
      }
    case .rows:
      // Under 12 columns there is no room for the value.
      let hasValue = width >= 12
      for row in 0..<min(count, height) {
        pen.bar(in: &region, row: row, column: 0, length: 1)
        let share = Self.rowShares[row % Self.rowShares.count]
        pen.bar(
          in: &region, row: row, column: 2,
          length: Self.share(share, of: width - (hasValue ? 10 : 2)))
        if hasValue {
          pen.bar(in: &region, row: row, column: width - 6, length: 6)
        }
      }
    case .text:
      for row in 0..<min(count, height) {
        let share =
          row == count - 1
          ? Self.lastLineShare : Self.lineShares[row % Self.lineShares.count]
        pen.bar(in: &region, row: row, column: 0, length: Self.share(share, of: width))
      }
    }
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    switch variant {
    case .pulse: TickRequirement.every(.seconds(1)).decorative(in: environment)
    case .shimmer: TickRequirement.every(LightBand.frame).decorative(in: environment)
    case .wire: .none
    }
  }

  /// The rows of a block: its least height when it has one, else four rows or its greatest
  /// height when that is under four.
  ///
  /// A fraction is of the room around the frame that sets it. The frame says what its least
  /// height comes to and offers no more than its greatest, so the cells of both are in
  /// `proposal`.
  private func blockRows(in proposal: ProposedSize) -> Int {
    if let leastRows {
      let cells =
        leastRows.fraction == nil
        ? leastRows.cells(of: nil) : proposal.givenHeight?.leastRows
      if let cells {
        return cells
      }
    }
    guard let mostRows else {
      return 4
    }
    return min(4, mostRows.cells(of: nil) ?? proposal.height ?? 4)
  }

  private func tilesPerRow(in width: Int) -> Int {
    max((width + Self.tileGap) / (Self.tileWidth + Self.tileGap), 1)
  }

  private func tileRows(in width: Int) -> Int {
    let perRow = tilesPerRow(in: width)
    return (count + perRow - 1) / perRow
  }
}

/// How the cells of one skeleton look at one instant: the glyphs and styles the terminal
/// takes, and which columns are a step brighter.
private struct SkeletonPen {
  private enum Ink {
    /// Half-height blocks in a fill colour, and in a brighter one where lit.
    case blocks(fill: Style, lit: Style)
    /// Shades, told apart by their glyphs.
    case shades(Style, ascii: Bool)
    /// Dashes with no fill.
    case wire(Style, ascii: Bool)
  }

  private enum Light {
    case band(LightBand, columns: Range<Int>)
    case everywhere
    case nowhere
  }

  private let ink: Ink
  private let light: Light
  private let hairlineStyle: Style
  private let hairlineGlyph: String

  init(
    variant: SkeletonVariant, hue: StyleRole?, width: Int, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let ascii = environment.charset == .ascii
    let base = environment.defaultStyle
    let border = base.merging(roles[.border])
    let tier = roles.inputs.tier
    hairlineStyle = border
    hairlineGlyph = ascii ? "|" : "│"

    if variant == .wire {
      // Without colour a tone's role may carry no dim, so every dash takes the border's.
      let style = tier == .monochrome ? border : hue.map { base.merging(roles[$0]) }
      ink = .wire(style ?? border, ascii: ascii)
    } else if !ascii, tier == .derived,
      roles.resolution(of: hue ?? .offFill).tier == .derived
    {
      let fill = hue.map { roles.faint($0) } ?? roles[.offFill]
      let step = hue.map { roles.soft($0) } ?? roles[.border]
      ink = .blocks(
        fill: base.merging(Style(foreground: fill.background)),
        lit: base.merging(Style(foreground: step.foreground)))
    } else {
      let style = tier == .monochrome ? border : hue.map { base.merging(roles[$0]) }
      ink = .shades(style ?? border, ascii: ascii)
    }

    // Time zero has no step, which is also how a skeleton stands still.
    let now = environment.reducesMotion ? .zero : environment.now
    switch variant {
    case .pulse:
      light = now.components.seconds % 2 == 1 ? .everywhere : .nowhere
    case .shimmer:
      let band = LightBand(over: width, at: now)
      light = .band(band, columns: band.columns(below: width))
    case .wire:
      light = .nowhere
    }
  }

  /// A bar of `length` cells: the lower half of a block, or a dash.
  func bar(in region: inout RenderRegion, row: Int, column: Int, length: Int) {
    draw(in: &region, row: row, column: column, length: length, half: true)
  }

  /// A whole cell of a tile or a block under its first row.
  func fill(in region: inout RenderRegion, row: Int, column: Int, length: Int) {
    draw(in: &region, row: row, column: column, length: length, half: false)
  }

  /// The dashed frame `wire` draws a block as.
  func frame(in region: inout RenderRegion) {
    guard case .wire(let style, let ascii) = ink else {
      return
    }
    let size = region.bounds.size
    let dash = Cell(content: .grapheme(ascii ? "-" : "╌"), style: style)
    let corner = ascii ? Cell(content: .grapheme("+"), style: style) : dash
    let side = Cell(content: .grapheme(ascii ? ":" : "╎"), style: style)
    for row in [0, size.rows - 1] {
      for column in 0..<size.columns {
        let isCorner = column == 0 || column == size.columns - 1
        region.setCell(
          isCorner ? corner : dash, at: TerminalPosition(column: column, row: row))
      }
    }
    for row in 1..<size.rows - 1 {
      region.setCell(side, at: TerminalPosition(column: 0, row: row))
      region.setCell(side, at: TerminalPosition(column: size.columns - 1, row: row))
    }
  }

  /// One cell of the line between two tiles, which the light does not touch.
  func hairline(in region: inout RenderRegion, row: Int, column: Int) {
    region.setCell(
      Cell(content: .grapheme(hairlineGlyph), style: hairlineStyle),
      at: TerminalPosition(column: column, row: row))
  }

  private func draw(
    in region: inout RenderRegion, row: Int, column: Int, length: Int, half: Bool
  ) {
    let size = region.bounds.size
    guard row < size.rows else {
      return
    }
    for column in column..<max(min(column + length, size.columns), column) {
      region.setCell(
        cell(at: column, half: half), at: TerminalPosition(column: column, row: row))
    }
  }

  private func cell(at column: Int, half: Bool) -> Cell {
    let lit: Bool
    let middle: Bool
    switch light {
    case .band(let band, let columns):
      lit = columns.contains(column)
      middle = lit && band.isHigh(column)
    case .everywhere:
      lit = true
      middle = false
    case .nowhere:
      lit = false
      middle = false
    }
    return switch ink {
    case .blocks(let fill, let step):
      Cell(content: .grapheme(half ? "▄" : "█"), style: lit ? step : fill)
    case .shades(let style, let ascii):
      if !lit {
        Cell(content: .grapheme(ascii ? "." : "░"), style: style)
      } else if middle {
        Cell(content: .grapheme(ascii ? "#" : "▓"), style: style)
      } else {
        Cell(content: .grapheme(ascii ? ":" : "▒"), style: style)
      }
    case .wire(let style, let ascii):
      Cell(content: .grapheme(ascii ? "-" : "╌"), style: style)
    }
  }
}
