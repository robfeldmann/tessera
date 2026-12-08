import TesseraCore

/// Text in one or more styles (`text`): a plain string, or spans.
///
/// It breaks lines by word, by character, or not at all, can be clamped to a number of
/// lines or cut at one end where it overflows, and can cite the sources of its spans.
@_spi(Kinds) public struct Text: KindView {
  package static var role: String { "text" }

  package static var cells: KindCells { .fallback }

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
  /// Where an overflowing text is cut.
  public var truncation: Truncation?
  /// The most lines the text shows.
  public var lineLimit: Int?
  /// How long the text's lines may grow.
  public var measure: TextMeasure?
  /// How the sources the spans cite look.
  public var cite: TextCite?
  /// Whether the numbered list of cited sources is drawn under the text.
  public var showsSources: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  /// The text, each of its lines cut at the box's edge: the core text's line limit is what
  /// clamps a line to the width it is offered, and the text's own line count shows every
  /// line.
  public var body: some View {
    FallbackBox(Self.role) {
      TesseraCore.Text(text.plainText).lineLimit(lineCount)
    }
  }

  /// The number of lines the text's own line breaks make, at least one.
  private var lineCount: Int {
    max(text.plainText.split(separator: "\n", omittingEmptySubsequences: false).count, 1)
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

  /// This text with the numbered list of the sources its spans cite drawn under it, or
  /// not. It is drawn by default for the note look and not otherwise, and never while the
  /// text is cut or limited to lines.
  public func sources(_ show: Bool = true) -> Self {
    setting(\.showsSources, show)
  }
}
