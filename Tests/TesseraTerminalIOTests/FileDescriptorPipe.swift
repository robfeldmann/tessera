#if os(macOS) || os(Linux)
  @testable import TesseraTerminalIO

  /// A pipe one test body creates, uses, and closes on its own task. It never goes to a
  /// `@Sendable` closure; only the descriptors' integers do.
  final class FileDescriptorPipe {
    private var descriptors: [CInt] = [-1, -1]

    var readDescriptor: CInt {
      descriptors[0]
    }

    var writeDescriptor: CInt {
      descriptors[1]
    }

    init() throws {
      guard pipe(&descriptors) == 0 else {
        throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
      }
      // On Linux the child of an exit test that runs at the same time would inherit the
      // write end, and hold off the end of the file for as long as it lives. One that
      // starts before these calls still does, so no test may block until the end.
      for descriptor in descriptors {
        _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)
      }
    }

    func closeAll() {
      closeReadDescriptor()
      closeWriteDescriptor()
    }

    func closeReadDescriptor() {
      if descriptors[0] >= 0 {
        close(descriptors[0])
        descriptors[0] = -1
      }
    }

    func closeWriteDescriptor() {
      if descriptors[1] >= 0 {
        close(descriptors[1])
        descriptors[1] = -1
      }
    }

    /// What the pipe holds now. It waits for nothing, so the read end is non-blocking from
    /// then on.
    func readAvailable() throws -> [UInt8] {
      _ = fcntl(descriptors[0], F_SETFL, O_NONBLOCK)
      var bytes: [UInt8] = []
      var buffer = [UInt8](repeating: 0, count: 4_096)

      while true {
        let count = read(descriptors[0], &buffer, buffer.count)

        if count > 0 {
          bytes.append(contentsOf: buffer.prefix(count))
        } else if count == 0 || errno == EAGAIN {
          return bytes
        } else if errno != EINTR {
          throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
        }
      }
    }

    func write(_ bytes: [UInt8]) throws {
      guard systemWrite(descriptors[1], bytes, bytes.count) == bytes.count else {
        throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
      }
    }

    /// Writes one byte and returns the error, or 0. It holds back the signal that a pipe
    /// without a reader sends, which would end the process.
    func writeErrorOfOneByte() -> CInt {
      #if os(macOS)
        // The signal goes to the whole process here, so a thread's mask does not stop it.
        _ = fcntl(descriptors[1], F_SETNOSIGPIPE, 1)
        return systemWrite(descriptors[1], [0x61], 1) == 1 ? 0 : errno
      #else
        var brokenPipe = sigset_t()
        sigemptyset(&brokenPipe)
        sigaddset(&brokenPipe, SIGPIPE)
        var previous = sigset_t()
        pthread_sigmask(SIG_BLOCK, &brokenPipe, &previous)
        defer { pthread_sigmask(SIG_SETMASK, &previous, nil) }

        guard systemWrite(descriptors[1], [0x61], 1) != 1 else {
          return 0
        }
        let error = errno
        if error == EPIPE {
          // Takes the signal, which waits for this thread.
          var signal: CInt = 0
          sigwait(&brokenPipe, &signal)
        }
        return error
      #endif
    }
  }

  // Inside the class, `write` is its own method.
  private func systemWrite(
    _ descriptor: CInt,
    _ bytes: UnsafeRawPointer?,
    _ count: Int
  ) -> Int {
    write(descriptor, bytes, count)
  }
#endif
