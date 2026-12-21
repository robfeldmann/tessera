import TesseraCore
import TesseraTerminalCore

/// What a ``ScrollView`` holds as it was last laid out: the size of its content, the size
/// of the container that shows it, and the offset the content is drawn at.
///
/// A program reads it through `onScrollGeometryChange(for:of:action:)`, to page by its own
/// keys or to show whether there is anything to scroll.
public struct ScrollGeometry: Equatable, Sendable {
  /// The offset the content is drawn at, between zero and ``maximumOffset`` on each axis.
  public let contentOffset: TerminalPosition

  /// The size the content measured at.
  ///
  /// On an axis the view scrolls, the content measures at its ideal length; on the other it
  /// is offered the container's.
  public let contentSize: TerminalSize

  /// The size of the part of the view that shows the content, without the cells its
  /// ``ScrollIndicator`` takes.
  public let containerSize: TerminalSize

  /// The largest offset that still fills the container: `max(content - container, 0)` on
  /// each axis the view scrolls, and zero on an axis it does not.
  public let maximumOffset: TerminalPosition

  /// The part of the content the container shows, in the content's cells.
  public var visibleRect: Rect {
    Rect(origin: contentOffset, size: containerSize)
  }

  /// The geometry of `port`, or the zero geometry when there is none, which is what an
  /// action's old value is made from at the first layout.
  init(_ port: ScrollPort?) {
    let zero = TerminalPosition(column: 0, row: 0)
    contentOffset = port?.offset ?? zero
    contentSize = port?.contentSize ?? TerminalSize(columns: 0, rows: 0)
    containerSize = port?.viewportSize ?? TerminalSize(columns: 0, rows: 0)
    maximumOffset = port?.maximumOffset ?? zero
  }
}

extension View {
  /// Runs `action` when a value made from the geometry of the nearest scroll view in this
  /// view changes, with the value before and the value after.
  ///
  /// After each layout that leaves the scroll view's geometry other than the geometry last
  /// given here, `transform` makes a value of the new geometry and of the old, and
  /// `action` runs only when the two differ. Make the value no larger than what the program
  /// shows, such as whether there is anything to scroll, so a move that changes nothing
  /// the program shows runs nothing:
  ///
  /// ```swift
  /// ScrollView(.vertical, offset: $offset) { rows }
  ///   .scrollIndicators(.hidden)
  ///   .onScrollGeometryChange(for: Bool.self) { geometry in
  ///     geometry.maximumOffset.row > 0
  ///   } action: { _, canScroll in
  ///     self.canScroll = canScroll
  ///   }
  /// ```
  ///
  /// At the first layout the old value is made from a geometry of zero sizes and offsets,
  /// so `action` runs then only when the value of the first geometry differs from that of
  /// zero.
  ///
  /// The nearest scroll view is the first in document order that no other scroll view in
  /// this view holds. A scroll view another holds is never this view's, and a view that
  /// holds no scroll view never runs `action`. Calling the modifier again keeps both, each
  /// with its own value; the inner runs first.
  ///
  /// The action runs after layout, never while a view is measured or drawn. When it runs,
  /// what it changes of the program shows in the frame that same layout draws: the graph
  /// evaluates the program's body again and lays out once more before it draws. When no
  /// action runs, the graph does neither. A program that answers each change with one that
  /// changes the value again is stopped there: the graph lays out at most three times
  /// before it draws, so the action runs at most twice, and the geometry of the third
  /// layout is given when something next lays the view out.
  ///
  /// A scroll view drawn on a described surface, whose terminal owns the offset, reports
  /// no geometry.
  ///
  /// - Parameters:
  ///   - type: The type of the value made from the geometry.
  ///   - transform: Makes the value from a geometry.
  ///   - action: What the program runs with the old value and the new when the value
  ///     changes.
  /// - Returns: This view, running `action` when the value changes.
  public func onScrollGeometryChange<T>(
    for type: T.Type,
    of transform: @escaping (ScrollGeometry) -> T,
    action: @escaping (_ oldValue: T, _ newValue: T) -> Void
  ) -> some View where T: Equatable {
    ScrollGeometryObserver(content: self, transform: transform, action: action)
  }
}

/// The view that runs a program's action when a value made from the geometry of the
/// nearest scroll view it holds changes.
///
/// It is a structural view with one child, so layout, drawing and the described tree look
/// through it as they do through an identity modifier; only the graph's walk after layout
/// sees it.
struct ScrollGeometryObserver<Content: View, Value: Equatable>: _ScrollPortObserver {
  typealias Body = Never

  var content: Content
  var transform: (ScrollGeometry) -> Value
  var action: (Value, Value) -> Void

  func observe(from old: ScrollPort?, to new: ScrollPort) -> Bool {
    let oldValue = transform(ScrollGeometry(old))
    let newValue = transform(ScrollGeometry(new))
    guard oldValue != newValue else {
      return false
    }
    action(oldValue, newValue)
    return true
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .body, view: content, environment: environment,
        environmentOverrides: environmentOverrides))
  }
}
