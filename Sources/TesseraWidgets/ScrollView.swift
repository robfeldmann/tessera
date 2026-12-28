import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// A viewport that presents a translated portion of its content.
///
/// Given an `offset` binding, the view lays out the binding's value, and every move it makes
/// writes through the binding. Given none, the view keeps an offset of its own, which starts
/// at the origin and lasts as long as the view's place in the hierarchy. Either way the
/// content is drawn at the offset held to `0...max(content - viewport, 0)` on each axis the
/// view scrolls, and at zero on the other; holding it never writes the binding.
///
/// Several views the view holds stand one under the other, flush leading with no space
/// between them, whichever axes it scrolls. A program that wants them another way gives the
/// view one that arranges them, such as an `HStack`. A `Divider` or a `Spacer` among them
/// follows that column, whatever stack the scroll view is in.
///
/// A turn of the mouse wheel over the view moves it one row, or one column sideways, unless
/// a view under the pointer inside it takes the turn; at an end the turn passes to the
/// scroll view that holds it. While its content overflows, a scroll view asks the terminal
/// to report the mouse, so a plain drag there no longer selects text and the user holds
/// the terminal's bypass key, such as Shift, to select.
///
/// While its content overflows an axis it scrolls, the view takes the arrow keys, Page Up,
/// Page Down, Home and End, and the letters `h`, `j`, `k`, `l`, `g` and `G` for Left, Down,
/// Up, Right, Home and End, as the library's fallback: after every key the views in focus
/// and the views of the kinds take, and after every key the program declares with
/// `keyBinding`. The scroll views around the focused view come first, the innermost first.
/// A key none of them has goes to the first scroll view in sight that has it, in document
/// order, and the innermost there. A view has Left and Right only while its content
/// overflows sideways, and the up and down keys only while it overflows downward; at an end
/// it still has them. So Page Down scrolls the page beside a focused list, and Down does
/// once the list is at its end and the key is pressed anew: the repeats of a held key go
/// only to the view that took the press. A letter never scrolls while a view takes text. A
/// layer that takes the keys keeps what is behind it still; beside one that leaves the
/// focus where it is, the scroll views around the focused view scroll.
///
/// The view takes no focus. Tab reaches the views it has scrolled away, and a view that
/// takes focus there is brought into sight. A program that handles keys only in
/// `Application.apply` is invisible to the view's routing, so declare those keys with
/// `keyBinding`: `apply` sees such a letter or arrow only when no scroll view offered it can
/// move further that way. A binding that refuses every write leaves the keys declared and
/// unanswered, and focus that lands on a view out of sight stays there, unseen.
///
/// A view whose content overflows rows draws a ``ScrollIndicator`` in its last column,
/// which it takes from the content's width, and one whose content overflows columns draws
/// one in its last row. Content that fits draws none and keeps the whole frame.
/// `scrollIndicators(_:)` chooses whether the view draws them,
/// `scrollIndicatorStyle(_:)` the glyphs it draws them with, and
/// `scrollIndicatorPlacement(_:)` can put the thumb of the vertical one on the right edge
/// of the `Box` around the view instead, which leaves the last column to the content.
///
/// A program reads what the view holds through `onScrollGeometryChange(for:of:action:)`.
public struct ScrollView<Content: View>: View, _LayoutValueProvider, _ScrollPortView {
  public typealias Body = Never

  let axes: Axis.Set
  /// The offset the binding held when this view was built. Reconciliation compares it and
  /// layout reads it, so a view lays out exactly the offset it was compared on.
  let offset: TerminalPosition?
  /// The program's binding, which a move writes through.
  let binding: Binding<TerminalPosition>?
  let content: Content

  package var nodeOffset: Binding<KeptScrollOffset>?
  package var nodePort: (() -> ScrollPort?)?
  package var port: ScrollPort?
  package var wording = Wording()
  /// Whether the view declares keys while its content overflows.
  private(set) var offersKeys = true
  /// Whether the view was made to keep its place in its content, so a view that was not
  /// never casts its content to find out.
  private(set) var keepsPlace = false
  /// What the view adds as the pane of a ``Scroll``; `nil` in a scroll view of its own.
  private(set) var pane: ScrollPane?

  public init(
    _ axes: Axis.Set = .vertical,
    offset: Binding<TerminalPosition>? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.axes = axes
    self.offset = offset?.wrappedValue
    binding = offset
    self.content = content()
  }

  /// A scroll view that keeps its place in `content`, as ``_ScrollAnchoring`` says. The
  /// content is given whole, as a builder would wrap it in a view that keeps no place.
  package init(
    _ axes: Axis.Set = .vertical,
    offset: Binding<TerminalPosition>? = nil,
    keepingPlaceIn content: Content
  ) where Content: _ScrollAnchoring {
    self.axes = axes
    self.offset = offset?.wrappedValue
    binding = offset
    self.content = content
    keepsPlace = true
  }

  /// The scroll view of a ``Scroll``, which keeps its place in `content` and draws what
  /// `pane` adds over the rows in sight.
  init(
    offset: Binding<TerminalPosition>?, pane: ScrollPane, keepingPlaceIn content: Content
  ) where Content: _ScrollAnchoring {
    self.init(offset: offset, keepingPlaceIn: content)
    self.pane = pane
  }

  /// The scroll view that is the pane of a split, with what `pane` asks of it.
  init(pane: ScrollPane, @ViewBuilder content: () -> Content) {
    self.init(content: content)
    self.pane = pane
  }

  /// This view, declaring its keys only if `offersKeys`: a layer whose owner has its keys
  /// is offered those of a scroll view in it before what the layer declined.
  func offeringKeys(_ offersKeys: Bool) -> Self {
    var view = self
    view.offersKeys = offersKeys
    return view
  }
}
