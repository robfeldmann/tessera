import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalCore
import TesseraTerminalInput

/// How far rows wider than their room are moved to the left, for a kind that keeps each row
/// on one line: its keys, the wheel, and the bar under the rows.
///
/// The kind keeps one in its state and tells it with ``fit(content:viewport:)`` how wide
/// the rows are. While ``canMove`` says there is somewhere to go, the kind takes the focus,
/// declares ``keys(isListed:)``, and gives the bar a row; else it does none of the three.
/// It hands ``take(_:)`` the events of the keys and of ``event(for:)``.
///
/// It gives an ``offset`` and crops nothing: the kind leaves the first cells of its own
/// rows out, and blanks what is left of a wide character cut by the edge.
package struct SidewaysScroll: Equatable, Sendable {
  private static let left = DescribedEvent(name: "scroll", value: .string("left"))
  private static let right = DescribedEvent(name: "scroll", value: .string("right"))

  /// The cells the rows are moved to the left.
  package private(set) var offset = 0
  /// The cells of the widest row.
  package private(set) var content = 0
  /// The cells there are for a row.
  package private(set) var viewport = 0

  /// The offset that shows the end of the widest row.
  package var maximum: Int {
    max(content - viewport, 0)
  }

  /// Whether a row is wider than its room, and there is room at all. With none the offset
  /// is kept for when there is.
  package var canMove: Bool {
    viewport > 0 && maximum > 0
  }

  package init() {}

  /// Left and Right, and `h` and `l`; none while every row fits. The key legend has one of
  /// them, Right, when `isListed`; one that `hasOnlySpareRoom`, for a kind whose rows
  /// scroll too, takes only the room every other key leaves. They are declared at an end
  /// too, where ``take(_:)`` leaves them to the views around.
  package func keys(
    in wording: Wording, isListed: Bool = true, hasOnlySpareRoom: Bool = false
  ) -> [KeyDeclaration] {
    guard canMove else {
      return []
    }
    func key(
      _ code: KeyCode, _ event: DescribedEvent, isListed: Bool = false,
      priority: KeyLegendPriority = .standard
    ) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(code), label: wording.legend.scroll, event: event, priority: priority,
        isListed: isListed)
    }
    return [
      key(.left, Self.left),
      key(
        .right, Self.right, isListed: isListed,
        priority: hasOnlySpareRoom ? .spare : .standard),
      key(.character("h"), Self.left),
      key(.character("l"), Self.right),
    ]
  }

  /// The event of a wheel turned `direction`, `nil` for one turned up or down or while
  /// every row fits.
  package func event(for direction: MouseScrollDirection) -> DescribedEvent? {
    switch direction {
    case .left where canMove: Self.left
    case .right where canMove: Self.right
    default: nil
    }
  }

  /// Takes the widths of a new layout, and holds the offset to the end of the widest row.
  package mutating func fit(content: Int, viewport: Int) {
    self.content = content
    self.viewport = viewport
    offset = min(offset, maximum)
  }

  /// Moves the rows by `cells`, to the left when positive, and answers whether they moved.
  package mutating func move(by cells: Int) -> Bool {
    let target = min(max(offset + cells, 0), maximum)
    defer { offset = target }
    return target != offset
  }

  /// Moves the rows a column for an event of ``keys(isListed:)`` or of the wheel, ignoring
  /// one with nothing further that way; `nil` for any other event.
  package mutating func take(_ event: DescribedEvent) -> EventDisposition? {
    switch event {
    case Self.left: move(by: -1) ? .handled : .ignored
    case Self.right: move(by: 1) ? .handled : .ignored
    default: nil
    }
  }

  /// The bar, as wide as the room of a row: the thumb and track of a ``ScrollIndicator``,
  /// the track in `focus` while the kind has the focus, on the `fill` the rows stand on.
  func bar(isFocused: Bool, on fill: Color, in environment: EnvironmentValues) -> RowLine
  {
    let indicator = ScrollIndicator(
      axis: .horizontal, contentExtent: content, viewportExtent: viewport,
      effectiveOffset: offset)
    let thumb = indicator.thumb(track: viewport)
    var line = RowLine()
    for index in 0..<viewport {
      let cell = indicator.cell(
        index, of: thumb, isFocused: isFocused, on: fill, in: environment)
      line.append(cell.text, cell.style)
    }
    return line
  }
}
