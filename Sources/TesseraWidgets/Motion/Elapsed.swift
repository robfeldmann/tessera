import TesseraCore

/// A live timer that counts up from an age, or down to zero (`elapsed`).
///
/// Each age that arrives, in a new view or in a change that includes it, re-anchors the
/// count, even when the number is unchanged; a change of other props leaves the count
/// running.
@_spi(Kinds) public struct Elapsed: KindView {
  package static var role: String { "elapsed" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("age", \.age),
      KindProp("stopped", \.stopped),
      KindProp("format", \.format),
    ]
  }

  /// The milliseconds already elapsed; a negative age counts down to zero.
  public var age: Int?
  /// The milliseconds the display freezes at, which stops the timer.
  public var stopped: Int?
  /// How the time reads.
  public var format: ElapsedFormat?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A timer that has run `age` milliseconds, or one frozen at `stopped` milliseconds.
  public init(age: Int? = nil, stopped: Int? = nil) {
    self.age = age
    self.stopped = stopped
  }

  /// This timer reading as `format`.
  public func format(_ format: ElapsedFormat) -> Self {
    setting(\.format, format)
  }
}
