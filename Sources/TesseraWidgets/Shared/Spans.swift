import TesseraCore

/// Text a person reads, as styled runs: the value of a prop such as a card's title.
package struct Spans: Equatable, ExpressibleByStringInterpolation, PropValue, Sendable {
  package static var propKinds: PropKinds { .spans }

  /// The runs, in order.
  package var runs: [TextSpan]

  package var descriptionValue: DescriptionValue { .spans(runs) }

  /// The runs' text joined, without their styles.
  package var plainText: String {
    runs.count == 1 ? runs[0].content : runs.map(\.content).joined()
  }

  /// Text of `runs`, in order.
  package init(_ runs: [TextSpan]) {
    self.runs = runs
  }

  /// Text of one plain run of `value`.
  package init(stringLiteral value: String) {
    self.init([TextSpan(value)])
  }
}

/// A value a prop that takes text accepts: a string, a span, a list of spans, or ``Spans``.
package protocol SpansConvertible {
  /// This value as styled runs.
  var spans: Spans { get }
}

extension Spans: SpansConvertible {
  package var spans: Spans { self }
}

extension String: SpansConvertible {
  package var spans: Spans { Spans([TextSpan(self)]) }
}

extension Substring: SpansConvertible {
  package var spans: Spans { Spans([TextSpan(String(self))]) }
}

extension TextSpan: SpansConvertible {
  package var spans: Spans { Spans([self]) }
}

extension Array: SpansConvertible where Element == TextSpan {
  package var spans: Spans { Spans(self) }
}
