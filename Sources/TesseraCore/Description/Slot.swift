/// Marks where a described view's body places the content its caller gave it.
///
/// In cells a slot is invisible: its content lays out as though the body held it directly,
/// so `VStack { title; Slot(content) }` stacks each view of `content` as a row of the stack.
/// For the walk that builds the described tree, a slot is the only way into a described view's
/// body: the view's own cells around it are never sent, and the content inside it is. A slot
/// is the default slot, or a named one such as `end`, `head`, or `actions`.
package struct Slot<Content: View>: View, _SlotMarker, _ViewList {
  package typealias Body = Never

  /// The slot's name, or `nil` for the default slot.
  package let name: String?
  private let content: Content

  /// Places `content` in the default slot.
  package init(_ content: Content) {
    name = nil
    self.content = content
  }

  /// Places `content` in the slot called `name`.
  package init(_ name: String, _ content: Content) {
    self.name = name
    self.content = content
  }

  package static func _holdsKeyedViews(
    passing passed: inout Set<ObjectIdentifier>
  ) -> Bool {
    TesseraCore._holdsKeyedViews(Content.self, passing: &passed)
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    // A described view that passes its caller's content into an inner view's slot holds
    // `Slot(content)` inside the inner view's own slot, where it stays a node of its own.
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides,
      keepingSlot: true,
      visit
    )
  }
}

/// The type-erased view of a ``Slot`` the walk reads.
package protocol _SlotMarker {
  /// The slot's name, or `nil` for the default slot.
  var name: String? { get }
}
