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

  private var onChange: ((String) -> Void)?
  private var onComment: ((DocCommentTarget, String) -> Void)?
  private var onEditing: ((Bool) -> Void)?
  private var onUncomment: ((String) -> Void)?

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

  /// This document calling `action` with its whole new source while a reader edits it, and
  /// when the editing ends. The program keeps the edit by setting the source as the text.
  public func onChange(_ action: @escaping (_ source: String) -> Void) -> Self {
    setting(\.onChange, action)
  }

  /// This document calling `action` when a reader saves a note, with what the note is on
  /// and the note.
  public func onComment(
    _ action: @escaping (_ target: DocCommentTarget, _ note: String) -> Void
  ) -> Self {
    setting(\.onComment, action)
  }

  /// This document calling `action` with a comment's id when a reader deletes it.
  public func onUncomment(_ action: @escaping (_ id: String) -> Void) -> Self {
    setting(\.onUncomment, action)
  }

  /// This document calling `action` when in-place editing starts or ends.
  public func onEditing(_ action: @escaping (_ isEditing: Bool) -> Void) -> Self {
    setting(\.onEditing, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    let fields: [String: DescriptionValue]
    if case .record(let record)? = event.value {
      fields = record
    } else {
      fields = [:]
    }
    switch event.name {
    case "change":
      // A terminal sends the source as the field `text`.
      guard let onChange, case .string(let source)? = fields["text"] ?? event.value else {
        return .ignored
      }
      onChange(source)
    case "comment":
      guard let onComment, case .string(let note)? = fields["note"] else {
        return .ignored
      }
      if case .string(let id)? = fields["comment"] {
        onComment(.comment(id), note)
      } else if case .string(let quote)? = fields["quote"],
        case .integer(let start)? = fields["at"]
      {
        onComment(.quote(quote, at: start), note)
      } else {
        return .ignored
      }
    case "uncomment":
      guard let onUncomment, case .string(let id)? = fields["comment"] else {
        return .ignored
      }
      onUncomment(id)
    case "editing":
      guard let onEditing, case .bool(let isEditing)? = fields["on"] else {
        return .ignored
      }
      onEditing(isEditing)
    default:
      return .ignored
    }
    return .handled
  }
}

/// What a note saved in a ``Doc`` is on.
@_spi(Kinds) public enum DocCommentTarget: Hashable, Sendable {
  /// The note of the comment with this id, rewritten.
  case comment(String)
  /// A new comment on these words, which start at `at` of the source, in UTF-16 units.
  case quote(String, at: Int)
}
