import TesseraCore

/// A rich Markdown document the user reads, selects, edits in place and comments on
/// (`doc`): omp's dialect of Markdown, drawn with a margin for comments.
///
/// The kind is the wire's own, outside the reference's pages. The source is the program's:
/// the surface reports an edit with the whole new source, and the program keeps it by
/// setting it as the text again, which a document ignores when it equals its own source.
@_spi(Kinds) public struct Doc: KindView {
  package static var role: String { "doc" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("edit", \.isEditable),
      KindProp("comment", \.isCommentable),
      KindProp("comments", \.comments),
      KindProp("jump", \.jump),
    ]
  }

  /// The Markdown source; a document with none is empty.
  public var text: String?
  /// Whether a double click enters the document for editing in place.
  public var isEditable = false
  /// Whether holding a still, non-empty selection offers a Comment bubble.
  public var isCommentable = false
  /// The comments drawn in the margin.
  public var comments: [DocMarginComment] = []
  /// The heading to scroll to the top.
  public var jump: DocHeadingJump?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A document of the Markdown source `text`.
  public init(_ text: String? = nil) {
    self.text = text
  }

  /// This document, or not, entered into for editing in place by a double click; Esc or a
  /// press outside leaves it.
  public func edit(_ edit: Bool = true) -> Self {
    setting(\.isEditable, edit)
  }

  /// This document, or not, offering a Comment bubble when the user holds a still,
  /// non-empty selection.
  public func comment(_ comment: Bool = true) -> Self {
    setting(\.isCommentable, comment)
  }

  /// This document with `comments` drawn in its margin.
  public func comments(_ comments: [DocMarginComment]) -> Self {
    setting(\.comments, comments)
  }

  /// This document scrolled so the heading `jump` names sits at its top; each new request
  /// number scrolls again.
  public func jump(_ jump: DocHeadingJump) -> Self {
    setting(\.jump, jump)
  }
}
