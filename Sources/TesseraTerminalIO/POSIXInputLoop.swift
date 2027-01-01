#if os(macOS) || os(Linux)
  import Foundation
  import Synchronization
  import TesseraTerminalInput

  /// Async byte stream backed by non-blocking POSIX input.
  package enum POSIXInputLoop {
    /// The reader thread behind one input stream, and the handle that stops it.
    ///
    /// Each source owns a private cancellation pipe. Writing a byte to it wakes the
    /// reader out of `poll`, so cancelling never waits for a poll timeout.
    ///
    /// The source reads through a duplicate of the input descriptor, because the reader
    /// outlives a cancelled stream by a moment in which the caller may close its own. The
    /// duplicate shares the file status flags, so restoring them reaches the caller's.
    ///
    /// Only the reader thread uses the duplicate once it runs, and it closes it as it ends,
    /// before the stream finishes. Keeping the source longer keeps no file open.
    ///
    /// The pipe is closed only in `deinit`. The reader thread and the stream's
    /// termination handler both hold the source, so neither can touch a descriptor that
    /// was already closed, and possibly reused for an unrelated file. That lifetime
    /// replaces a lock around the descriptor. The stop flag is an atomic instead of
    /// actor state because the reader is a blocking thread that cannot `await`, and
    /// cancelling must never queue behind it.
    package final class InputSource: Sendable {
      /// What a caller wants done with the descriptor while the reader leaves it alone. The
      /// closure it returns tells the caller of the result.
      private typealias Work = @Sendable () -> @Sendable () -> Void

      private enum Handover {
        case none
        /// A caller waits for the reader to stop reading; the answer is `false` when the
        /// reader has ended.
        case asked(CheckedContinuation<Bool, Never>)
        /// The reader waits for the caller to let it go.
        case parked
        case letGo(Work)
        /// The reader has ended and takes no more.
        case ended
      }

      private let cancelReadDescriptor: CInt
      private let cancelWriteDescriptor: CInt
      private let fileDescriptor: CInt
      private let handover = Mutex<Handover>(.none)
      private let isLetGo = DispatchSemaphore(value: 0)
      private let isStopRequested = Atomic<Bool>(false)
      private let originalFlags: CInt
      private let pollTimeoutMilliseconds: CInt
      private let quit: (@Sendable () -> Void)?
      private let system: POSIXSystem

      private init(
        fileDescriptor: CInt,
        cancelReadDescriptor: CInt,
        cancelWriteDescriptor: CInt,
        pollTimeoutMilliseconds: CInt,
        system: POSIXSystem,
        quit: (@Sendable () -> Void)?
      ) {
        self.cancelReadDescriptor = cancelReadDescriptor
        self.cancelWriteDescriptor = cancelWriteDescriptor
        self.fileDescriptor = fileDescriptor
        self.originalFlags = system.fcntlGet(fileDescriptor, F_GETFL)
        self.pollTimeoutMilliseconds = pollTimeoutMilliseconds
        self.quit = quit
        self.system = system
        if originalFlags != -1 {
          _ = system.fcntlSet(fileDescriptor, F_SETFL, originalFlags | O_NONBLOCK)
        }
      }

      /// Starts the reader thread for `fileDescriptor`.
      ///
      /// The reader has a descriptor of its own, so closing `fileDescriptor` does not stop
      /// it: cancel the source, or cancel or release the stream. Returns `nil` when that
      /// descriptor or the cancellation pipe cannot be created. The stream finishes when
      /// the input ends, and cancels the source when the consumer cancels or releases it.
      ///
      /// With `quit`, the reader calls it on its own thread for a Ctrl-`\` that the terminal
      /// sends as a key (``QuitKeyScanner``), before it passes the bytes on, so the key ends
      /// a program that no longer takes its input.
      package static func start(
        fileDescriptor: CInt,
        pollTimeoutMilliseconds: CInt = 25,
        system: POSIXSystem = .current,
        quit: (@Sendable () -> Void)? = nil
      ) -> (source: InputSource, bytes: AsyncStream<[UInt8]>)? {
        let ownDescriptor = system.duplicate(fileDescriptor)
        guard ownDescriptor != -1 else {
          return nil
        }
        var cancelPipe: [CInt] = [-1, -1]
        guard system.pipe(&cancelPipe) == 0 else {
          _ = system.close(ownDescriptor)
          return nil
        }

        let source = InputSource(
          fileDescriptor: ownDescriptor,
          cancelReadDescriptor: cancelPipe[0],
          cancelWriteDescriptor: cancelPipe[1],
          pollTimeoutMilliseconds: pollTimeoutMilliseconds,
          system: system,
          quit: quit
        )
        let (bytes, continuation) = AsyncStream<[UInt8]>.makeStream()
        continuation.onTermination = { _ in
          source.cancel()
        }

        let thread = Thread {
          source.run(continuation)
        }
        thread.name = "TesseraTerminalIO.POSIXInputLoop"
        thread.start()

        return (source, bytes)
      }

      /// Wakes the reader and tells it to stop.
      ///
      /// Only the first call, and only while the reader is still running, writes to
      /// the cancellation pipe.
      package func cancel() {
        guard !isStopRequested.exchange(true, ordering: .acquiringAndReleasing) else {
          return
        }

        var byte: UInt8 = 0
        _ = withUnsafeBytes(of: &byte) { buffer in
          system.write(cancelWriteDescriptor, buffer.baseAddress, 1)
        }
      }

      /// Stops the reader, runs `prepare`, and then runs `work` on the reader thread with the
      /// descriptor's original flags restored; `work` may block. The reader reads nothing
      /// from before `prepare` until `work` returns.
      ///
      /// The reader stops within a poll timeout. An error of `prepare` skips `work`. Returns
      /// `nil` and runs neither when the reader has ended or ends first. One call runs at a
      /// time.
      @discardableResult
      package func withReaderParked<Value: Sendable>(
        after prepare: @Sendable () async throws -> Void = {},
        _ work: @escaping @Sendable () throws -> Value
      ) async throws -> Value? {
        guard await park() else {
          return nil
        }
        do {
          try await prepare()
        } catch {
          letGo(leaving: .none)
          throw error
        }
        return try await withCheckedThrowingContinuation { continuation in
          letGo(
            leaving: .letGo {
              let result = Result { try work() }
              return { continuation.resume(with: result.map(Optional.some)) }
            })
        }
      }

      /// Waits until the reader has stopped reading, and answers whether it still runs.
      private func park() async -> Bool {
        await withCheckedContinuation { continuation in
          let isRefused = handover.withLock { state in
            guard case .none = state else {
              return true
            }
            state = .asked(continuation)
            return false
          }
          if isRefused {
            continuation.resume(returning: false)
          }
        }
      }

      private func letGo(leaving next: Handover) {
        handover.withLock { $0 = next }
        isLetGo.signal()
      }

      /// Puts `next` in place of the handover, and returns the one there was.
      private func exchangeHandover(for next: Handover) -> Handover {
        handover.withLock { state in
          defer { state = next }
          return state
        }
      }

      /// Reads and discards input until the terminal has answered `count` queries for its
      /// primary device attributes, or `limit` is up, or the input ends or the source is
      /// cancelled. Call it only from the work of ``withReaderParked(after:_:)``.
      package func dropInput(
        untilAnswers count: Int,
        limit: Duration = .milliseconds(500)
      ) {
        var parser = InputParser()
        var buffer = [UInt8](repeating: 0, count: 256)
        var due = count
        let deadline = ContinuousClock.now + limit
        while due > 0, !isStopRequested.load(ordering: .acquiring) {
          let remaining = ContinuousClock.now.duration(to: deadline)
          guard remaining > .zero else {
            return
          }
          var descriptors = [
            pollfd(fd: fileDescriptor, events: Int16(POLLIN), revents: 0),
            pollfd(fd: cancelReadDescriptor, events: Int16(POLLIN), revents: 0),
          ]
          let timeout = CInt((remaining / .milliseconds(1)).rounded(.up))
          let result = descriptors.withUnsafeMutableBufferPointer { pointer in
            system.poll(pointer.baseAddress, nfds_t(pointer.count), timeout)
          }
          if result < 0, errno != EINTR {
            return
          }
          guard result > 0 else {
            continue
          }
          guard descriptors[1].revents == 0,
            POSIXInputLoop.hasAnyEvent(descriptors[0].revents, POLLIN)
          else {
            return
          }
          let readCount = buffer.withUnsafeMutableBufferPointer { pointer in
            system.read(fileDescriptor, pointer.baseAddress, pointer.count)
          }
          if readCount > 0 {
            for event in parser.feed(contentsOf: buffer[..<readCount]) {
              if case .primaryDeviceAttributes = event {
                due -= 1
              }
            }
          } else if readCount == 0 || (errno != EINTR && errno != EAGAIN) {
            return
          }
        }
      }

      /// On the reader thread: stops for the caller that asked, if one did, until it lets
      /// the reader go, and does its work. Returns whether it did any.
      private func parkIfAsked() -> Bool {
        let caller = handover.withLock { state -> CheckedContinuation<Bool, Never>? in
          guard case .asked(let caller) = state else {
            return nil
          }
          state = .parked
          return caller
        }
        guard let caller else {
          return false
        }
        caller.resume(returning: true)
        isLetGo.wait()
        guard case .letGo(let work) = exchangeHandover(for: .none) else {
          return false
        }
        if originalFlags != -1 {
          _ = system.fcntlSet(fileDescriptor, F_SETFL, originalFlags)
        }
        let tellCaller = work()
        if originalFlags != -1 {
          _ = system.fcntlSet(fileDescriptor, F_SETFL, originalFlags | O_NONBLOCK)
        }
        tellCaller()
        return true
      }

      private func run(_ continuation: AsyncStream<[UInt8]>.Continuation) {
        var buffer = [UInt8](repeating: 0, count: 256)
        var scanner = QuitKeyScanner()
        while let chunk = nextChunk(into: &buffer, scanner: &scanner) {
          if scanner.scan(chunk) {
            quit?()
          }
          if case .terminated = continuation.yield(chunk) {
            break
          }
        }

        isStopRequested.store(true, ordering: .releasing)
        if originalFlags != -1 {
          _ = system.fcntlSet(fileDescriptor, F_SETFL, originalFlags)
        }
        _ = system.close(fileDescriptor)
        continuation.finish()
        if case .asked(let caller) = exchangeHandover(for: .ended) {
          caller.resume(returning: false)
        }
      }

      // `nil` ends the input; an empty chunk is a timeout event.
      private func nextChunk(
        into buffer: inout [UInt8], scanner: inout QuitKeyScanner
          // swiftlint:disable:next discouraged_optional_collection
      ) -> [UInt8]? {
        while !isStopRequested.load(ordering: .acquiring) {
          // The program was away, and input of that time is gone. A paste under way would
          // wait for its end for good.
          if parkIfAsked(), scanner.endPaste() {
            return QuitKeyScanner.pasteEnd
          }
          var descriptors = [
            pollfd(fd: fileDescriptor, events: Int16(POLLIN), revents: 0),
            pollfd(fd: cancelReadDescriptor, events: Int16(POLLIN), revents: 0),
          ]
          let pollStart = ContinuousClock.now
          let result = descriptors.withUnsafeMutableBufferPointer { pointer in
            system.poll(
              pointer.baseAddress, nfds_t(pointer.count), pollTimeoutMilliseconds)
          }

          if result < 0 {
            if errno == EINTR {
              continue
            }
            return nil
          }
          guard result > 0 else {
            waitOutIdleTimeout(since: pollStart)
            return []
          }
          if POSIXInputLoop.hasAnyEvent(
            descriptors[1].revents,
            POLLIN,
            POLLHUP,
            POLLERR,
            POLLNVAL
          ) {
            return nil
          }
          let isHungUp = POSIXInputLoop.hasAnyEvent(
            descriptors[0].revents,
            POLLHUP,
            POLLERR,
            POLLNVAL
          )
          // A hang-up can come with bytes still to read, and `read` reports the end after them.
          guard POSIXInputLoop.hasAnyEvent(descriptors[0].revents, POLLIN) else {
            if isHungUp {
              return nil
            }
            continue
          }

          let readCount = buffer.withUnsafeMutableBufferPointer { pointer in
            system.read(fileDescriptor, pointer.baseAddress, pointer.count)
          }

          if readCount > 0 {
            return Array(buffer[..<readCount])
          }
          if readCount == 0 {
            return nil
          }
          // A hung-up descriptor with nothing to give would report the same on every poll.
          if errno == EINTR || (errno == EAGAIN && !isHungUp) {
            continue
          }
          return nil
        }
        return nil
      }

      /// Sleeps out the rest of the poll timeout after `poll` reports no events.
      ///
      /// A real `poll` returns zero only once the full timeout has elapsed, so this
      /// returns at once. A `poll` that returns early, such as a test stub, would
      /// otherwise turn idle chunks into a busy loop that floods the stream.
      private func waitOutIdleTimeout(since start: ContinuousClock.Instant) {
        let remaining =
          Duration.milliseconds(pollTimeoutMilliseconds) - start.duration(to: .now)
        if remaining > .zero {
          Thread.sleep(forTimeInterval: remaining / .seconds(1))
        }
      }

      deinit {
        _ = system.close(cancelReadDescriptor)
        _ = system.close(cancelWriteDescriptor)
      }
    }

    /// Creates an input byte-chunk stream for `fileDescriptor`.
    ///
    /// A dedicated thread polls and reads the descriptor and yields chunks into the
    /// stream, so no blocking wait occupies an actor or a cooperative-pool thread. Empty
    /// chunks represent input-idle poll timeouts. The thread stops, and the descriptor's
    /// original flags are restored, when the input ends or fails, or when the consumer
    /// cancels or releases the stream.
    package static func bytes(
      fileDescriptor: CInt,
      pollTimeoutMilliseconds: CInt = 25
    ) -> AsyncStream<[UInt8]> {
      InputSource.start(
        fileDescriptor: fileDescriptor,
        pollTimeoutMilliseconds: pollTimeoutMilliseconds,
        system: .current
      )?.bytes ?? AsyncStream { $0.finish() }
    }

    private static func hasAnyEvent(_ revents: Int16, _ events: CInt...) -> Bool {
      let mask = events.reduce(Int16(0)) { partialResult, event in
        partialResult | Int16(event)
      }

      return revents & mask != 0
    }
  }
#endif
