/// A view that says whether the views it holds are inert.
///
/// The graph reads it as it routes input: an inert view and every view in it take no
/// focus, are offered no key, paste or pointer event, and capture no input. Such a view is
/// no described view: layout, drawing and the described tree look through it.
package protocol _InertView: View {
  /// Whether the views this one holds are inert.
  var isInert: Bool { get }

  /// Whether the views it holds own the keys they show while they are inert, as disabled
  /// ones do, so that a host leaves those keys alone.
  var ownsKeys: Bool { get }
}

/// The view that makes what it holds inert.
struct InertView<Content: View>: _InertView, _StructuralView {
  typealias Body = Never

  var content: Content
  var isInert: Bool
  var ownsKeys = false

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
  /// This view drawn as it is, but taking no part in input.
  ///
  /// An inert view and every view in it take no focus, so Tab passes them by and focus is
  /// never given to them by default, and none of them is offered a key, a paste or a
  /// pointer event, or captures input. A key or a click reaches the program as though they
  /// were not there. They draw unchanged: an inert list draws its selection as a list that
  /// does not have focus does, and an inert button draws as an enabled one. A menu or a
  /// dialog open in one is drawn over the page, takes neither keys nor presses, and is not
  /// closed by them.
  ///
  /// Use it to show a live sample of a view inside a program that keeps the keys for
  /// itself, as a catalogue does that moves its page with the same keys its sample lists
  /// would take, declaring them with `keyBinding`. A view that should look unavailable is
  /// `disabled(_:)` instead.
  ///
  /// `inert(false)` inside an inert view does not make what it holds take part again.
  ///
  /// ```swift
  /// VStack {
  ///   TreeControl(nodes: sampleFolders).inert()
  /// }
  /// .keyBinding("down", label: "next sample") { sample += 1 }
  /// ```
  ///
  /// - Parameter isInert: Whether the view and the views in it take no part in input:
  ///   `true` by default.
  public func inert(_ isInert: Bool = true) -> some View {
    InertView(content: self, isInert: isInert)
  }

  /// This view inert while `isDisabled`, as ``inert(_:)`` makes it, but still owning the
  /// keys it shows: a disabled control answers for its key, and a sample does not.
  package func inertAsDisabled(_ isDisabled: Bool) -> some View {
    InertView(content: self, isInert: isDisabled, ownsKeys: true)
  }
}

extension InertView: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    InertView<_>(content: row, isInert: isInert, ownsKeys: ownsKeys)
  }
}
