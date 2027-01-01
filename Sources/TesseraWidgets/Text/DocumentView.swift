@_spi(Kinds) import TesseraCore

/// A document the user reads, selects, edits in place and comments on (`doc`), drawn with a
/// margin for comments. Its text is omp's dialect of Markdown, drawn rich, or plain text
/// where the program names that ``DocumentFormat``.
///
/// The kind is the wire's own, outside the reference's pages. The source is the program's:
/// the surface reports an edit with the whole new source, and the program keeps it by
/// setting it as the text again, which a document ignores when it equals its own source.
@_spi(Kinds) public struct DocumentView: InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "doc" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("format", \.statedFormat),
      KindProp("edit", \.isEditable),
      KindProp("comment", \.isCommentable),
      KindProp("comments", \.comments),
      KindProp("jump", \.jump),
    ]
  }

  /// Called each time a document is laid out, by a test that counts them.
  @TaskLocal package static var onLayout: (@Sendable () -> Void)?

  /// The source; a document with none is empty.
  public var text: String?
  /// What ``text`` is written in.
  public var format: DocumentFormat
  /// Whether a double click, or Enter at a word, enters the document for editing in place.
  public var isEditable = false
  /// Whether selected words offer a Comment button and a comment opens for writing.
  public var isCommentable = false
  /// The comments drawn in the margin.
  public var comments: [DocumentMarginComment] = []
  /// The heading to scroll to the top.
  public var jump: DocumentHeadingJump?
  /// Whether a reader who comes to the document is at its last word, and not at the first in
  /// view.
  private(set) var isStartingAtEnd = false
  /// The notes the program holds that are written and not saved.
  private(set) var unsavedNotes: [DocumentUnsavedNote] = []

  private var unsavedNotesBinding: Binding<[DocumentUnsavedNote]>?
  private var onChange: ((String) -> Void)?
  private var onComment: ((DocumentCommentTarget, String) -> Void)?
  private var onEditing: ((Bool) -> Void)?
  private var onUncomment: ((String) -> Void)?

  package var viewState = DocumentViewState()
  package var laidOut: LaidOutGeometry?
  /// The words of the environment the view sits in.
  var wording = Wording()

  package var bodyReadsLaidOutSize: Bool { true }

  public var body: some View {
    let stops = viewState.stops
    DocumentStack(blocks: stops.map(\.cells)) {
      EnvironmentReader { environment in
        DocumentRows(
          state: viewState, isFocused: environment.isFocused,
          hoveredButton: environment.hoveredPart.flatMap(DocumentButton.init))
      }
      ForEach(stops, id: \.index) { $0 }
    }
  }

  /// The format a description states: none for Markdown, which a description without one
  /// means.
  private var statedFormat: DocumentFormat? {
    format == .markdown ? nil : format
  }

  /// A document of the source `text`, written in `format`.
  public init(_ text: String? = nil, format: DocumentFormat = .markdown) {
    self.text = text
    self.format = format
  }

  /// A document that edits the text of `binding`, written in `format`. It can be entered
  /// for editing, as after ``edit(_:)``, unless the binding is constant.
  public init(text binding: Binding<String>, format: DocumentFormat = .markdown) {
    self.init(binding.wrappedValue, format: format)
    isEditable = !binding.isConstant
    onChange = binding.isConstant ? nil : { binding.wrappedValue = $0 }
  }

  /// This document, or not, entered into for editing in place by a double click or by Enter
  /// at a word; Escape or a press outside leaves it.
  public func edit(_ edit: Bool = true) -> Self {
    setting(\.isEditable, edit)
  }

  /// This document, or not, starting at its end: a reader who comes to it with the keyboard is
  /// at the last word, and Enter there puts the caret after everything that is written. It is
  /// for a text that the reader goes on with, such as a drafted letter.
  public func startsAtEnd(_ startsAtEnd: Bool = true) -> Self {
    setting(\.isStartingAtEnd, startsAtEnd)
  }

  /// This document, or not, offering a Comment button for the words the reader selects, and
  /// opening a comment for writing.
  public func comment(_ comment: Bool = true) -> Self {
    setting(\.isCommentable, comment)
  }

  /// This document with `comments` drawn in its margin.
  public func comments(_ comments: [DocumentMarginComment]) -> Self {
    setting(\.comments, comments)
  }

  /// This document scrolled so the heading `jump` names sits at its top; each new request
  /// number scrolls again.
  public func jump(_ jump: DocumentHeadingJump) -> Self {
    setting(\.jump, jump)
  }

  /// This document with its unsaved notes in `notes`, so that the program can say that there
  /// are some, bring its reader back to one and keep them while the document is not on the
  /// screen.
  ///
  /// The document sets `notes` with every edit of a note. Escape closes a note and leaves its
  /// text there; the note goes when it is saved or deleted, or when its text is empty. A
  /// program that sets another value opens the note that says it is open, with that text, and
  /// closes the others.
  public func unsavedNotes(_ notes: Binding<[DocumentUnsavedNote]>) -> Self {
    var copy = self
    copy.unsavedNotes = notes.wrappedValue
    copy.unsavedNotesBinding = notes
    return copy
  }

  /// This document calling `action` with its whole new source while a reader edits it, and
  /// when the editing ends, after the binding is written when it has one. Without a binding
  /// the program keeps the edit by setting the source as the text.
  public func onChange(_ action: @escaping (_ source: String) -> Void) -> Self {
    let write = onChange
    return setting(\.onChange) {
      write?($0)
      action($0)
    }
  }

  /// This document calling `action` when a reader saves a note, with what the note is on
  /// and the note.
  public func onComment(
    _ action: @escaping (_ target: DocumentCommentTarget, _ note: String) -> Void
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

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }

  /// Tells the program what the reader did.
  func send(_ report: DocumentReport) {
    switch report {
    case .change(let source): onChange?(source)
    case .comment(let target, let note): onComment?(target, note)
    case .editing(let isEditing): onEditing?(isEditing)
    case .uncomment(let id): onUncomment?(id)
    }
  }

  /// Whether the program keeps the unsaved notes and does not know them as they are.
  func owesUnsavedNotes(of state: DocumentState) -> Bool {
    unsavedNotesBinding != nil && state.owesUnsavedNotes
  }

  /// Hands the program the unsaved notes, when they are others than it knows of.
  func tellUnsavedNotes(of state: inout DocumentState) {
    if owesUnsavedNotes(of: state) {
      state.tellUnsavedNotes()
      unsavedNotesBinding?.wrappedValue = state.unsavedNotes
    }
  }

  /// Takes an event of a surface that draws documents itself and reports what was done.
  func receiveReport(_ event: DescribedEvent) -> EventDisposition {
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

/// A note written in a ``DocumentView`` and not saved.
@_spi(Kinds) public struct DocumentUnsavedNote: Hashable, Sendable {
  /// What the note is on.
  public var target: DocumentCommentTarget
  /// The text as it was last written.
  public var text: String
  /// Whether the note is open for writing, or was closed with Escape.
  public var isOpen: Bool

  /// A note with `text` on `target`, open for writing unless `isOpen` is `false`.
  public init(_ target: DocumentCommentTarget, text: String, isOpen: Bool = true) {
    self.target = target
    self.text = text
    self.isOpen = isOpen
  }
}

/// What a note saved in a ``DocumentView`` is on.
@_spi(Kinds) public enum DocumentCommentTarget: Hashable, Sendable {
  /// The note of the comment with this id, rewritten.
  case comment(String)
  /// A new comment on these words, which start at `at` of the source, in UTF-16 units.
  case quote(String, at: Int)
}

extension DocumentView: _CopyableTextView {
  /// The source, as the program states it.
  package var copyableText: String { text ?? "" }
}
