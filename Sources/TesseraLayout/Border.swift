import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The six glyphs of a custom border ring.
///
/// Each glyph is a single character that draws one cell wide; a glyph that draws wider
/// fails a precondition at construction, so a malformed set cannot throw the corners out
/// of step with the edges.
public struct BorderGlyphs: Equatable, Sendable {
  /// The glyph at the bottom-leading corner.
  public let bottomLeading: Character
  /// The glyph at the bottom-trailing corner.
  public let bottomTrailing: Character
  /// The glyph repeated along the top and bottom edges.
  public let horizontal: Character
  /// The glyph at the top-leading corner.
  public let topLeading: Character
  /// The glyph at the top-trailing corner.
  public let topTrailing: Character
  /// The glyph repeated down the leading and trailing edges.
  public let vertical: Character

  /// Creates a glyph set from four corners and the two edge glyphs.
  public init(
    topLeading: Character,
    topTrailing: Character,
    bottomLeading: Character,
    bottomTrailing: Character,
    horizontal: Character,
    vertical: Character
  ) {
    for glyph in [
      topLeading, topTrailing, bottomLeading, bottomTrailing, horizontal, vertical,
    ] {
      precondition(
        terminalCellWidth(of: String(glyph)) == 1,
        "A border glyph must draw one cell wide."
      )
    }
    self.bottomLeading = bottomLeading
    self.bottomTrailing = bottomTrailing
    self.horizontal = horizontal
    self.topLeading = topLeading
    self.topTrailing = topTrailing
    self.vertical = vertical
  }

  /// Creates a glyph set whose four corners are `corner`.
  public init(corner: Character, horizontal: Character, vertical: Character) {
    self.init(
      topLeading: corner,
      topTrailing: corner,
      bottomLeading: corner,
      bottomTrailing: corner,
      horizontal: horizontal,
      vertical: vertical
    )
  }
}

extension BorderGlyphs {
  /// The `ascii` set: `+` corners, `-` across, `|` down.
  static let ascii = BorderGlyphs(corner: "+", horizontal: "-", vertical: "|")
  /// The `ascii` form of the dashed sets: the vertical keeps a gap a rule would close.
  static let asciiDashed = BorderGlyphs(corner: "+", horizontal: "-", vertical: ":")
  /// The `dashed` set: light dashes everywhere, corners included.
  static let dashed = BorderGlyphs(corner: "╌", horizontal: "╌", vertical: "╎")
  /// The `double` set.
  static let double = BorderGlyphs(
    topLeading: "╔", topTrailing: "╗", bottomLeading: "╚", bottomTrailing: "╝",
    horizontal: "═", vertical: "║"
  )
  /// The `heavy` set.
  static let heavy = BorderGlyphs(
    topLeading: "┏", topTrailing: "┓", bottomLeading: "┗", bottomTrailing: "┛",
    horizontal: "━", vertical: "┃"
  )
  /// The `heavy` dashed set: heavy dashes everywhere, corners included.
  static let heavyDashed = BorderGlyphs(corner: "╍", horizontal: "╍", vertical: "╏")
  /// The `light` set.
  static let light = BorderGlyphs(
    topLeading: "┌", topTrailing: "┐", bottomLeading: "└", bottomTrailing: "┘",
    horizontal: "─", vertical: "│"
  )
  /// The `rounded` set.
  static let rounded = BorderGlyphs(
    topLeading: "╭", topTrailing: "╮", bottomLeading: "╰", bottomTrailing: "╯",
    horizontal: "─", vertical: "│"
  )
}

/// The glyph family of a border ring.
///
/// Every case but `custom` has a form in the `ascii` charset, which the ring draws when the
/// environment's charset is `ascii`; `custom` draws its own glyphs in every charset.
public enum BorderStyle: Equatable, Sendable {
  /// `+` corners, `-` across, `|` down, in every charset.
  case ascii
  /// A caller-supplied glyph set.
  case custom(BorderGlyphs)
  /// Light dashes: `╌` across and at the corners, `╎` down.
  case dashed
  /// Double lines `╔═╗║╚═╝`.
  case double
  /// Heavy lines `┏━┓┃┗━┛`.
  case heavy
  /// Heavy dashes: `╍` across and at the corners, `╏` down.
  case heavyDashed
  /// Rounded light lines `╭─╮│╰─╯`.
  case rounded
  /// Light lines `┌─┐│└─┘`.
  case single

  /// The style of a focused ring: heavy for a light or rounded one, which changes the set
  /// and keeps the geometry; every other style keeps its set, and the focus role carries
  /// the difference.
  package var focused: Self {
    switch self {
    case .rounded, .single: .heavy
    case .ascii, .custom, .dashed, .double, .heavy, .heavyDashed: self
    }
  }

  /// The glyphs the ring draws in `charset`.
  package func glyphs(in charset: Charset) -> BorderGlyphs {
    switch self {
    case .custom(let glyphs):
      return glyphs
    case .ascii:
      return .ascii
    case .dashed, .heavyDashed:
      return charset == .ascii ? .asciiDashed : (self == .dashed ? .dashed : .heavyDashed)
    case .double:
      return charset == .ascii ? .ascii : .double
    case .heavy:
      return charset == .ascii ? .ascii : .heavy
    case .rounded:
      return charset == .ascii ? .ascii : .rounded
    case .single:
      return charset == .ascii ? .ascii : .light
    }
  }
}

/// Draws a border ring over every cell of its region.
///
/// A region narrower or shorter than two cells has no room for a ring: it draws only the
/// top-leading corner, and nothing at all when it is empty.
///
/// A ring with an `edge` draws the thumb of the scroll view riding it on its right edge,
/// over the rows beside the scroll view's viewport between the corners. The ring's cells
/// lie outside the region of everything inside it, so drawing the thumb with the ring is
/// drawing it over the box's content.
///
/// Without a `lineStyle` the ring draws in the `border` role. One that is given draws as
/// it is, an empty `Style()` as the terminal's own style.
///
/// A ring that `followsHost` is the one of the view holding it, and draws in the `focus`
/// role, in its own set, while focus within tints that view.
package struct _BorderRing: Equatable, _FocusRingPart {
  package typealias Body = Never

  /// Reads the scroll view riding the ring's right edge, as the last layout placed it.
  package let edge: (() -> _ScrollEdgeRide?)?
  package let followsHost: Bool
  package let isFocused: Bool
  package let lineStyle: Style?
  package let style: BorderStyle

  package init(
    style: BorderStyle, lineStyle: Style? = nil, isFocused: Bool = false,
    followsHost: Bool = false, edge: (() -> _ScrollEdgeRide?)? = nil
  ) {
    self.edge = edge
    self.followsHost = followsHost
    self.isFocused = isFocused
    self.lineStyle = lineStyle
    self.style = style
  }

  package static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.isFocused == rhs.isFocused && lhs.lineStyle == rhs.lineStyle
      && lhs.style == rhs.style && lhs.followsHost == rhs.followsHost
  }

  package func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  package func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let rows = region.bounds.size.rows
    guard columns > 0, rows > 0 else {
      return
    }
    let glyphs = (isFocused ? style.focused : style).glyphs(in: environment.charset)
    var ring = lineStyle ?? environment.styleRoles[.border]
    if isFocused {
      ring = environment.styleRoles[.focus]
      // ASCII has no heavier set, so bold carries focus whatever the `focus` role is.
      if environment.charset == .ascii {
        ring.attributes.insert(.bold)
      }
    } else if followsHost, environment.drawsFocusWithinRing {
      ring = environment.focusWithinRingStyle
    }
    let paint = environment.defaultStyle.merging(ring)
    guard columns >= 2, rows >= 2 else {
      region.write(
        String(glyphs.topLeading), at: TerminalPosition(column: 0, row: 0), style: paint)
      return
    }
    let across = String(repeating: glyphs.horizontal, count: columns - 2)
    region.write(
      "\(glyphs.topLeading)\(across)\(glyphs.topTrailing)",
      at: TerminalPosition(column: 0, row: 0),
      style: paint
    )
    region.write(
      "\(glyphs.bottomLeading)\(across)\(glyphs.bottomTrailing)",
      at: TerminalPosition(column: 0, row: rows - 1),
      style: paint
    )
    for row in 1..<(rows - 1) {
      region.write(
        String(glyphs.vertical), at: TerminalPosition(column: 0, row: row), style: paint)
      region.write(
        String(glyphs.vertical),
        at: TerminalPosition(column: columns - 1, row: row),
        style: paint
      )
    }
    guard let ride = edge?() else {
      return
    }
    let track = ride.rows.clamped(to: 1..<(rows - 1))
    if !track.isEmpty {
      ride.rider.drawEdge(
        in: &region, column: columns - 1, track: track, environment: environment,
        riderEnvironment: ride.environment)
    }
  }
}

extension _BorderRing: _HollowLeafView {
  /// The ring draws its edges, or, with no room for a ring, only its top-leading corner.
  package func isBlank(at position: TerminalPosition, in size: TerminalSize) -> Bool {
    guard size.columns >= 2, size.rows >= 2 else {
      return position != TerminalPosition(column: 0, row: 0)
    }
    return (1..<(size.columns - 1)).contains(position.column)
      && (1..<(size.rows - 1)).contains(position.row)
  }
}

/// A layout that draws a ring of its own around its content, so a scroll view inside rides
/// no ``_ScrollEdgeHost`` beyond it.
package protocol _ScrollEdgeBarrierLayout: Layout {}

extension _LayoutContainer: _ScrollEdgeBarrier
where Algorithm: _ScrollEdgeBarrierLayout {}

extension _ScrollEdgeTakenKey: LayoutValueKey {
  package static let defaultValue = false
}

extension _ScrollEdgeBesideRingKey: LayoutValueKey {
  package static let defaultValue = false
}

/// Lays the ring, its first subview, over the whole bounds and the rest, the content, in the
/// interior by ``_StackedLayout``.
private struct _BorderLayout: Equatable, _DecoratingLayout, _ScrollEdgeBarrierLayout {
  static var decoratedIndex: Int { 1 }
  static var fitsOneLine: Bool { false }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let child = _StackedLayout().sizeThatFits(
      proposal.inset(columns: 2, rows: 2),
      subviews: Subviews(subviews.dropFirst())
    )
    return TerminalSize(
      columns: _ringColumns(proposal: proposal.width, ideal: child.columns + 2),
      rows: _ringExtent(proposal: proposal.height, ideal: child.rows + 2)
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let ring = subviews.first else {
      return
    }
    ring.place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows)
    )
    let interior = _ringInterior(of: bounds)
    _StackedLayout().placeSubviews(
      in: interior,
      proposal: proposal.placed(in: bounds.size)
        .inset(columns: 2, rows: 2),
      subviews: Subviews(subviews.dropFirst(), clip: interior)
    )
  }
}

/// The rows a ring needs to show a row of what is inside it.
package let _ringRows = 3

/// The extent a ring and its content take on one axis: `ideal`, or the proposal itself
/// when it leaves no room for a ring.
package func _ringExtent(proposal: Int?, ideal: Int) -> Int {
  guard let proposal, proposal < 2 else {
    return ideal
  }
  return max(proposal, 0)
}

/// The columns a ring and its content take: ``_ringExtent(proposal:ideal:)``, but never so few
/// that the ring has no cell inside, so a row keeps room for it. Offered 0, a ring answers with
/// its least width, `ideal`, and no fewer than those columns.
package func _ringColumns(proposal: Int?, ideal: Int) -> Int {
  proposal == 0
    ? max(ideal, 3) : max(_ringExtent(proposal: proposal, ideal: ideal), min(ideal, 3))
}

/// The cells inside a ring of `bounds`: empty when the ring has collapsed.
package func _ringInterior(of bounds: Rect) -> Rect {
  Rect(
    column: bounds.origin.column + 1,
    row: bounds.origin.row + 1,
    columns: max(bounds.size.columns - 2, 0),
    rows: max(bounds.size.rows - 2, 0)
  )
}

extension View {
  /// Draws a one-cell ring around this view and proposes the interior to it.
  ///
  /// With the default `lineStyle` the ring draws in the `border` role. An empty `Style()` is
  /// that default, so it cannot opt a ring out of the role. Below two cells on an axis the
  /// interior is empty and the ring collapses to its top-leading corner. One view is
  /// proposed the whole interior; several views, as a `ForEach` gives, stack top to bottom,
  /// flush leading, inside one ring; around no view the ring is drawn empty.
  public func border(
    _ style: BorderStyle = .single,
    _ lineStyle: Style = Style()
  ) -> some View {
    border(style, lineStyle == Style() ? nil : lineStyle, isFocused: false)
  }

  /// Draws the ring of ``border(_:_:)``, as a focused ring when `isFocused`: in the `focus`
  /// role, whatever `lineStyle` is, and in the heavy set when `style` is light or rounded.
  package func border(
    _ style: BorderStyle,
    _ lineStyle: Style? = nil,
    isFocused: Bool
  ) -> some View {
    let layout = _BorderLayout()
    return layout {
      _BorderRing(style: style, lineStyle: lineStyle, isFocused: isFocused)
      self
    }
  }
}
