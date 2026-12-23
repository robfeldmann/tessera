/// A view that says whether the views it holds have focus by default.
///
/// The graph reads it as it collects the focus order: a view that takes focus inside one
/// that prefers default focus, and in no nearer one that does not, is a candidate. Such a
/// view is no described view: layout, drawing and the described tree look through it.
package protocol _DefaultFocusPreferring: View {
  /// Whether the views this one holds prefer default focus.
  var prefersDefaultFocus: Bool { get }
}

/// The view that marks what it holds as where focus goes by default.
struct DefaultFocusView<Content: View>: _DefaultFocusPreferring, _StructuralView {
  typealias Body = Never

  var content: Content
  var prefersDefaultFocus: Bool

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

/// A view a program asks to give focus to, or to a view it holds.
///
/// The graph gives focus when the request of a view it holds changes to one that is not
/// nil. Such a view is no described view: layout, drawing and the described tree look
/// through it.
package protocol _FocusRequesting: View {
  /// What the program last asked with, or `nil` when it asks for nothing.
  var focusRequest: (any Equatable)? { get }
}

/// The view that gives what it holds focus when the program asks.
struct FocusRequestView<Content: View, Request: Equatable>: _FocusRequesting,
  _StructuralView
{
  typealias Body = Never

  var content: Content
  var request: Request?

  var focusRequest: (any Equatable)? {
    request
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

extension View {
  /// This view preferred as the one that has focus when the graph gives focus by default.
  ///
  /// While any view on screen takes focus, one has it. The graph gives it by default when
  /// no view has it, as at launch, and when the focused view stops taking focus: it is
  /// removed, as the content of a tab is when another tab is chosen, hidden, disabled, or
  /// made inert. Focus then goes to the first view on screen, in document order, that
  /// prefers default focus, or, when none does, to the first view on screen that takes
  /// focus. A focused view scrolled out of sight keeps focus, and a view scrolled out of
  /// sight is given none by default.
  ///
  /// The view it is written on is preferred when it takes focus, and otherwise the views
  /// in it that take focus are, the first of them on screen winning. A preference
  /// holds only while its view is on screen, so the content of each tab can name its own
  /// first view, and a nearer `prefersDefaultFocus(false)` takes it back for what it holds.
  /// Tab, Shift-Tab, a click and every other way focus moves are unchanged by it.
  ///
  /// ```swift
  /// Col {
  ///   Filters()
  ///   Table(columns: columns, rows: rows)
  ///     .selectable()
  ///     .prefersDefaultFocus()
  /// }
  /// ```
  ///
  /// - Parameter prefersDefaultFocus: Whether the view, or the views in it, prefer default
  ///   focus: `true` by default.
  public func prefersDefaultFocus(_ prefersDefaultFocus: Bool = true) -> some View {
    DefaultFocusView(content: self, prefersDefaultFocus: prefersDefaultFocus)
  }

  /// This view given focus when the program asks with a new `request`.
  ///
  /// Focus goes to this view, or to its default field, each time `request` changes to
  /// another value that is not `nil`, even out of sight; the page scrolls to it. The default
  /// field is the first view in it that prefers default focus, or else the first that takes
  /// focus.
  ///
  /// Only a change asks, so give each attempt a value of its own: a form that is saved
  /// twice with the same first error asks twice, with a count of the attempts for instance.
  /// The value the view is first built with asks for nothing; ``prefersDefaultFocus(_:)``
  /// says where focus starts.
  ///
  /// ```swift
  /// Input($name).takesFocus(on: firstError == .name ? attempts : nil)
  /// ```
  ///
  /// Of two views asked in one update the first in document order has it. A request made
  /// under an open layer that takes the keys waits for the layer to close, and gives way to
  /// a later one; one that changes to `nil` while it waits is withdrawn, and focus goes back
  /// to where it was. When nothing in the view takes focus, as while it is disabled, inert or
  /// hidden, focus stays where it is and the request is spent.
  ///
  /// - Parameter request: What the program asks with, or `nil` while it asks for nothing.
  @_spi(Kinds)
  public func takesFocus<Request: Equatable>(on request: Request?) -> some View {
    FocusRequestView(content: self, request: request)
  }
}
