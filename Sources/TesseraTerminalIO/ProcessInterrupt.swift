import CTesseraTerminalPlatform

/// Ends this process as interrupted.
package enum ProcessInterrupt {
  /// Ends the process the way Ctrl-C ends a program that leaves the key to its terminal.
  ///
  /// On macOS and Linux every process of the group gets SIGINT, so a command that wraps this
  /// one ends too, and whoever waits for this one sees that the signal ended it. On Windows
  /// the process exits with `STATUS_CONTROL_C_EXIT`. Call it once the terminal is restored.
  package static func end() -> Never {
    tessera_end_interrupted()
  }
}
