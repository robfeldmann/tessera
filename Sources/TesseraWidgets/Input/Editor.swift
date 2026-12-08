import TesseraCore

/// A multi-line text field the program owns (`editor`): a composer, a note, a code buffer,
/// a shell line.
///
/// Its text, caret and selection are the program's; the surface draws them and reports the
/// user's edits.
@_spi(Kinds) public struct Editor: KindView {
  package static var role: String { "editor" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("cursor", \.cursor),
      KindProp("anchor", \.anchor),
      KindProp("decor", \.decorations),
      KindProp("ghost", \.ghost),
      KindProp("placeholder", \.placeholder),
      KindProp("prompt", \.prompt),
      KindProp("mode", \.mode),
      KindProp("language", \.language),
      KindProp("highlight", \.isHighlighted),
      KindProp("readonly", \.isReadonly),
      KindProp("sendable", \.isSendable),
      KindProp("typeahead", \.hasTypeahead),
      KindProp("maxLines", \.maxLines),
      KindProp("nowrap", \.isNowrap),
      KindProp("topline", \.topline),
      KindProp("followCursor", \.followsCursor),
      KindProp("gutter", \.gutter),
      KindProp("virtualText", \.virtualText),
      KindProp("variant", \.variant),
      KindProp("buttons", \.buttons),
    ]
  }

  /// The text.
  public var text: String?
  /// The caret, a UTF-16 offset; the end of the text when `nil`.
  public var cursor: Int?
  /// The end of the selection opposite the caret, a UTF-16 offset.
  public var anchor: Int?
  /// The styled ranges of the text.
  public var decorations: [EditorDecor] = []
  /// A completion drawn dim right after the caret.
  public var ghost: String?
  /// Dim text shown while the text is empty.
  public var placeholder: Spans?
  /// Spans before the first line.
  public var prompt: Spans?
  /// A mode label in a chip, which also turns native editing off.
  public var mode: String?
  /// The language of the text as code.
  public var language: String?
  /// Whether the syntax highlighter colors the text; the program's own colors when `false`.
  public var isHighlighted: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// Whether the text cannot be edited.
  public var isReadonly = false
  /// Whether the owner accepts an atomic send of text.
  public var isSendable = false
  /// Whether text typed while the program cannot read input yet is kept and drawn.
  public var hasTypeahead = false
  /// The most lines of height before the editor scrolls inside.
  public var maxLines: Int?
  /// Whether a long line clips like a terminal row instead of wrapping.
  public var isNowrap = false
  /// The line, counted from 0, at the top of the editor.
  public var topline: Int?
  /// Whether the editor scrolls to keep the caret in view; `false` leaves its scroll alone.
  public var followsCursor: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// A column of spans outside the text, one entry per line.
  public var gutter: [Spans] = []
  /// Spans at the end of each line, outside the text, one entry per line.
  public var virtualText: [Spans] = []
  /// The editor's look.
  public var variant: EditorVariant?
  /// The buttons attached to the editor, in order.
  public var buttons: [EditorButton] = []

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// An editor holding `text`.
  public init(_ text: String? = nil) {
    self.text = text
  }

  /// This editor using the program's own decoration colors when `highlight` is false.
  public func highlight(_ highlight: Bool) -> Self {
    setting(\.isHighlighted, highlight)
  }

  /// This editor capped at `lines` lines of height, scrolling inside.
  public func maxLines(_ lines: Int) -> Self {
    setting(\.maxLines, lines)
  }

  /// This editor clipping a long line like a terminal row, not wrapping it.
  public func nowrap(_ nowrap: Bool = true) -> Self {
    setting(\.isNowrap, nowrap)
  }

  /// This editor scrolled so line `line`, counted from 0, sits at its top.
  public func topline(_ line: Int) -> Self {
    setting(\.topline, line)
  }

  /// This editor leaving its scroll alone when the caret moves, when `follow` is false.
  public func followCursor(_ follow: Bool) -> Self {
    setting(\.followsCursor, follow)
  }

  /// This editor with `gutter` as a column of spans, one entry per line, outside its text.
  public func gutter(_ gutter: [Spans]) -> Self {
    setting(\.gutter, gutter)
  }

  /// This editor with `virtual` spans at the end of each line, one entry per line, for
  /// inlay hints and diagnostics, outside its text.
  public func virtualText(_ virtual: [Spans]) -> Self {
    setting(\.virtualText, virtual)
  }

  /// This editor with its caret at `cursor`, a UTF-16 offset.
  public func cursor(_ cursor: Int) -> Self {
    setting(\.cursor, cursor)
  }

  /// This editor with the selection running from `anchor`, a UTF-16 offset, to the caret.
  public func anchor(_ anchor: Int?) -> Self {
    setting(\.anchor, anchor)
  }

  /// This editor with `decorations` styling ranges of its text.
  public func decor(_ decorations: [EditorDecor]) -> Self {
    setting(\.decorations, decorations)
  }

  /// This editor with `ghost` drawn dim right after the caret.
  public func ghost(_ ghost: String) -> Self {
    setting(\.ghost, ghost)
  }

  /// This editor showing `placeholder` dim while its text is empty.
  public func placeholder(_ placeholder: some SpansConvertible) -> Self {
    setting(\.placeholder, placeholder.spans)
  }

  /// This editor with `prompt` before its first line.
  public func prompt(_ prompt: some SpansConvertible) -> Self {
    setting(\.prompt, prompt.spans)
  }

  /// This editor showing `mode` in a mode chip.
  public func mode(_ mode: String) -> Self {
    setting(\.mode, mode)
  }

  /// This editor's text as code in `language`.
  public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This editor not editable when `readonly` is true.
  public func readonly(_ readonly: Bool = true) -> Self {
    setting(\.isReadonly, readonly)
  }

  /// This editor accepting an atomic send from its owner when `sendable` is true.
  public func sendable(_ sendable: Bool = true) -> Self {
    setting(\.isSendable, sendable)
  }

  /// This editor keeping the text typed into it while the program cannot read input yet.
  public func typeahead(_ typeahead: Bool = true) -> Self {
    setting(\.hasTypeahead, typeahead)
  }

  /// This editor's look.
  public func variant(_ variant: EditorVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This editor with `buttons` attached, in order.
  public func buttons(_ buttons: [EditorButton]) -> Self {
    setting(\.buttons, buttons)
  }
}
