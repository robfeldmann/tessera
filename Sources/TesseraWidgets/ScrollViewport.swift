import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// The port of a scroll view: a viewport that presents a translated portion of its content,
/// takes the wheel and the keys that move it, and draws its marks. ``ScrollView`` is one,
/// and so are the scrolling parts of a split, an overlay, and a picker sheet.
///
/// It lays out the offset `offset` holds, or one its node keeps when given none, held to
/// `0...max(content - viewport, 0)` on each axis it scrolls and at zero on the other.
struct ScrollViewport<Content: View>: View, _LayoutValueProvider, _ScrollPortView {
  typealias Body = Never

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
  /// What the view adds over its rows; `nil` in one that adds nothing.
  private(set) var pane: ScrollPane?

  init(
    offset: Binding<TerminalPosition>? = nil, @ViewBuilder content: () -> Content
  ) {
    axes = .vertical
    self.offset = offset?.wrappedValue
    binding = offset
    self.content = content()
  }

  /// The port of a ``ScrollView``, which keeps its place in `content`, as
  /// ``_ScrollAnchoring`` says, and draws what `pane` adds over the rows in sight. The
  /// content is given whole, as a builder would wrap it in a view that keeps no place.
  init(
    _ axes: Axis.Set = .vertical, offset: Binding<TerminalPosition>?,
    pane: ScrollPane? = nil, keepingPlaceIn content: Content
  ) where Content: _ScrollAnchoring {
    self.axes = axes
    self.offset = offset?.wrappedValue
    binding = offset
    self.content = content
    keepsPlace = true
    self.pane = pane
  }

  /// The port that is the pane of a split, with what `pane` asks of it.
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
