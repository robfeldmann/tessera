#if os(macOS) || os(Linux)
  import TesseraTerminalIO

  /// A pseudo-terminal a test plays the terminal of: it holds both ends, sends what the
  /// keys send, and reads what the program writes.
  ///
  /// A test closes it once, with ``closeAll()``, when nothing uses it any more.
  package final class PTYFixture: Sendable {
    /// What the device does with the bytes that pass through it, as `tcgetattr` reports it.
    package struct Attributes: Equatable, Sendable {
      package var input: tcflag_t
      package var output: tcflag_t
      package var control: tcflag_t
      /// The local modes, but `PENDIN`, which the device sets by itself when it goes back to
      /// reading lines and clears with the next read.
      package var local: tcflag_t
      package var characters: [cc_t]
    }

    /// The path of the replica, for a program that opens it as its own terminal.
    package let path: String

    private let primaryFileDescriptor: CInt
    private let replicaFileDescriptor: CInt

    /// The attributes of the device now, also once a program that had it as its controlling
    /// terminal is gone, which cuts off the replica.
    package var attributes: Attributes {
      get throws {
        let value = try readTermios(of: primaryFileDescriptor)
        return Attributes(
          input: value.c_iflag, output: value.c_oflag, control: value.c_cflag,
          local: value.c_lflag & ~tcflag_t(PENDIN),
          characters: withUnsafeBytes(of: value.c_cc) { Array($0) })
      }
    }

    /// The process group the device sends its signals to, or 0 when it has none.
    package var foregroundProcessGroup: pid_t {
      tcgetpgrp(primaryFileDescriptor)
    }

    package init() throws {
      var primary: CInt = -1
      var replica: CInt = -1
      guard openpty(&primary, &replica, nil, nil, nil) == 0 else {
        throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
      }
      let flags = fcntl(primary, F_GETFL)
      _ = fcntl(primary, F_SETFL, flags | O_NONBLOCK)
      primaryFileDescriptor = primary
      replicaFileDescriptor = replica
      // `ttyname` answers in one buffer for the whole process, which tests that run at the
      // same time would write over.
      let capacity = 128
      let name = UnsafeMutablePointer<CChar>.allocate(capacity: capacity)
      defer { name.deallocate() }
      let nameError = ttyname_r(replica, name, capacity)
      guard nameError == 0 else {
        close(primary)
        close(replica)
        throw PlatformIOError.writeFailed(errno: .init(rawValue: nameError))
      }
      path = String(cString: name)
    }

    /// Makes the device at `path` this process's terminal: its controlling terminal, in a
    /// session of its own, and its standard input, output, and error.
    package static func adopt(path: String) throws {
      // A device whose terminal has hung up would hold a blocking `open` forever.
      let fileDescriptor = open(path, O_RDWR | O_NONBLOCK)
      guard fileDescriptor >= 0,
        fcntl(fileDescriptor, F_SETFL, O_RDWR) == 0,
        login_tty(fileDescriptor) == 0
      else {
        throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
      }
    }

    /// Replaces this process with the program at `path`, as a login does: every signal that
    /// job control uses has its default effect and none is held back.
    package static func execute(
      _ path: String, _ arguments: [String], environment: [String: String]
    ) throws -> Never {
      for number in [
        SIGINT, SIGQUIT, SIGTERM, SIGHUP, SIGCHLD, SIGTSTP, SIGTTIN, SIGTTOU,
      ] {
        _ = signal(number, SIG_DFL)
      }
      var none = sigset_t()
      sigemptyset(&none)
      sigprocmask(SIG_SETMASK, &none, nil)
      for (name, value) in environment {
        setenv(name, value, 1)
      }
      var words = ([path] + arguments).map { strdup($0) }
      words.append(nil)
      execv(path, words)
      throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
    }

    package func io(readsInterruptKeys: Bool = false) -> PlatformIO {
      PlatformIO(
        terminalDevice: .live(handles: handles(), readsInterruptKeys: readsInterruptKeys),
        cleanupRegistry: .disabled)
    }

    package func handles() -> PlatformHandles {
      PlatformHandles(
        stdin: FileDescriptor(rawValue: replicaFileDescriptor),
        stdout: FileDescriptor(rawValue: replicaFileDescriptor)
      )
    }

    /// Hangs up the terminal, which ends a program that runs in it or is about to.
    ///
    /// ``closeAll()`` is still due.
    package func hangUp() {
      // The number stays taken, so that `closeAll` closes nothing of anyone else's.
      let null = open("/dev/null", O_RDWR)
      dup2(null, primaryFileDescriptor)
      close(null)
    }

    /// Ends the program that has the terminal, stopped or not, and hangs the terminal up,
    /// which also ends a program that does not have it yet, one that waits for it to take
    /// its last bytes, and the jobs a shell in it has stopped.
    ///
    /// ``closeAll()`` is still due.
    package func endProgram() {
      let group = foregroundProcessGroup
      if group > 1, group != getpgrp() {
        kill(-group, SIGCONT)
        kill(-group, SIGKILL)
      }
      hangUp()
    }

    /// Does `work`, which waits for a child process that runs in the terminal, and takes
    /// what the child writes meanwhile, since a process that ends waits for its terminal to
    /// take its last bytes. A child that is not gone by `deadline` is ended, and the answer
    /// is `false`.
    package func reading(
      deadline: Duration = .seconds(30), isolation: isolated (any Actor)? = #isolation,
      while work: () async -> Void
    ) async -> Bool {
      let reader = Task { [self] in
        let end = ContinuousClock.now + deadline
        while !Task.isCancelled {
          guard ContinuousClock.now < end else {
            endProgram()
            return false
          }
          _ = try? readAvailable()
          try? await Task.sleep(for: .milliseconds(10))
        }
        return true
      }
      await work()
      reader.cancel()
      return await reader.value
    }

    package func closeAll() {
      close(primaryFileDescriptor)
      close(replicaFileDescriptor)
    }

    package func readAvailable() throws -> [UInt8] {
      var bytes: [UInt8] = []
      var buffer = [UInt8](repeating: 0, count: 1_024)
      while true {
        let count = buffer.withUnsafeMutableBufferPointer { pointer in
          read(primaryFileDescriptor, pointer.baseAddress, pointer.count)
        }
        if count > 0 {
          bytes.append(contentsOf: buffer.prefix(count))
        } else if count < 0, errno == EAGAIN || errno == EWOULDBLOCK {
          return bytes
        } else if count == 0 {
          return bytes
        } else if errno == EINTR {
          continue
        } else {
          throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
        }
      }
    }

    /// Writes `bytes` as the terminal does when keys are pressed.
    package func send(_ bytes: [UInt8]) throws {
      guard write(primaryFileDescriptor, bytes, bytes.count) == bytes.count else {
        throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
      }
    }

    package func setSize(
      columns: UInt16,
      rows: UInt16,
      xPixels: UInt16 = 0,
      yPixels: UInt16 = 0
    ) throws {
      var size = winsize(
        ws_row: rows,
        ws_col: columns,
        ws_xpixel: xPixels,
        ws_ypixel: yPixels
      )
      guard ioctl(replicaFileDescriptor, UInt(TIOCSWINSZ), &size) == 0 else {
        throw PlatformIOError.terminalSizeUnavailable(errno: .init(rawValue: errno))
      }
    }

    package func termios() throws -> termios {
      try readTermios(of: replicaFileDescriptor)
    }
  }

  private func readTermios(of fileDescriptor: CInt) throws -> termios {
    var value = termios()
    guard tcgetattr(fileDescriptor, &value) == 0 else {
      throw PlatformIOError.rawModeFailed(errno: .init(rawValue: errno))
    }
    return value
  }
#endif
