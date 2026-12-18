import TesseraCore
import TesseraTerminalInput

/// The one loop body that every host runs once per input event.
///
/// A host owns an application and a ``ViewGraph`` in its own isolation and calls
/// ``run(_:graph:event:time:isolation:)`` for each event it receives. The function is nonisolated
/// and takes that isolation as a parameter, so the compiler proves that the application is
/// only ever touched from the host that owns it: a main-actor host passes `MainActor.shared`,
/// which accepts an application with a main-actor isolated conformance, and a host on any
/// other actor passes `self`, which rejects it at the call site. There is no default for the
/// parameter, so a caller must name an isolation: a synchronous nonisolated caller cannot
/// compile the call, and an async caller that passes another actor hops to it.
package enum Step {
  /// Delivers one input event to the graph and the application, then updates the graph.
  ///
  /// The order is fixed:
  ///
  /// 1. A `.resize` event resizes the graph first, so every later stage sees the new size.
  /// 2. The graph dispatches the event to its views.
  /// 3. The application applies the event when the graph left it `.ignored`, and always when it
  ///    is a resize.
  /// 4. The graph updates, so the next render reflects whatever the application changed.
  ///
  /// A resize always reaches the application, whatever the graph answered. It describes the
  /// terminal rather than the user, so it is never routed to a view, and a view that handled it
  /// would otherwise hide the new size from the application's model. Events other than resizes
  /// reach the application only when no view handled them.
  ///
  /// - Parameters:
  ///   - app: The application, owned by the host.
  ///   - graph: The view graph that lowers `app.body`, owned by the host.
  ///   - event: The input event to deliver.
  ///   - time: When the event arrived on the host's input clock, a duration from any origin
  ///     the host keeps fixed, which the graph counts double clicks by; `nil` counts every
  ///     press as a single click.
  ///   - isolation: The host's isolation; the host passes its own.
  /// - Returns: How the graph disposed of the event.
  @discardableResult
  package static func run<App: Application>(
    _ app: App,
    graph: ViewGraph,
    event: InputEvent,
    time: Duration? = nil,
    isolation: isolated any Actor
  ) -> EventDisposition {
    step(app, graph: graph, event: event, time: time, routes: true, isolation: isolation)
  }

  /// Delivers one input event to the application without routing it to views, then
  /// updates the graph.
  ///
  /// This is the step for a host whose views draw on a described surface, where the
  /// terminal owns focus and sends a view its events itself: the graph moves no focus and
  /// offers no key to a view, so every event reaches ``Application/apply(_:)``, Tab
  /// included. A resize resizes the graph first, as in ``run(_:graph:event:time:isolation:)``.
  ///
  /// - Parameters:
  ///   - app: The application, owned by the host.
  ///   - graph: The view graph that lowers `app.body`, owned by the host.
  ///   - event: The input event to deliver.
  ///   - isolation: The host's isolation; the host passes its own.
  package static func runUnrouted<App: Application>(
    _ app: App,
    graph: ViewGraph,
    event: InputEvent,
    isolation: isolated any Actor
  ) {
    step(app, graph: graph, event: event, time: nil, routes: false, isolation: isolation)
  }

  @discardableResult
  private static func step<App: Application>(
    _ app: App,
    graph: ViewGraph,
    event: InputEvent,
    time: Duration?,
    routes: Bool,
    isolation: isolated any Actor
  ) -> EventDisposition {
    graph.beginStep()
    var isResize = false
    if case .resize(let size) = event {
      isResize = true
      graph.resize(to: size)
    }
    let disposition = routes ? graph.dispatch(event, at: time) : .ignored
    if disposition == .ignored || isResize {
      app.apply(event)
    }
    graph.update()
    return disposition
  }

  /// Delivers one described event to a node of the graph, then updates the graph.
  ///
  /// This is the step for an event that is not raw input: one a surface or a scenario
  /// addresses to a described node by identity. The node's view takes it through its
  /// `receive`, which changes the app's state, and the graph updates so the next render
  /// reflects the change; a change that alters nothing leaves the graph clean. The
  /// application's ``Application/apply(_:)`` is not called, because it is the place for
  /// raw input that no kind took, and this event is addressed to a kind.
  ///
  /// An event for a node the graph no longer holds throws before anything changes, and the
  /// graph is not updated.
  ///
  /// - Parameters:
  ///   - event: The described event to deliver.
  ///   - identity: The node, as the graph's described tree reports it.
  ///   - graph: The view graph that lowers the application's body, owned by the host.
  ///   - isolation: The host's isolation; the host passes its own.
  /// - Returns: Whether the node's view took the event.
  @discardableResult
  package static func deliver(
    _ event: DescribedEvent,
    to identity: NodeIdentity,
    graph: ViewGraph,
    isolation: isolated any Actor
  ) throws(EventDeliveryError) -> EventDisposition {
    let disposition = try graph.deliver(event, to: identity)
    graph.beginStep()
    graph.update()
    return disposition
  }
}
