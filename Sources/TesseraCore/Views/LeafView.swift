import TesseraTerminalCore
import TesseraTerminalInput

/// A primitive view whose measurement and rendering are implemented directly.
///
/// Leaves are values, not runtime nodes. The graph owns their state and lends the scoped
/// capabilities supplied to their methods synchronously.
///
/// A leaf must not change, while it draws, state that its measurement reads: the graph
/// keeps its measured sizes and does not measure it again for such a change.
public protocol LeafView: View where Body == Never {
  associatedtype NodeState = Void

  func makeState() -> NodeState

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout NodeState,
    environment: EnvironmentValues
  ) -> TerminalSize

  func render(
    in region: inout RenderRegion,
    state: inout NodeState,
    environment: EnvironmentValues
  )

  /// The leaf's answer to an event routed to it while it has focus or lies on the event
  /// bubble path. The view graph does not call it.
  func handleEvent(
    _ event: InputEvent,
    state: inout NodeState,
    context: inout ResponderContext
  ) -> EventDisposition
}

/// A leaf view that draws from the time it reads in ``EnvironmentValues/now``, such as a
/// spinner.
///
/// An instant it asks for draws the leaf again, without measuring or placing it: what the
/// time changes is what it draws, never its size.
package protocol _TickingLeaf: LeafView {
  /// When the leaf is to be drawn again as time passes, in the `size` it was laid out in,
  /// which may decide what it draws. The graph asks after each layout, while a cell of the
  /// leaf is in sight, and after each instant, before it draws. A leaf whose frame has no
  /// cells is not asked: time never changes its size, so no instant can give it one.
  func tickRequirement(
    state: NodeState, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement
}

extension LeafView where NodeState == Void {
  /// Creates the stateless leaf's empty node state.
  public func makeState() {}
}

extension LeafView {
  /// Ignores events unless a leaf supplies an explicit handler.
  public func handleEvent(
    _ event: InputEvent,
    state: inout NodeState,
    context: inout ResponderContext
  ) -> EventDisposition {
    .ignored
  }
}
