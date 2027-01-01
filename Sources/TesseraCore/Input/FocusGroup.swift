/// A view whose focusable views are one Tab stop, between which the arrows move focus.
///
/// The graph reads it as it collects the focus order. Such a view is no described view:
/// layout, drawing and the described tree look through it.
package protocol _FocusGroupView: View {}

/// The view that makes one Tab stop of the views it holds.
struct FocusGroupView<Content: View>: _FocusGroupView, _StructuralView {
  typealias Body = Never

  var content: Content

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
  /// Makes the views in this one that take focus a single Tab stop, and lets the arrow
  /// keys move focus between them.
  ///
  /// Use it for a run of views that belong together, such as the messages of a
  /// conversation or a row of attachments, so that Tab passes them in one step.
  ///
  /// ```swift
  /// ScrollView {
  ///   VStack {
  ///     ForEach(messages) { message in
  ///       MessageView(message)
  ///     }
  ///   }
  ///   .focusGroup()
  /// }
  /// ```
  ///
  /// Tab and Shift-Tab into the group give focus to the view that last had it there. When
  /// none has, Tab goes to the first view in sight and Shift-Tab to the last. When the
  /// remembered view is gone or disabled, its nearest neighbor takes its place. The next
  /// Tab or Shift-Tab leaves the group.
  ///
  /// An arrow key that the focused view does not use moves focus to the next or the
  /// previous view, in the order Tab would take. Views stacked in a column answer Up and
  /// Down, views side by side Left and Right, and views in several rows and columns all
  /// four. In a grid Down also goes to the next view in Tab order, which can be the one
  /// to the right. Focus does not wrap: at either end of the group, the key goes on to
  /// the views around it.
  ///
  /// A text field or a slider in a row keeps Left and Right for itself, so stack such
  /// views in a column.
  ///
  /// The letters `h`, `j`, `k` and `l` do what the arrows do when no view uses them and
  /// the focused view takes no text. A program that needs one of them binds it with
  /// `keyBinding`, which comes first.
  ///
  /// In a scroll view, the view focus arrives at is brought into sight. An arrow first
  /// scrolls through the rest of a view too tall to be seen at once, and through what
  /// lies between two views, and moves focus once the next view is near. When the user
  /// has scrolled the focused view out of sight, an arrow goes on from what is in sight.
  ///
  /// A group inside a group is one of the outer group's views: an arrow moves into it
  /// and, at its end or across its direction, out of it. Give each of several columns
  /// side by side a group of its own inside the outer one, so that Left and Right move
  /// between them.
  public func focusGroup() -> some View {
    FocusGroupView(content: self)
  }
}

extension FocusGroupView: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    FocusGroupView<_>(content: row)
  }
}
