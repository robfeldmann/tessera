import TesseraCore

/// How a ``Stacktrace`` draws, set with ``TesseraCore/View/stacktraceStyle(_:)``.
@_spi(Kinds) public struct StacktraceStyle: Equatable, Sendable {
  enum Look {
    case frames
    case mono
    case split
  }

  // swiftformat:sort:begin
  /// ``frames``.
  public static let automatic = frames

  /// A card: the error, the calls with each run of library calls folded, and under them
  /// the source of the chosen call.
  public static let frames = Self(look: .frames)

  /// Plain lines, each written `at fn (file:line:col)`, with a button that copies them.
  public static let mono = Self(look: .mono)

  /// The error over the calls at the left and the source of the chosen call at the right,
  /// or under them where the trace is narrow.
  public static let split = Self(look: .split)
  // swiftformat:sort:end

  let look: Look
}

private enum StacktraceStyleKey: EnvironmentKey {
  static var defaultValue: StacktraceStyle { .automatic }
}

extension EnvironmentValues {
  /// How the stack traces here draw.
  package var stacktraceStyle: StacktraceStyle {
    get { self[StacktraceStyleKey.self] }
    set { self[StacktraceStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the stack traces in this view draw: one trace or a whole screen.
  ///
  /// ```swift
  /// Stacktrace(error: failure, frames: calls)
  ///   .stacktraceStyle(.split)
  /// ```
  @_spi(Kinds)
  public func stacktraceStyle(_ style: StacktraceStyle) -> some View {
    environment(\.stacktraceStyle, style)
  }
}
