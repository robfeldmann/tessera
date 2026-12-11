import TesseraCore

/// A one-line text field the program owns (`input`): a search box, a command line, a URL,
/// a secret.
///
/// It takes an editor's text, caret, decoration and editing props, and addons: an icon, a
/// key hint, a clear button, a prefix, a suffix, a unit, a stepper, an eye and buttons.
@_spi(Kinds) public struct Input: KindView {
  package static var role: String { "input" }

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
      KindProp("readonly", \.isReadonly),
      KindProp("sendable", \.isSendable),
      KindProp("variant", \.variant),
      KindProp("icon", \.icon),
      KindProp("keyboardShortcut", \.keys),
      KindProp("mono", \.isMono),
      KindProp("clear", \.isClearable),
      KindProp("prefix", \.prefix),
      KindProp("suffix", \.suffix),
      KindProp("unit", \.unit),
      KindProp("stepper", \.hasStepper),
      KindProp("secret", \.isSecret),
      KindProp("reveal", \.isRevealed),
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
  /// Whether the text cannot be edited.
  public var isReadonly = false
  /// Whether the owner accepts an atomic send of text.
  public var isSendable = false
  /// The input's look.
  public var variant: EditorVariant?
  /// A leading icon.
  public var icon: IconName?
  /// The keys of a chord shown as one keycap at the end while the input is idle and empty.
  public var keys: [String] = []
  /// Whether the text keeps the mono face in a region that is not mono.
  public var isMono = false
  /// Whether a circled × at the end clears the text.
  public var isClearable = false
  /// A mono well before the text.
  public var prefix: String?
  /// A mono well after the text.
  public var suffix: String?
  /// A mono unit after the text, inside the input.
  public var unit: String?
  /// Whether an attached segment of two arrows steps the value.
  public var hasStepper = false
  /// Whether the text is drawn as dots.
  public var isSecret = false
  /// Whether a secret's text shows.
  public var isRevealed = false
  /// The buttons attached to the input, in order.
  public var buttons: [EditorButton] = []

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// An input holding `text`.
  public init(_ text: String? = nil) {
    self.text = text
  }

  /// This input with the icon `icon` leading it.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This input showing the key `key` as a keycap at its end while idle and empty.
  public func keyboardShortcut(_ key: String) -> Self {
    setting(\.keys, [key])
  }

  /// This input showing `keys` as one keycap for the chord at its end while idle and empty.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This input showing the chord `first`, `second` and `more` as one keycap at its end
  /// while idle and empty.
  public func keyboardShortcut(_ first: String, _ second: String, _ more: String...)
    -> Self
  {
    setting(\.keys, [first, second] + more)
  }

  /// This input keeping the mono face for its text in a region that is not mono.
  public func mono(_ mono: Bool = true) -> Self {
    setting(\.isMono, mono)
  }

  /// This input with a circled × at its end while it has text and is not readonly.
  public func clear(_ clear: Bool = true) -> Self {
    setting(\.isClearable, clear)
  }

  /// This input with `prefix` in a mono well before its text.
  public func prefix(_ prefix: String) -> Self {
    setting(\.prefix, prefix)
  }

  /// This input with `suffix` in a mono well after its text.
  public func suffix(_ suffix: String) -> Self {
    setting(\.suffix, suffix)
  }

  /// This input with `unit` in mono after its text, inside the input.
  public func unit(_ unit: String) -> Self {
    setting(\.unit, unit)
  }

  /// This input with an attached segment of two arrows that step its value.
  public func stepper(_ stepper: Bool = true) -> Self {
    setting(\.hasStepper, stepper)
  }

  /// This input drawing a dot per UTF-16 unit of its text, with an eye that reveals it.
  public func secret(_ secret: Bool = true) -> Self {
    setting(\.isSecret, secret)
  }

  /// This secret input showing its text when `reveal` is true.
  public func reveal(_ reveal: Bool = true) -> Self {
    setting(\.isRevealed, reveal)
  }

  /// This input with its caret at `cursor`, a UTF-16 offset.
  public func cursor(_ cursor: Int) -> Self {
    setting(\.cursor, cursor)
  }

  /// This input with the selection running from `anchor`, a UTF-16 offset, to the caret.
  public func anchor(_ anchor: Int?) -> Self {
    setting(\.anchor, anchor)
  }

  /// This input with `decorations` styling ranges of its text.
  public func decor(_ decorations: [EditorDecor]) -> Self {
    setting(\.decorations, decorations)
  }

  /// This input with `ghost` drawn dim right after the caret.
  public func ghost(_ ghost: String) -> Self {
    setting(\.ghost, ghost)
  }

  /// This input showing `placeholder` dim while its text is empty.
  public func placeholder(_ placeholder: some SpansConvertible) -> Self {
    setting(\.placeholder, placeholder.spans)
  }

  /// This input with `prompt` before its text.
  public func prompt(_ prompt: some SpansConvertible) -> Self {
    setting(\.prompt, prompt.spans)
  }

  /// This input showing `mode` in a mode chip.
  public func mode(_ mode: String) -> Self {
    setting(\.mode, mode)
  }

  /// This input's text as code in `language`.
  public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This input not editable when `readonly` is true.
  public func readonly(_ readonly: Bool = true) -> Self {
    setting(\.isReadonly, readonly)
  }

  /// This input accepting an atomic send from its owner when `sendable` is true.
  public func sendable(_ sendable: Bool = true) -> Self {
    setting(\.isSendable, sendable)
  }

  /// This input's look.
  public func variant(_ variant: EditorVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This input with `buttons` attached, in order.
  public func buttons(_ buttons: [EditorButton]) -> Self {
    setting(\.buttons, buttons)
  }
}
