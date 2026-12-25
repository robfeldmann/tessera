/// The clock a session stamps its input with and wakes a waiting reader by.
///
/// A test passes one it moves itself, so that no test waits for real time to pass.
package struct TerminalSessionClock: Sendable {
  /// The system's clock, which goes on while the machine sleeps.
  package static let continuous = Self(
    now: { ContinuousClock.now },
    sleep: { try await ContinuousClock().sleep(until: $0) })

  package var now: @Sendable () -> ContinuousClock.Instant

  /// Returns once `now` has reached the instant, and throws when the task is cancelled
  /// before that.
  package var sleep: @Sendable (ContinuousClock.Instant) async throws -> Void

  package init(
    now: @escaping @Sendable () -> ContinuousClock.Instant,
    sleep: @escaping @Sendable (ContinuousClock.Instant) async throws -> Void
  ) {
    self.now = now
    self.sleep = sleep
  }
}
