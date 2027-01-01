import Synchronization

/// How code outside the views asks a graph's host for an update: something the views read
/// changed with no event and no instant to say so.
///
/// Every graph has one, which its views find in ``EnvironmentValues/wakeSignal``. ``wake()``
/// may be called from anywhere. The first call since the root was last evaluated notes that
/// an evaluation is owed and tells the host, and the ones after it do nothing, so however
/// many there are before a frame, they cost one evaluation. Evaluating the root pays what
/// is owed, whatever brought it about, so a host that is told and finds nothing owed has
/// nothing to do.
///
/// A host that has ended takes its handler back, and a wake then does nothing.
///
/// Its state is behind a lock and not in an actor because every caller is synchronous: a wake
/// comes from any thread, also from a `deinit`, and evaluating the root settles it.
package final class WakeSignal: Equatable, Sendable {
  private struct State {
    var isOwed = false
    var handler: (@Sendable () -> Void)?
  }

  private let state = Mutex(State())

  /// Whether a wake came since the root was last evaluated.
  package var isOwed: Bool {
    state.withLock { $0.isOwed }
  }

  package init() {}

  package static func == (lhs: WakeSignal, rhs: WakeSignal) -> Bool {
    lhs === rhs
  }

  /// Asks for the root to be evaluated again, by the graph's host and in its own time.
  package func wake() {
    let handler = state.withLock { state in
      guard !state.isOwed else {
        return nil as (@Sendable () -> Void)?
      }
      state.isOwed = true
      return state.handler
    }
    handler?()
  }

  /// Tells the host of each wake through `handler`, which runs where the wake was called
  /// and must not wait, and at once when one is owed already. `nil` tells nobody.
  package func setHandler(_ handler: (@Sendable () -> Void)?) {
    // The old handler goes out of the lock, since what it held may wake as it goes.
    let (isOwed, old) = state.withLock { state in
      let old = state.handler
      state.handler = handler
      return (state.isOwed, old)
    }
    _ = old
    if isOwed {
      handler?()
    }
  }

  /// Notes that the root is about to be evaluated, and reads everything there is.
  func settle() {
    state.withLock { $0.isOwed = false }
  }
}

private enum WakeSignalKey: EnvironmentKey {
  static var defaultValue: WakeSignal? { nil }
}

extension EnvironmentValues {
  /// The wake signal of the graph that draws the view; `nil` outside a graph.
  package internal(set) var wakeSignal: WakeSignal? {
    get { self[WakeSignalKey.self] }
    set { self[WakeSignalKey.self] = newValue }
  }
}
