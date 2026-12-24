import TesseraCore
import TesseraTerminalInput

/// The one loop body that every host runs once per input event.
///
/// A host owns an application and a ``ViewGraph`` in its own isolation and calls
/// ``run(_:graph:event:time:viewTime:isolation:)`` for each event it receives. The function is
/// nonisolated and takes that isolation as a parameter, so the compiler proves that the application is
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
  /// 1. The views' clock moves on to `viewTime`, so that every later stage, and the views
  ///    whose instant has come, read the time of the event. When views were due, they are
  ///    laid out and `dueViews` gets the work, which the graph's later update forgets; a
  ///    `.resize` leaves that work for its own update to count.
  /// 2. A `.resize` event resizes the graph first, so every later stage sees the new size.
  /// 3. The graph dispatches the event to its views.
  /// 4. The application applies the event when the graph left it `.ignored`, and always when it
  ///    is a resize. It gets a key as the key it stands for, which a view may name as reported.
  /// 5. The graph updates, so the next render reflects whatever the application changed.
  ///
  /// A move of the pointer that no view took and that the terminal reports only so views
  /// can draw what is under it stops at the graph: the application neither hears of it nor
  /// evaluates its body again, and only the views the pointer came to or left are drawn.
  ///
  /// A graph that routes no input, as a described surface's host sets it, answers every
  /// event `.ignored`, so each reaches the application.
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
  ///   - viewTime: The time of the event since the program's first frame, which the graph's
  ///     clock is moved on to; `nil`, or a time the clock has passed, leaves it as it is.
  ///   - isolation: The host's isolation; the host passes its own.
  ///   - dueViews: Receives the work of bringing the due views up to date, for a host that
  ///     counts what an event cost.
  /// - Returns: How the graph disposed of the event.
  @discardableResult
  package static func run<App: Application>(
    _ app: App,
    graph: ViewGraph,
    event: InputEvent,
    time: Duration? = nil,
    viewTime: Duration? = nil,
    isolation: isolated any Actor,
    dueViews: (GraphStatistics) -> Void = { _ in }
  ) -> EventDisposition {
    graph.beginStep()
    var isResize = false
    if case .resize = event {
      isResize = true
    }
    if let viewTime, graph.advance(to: viewTime), !isResize {
      graph.layoutIfNeeded()
      dueViews(graph.statistics)
    }
    if case .resize(let size) = event {
      graph.resize(to: size)
    }
    let disposition = graph.dispatch(event, at: time)
    if graph.lastDispatch?.stage == .hover {
      graph.updateHover()
      return disposition
    }
    if disposition == .ignored || isResize {
      if case .key(let key) = event {
        app.apply(.key(key.applied))
      } else {
        app.apply(event)
      }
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
