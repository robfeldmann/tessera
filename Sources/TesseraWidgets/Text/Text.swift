import TesseraCore

/// A run of text, from a plain string or from spans with their own styles (`text`).
///
/// Lines may wrap between words, between characters or never; the text can be limited to so
/// many lines, or truncated at its start, middle or end when it is too long; and spans can
/// point to where their content came from.
@_spi(Kinds) public struct Text: KindView {
  package static var role: String { "text" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("wrap", \.wrap),
      KindProp("truncationMode", \.truncation),
      KindProp("lineLimit", \.lineLimit),
      KindProp("measure", \.measure),
      KindProp("cite", \.cite),
      KindProp("sources", \.showsSources),
    ]
  }

  /// The text, in its spans.
  public var text: Spans
  /// How the text breaks into lines.
  public var wrap: TextWrap?
  /// Where characters are left out when the text is too long: its start, middle or end.
  public var truncation: Truncation?
  /// The most lines the text shows.
  public var lineLimit: Int?
  /// How long the text's lines may grow.
  public var measure: TextMeasure?
  /// How the sources the spans cite look.
  public var cite: TextCite?
  /// Whether the numbered list of cited sources is drawn under the text.
  public var showsSources: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  /// The text drawn in the cells of its width, in the primary role under any style the
  /// views around it set.
  public var body: some View {
    TextLeaf(
      spans: text.runs, wrap: wrap, truncation: truncation, lineLimit: lineLimit,
      measure: measure)
  }

  /// Text of `spans`, in order.
  public init(_ spans: TextSpan...) {
    text = Spans(spans)
  }

  /// Text of the plain string `text`.
  public init(_ text: String) {
    self.text = text.spans
  }

  /// Text of `spans`, in order.
  public init(_ spans: [TextSpan]) {
    text = Spans(spans)
  }

  /// Text of `text`: a plain string, a span, or spans.
  public init(_ text: some SpansConvertible) {
    self.text = text.spans
  }

  /// This text broken into lines by `wrap`: by word by default.
  public func wrap(_ wrap: TextWrap) -> Self {
    setting(\.wrap, wrap)
  }

  /// This text cut by `truncation` where it overflows: at the end by default.
  ///
  /// Where SwiftUI's `truncationMode` leaves line breaking alone, a text cut with no
  /// breaking mode or line limit stays on one line.
  public func truncationMode(_ truncation: Truncation) -> Self {
    setting(\.truncation, truncation)
  }

  /// This text clamped to `limit` lines, the last ending in an ellipsis. Zero is no clamp,
  /// and one keeps a single line.
  public func lineLimit(_ limit: Int) -> Self {
    setting(\.lineLimit, limit)
  }

  /// This text with its lines capped by `measure`.
  public func measure(_ measure: TextMeasure) -> Self {
    setting(\.measure, measure)
  }

  /// This text drawing the sources its spans cite as `look`: a chip by default.
  public func cite(_ look: TextCite) -> Self {
    setting(\.cite, look)
  }

  /// This text asking for the numbered list of the sources its spans cite under it, or not.
  /// A span carries no citation, so the text draws no list either way.
  public func sources(_ show: Bool = true) -> Self {
    setting(\.showsSources, show)
  }
}

extension Text: _CopyableTextView {
  package var copyableText: String { text.plainText }
}
