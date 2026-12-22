import TesseraTerminalCore
import TesseraTerminalInput

/// The pointer input a described view asks for.
///
/// A view states its interest once, from its current value, and the graph uses it twice:
/// routing offers a pointer event only to a view that asks for its kind, and the graph asks
/// the terminal to report the pointer only while a visible view asks for something, so a
/// screen with no pointer handler leaves the terminal's own text selection alone.
package struct PointerInterest: OptionSet, Equatable, Hashable, Sendable {
  /// Presses on the view, and the drags and the release that follow one it took.
  package static let presses = Self(rawValue: 1 << 0)

  /// The pointer moving over the view with no button held. Asking for it asks the terminal
  /// to report every movement, which costs input on every cell the pointer crosses.
  package static let motion = Self(rawValue: 1 << 1)

  /// The wheel turned over the view.
  package static let wheel = Self(rawValue: 1 << 2)

  /// Presses anywhere outside the view, offered before the views under the pointer, as an
  /// open menu needs to close on a press elsewhere without that press acting on what is
  /// under it.
  package static let outsidePresses = Self(rawValue: 1 << 3)

  /// The wheel turned anywhere outside the view, offered before the views under the
  /// pointer, as a view that holds the screen while it asks needs the wheel to move nothing
  /// under it.
  package static let outsideWheel = Self(rawValue: 1 << 4)

  /// The pointer resting on the view, for a view that draws the part under it otherwise, as
  /// its ``DescribedView/hoverPart(at:)`` names it. It asks the terminal to report every
  /// movement, as ``motion`` does, but sends the view no event: the graph follows the
  /// pointer itself and gives the view's body ``EnvironmentValues/hoveredPart``.
  ///
  /// Unlike the others it counts while the view is scrolled out of sight or an open layer
  /// keeps input from it too, so a page asks the terminal for the same reports wherever it
  /// is scrolled, and is hovered again as soon as the layer closes.
  package static let hover = Self(rawValue: 1 << 5)

  package var rawValue: UInt8

  package init(rawValue: UInt8) {
    self.rawValue = rawValue
  }
}

/// How much pointer input the graph asks the terminal to report.
package enum PointerTracking: Equatable, Sendable {
  /// Presses, releases, drags with a button held, and the wheel.
  case buttons
  /// Every movement as well, with or without a button held.
  case motion
  /// No pointer reports: the terminal keeps its own text selection.
  case none

  /// The tracking that delivers what `interest` asks for.
  package init(_ interest: PointerInterest) {
    if !interest.isDisjoint(with: [.hover, .motion]) {
      self = .motion
    } else if interest.isEmpty {
      self = .none
    } else {
      self = .buttons
    }
  }
}

/// A view that labels what its parent holds beside it, as a field's label and note do.
///
/// A primary press on it goes to the first control under its parent, in document order, by
/// the rules of a press on that view: one that asks for presses is sent the press at its
/// first cell with ``PointerEvent/isFromLabel`` set, holds the capture and takes the focus,
/// and a focusable one that asks for none takes the focus. The label does nothing when that
/// control cannot act: it is out of sight, hidden, inert or disabled. The press then goes on
/// as one on any view does. The release counts as on the pressed view over any label under
/// that parent too, and the drags between reach no view.
package protocol _PressLabelView {
  /// Whether a primary press on `cell`, in the view's own cells, is one on the label: not
  /// on a blank cell beside its text, nor while what it labels is off.
  func labelsPress(
    at cell: TerminalPosition, size: TerminalSize, environment: EnvironmentValues
  ) -> Bool
}

extension _PressLabelView {
  /// A view that is a label on every one of its cells.
  package func labelsPress(
    at cell: TerminalPosition, size: TerminalSize, environment: EnvironmentValues
  ) -> Bool {
    true
  }
}

/// A pointer event as one described view meets it: what happened, and where, in the view's
/// own cells.
///
/// The graph hands one to the view's `describedEvent(for:)` for each
/// view it offers the event to, so a kind works out which of its parts was hit (a row, a
/// title, a divider) from `position` alone.
package struct PointerEvent {
  /// What the pointer did: a press, a drag or a release with its button, a move, or a turn
  /// of the wheel.
  package var kind: MouseEventKind

  /// Where it happened, relative to the view's top-left cell. Outside the view, as a
  /// captured drag or an outside press can be, a coordinate is negative or at least the
  /// view's size.
  package var position: TerminalPosition

  /// The size of the view as the last layout placed it.
  package var size: TerminalSize

  /// The modifiers held with the event.
  package var modifiers: Modifiers

  /// Which press in a row this is: 1 for a single click, 2 for the second press of a
  /// double click, and so on; for a drag or a release, that of the press it follows; 1 for
  /// a move or a turn of the wheel.
  ///
  /// The graph counts a press as the next in a row when it is of the same button, on the
  /// same cell, and comes within ``ViewGraph/multiClickInterval`` of the previous press,
  /// by the time the host gives with the event.
  package var clickCount: Int

  /// The charset the view was drawn in, which sets the width of glyphs and keycaps, so a
  /// view that works out what a cell shows measures it the way it was drawn.
  ///
  /// This is the charset of the view's last update even during a capture, where
  /// ``environment`` is the press's: a drag or a release is hit against what the view
  /// shows now, as ``position`` and ``size`` are.
  package var charset: Charset

  /// The view's environment at its last update; for a drag or a release, the environment
  /// of the view that took the press as it was at the press, so the press alone decides
  /// what a value read from it means for its release.
  package var environment: EnvironmentValues

  /// For a drag or a release, the described event the press it follows sent the view, so
  /// the view knows what was pressed whatever has moved under the pointer since: a row
  /// the wheel scrolled, a row the press's own handler added above, a resize. `nil` for a
  /// press, a move or a turn of the wheel.
  package var pressEvent: DescribedEvent?

  /// For a release, whether a primary press where it landed would go to this view, the one
  /// that took the press: on its own cells with no other view over them or taking the press
  /// first, or on the blank row beside it where it takes such presses. Only the graph knows,
  /// so a view that acts when the pointer is let go on it reads this instead of
  /// ``isInside``. `false` for every other event.
  package var isOnPressedView: Bool

  /// Whether the press, or for a release the press it follows, landed on a
  /// ``_PressLabelView`` rather than on the view. The press's position is then the view's
  /// first cell, which the user did not point at: a view where the place says something
  /// takes such a press for the focus and changes nothing by it.
  package var isFromLabel: Bool

  /// Whether `position` falls on the view.
  package var isInside: Bool {
    (0..<size.columns).contains(position.column) && (0..<size.rows).contains(position.row)
  }

  /// An event of `kind` at `position` in a view of `size`.
  package init(
    kind: MouseEventKind,
    position: TerminalPosition,
    size: TerminalSize,
    modifiers: Modifiers = [],
    clickCount: Int = 1,
    charset: Charset,
    environment: EnvironmentValues = EnvironmentValues(),
    pressEvent: DescribedEvent? = nil,
    isOnPressedView: Bool = false,
    isFromLabel: Bool = false
  ) {
    self.kind = kind
    self.position = position
    self.size = size
    self.modifiers = modifiers
    self.clickCount = clickCount
    self.charset = charset
    self.environment = environment
    self.pressEvent = pressEvent
    self.isOnPressedView = isOnPressedView
    self.isFromLabel = isFromLabel
  }
}
