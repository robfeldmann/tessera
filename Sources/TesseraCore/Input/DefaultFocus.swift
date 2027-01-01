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
  /// VStack {
  ///   Filters()
  ///   Table(animals, selection: $selected) {
  ///     TableColumn("Animal", value: \.name)
  ///   }
  ///   .prefersDefaultFocus()
  /// }
  /// ```
  ///
  /// - Parameter prefersDefaultFocus: Whether the view, or the views in it, prefer default
  ///   focus: `true` by default.
  public func prefersDefaultFocus(_ prefersDefaultFocus: Bool = true) -> some View {
    DefaultFocusView(content: self, prefersDefaultFocus: prefersDefaultFocus)
  }
}

extension DefaultFocusView: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    DefaultFocusView<_>(content: row, prefersDefaultFocus: prefersDefaultFocus)
  }
}
