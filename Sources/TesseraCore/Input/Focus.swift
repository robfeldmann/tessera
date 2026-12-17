import TesseraTerminalInput

/// Which way focus moves through the focus order.
package enum FocusDirection: Equatable, Sendable {
  /// To the focusable view before the focused one, from the first to the last.
  case backward
  /// To the focusable view after the focused one, from the last to the first.
  case forward
}

/// One change of the graph's focus: the view that held it, the view that holds it now, and
/// why it moved.
package struct FocusChange: Equatable, Sendable {
  /// Why focus moved.
  package enum Cause: Equatable, Sendable {
    /// A click on a focusable view.
    case click
    /// A call to ``ViewGraph/focus(_:)`` or ``ViewGraph/advanceFocus(_:)``.
    case programmatic
    /// The focused view left the focus order: it was removed, hidden, disabled, clipped
    /// out of sight, or given no room.
    case removed
    /// Tab or Shift-Tab.
    case tab
  }

  /// The view that held focus, or `nil` when none did.
  package var from: NodeIdentity?

  /// The view that holds focus now, or `nil` when none does.
  package var to: NodeIdentity?

  /// Why focus moved.
  package var cause: Cause

  /// A change from `from` to `to` because of `cause`.
  package init(from: NodeIdentity?, to: NodeIdentity?, cause: Cause) {
    self.from = from
    self.to = to
    self.cause = cause
  }
}

/// The step of key routing at which a view takes an event, or would.
package enum DispatchStage: Equatable, Sendable {
  /// An ancestor of the focused view.
  case ancestor
  /// A visible view that declares the key and is not on the focus chain.
  case declared
  /// The focused view.
  case focused
  /// The graph itself, which moved focus for Tab or Shift-Tab.
  case focusMove
}

/// What ``ViewGraph/dispatch(_:)`` did with one input event.
package struct DispatchRecord: Equatable, Sendable {
  /// The event dispatched.
  package var event: InputEvent

  /// What the graph answered: ``EventDisposition/ignored`` sends the event on to the
  /// application.
  package var disposition: EventDisposition

  /// The view that took the event; `nil` when the event was ignored or the graph moved
  /// focus.
  package var handler: NodeIdentity?

  /// The step at which the event was taken; `nil` when it was ignored.
  package var stage: DispatchStage?

  /// The described event the handler received; `nil` when no view took the event.
  package var describedEvent: DescribedEvent?

  /// Every view offered the event, in the order offered, the handler last.
  package var path: [NodeIdentity]

  /// A record of `event` and what became of it.
  package init(
    event: InputEvent,
    disposition: EventDisposition,
    handler: NodeIdentity? = nil,
    stage: DispatchStage? = nil,
    describedEvent: DescribedEvent? = nil,
    path: [NodeIdentity] = []
  ) {
    self.event = event
    self.disposition = disposition
    self.handler = handler
    self.stage = stage
    self.describedEvent = describedEvent
    self.path = path
  }
}

/// A key a visible view declares, with where routing would offer it to that view.
package struct DeclaredKey: Equatable, Sendable {
  /// The view that declares the key.
  package var node: NodeIdentity

  /// The declaration.
  package var declaration: KeyDeclaration

  /// Where the view stands in routing: ``DispatchStage/focused``,
  /// ``DispatchStage/ancestor`` for a view on the focus chain, and otherwise
  /// ``DispatchStage/declared``.
  package var stage: DispatchStage

  /// The key `declaration` of the view `node`, offered at `stage`.
  package init(node: NodeIdentity, declaration: KeyDeclaration, stage: DispatchStage) {
    self.node = node
    self.declaration = declaration
    self.stage = stage
  }
}

package enum _IsFocusedKey: EnvironmentKey {
  package static var defaultValue: Bool { false }
}

extension EnvironmentValues {
  /// Whether the nearest focusable view that holds this place, the view itself included,
  /// has focus.
  ///
  /// The graph sets it for what a focusable view's body holds, so a kind reads it with an
  /// ``EnvironmentReader`` in its body to draw its focused form. A view that is not
  /// focusable passes on the value it was given, so content inside a focused pane reads
  /// `true`, and a focusable view nested in it reads its own focus.
  package var isFocused: Bool {
    get { self[_IsFocusedKey.self] }
    set { self[_IsFocusedKey.self] = newValue }
  }
}
