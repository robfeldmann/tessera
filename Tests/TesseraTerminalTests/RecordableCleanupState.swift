import TesseraTerminalIO

/// A cleanup state with nothing to restore that still installs its teardown bytes, so a
/// test's cleanup registry sees the registration on every platform. On Windows a state
/// with no saved console modes installs nothing.
func recordableCleanupState() -> PlatformCleanupState {
  #if os(macOS) || os(Linux)
    PlatformCleanupState(
      inputFileDescriptor: -1,
      outputFileDescriptor: -1
    ) { nil }
  #elseif os(Windows)
    PlatformCleanupState(
      inputHandle: 0,
      outputHandle: 0
    ) { .init(input: 0, output: 0) }
  #else
    .unavailable
  #endif
}
