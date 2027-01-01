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
  ///
  /// A press inside a layer that is the view's companion is offered here too, so the
  /// owner tells the two apart.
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
  /// is scrolled, and is hovered again as soon as the layer closes. A key or a paste takes
  /// the hover away until the pointer is next reported.
  package static let hover = Self(rawValue: 1 << 5)

  /// Word of each press the view is not offered: one outside it, or one a view inside it
  /// takes. What the view answers takes the press from no view, and asking holds off
  /// neither the press nor the hover of any view, as a row of actions a press keeps in
  /// sight needs to learn of the next press elsewhere.
  package static let watchedPresses = Self(rawValue: 1 << 6)

  /// Word, through its hovered part, that the pointer rests somewhere on the view, a view
  /// inside it that asks for the pointer included. The part is `-1` while such a view holds
  /// the pointer. It asks for moves only with ``hover``, which it goes with.
  package static let hoverWithin = Self(rawValue: 1 << 7)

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

/// A view that labels what its parent holds beside it, as a field's label does.
///
/// A primary press on it goes to the first control under its parent, in document order. One
/// that asks for presses and ``DescribedView/actsOnLabelPress`` is sent the press at its
/// first cell, holds the capture and takes the focus.
/// Any other focusable one takes the focus and is sent nothing. The label does nothing when
/// that control cannot act: it is out of sight, hidden, inert or disabled. The press then
/// goes on as one on any view does. A release counts as on the pressed view where a press on
/// that label would count, and the drags between reach no view.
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

  /// For a press offered to a view under the pointer, the part of the view that was drawn
  /// as the one the pointer rests on, as ``EnvironmentValues/hoveredPart`` gave it to the
  /// view's body; `nil` when the view was drawn with no pointer on it, as on a terminal
  /// that reports no motion, and for every other event. A view that shows targets only
  /// while the pointer is over it reads this to act only on one that was in sight.
  package var hoveredPart: Int?
  /// For a press offered to a view under the pointer, whether it comes within
  /// ``ViewGraph/multiClickInterval`` of the last press a view took with the same button,
  /// whichever view and cell that was on; `false` for every other event.
  ///
  /// ``clickCount`` starts again when the pointer slips to another cell between two presses
  /// of a multiple click. A view that must not take the rest of such a click for an answer
  /// reads this instead.
  package var isSoonAfterPress = false
  /// Whether a press that ``isSoonAfterPress`` is on the cell of that last press or one that
  /// touches it, as the rest of a multiple click is when the hand slips; `false` for every
  /// other event. Quick presses on two rows apart are two clicks.
  package var isNearLastPress = false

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
    hoveredPart: Int? = nil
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
    self.hoveredPart = hoveredPart
  }
}
