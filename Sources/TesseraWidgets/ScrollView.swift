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
public struct ScrollView<Content: View>: View, _ScrollPortView {
  public typealias Body = Never

  let axes: Axis.Set
  /// The offset the binding held when this view was built. Reconciliation compares it and
  /// layout reads it, so a view lays out exactly the offset it was compared on.
  let offset: TerminalPosition?
  /// The program's binding, which a move writes through.
  let binding: Binding<TerminalPosition>?
  let content: Content

  package var nodeOffset: Binding<TerminalPosition>?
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
}
