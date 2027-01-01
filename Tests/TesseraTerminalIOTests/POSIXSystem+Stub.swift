#if os(macOS) || os(Linux)
  @testable import TesseraTerminalIO

  extension POSIXSystem {
    static func duplicateStub(
      _ duplicate: @escaping @Sendable (CInt) -> CInt
    ) -> Self {
      stub(duplicate: duplicate)
    }

    static func pollStub(
      _ poll:
        @escaping @Sendable (
          UnsafeMutablePointer<pollfd>?, nfds_t, CInt
        ) -> CInt
    ) -> Self {
      stub(poll: poll)
    }

    static func writeStub(
      _ write:
        @escaping @Sendable (
          CInt, UnsafeRawPointer?, Int
        ) -> Int
    ) -> Self {
      stub(write: write)
    }

    /// A syscall surface whose calls default to harmless no-ops for tests.
    static func stub(
      close: @escaping @Sendable (CInt) -> CInt = { _ in 0 },
      duplicate: @escaping @Sendable (CInt) -> CInt = \.self,
      fcntlGet: @escaping @Sendable (CInt, CInt) -> CInt = { _, _ in -1 },
      fcntlSet: @escaping @Sendable (CInt, CInt, CInt) -> CInt = { _, _, _ in 0 },
      pipe: @escaping @Sendable (UnsafeMutablePointer<CInt>) -> CInt = { descriptors in
        descriptors[0] = 100
        descriptors[1] = 101
        return 0
      },
      poll:
        @escaping @Sendable (
          UnsafeMutablePointer<pollfd>?, nfds_t, CInt
        ) -> CInt = { _, _, _ in
          // Without a limit a real `poll` would not return, so at least do not spin.
          usleep(1_000)
          return 0
        },
      read:
        @escaping @Sendable (
          CInt, UnsafeMutableRawPointer?, Int
        ) -> Int = { _, _, _ in 0 },
      write:
        @escaping @Sendable (
          CInt, UnsafeRawPointer?, Int
        ) -> Int = { _, _, count in count }
    ) -> Self {
      Self(
        close: close,
        duplicate: duplicate,
        fcntlGet: fcntlGet,
        fcntlSet: fcntlSet,
        pipe: pipe,
        poll: poll,
        read: read,
        write: write
      )
    }
  }
#endif
