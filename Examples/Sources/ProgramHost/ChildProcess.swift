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
  /// hung up when the host ends in any way. Nothing here waits: what the command writes is read
  /// as it comes, ``takeOutput()`` gives it, and ``send(_:)`` keeps what the command is not
  /// ready to read and writes it in order as the command reads on.
  ///
  /// A command whose `ChildProcess` goes first is hung up, and leaves no zombie when it ends.
  @MainActor
  final class ChildProcess {
    /// How the command ended.
    enum End: Equatable {
      case exited(Int32)
      case signalled(Int32)
      /// It ended and its status went to no one: the process ignores `SIGCHLD`, or something
      /// else in it waited for the command.
      case unknown
    }

    struct Failure: Error, CustomStringConvertible {
      var call: String
      var code: Int32

      var description: String { "\(call): \(String(cString: strerror(code)))" }
    }

    /// How long the output of a command that ended is waited for, when a process it left
    /// behind keeps its terminal open.
    private static let lastOutputWait = Duration.milliseconds(250)
    /// How much is kept untaken before the command has to wait.
    private static let outputLimit = 4_194_304
    /// How much is read before the main actor's other work has its turn.
    private static let readLimit = 65_536

    let process: pid_t
    private let primary: CInt
    private var buffer = [UInt8](repeating: 0, count: 16_384)
    private var output: [UInt8] = []
    private var reachedEnd = false
    private var unsent: ArraySlice<UInt8> = []
    private var readiness: ReadyWatch?
    private var room: ReadyWatch?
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
      _ = fcntl(replica, F_SETFD, FD_CLOEXEC)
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
      readiness = ReadyWatch(
        DispatchSource.makeReadSource(fileDescriptor: primary, queue: .main),
        closing: primary
      ) { [weak self] in self?.readOutput() }
      // Each watch closes a descriptor of its own, once nothing watches it any more.
      let second = fcntl(primary, F_DUPFD_CLOEXEC, 0)
      room = ReadyWatch(
        DispatchSource.makeWriteSource(fileDescriptor: second, queue: .main),
        closing: second
      ) { [weak self] in self?.flush() }
      readiness?.isOn = true
    }

    /// Takes the status of `process` once it ends, on a thread of its own: a command that
    /// ignores the hang-up can take any time, and Linux has no dispatch source for its end.
    private static func reap(_ process: pid_t) {
      Thread.detachNewThread {
        var status: Int32 = 0
        while waitpid(process, &status, 0) < 0, errno == EINTR {}
      }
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
      defer {
        output = []
        readiness?.isOn = !reachedEnd
      }
      return output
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
        switch waitpid(process, &status, WNOHANG) {
        case process:
          let signal = status & 0x7F
          ended = (signal == 0 ? .exited((status >> 8) & 0xFF) : .signalled(signal), .now)
        case -1 where errno == ECHILD:
          ended = (.unknown, .now)
        default:
          return nil
        }
      }
      guard let ended,
        reachedEnd && output.isEmpty
          || ended.time.duration(to: .now) > Self.lastOutputWait
      else {
        return nil
      }
      return ended.end
    }

    /// Reads what the terminal has, up to a turn's worth.
    private func readOutput() {
      let start = output.count
      while output.count - start < Self.readLimit {
        let count = read(primary, &buffer, buffer.count)
        if count > 0 { output += buffer[..<count] }
        if count < 0, errno == EINTR { continue }
        if count < 0, errno == EAGAIN { break }
        // Linux says the end of a terminal as an error (`EIO`).
        if count <= 0 {
          reachedEnd = true
          break
        }
      }
      readiness?.isOn = !reachedEnd && output.count < Self.outputLimit
    }

    /// Writes what the terminal takes of the unsent bytes, and the rest once it has room.
    private func flush() {
      while !unsent.isEmpty {
        let count = unsent.withUnsafeBytes { write(primary, $0.baseAddress, $0.count) }
        if count > 0 {
          unsent.removeFirst(count)
        } else if count < 0, errno == EINTR {
          continue
        } else if count == 0 || errno == EAGAIN {
          break
        } else {
          // The terminal is gone, and nothing will read them.
          unsent = []
        }
      }
      room?.isOn = !unsent.isEmpty
    }

    isolated deinit {
      if ended == nil { Self.reap(process) }
    }
  }

  /// Calls back on the main actor while a descriptor is ready, and closes the descriptor when
  /// it goes, which for the last one of a terminal hangs its programs up.
  @MainActor
  private final class ReadyWatch {
    private let source: any DispatchSourceProtocol

    /// Whether it calls back; it starts off.
    var isOn = false {
      didSet {
        guard isOn != oldValue else {
          return
        }
        if isOn { source.resume() } else { source.suspend() }
      }
    }

    /// A watch of `source`, a source of the main queue on `descriptor`.
    init(
      _ source: any DispatchSourceProtocol, closing descriptor: CInt,
      onReady: @escaping @MainActor @Sendable () -> Void
    ) {
      self.source = source
      source.setEventHandler { MainActor.assumeIsolated(onReady) }
      source.setCancelHandler { close(descriptor) }
    }

    isolated deinit {
      source.cancel()
      // A source that is off is never cancelled to its end.
      if !isOn { source.resume() }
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
