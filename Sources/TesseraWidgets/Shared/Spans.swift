import TesseraCore

/// Text a person reads, as styled runs: the value of a prop such as a card's title.
@_spi(Kinds)
public struct Spans: Equatable, ExpressibleByStringInterpolation, PropValue, Sendable {
  package static var propKinds: PropKinds { .spans }

  /// The runs, in order.
  public var runs: [TextSpan]

  package var descriptionValue: DescriptionValue { .spans(runs) }

  /// The runs' text joined, without their styles.
  public var plainText: String {
    runs.count == 1 ? runs[0].content : runs.map(\.content).joined()
  }

  /// Text of `runs`, in order.
  public init(_ runs: [TextSpan]) {
    self.runs = runs
  }

  /// Text of one plain run of `value`.
  public init(stringLiteral value: String) {
    self.init([TextSpan(value)])
  }
}

/// A value a prop that takes text accepts: a string, a span, a list of spans, or ``Spans``.
@_spi(Kinds) public protocol SpansConvertible {
  /// This value as styled runs.
  var spans: Spans { get }
}

extension Spans: SpansConvertible {
  @_spi(Kinds) public var spans: Spans { self }
}

@_spi(Kinds) extension String: SpansConvertible {
  @_spi(Kinds) public var spans: Spans { Spans([TextSpan(self)]) }
}

@_spi(Kinds) extension Substring: SpansConvertible {
  @_spi(Kinds) public var spans: Spans { Spans([TextSpan(String(self))]) }
}

@_spi(Kinds) extension TextSpan: SpansConvertible {
  @_spi(Kinds) public var spans: Spans { Spans([self]) }
}

@_spi(Kinds) extension Array: SpansConvertible where Element == TextSpan {
  @_spi(Kinds) public var spans: Spans { Spans(self) }
}

/// How a styled range of text moves.
@_spi(Kinds) public enum SpanEffect: NamedOption {
  /// No effect.
  case none
  /// The range fades in and out.
  case pulse
  /// A highlight sweeps across the characters.
  case shimmer
}
