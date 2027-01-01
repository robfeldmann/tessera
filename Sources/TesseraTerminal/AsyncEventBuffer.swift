/// A cancellation-safe asynchronous FIFO buffer for session event streams.
package actor AsyncEventBuffer<Element: Sendable> {
  package typealias CoalescingPredicate =
    @Sendable (
      _ buffered: Element,
      _ incoming: Element
    ) -> Bool

  /// How a read that may have a deadline ended.
  package enum Read {
    case element(Element)
    /// The buffer finished, with every element read.
    case finished
    /// The deadline passed with no element to read.
    case timedOut
    /// ``AsyncEventBuffer/wake()`` ended the read, with no element to read.
    case woken
  }

  private struct Waiter {
    let id: Int
    let continuation: CheckedContinuation<Read, any Error>
    /// Sleeps until the read's deadline, when it has one.
    let timer: Task<Void, Never>?
    /// Whether ``AsyncEventBuffer/wake()`` ends the read.
    let isWakeable: Bool

    /// Ends the read, whose timer has nothing left to wait for.
    func resume(with result: Result<Read, any Error>) {
      timer?.cancel()
      continuation.resume(with: result)
    }
  }

  /// Waiters cancelled before their continuation was appended.
  ///
  /// `cancelWaiter(id:)` records an ID here only while `next()` for that ID is pending, so
  /// a cancellation that arrives after the waiter already received its element leaves no
  /// entry behind.
  private var cancelledWaiterIDs: Set<Int> = []
  private var elements: [Element] = []
  private var finished = false
  /// Whether a wake came that no read has answered.
  private var isWoken = false
  private var nextWaiterID = 0
  private var pendingWaiterIDs: Set<Int> = []
  private var waiters: [Waiter] = []
  private let coalescing: CoalescingPredicate?

  package var waiterCount: Int {
    waiters.count
  }

  /// The number of recorded early cancellations; a test seam for the waiter-ID bookkeeping.
  package var cancelledWaiterCount: Int {
    cancelledWaiterIDs.count
  }

  package init(coalescing: CoalescingPredicate? = nil) {
    self.coalescing = coalescing
  }

  package func finish() {
    guard finished == false else {
      return
    }

    finished = true
    let waiters = waiters
    self.waiters = []
    cancelledWaiterIDs.removeAll()

    for waiter in waiters {
      waiter.resume(with: .success(.finished))
    }
  }

  /// Waits for the next element; `nil` once the buffer has finished and holds none.
  package func next() async throws -> Element? {
    if case .element(let element) = try await read(until: nil, isWakeable: false) {
      return element
    }
    return nil
  }

  /// Waits for the next element until `deadline` on `clock`, or for as long as it takes when
  /// that is `nil`, with no timer, and until ``wake()``.
  ///
  /// The buffer decides between an element and the deadline in its own isolation, so an
  /// element that arrives as the deadline passes is either this read's result or still
  /// buffered for the next one. An element that is already buffered is read however late
  /// it is, and a deadline that has passed ends the read without a wait.
  package func next(
    until deadline: ContinuousClock.Instant?, on clock: TerminalSessionClock
  ) async throws -> Read {
    try await read(until: deadline.map { ($0, clock) }, isWakeable: true)
  }

  /// Ends the read that waits in ``next(until:on:)``, or the next one that finds no element,
  /// as `woken`. Wakes that no read has answered count as one.
  package func wake() {
    guard finished == false else {
      return
    }
    if let index = waiters.firstIndex(where: \.isWakeable) {
      waiters.remove(at: index).resume(with: .success(.woken))
    } else {
      isWoken = true
    }
  }

  private func read(
    until limit: (deadline: ContinuousClock.Instant, clock: TerminalSessionClock)?,
    isWakeable: Bool
  ) async throws -> Read {
    if elements.isEmpty == false {
      return .element(elements.removeFirst())
    }

    if finished {
      return .finished
    }

    if isWakeable, isWoken {
      try Task.checkCancellation()
      isWoken = false
      return .woken
    }

    if let limit, limit.clock.now() >= limit.deadline {
      // Nothing below runs to notice the cancellation of a reader that is always late.
      try Task.checkCancellation()
      return .timedOut
    }

    let waiterID = nextWaiterID
    nextWaiterID += 1
    pendingWaiterIDs.insert(waiterID)
    defer {
      pendingWaiterIDs.remove(waiterID)
      cancelledWaiterIDs.remove(waiterID)
    }

    return try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        if cancelledWaiterIDs.remove(waiterID) != nil {
          continuation.resume(throwing: CancellationError())
        } else {
          let timer = limit.map { limit in
            Task {
              guard (try? await limit.clock.sleep(limit.deadline)) != nil else {
                return
              }
              self.expireWaiter(id: waiterID)
            }
          }
          waiters.append(
            Waiter(
              id: waiterID, continuation: continuation, timer: timer,
              isWakeable: isWakeable))
        }
      }
    } onCancel: {
      Task {
        await self.cancelWaiter(id: waiterID)
      }
    }
  }

  /// Removes and returns every element waiting to be read, oldest first, without waiting
  /// for more.
  package func takeBuffered() -> [Element] {
    defer { elements.removeAll() }
    return elements
  }

  package func yield(_ element: Element) {
    guard finished == false else {
      return
    }

    if waiters.isEmpty == false {
      let waiter = waiters.removeFirst()
      waiter.resume(with: .success(.element(element)))
    } else if shouldCoalesce(elements.last, with: element) {
      elements[elements.index(before: elements.endIndex)] = element
    } else {
      elements.append(element)
    }
  }

  private func shouldCoalesce(_ buffered: Element?, with incoming: Element) -> Bool {
    guard let buffered, let coalescing else {
      return false
    }
    return coalescing(buffered, incoming)
  }

  /// Ends the read with `id` at its deadline, unless it has already returned.
  private func expireWaiter(id: Int) {
    if let index = waiters.firstIndex(where: { $0.id == id }) {
      waiters.remove(at: index).resume(with: .success(.timedOut))
    }
  }

  /// Cancels the read with `id`: a queued waiter resumes by throwing `CancellationError`,
  /// and a pending read that has not queued yet throws when it does. A cancellation for a
  /// read that already returned is ignored. Package-visible as a test seam.
  package func cancelWaiter(id: Int) {
    guard finished == false else {
      return
    }

    if let index = waiters.firstIndex(where: { $0.id == id }) {
      let waiter = waiters.remove(at: index)
      waiter.resume(with: .failure(CancellationError()))
    } else if pendingWaiterIDs.contains(id) {
      cancelledWaiterIDs.insert(id)
    }
  }
}

extension AsyncEventBuffer.Read: Equatable where Element: Equatable {}

extension AsyncEventBuffer.Read: Sendable {}
