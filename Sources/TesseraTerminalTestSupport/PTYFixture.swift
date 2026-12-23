#if os(macOS)
  import Darwin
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
        var value = Darwin.termios()
        guard tcgetattr(primaryFileDescriptor, &value) == 0 else {
          throw PlatformIOError.rawModeFailed(errno: .init(rawValue: errno))
        }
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
      path = String(cString: ttyname(replica))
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
      var value = Darwin.termios()
      guard tcgetattr(replicaFileDescriptor, &value) == 0 else {
        throw PlatformIOError.rawModeFailed(errno: .init(rawValue: errno))
      }
      return value
    }
  }
#endif
