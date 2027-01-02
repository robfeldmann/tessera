import CustomDump
import TesseraTerminalInput
import Testing

@testable import TesseraTerminalIO

#if os(macOS) || os(Linux)
  @Test(.timeLimit(.minutes(1)))
  func `posix input loop yields bytes written to descriptor as a chunk`() async throws {
    let pipe = try FileDescriptorPipe()
    defer { pipe.closeAll() }

    let stream = POSIXInputLoop.bytes(fileDescriptor: pipe.readDescriptor)
    var iterator = stream.makeAsyncIterator()

    try pipe.write([0x61, 0x62])

    let chunk = await iterator.next()

    expectNoDifference(chunk, [0x61, 0x62])
  }

  @Test(.timeLimit(.minutes(1)))
  func `posix input loop finishes on eof`() async throws {
    let pipe = try FileDescriptorPipe()
    defer { pipe.closeAll() }

    let stream = POSIXInputLoop.bytes(fileDescriptor: pipe.readDescriptor)
    var iterator = stream.makeAsyncIterator()

    pipe.closeWriteDescriptor()

    let end = await iterator.next()

    expectNoDifference(end, nil)
  }

  @Test(.timeLimit(.minutes(1)))
  func `posix input loop yields what was written before the writer closed`() async throws
  {
    let pipe = try FileDescriptorPipe()
    defer { pipe.closeAll() }
    try pipe.write([0x71])
    pipe.closeWriteDescriptor()

    let stream = POSIXInputLoop.bytes(fileDescriptor: pipe.readDescriptor)
    var iterator = stream.makeAsyncIterator()

    let chunk = await iterator.next()
    let end = await iterator.next()

    expectNoDifference(chunk, [0x71])
    expectNoDifference(end, nil)
  }

  @Suite(.timeLimit(.minutes(1)))
  struct POSIXInputLoopSeamTests {
    /// The real calls, with the timeout of each `poll` as it starts.
    private static func recordingPollTimeouts()
      -> (system: POSIXSystem, timeouts: AsyncStream<CInt>)
    {
      let (timeouts, continuation) = AsyncStream.makeStream(of: CInt.self)
      var system = POSIXSystem.live
      system.poll = { descriptors, count, timeout in
        continuation.yield(timeout)
        return poll(descriptors, count, timeout)
      }
      return (system, timeouts)
    }

    @Test
    func `input loop finishes when cancellation pipe setup fails`() async {
      let duplicate: CInt = 42
      let closes = SyscallCallCounter()
      let value = await nextValue(
        with: .stub(
          close: { descriptor in
            if descriptor == duplicate {
              closes.increment()
            }
            return 0
          },
          duplicate: { _ in duplicate },
          pipe: { _ in -1 }
        )
      )

      expectNoDifference(value, nil)
      expectNoDifference(closes.value, 1)
    }

    @Test
    func `input loop finishes when its descriptor cannot be duplicated`() async {
      let value = await nextValue(with: .duplicateStub { _ in -1 })
      expectNoDifference(value, nil)
    }

    /// Counts the waits, so that a reader that wakes while nothing happens shows at once.
    @Test
    func `input loop says once that the input went idle and then sleeps`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let (system, timeouts) = Self.recordingPollTimeouts()
      let reader = try #require(
        POSIXInputLoop.InputSource.start(
          fileDescriptor: input.readDescriptor, system: system))
      defer { reader.source.cancel() }
      var chunks = reader.bytes.makeAsyncIterator()
      var waits = timeouts.makeAsyncIterator()

      // Nothing was typed yet, so there is no Escape to wait for.
      #expect(await waits.next() == -1)

      for _ in 0..<2 {
        try input.write([0x1B])
        #expect(await chunks.next() == [0x1B])
        #expect(await waits.next() == 25)
        #expect(await chunks.next()?.isEmpty == true)
        #expect(await waits.next() == -1)
      }
    }

    @Test
    func `input loop sleeps once an unfinished paste counts as over`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let (system, timeouts) = Self.recordingPollTimeouts()
      let reader = try #require(
        POSIXInputLoop.InputSource.start(
          fileDescriptor: input.readDescriptor, pollTimeoutMilliseconds: 1,
          system: system))
      defer { reader.source.cancel() }
      var waits = timeouts.makeAsyncIterator()
      #expect(await waits.next() == -1)

      let paste = Array("\u{1B}[200~cut".utf8)
      try input.write(paste)

      var count = 0
      while await waits.next() == 1 {
        count += 1
      }
      expectNoDifference(count, 40)

      // The empty chunks the reader sends are enough for the parser to let Ctrl-C through.
      try input.write([0x03])
      var chunks = reader.bytes.makeAsyncIterator()
      var events: [InputEvent] = []
      var parser = InputParser()
      for _ in 0..<(1 + 40 + 1 + 1) {
        let chunk = try #require(await chunks.next())
        events +=
          chunk.isEmpty ? parser.flushPendingEscape() : parser.feed(contentsOf: chunk)
      }
      expectNoDifference(
        events,
        [.unknown(paste), .key(Key(code: .character("c"), modifiers: .control))])
    }

    @Test
    func `a request to park wakes a sleeping reader once`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let (system, timeouts) = Self.recordingPollTimeouts()
      let reader = try #require(
        POSIXInputLoop.InputSource.start(
          fileDescriptor: input.readDescriptor, system: system))
      var waits = timeouts.makeAsyncIterator()
      #expect(await waits.next() == -1)

      for _ in 0..<3 {
        try await reader.source.withReaderParked {}
        // The one wait after the work: a byte left in the pipe would end it at once.
        #expect(await waits.next() == -1)
      }
      try input.write([0x62])
      var chunks = reader.bytes.makeAsyncIterator()
      #expect(await chunks.next() == [0x62])
      #expect(await waits.next() == 25)
      reader.source.cancel()
    }

    @Test
    func `a reader asked to poll again goes on with the paste under way`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))
      defer { reader.source.cancel() }
      var chunks = reader.bytes.makeAsyncIterator()
      let start = Array("\u{1B}[200~a".utf8)
      try input.write(start)
      #expect(await chunks.next() == start)

      await reader.source.pollAgain()
      try input.write([0x62])

      // A reader that drops what came in ends the paste with a chunk of its own first.
      var chunk = await chunks.next()
      while chunk?.isEmpty == true {
        chunk = await chunks.next()
      }
      expectNoDifference(chunk, [0x62])
    }

    /// Each request follows the last at once, often before the reader has woken from it.
    @Test
    func `no request that follows a request to poll again is lost`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))
      defer { reader.source.cancel() }

      // A lost request never returns and no time limit can end it, so it is waited for
      // through a stream, which the limit does end.
      let (done, continuation) = AsyncStream.makeStream(of: Void.self)
      Task {
        for _ in 0..<2_000 {
          await reader.source.pollAgain()
        }
        continuation.yield()
      }
      var finished = done.makeAsyncIterator()
      #expect(await finished.next() != nil)
    }

    @Test
    func `input loop skips poll timeout then yields readable byte`() async {
      let calls = SyscallCallCounter()
      let value = await nextNonEmptyValue(
        with: .stub(
          poll: { descriptors, _, _ in
            if calls.increment() == 0 {
              return 0
            }
            descriptors?[0].revents = Int16(POLLIN)
            return 1
          },
          read: { _, buffer, _ in
            buffer?.assumingMemoryBound(to: UInt8.self).pointee = 0x61
            return 1
          }
        )
      )
      expectNoDifference(value, [0x61])
    }

    @Test
    func `input loop ignores interrupted poll before eof`() async {
      let calls = SyscallCallCounter()
      let value = await nextValue(
        with: .stub(
          poll: { descriptors, _, _ in
            if calls.increment() == 0 {
              errno = EINTR
              return -1
            }
            descriptors?[0].revents = Int16(POLLIN)
            return 1
          },
          read: { _, _, _ in 0 }
        )
      )
      expectNoDifference(value, nil)
    }

    @Test
    func `input loop finishes on fatal poll failure`() async {
      let value = await nextValue(
        with: .pollStub { _, _, _ in
          errno = EIO
          return -1
        }
      )
      expectNoDifference(value, nil)
    }

    @Test
    func `input loop finishes when a hung up descriptor would block`() async {
      let value = await nextValue(
        with: .stub(
          poll: { descriptors, _, _ in
            descriptors?[0].revents = Int16(POLLIN | POLLHUP)
            return 1
          },
          read: { _, _, _ in
            errno = EAGAIN
            return -1
          }
        )
      )

      expectNoDifference(value, nil)
    }

    @Test
    func `input loop finishes when the pipe that wakes it fails`() async {
      let value = await nextValue(
        with: .pollStub { descriptors, _, _ in
          descriptors?[1].revents = Int16(POLLERR)
          return 1
        }
      )
      expectNoDifference(value, nil)
    }

    @Test(arguments: [EINTR, EAGAIN])
    func `input loop retries transient read failures`(errorNumber: CInt) async {
      let calls = SyscallCallCounter()
      let value = await nextValue(
        with: .stub(
          poll: { descriptors, _, _ in
            descriptors?[0].revents = Int16(POLLIN)
            return 1
          },
          read: { _, buffer, _ in
            if calls.increment() == 0 {
              errno = errorNumber
              return -1
            }
            buffer?.assumingMemoryBound(to: UInt8.self).pointee = 0x62
            return 1
          }
        )
      )
      expectNoDifference(value, [0x62])
    }

    @Test
    func `input loop finishes on fatal read failure`() async {
      let value = await nextValue(
        with: .stub(
          poll: { descriptors, _, _ in
            descriptors?[0].revents = Int16(POLLIN)
            return 1
          },
          read: { _, _, _ in
            errno = EIO
            return -1
          }
        )
      )
      expectNoDifference(value, nil)
    }

    @Test
    func `input loop restores descriptor flags on termination`() async {
      // The flag-restoring path reports each `fcntl(F_SETFL)` through this stream.
      let (flagChanges, flagChangeContinuation) = AsyncStream.makeStream(of: CInt.self)
      POSIXSystem.$override.withValue(
        .stub(
          fcntlGet: { _, _ in 0x04 },
          fcntlSet: { _, _, flags in
            flagChangeContinuation.yield(flags)
            return 0
          }
        )
      ) {
        var stream: AsyncStream<[UInt8]>? = POSIXInputLoop.bytes(fileDescriptor: 0)
        var iterator: AsyncStream<[UInt8]>.Iterator? = stream?.makeAsyncIterator()
        _ = iterator
        iterator = nil
        stream = nil
      }

      var changes = flagChanges.makeAsyncIterator()
      let nonBlocking = await changes.next()
      let restored = await changes.next()

      expectNoDifference(nonBlocking, 0x04 | O_NONBLOCK)
      expectNoDifference(restored, 0x04)
    }

    @Test
    func `input loop cancel wakes a blocked poll before its timeout`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let (polling, pollingContinuation) = AsyncStream.makeStream(of: Void.self)
      let (wakeups, wakeupContinuation) = AsyncStream.makeStream(of: CInt.self)
      var system = POSIXSystem.live
      // Blocks like a real poll waiting on the cancellation pipe. The 30 s cap only stops a
      // regression from hanging the suite; reaching it reports a timeout (0).
      system.poll = { descriptors, _, _ in
        pollingContinuation.yield()
        let result = poll(descriptors.map { $0 + 1 }, 1, 30_000)
        wakeupContinuation.yield(result)
        return result
      }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(
          fileDescriptor: input.readDescriptor,
          system: system
        )
      )
      var iterator = reader.bytes.makeAsyncIterator()
      var pollingIterator = polling.makeAsyncIterator()
      var wakeupIterator = wakeups.makeAsyncIterator()

      _ = await pollingIterator.next()
      reader.source.cancel()

      let end = await iterator.next()
      let wakeup = await wakeupIterator.next()

      expectNoDifference(end, nil)
      expectNoDifference(wakeup, 1)
    }

    @Test
    func `input loop paces idle chunks when poll returns immediately`() async {
      let clock = ContinuousClock()
      let start = clock.now
      let polls = SyscallCallCounter()
      // An unfinished paste makes every wait after it an idle one.
      let paste = Array("\u{1B}[200~".utf8)
      let system = POSIXSystem.stub(
        poll: { descriptors, _, _ in
          guard polls.increment() == 0 else {
            return 0
          }
          descriptors?[0].revents = Int16(POLLIN)
          return 1
        },
        read: { _, buffer, _ in
          buffer?.copyMemory(from: paste, byteCount: paste.count)
          return paste.count
        }
      )
      await POSIXSystem.$override.withValue(system) {
        let stream = POSIXInputLoop.bytes(fileDescriptor: 0, pollTimeoutMilliseconds: 20)
        var iterator = stream.makeAsyncIterator()
        #expect(await iterator.next() == paste)
        for _ in 0..<3 {
          #expect(await iterator.next()?.isEmpty == true)
        }
      }

      // Three idle chunks take at least three poll timeouts (60 ms) even though the stub
      // never waits; the margin absorbs timer rounding.
      #expect(start.duration(to: clock.now) >= .milliseconds(50))
    }

    @Test
    func `input loop cancel after the input ends issues no write`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let writes = SyscallCallCounter()
      var system = POSIXSystem.live
      system.write = { descriptor, buffer, count in
        writes.increment()
        return write(descriptor, buffer, count)
      }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(
          fileDescriptor: input.readDescriptor,
          system: system
        )
      )
      var iterator = reader.bytes.makeAsyncIterator()

      input.closeWriteDescriptor()
      let end = await iterator.next()
      reader.source.cancel()

      expectNoDifference(end, nil)
      expectNoDifference(writes.value, 0)
    }

    @Test
    func `input loop cancel writes the cancellation pipe only once`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let writes = SyscallCallCounter()
      var system = POSIXSystem.live
      system.write = { descriptor, buffer, count in
        writes.increment()
        return write(descriptor, buffer, count)
      }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(
          fileDescriptor: input.readDescriptor,
          system: system
        )
      )
      var iterator = reader.bytes.makeAsyncIterator()

      reader.source.cancel()
      reader.source.cancel()
      let end = await iterator.next()

      expectNoDifference(end, nil)
      expectNoDifference(writes.value, 1)
    }

    @Test
    func `input loop closes its cancel pipe when the source is released`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let closes = SyscallCallCounter()
      let (closed, closedContinuation) = AsyncStream.makeStream(of: Void.self)
      var system = POSIXSystem.live
      system.close = { descriptor in
        closes.increment()
        closedContinuation.yield()
        return close(descriptor)
      }

      do {
        let reader = try #require(
          POSIXInputLoop.InputSource.start(
            fileDescriptor: input.readDescriptor,
            system: system
          )
        )
        var iterator = reader.bytes.makeAsyncIterator()

        input.closeWriteDescriptor()
        _ = await iterator.next()

        // The reader has finished and closed its duplicate of the input, but the source
        // is still referenced, so a late cancellation could still reach the pipe.
        withExtendedLifetime(reader.source) {
          expectNoDifference(closes.value, 1)
        }
      }

      var closedIterator = closed.makeAsyncIterator()
      // The duplicate, and both ends of the cancel pipe.
      for _ in 0..<3 {
        _ = await closedIterator.next()
      }
      expectNoDifference(closes.value, 3)
    }

    @Test
    func `a source that outlives its stream holds no file open`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))

      reader.source.cancel()
      for await chunk in reader.bytes {
        expectNoDifference(chunk, [])
      }
      input.closeReadDescriptor()

      // A child that another test starts now can hold the read end for a while too.
      let clock = ContinuousClock()
      let deadline = clock.now + .seconds(20)
      var writeError = input.writeErrorOfOneByte()
      while writeError == 0, clock.now < deadline {
        try await Task.sleep(for: .milliseconds(10))
        writeError = input.writeErrorOfOneByte()
      }
      withExtendedLifetime(reader.source) {
        expectNoDifference(writeError, EPIPE)
      }
    }

    @Test
    func `a reader that outlives its descriptor leaves the next file alone`()
      async throws
    {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let next = try FileDescriptorPipe()
      defer { next.closeAll() }
      _ = fcntl(next.readDescriptor, F_SETFL, O_NONBLOCK)
      try next.write([0x62])
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))

      // Closes the input and opens the other file under its number, in one step.
      try #require(dup2(next.readDescriptor, input.readDescriptor) != -1)
      reader.source.cancel()
      for await chunk in reader.bytes {
        expectNoDifference(chunk, [])
      }

      // Were it blocking, the read below could wait for good.
      try #require(fcntl(input.readDescriptor, F_GETFL) & O_NONBLOCK != 0)
      var byte: UInt8 = 0
      #expect(read(input.readDescriptor, &byte, 1) == 1)
    }

    @Test
    func `a parked reader leaves the descriptor as it found it to the work`() async throws
    {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let descriptor = input.readDescriptor
      let original = fcntl(descriptor, F_GETFL)
      let (seen, seenContinuation) = AsyncStream.makeStream(of: CInt.self)
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: descriptor))

      try await reader.source.withReaderParked {
        seenContinuation.yield(fcntl(descriptor, F_GETFL))
      }

      var flags = seen.makeAsyncIterator()
      let whileParked = await flags.next()
      expectNoDifference(whileParked, original)
      expectNoDifference(fcntl(descriptor, F_GETFL), original | O_NONBLOCK)
      // The reader reads on.
      try input.write([0x62])
      var iterator = reader.bytes.makeAsyncIterator()
      var chunk = await iterator.next()
      while chunk?.isEmpty == true {
        chunk = await iterator.next()
      }
      expectNoDifference(chunk, [0x62])
    }

    @Test
    func `a parked reader reads nothing from before the preparation to the work`()
      async throws
    {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let descriptor = input.readDescriptor
      let writeDescriptor = input.writeDescriptor
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: descriptor))

      let whileParked = try await reader.source.withReaderParked(
        after: {
          var byte: UInt8 = 0x61
          try #require(write(writeDescriptor, &byte, 1) == 1)
          // Long enough for a reader that still ran to read it.
          try await Task.sleep(for: .milliseconds(100))
        },
        { () -> UInt8? in
          // The pipe blocks here, and no time limit ends a blocked read.
          var waiting = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
          guard poll(&waiting, 1, 0) == 1 else {
            return nil
          }
          var bytes: [UInt8] = [0, 0]
          return read(descriptor, &bytes, bytes.count) == 1 ? bytes[0] : nil
        })

      expectNoDifference(whileParked, 0x61)
    }

    @Test
    func `an error of the preparation skips the work and the reader reads on`()
      async throws
    {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let works = SyscallCallCounter()
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))

      await #expect(throws: ReaderTestError()) {
        try await reader.source.withReaderParked(
          after: { throw ReaderTestError() }, { works.increment() })
      }

      expectNoDifference(works.value, 0)
      try input.write([0x62])
      var iterator = reader.bytes.makeAsyncIterator()
      var chunk = await iterator.next()
      while chunk?.isEmpty == true {
        chunk = await iterator.next()
      }
      expectNoDifference(chunk, [0x62])
    }

    @Test
    func `an error of the work reaches the caller and the reader reads on`() async throws
    {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))

      await #expect(throws: ReaderTestError()) {
        try await reader.source.withReaderParked { throw ReaderTestError() }
      }

      expectNoDifference(
        fcntl(input.readDescriptor, F_GETFL) & O_NONBLOCK, O_NONBLOCK)
    }

    @Test
    func `parking a reader that has ended returns without doing the work`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let works = SyscallCallCounter()
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))
      var iterator = reader.bytes.makeAsyncIterator()

      input.closeWriteDescriptor()
      let end = await iterator.next()
      expectNoDifference(end, nil)
      try await reader.source.withReaderParked { works.increment() }

      expectNoDifference(works.value, 0)
    }

    /// The limit is far longer than the test may take, so only the answers end the drop.
    @Test
    func `input is dropped up to the answers asked for and read from there on`()
      async throws
    {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))
      defer { reader.source.cancel() }
      let writeDescriptor = input.writeDescriptor

      try await reader.source.withReaderParked {
        let sent = Array("\u{1B}[122;5:3u\u{1B}[?62c\u{1B}[?62c".utf8)
        _ = sent.withUnsafeBufferPointer {
          write(writeDescriptor, $0.baseAddress, $0.count)
        }
        reader.source.dropInput(untilAnswers: 2, limit: .seconds(120))
      }

      try input.write([0x62])
      var iterator = reader.bytes.makeAsyncIterator()
      var chunk = await iterator.next()
      while chunk?.isEmpty == true {
        chunk = await iterator.next()
      }
      expectNoDifference(chunk, [0x62])
    }

    @Test
    func `dropping input for a terminal that does not answer ends at the limit`()
      async throws
    {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))
      defer { reader.source.cancel() }
      let start = ContinuousClock.now

      try await reader.source.withReaderParked {
        reader.source.dropInput(untilAnswers: 1, limit: .milliseconds(200))
      }

      let elapsed = start.duration(to: .now)
      #expect(elapsed >= .milliseconds(200))
      #expect(elapsed < .seconds(10))
    }

    @Test
    func `cancelling the reader ends a drop of input`() async throws {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let reader = try #require(
        POSIXInputLoop.InputSource.start(fileDescriptor: input.readDescriptor))
      let start = ContinuousClock.now

      try await reader.source.withReaderParked {
        reader.source.cancel()
        reader.source.dropInput(untilAnswers: 1, limit: .seconds(120))
      }

      #expect(start.duration(to: .now) < .seconds(10))
    }

    @Test
    func
      `the reader calls quit for a control backslash key while nothing takes its input`()
      async throws
    {
      let input = try FileDescriptorPipe()
      defer { input.closeAll() }
      let (quits, continuation) = AsyncStream.makeStream(of: Void.self)
      let started = POSIXInputLoop.InputSource.start(
        fileDescriptor: input.readDescriptor
      ) { continuation.yield() }
      let reader = try #require(started)
      defer { reader.source.cancel() }
      var quit = quits.makeAsyncIterator()

      try input.write(Array("a\u{1B}[92;".utf8))
      try input.write(Array("5u".utf8))

      #expect(await quit.next() != nil)
    }

    // These helpers mirror AsyncIterator.next(): nil means stream end.
    // An empty array is a real idle chunk emitted by the input loop.
    // swiftlint:disable:next discouraged_optional_collection
    private func nextNonEmptyValue(with system: POSIXSystem) async -> [UInt8]? {
      await POSIXSystem.$override.withValue(system) {
        let stream = POSIXInputLoop.bytes(fileDescriptor: 0)
        var iterator = stream.makeAsyncIterator()
        while let value = await iterator.next() {
          if !value.isEmpty {
            return value
          }
        }
        return nil
      }
    }

    // Same AsyncIterator.next() semantics: nil is stream end.
    // An empty array is a real idle chunk emitted by the input loop.
    // swiftlint:disable:next discouraged_optional_collection
    private func nextValue(with system: POSIXSystem) async -> [UInt8]? {
      await POSIXSystem.$override.withValue(system) {
        let stream = POSIXInputLoop.bytes(fileDescriptor: 0)
        var iterator = stream.makeAsyncIterator()
        return await iterator.next()
      }
    }
  }

  private struct ReaderTestError: Error, Equatable {}
#endif
