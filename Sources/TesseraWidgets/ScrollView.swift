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
/// A turn of the mouse wheel over the view moves it one row, or one column sideways, unless
/// a view under the pointer inside it takes the turn; at an end the turn passes to the
/// scroll view that holds it. While its content overflows, a scroll view asks the terminal
/// to report the mouse, so a plain drag there no longer selects text and the user holds
/// the terminal's bypass key, such as Shift, to select.
///
/// While its content overflows an axis it scrolls, the view takes the arrow keys, Page Up,
/// Page Down, Home and End, as the library's fallback: after every key the views in focus
/// and the views of the kinds take, and after every key the program declares with
/// `keyBinding`. The view takes no focus. The keys are on offer while the view holds the
/// focused view and while no view on screen takes focus, and a key that moves nothing goes
/// on to the next view offered it. A program that handles keys only in
/// `Application.apply` is invisible to the view's routing, so declare those keys with
/// `keyBinding`. A binding that refuses every write leaves the keys declared and
/// unanswered.
///
/// A view whose content overflows rows draws a ``ScrollIndicator`` in its last column,
/// which it takes from the content's width, and one whose content overflows columns draws
/// one in its last row. Content that fits draws none and keeps the whole frame.
/// `scrollIndicators(_:)` chooses whether the view draws them.
///
/// A program reads what the view holds through ``onScrollGeometryChange(_:)``.
public struct ScrollView<Content: View>: View, _ScrollPortView {
  public typealias Body = Never

  let axes: Axis.Set
  /// The offset the binding held when this view was built. Reconciliation compares it and
  /// layout reads it, so a view lays out exactly the offset it was compared on.
  let offset: TerminalPosition?
  /// The program's binding, which a move writes through.
  let binding: Binding<TerminalPosition>?
  let content: Content
  /// What the program runs when the geometry the view was last laid out at changes.
  var geometryAction: ((ScrollGeometry) -> Void)?

  package var nodeOffset: Binding<TerminalPosition>?
  package var nodePort: (() -> ScrollPort?)?
  package var port: ScrollPort?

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

  /// Runs `action` with the scroll view's geometry after each layout that leaves it
  /// different from the geometry `action` was last given, the first layout included.
  ///
  /// The action runs after layout, never while a view is measured or drawn. What it changes
  /// of the program shows in the frame that same layout draws: the graph evaluates the
  /// program's body again and lays out once more before it draws. A program that answers
  /// each change with one that changes the geometry again is stopped there: the graph lays
  /// out at most three times before it draws, so the action runs at most twice, and the
  /// geometry of the third layout is given when something next lays the view out.
  ///
  /// A scroll view drawn on a described surface, whose terminal owns the offset, reports
  /// no geometry.
  ///
  /// Calling the modifier again keeps both actions, and runs them in the order they were
  /// added.
  ///
  /// - Parameter action: What the program runs with the new geometry.
  /// - Returns: The scroll view, reporting its geometry to `action`.
  public func onScrollGeometryChange(
    _ action: @escaping (ScrollGeometry) -> Void
  ) -> Self {
    var view = self
    if let earlier = geometryAction {
      view.geometryAction = { geometry in
        earlier(geometry)
        action(geometry)
      }
    } else {
      view.geometryAction = action
    }
    return view
  }
}
