#if os(macOS) || os(Linux)
  import Foundation

  #if canImport(Darwin)
    import Darwin
  #elseif canImport(Glibc)
    import Glibc
  #elseif canImport(Musl)
    import Musl
  #endif

  /// A command run by `/bin/sh` in a pseudo-terminal of its own.
  ///
  /// The command leads a session whose controlling terminal is the pseudo-terminal, so it is
  /// hung up when the host ends in any way. Nothing here waits: a thread reads what the
  /// command writes, ``takeOutput()`` gives what has come, and ``send(_:)`` keeps what the
  /// command is not ready to read.
  @MainActor
  final class ChildProcess {
    /// How the command ended.
    enum End: Equatable {
      case exited(Int32)
      case signalled(Int32)
    }

    struct Failure: Error, CustomStringConvertible {
      var call: String
      var code: Int32

      var description: String { "\(call): \(String(cString: strerror(code)))" }
    }

    /// How long the output of a command that ended is waited for, when a process it left
    /// behind keeps its terminal open.
    private static let lastOutputWait = Duration.milliseconds(250)

    private let process: pid_t
    private let primary: CInt
    private let output: OutputReader
    private var unsent: [UInt8] = []
    private var ended: (end: End, time: ContinuousClock.Instant)?

    /// Starts `command` with `environment` in a terminal of `columns` by `rows`.
    init(command: String, environment: [String: String], columns: Int, rows: Int) throws {
      var primary: CInt = -1
      var replica: CInt = -1
      var size = winsize(columns: columns, rows: rows)
      guard openpty(&primary, &replica, nil, nil, &size) == 0 else {
        throw Failure(call: "openpty", code: errno)
      }
      let path = String(cString: ttyname(replica))
      _ = fcntl(primary, F_SETFD, FD_CLOEXEC)
      _ = fcntl(primary, F_SETFL, fcntl(primary, F_GETFL) | O_NONBLOCK)
      do {
        process = try Self.spawn(command, environment: environment, terminal: path)
      } catch {
        close(replica)
        close(primary)
        throw error
      }
      close(replica)
      self.primary = primary
      output = OutputReader(primary)
      output.start()
    }

    private static func spawn(
      _ command: String, environment: [String: String], terminal: String
    ) throws -> pid_t {
      #if canImport(Darwin)
        var actions: posix_spawn_file_actions_t?
        var attributes: posix_spawnattr_t?
        let ownSession = Int32(POSIX_SPAWN_SETSID) | Int32(POSIX_SPAWN_CLOEXEC_DEFAULT)
      #else
        var actions = posix_spawn_file_actions_t()
        var attributes = posix_spawnattr_t()
        // `POSIX_SPAWN_SETSID`, which the C library shows only to GNU sources.
        let ownSession: Int32 = 0x80
      #endif
      posix_spawn_file_actions_init(&actions)
      posix_spawnattr_init(&attributes)
      defer {
        posix_spawn_file_actions_destroy(&actions)
        posix_spawnattr_destroy(&attributes)
      }
      // The first terminal the leader of a new session opens is the session's own.
      posix_spawn_file_actions_addopen(&actions, 0, terminal, O_RDWR, 0)
      posix_spawn_file_actions_adddup2(&actions, 0, 1)
      posix_spawn_file_actions_adddup2(&actions, 0, 2)
      // The host holds signals back and ignores some, which the command is not to inherit.
      var defaults = sigset_t()
      var none = sigset_t()
      sigemptyset(&none)
      sigemptyset(&defaults)
      for number in [
        SIGHUP, SIGINT, SIGQUIT, SIGPIPE, SIGTERM, SIGCHLD, SIGTSTP, SIGTTIN, SIGTTOU,
        SIGWINCH,
      ] {
        sigaddset(&defaults, number)
      }
      posix_spawnattr_setsigdefault(&attributes, &defaults)
      posix_spawnattr_setsigmask(&attributes, &none)
      posix_spawnattr_setflags(
        &attributes,
        Int16(ownSession | Int32(POSIX_SPAWN_SETSIGDEF) | Int32(POSIX_SPAWN_SETSIGMASK)))

      var arguments: [UnsafeMutablePointer<CChar>?] = ["sh", "-c", command].map {
        strdup($0 as String)
      }
      arguments.append(nil)
      var variables: [UnsafeMutablePointer<CChar>?] = environment.map {
        strdup("\($0.key)=\($0.value)")
      }
      variables.append(nil)
      defer { for word in arguments + variables { free(word) } }
      var process: pid_t = 0
      let code = posix_spawn(
        &process, "/bin/sh", &actions, &attributes, &arguments, &variables)
      guard code == 0 else {
        throw Failure(call: "posix_spawn", code: code)
      }
      return process
    }

    /// What the command has written since the last call.
    func takeOutput() -> [UInt8] {
      flush()
      return output.take()
    }

    /// Sends `bytes` as the terminal's input, once the command reads what was sent before.
    func send(_ bytes: [UInt8]) {
      unsent += bytes
      flush()
    }

    /// Gives the terminal a new size, which its programs are told of.
    func resize(columns: Int, rows: Int) {
      var size = winsize(columns: columns, rows: rows)
      _ = ioctl(primary, UInt(TIOCSWINSZ), &size)
    }

    /// Sends `signal` to the command and what it runs.
    func signal(_ signal: Int32) {
      guard ended == nil else {
        return
      }
      kill(-process, signal)
    }

    /// How the command ended; `nil` while it runs, and while its last output is still to
    /// come. It is asked before that output is taken, so none is left behind.
    func end() -> End? {
      if ended == nil {
        var status: Int32 = 0
        guard waitpid(process, &status, WNOHANG) == process else {
          return nil
        }
        let signal = status & 0x7F
        ended = (signal == 0 ? .exited((status >> 8) & 0xFF) : .signalled(signal), .now)
      }
      guard let ended,
        output.isAtEnd || ended.time.duration(to: .now) > Self.lastOutputWait
      else {
        return nil
      }
      return ended.end
    }

    private func flush() {
      while !unsent.isEmpty {
        let count = write(primary, unsent, unsent.count)
        if count > 0 {
          unsent.removeFirst(count)
        } else if count < 0, errno == EINTR {
          continue
        } else {
          return
        }
      }
    }

    deinit {
      // The reader closes the terminal, which hangs the command up.
      output.stop()
    }
  }

  /// Reads a terminal on a thread of its own, since a pseudo-terminal holds little and a
  /// command that writes much waits each time it is full.
  private final class OutputReader: @unchecked Sendable {
    /// How much is kept unread before the command has to wait.
    private static let limit = 4_194_304

    private let descriptor: CInt
    /// Guards the three below.
    private let lock = NSLock()
    private var bytes: [UInt8] = []
    private var reachedEnd = false
    private var isStopped = false

    /// Whether the terminal has nothing more to read and all of it was taken.
    var isAtEnd: Bool {
      lock.withLock { reachedEnd && bytes.isEmpty }
    }

    init(_ descriptor: CInt) {
      self.descriptor = descriptor
    }

    func start() {
      let thread = Thread { self.run() }
      thread.name = "ProgramHost output"
      thread.start()
    }

    func take() -> [UInt8] {
      lock.withLock {
        defer { bytes = [] }
        return bytes
      }
    }

    /// Ends the thread, which closes the terminal as it goes.
    func stop() {
      lock.withLock { isStopped = true }
    }

    private func run() {
      var buffer = [UInt8](repeating: 0, count: 65_536)
      while true {
        let (stops, isFull) = lock.withLock { (isStopped, bytes.count >= Self.limit) }
        if stops {
          close(descriptor)
          return
        }
        if isFull || lock.withLock({ reachedEnd }) {
          usleep(5_000)
          continue
        }
        var waited = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
        guard poll(&waited, 1, 50) > 0 else {
          continue
        }
        let count = read(descriptor, &buffer, buffer.count)
        if count > 0 {
          lock.withLock { bytes += buffer[..<count] }
        } else if count == 0 || errno != EAGAIN && errno != EINTR {
          // Linux says the end of a terminal as an error (`EIO`).
          lock.withLock { reachedEnd = true }
        }
      }
    }
  }

  extension winsize {
    fileprivate init(columns: Int, rows: Int) {
      self.init(
        ws_row: UInt16(clamping: rows), ws_col: UInt16(clamping: columns), ws_xpixel: 0,
        ws_ypixel: 0)
    }
  }
#endif
