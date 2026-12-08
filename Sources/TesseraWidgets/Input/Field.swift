import TesseraCore

/// A labelled form row (`field`): the label, the controls, then help or an error.
@_spi(Kinds) public struct Field<Content: View>: KindView {
  package static var role: String { "field" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("label", \.label),
      KindProp("hint", \.hint),
      KindProp("error", \.errorNote),
      KindProp("warning", \.warningNote),
      KindProp("required", \.isRequired),
      KindProp("labelWidth", \.labelWidth),
      KindProp("variant", \.variant),
    ]
  }

  /// The field's name.
  public var label: Spans?
  /// The help line, hidden while an error or a warning shows.
  public var hint: Spans?
  /// The error: a note and a ring on the control, or the ring alone.
  public var errorNote: FieldNote?
  /// The warning: a note and a ring on the control, or the ring alone; ignored while an
  /// error is set.
  public var warningNote: FieldNote?
  /// Whether the label carries a required mark.
  public var isRequired = false
  /// The width of the label column in the row and grid looks.
  public var labelWidth: Extent?
  /// The field's look.
  public var variant: FieldVariant?

  private let content: Content

  package var descriptionLabel: String? { label?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// A field around `content`, named `label`, drawn as `variant`.
  public init(
    _ label: (any SpansConvertible)? = nil, variant: FieldVariant? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.label = label?.spans
    self.variant = variant
    self.content = content()
  }

  /// This field with `hint` as its help line, hidden while an error or a warning shows.
  public func hint(_ hint: some SpansConvertible) -> Self {
    setting(\.hint, hint.spans)
  }

  /// This field with `message` as an error note and a ring on its control. It wins over a
  /// warning.
  public func error(_ message: some SpansConvertible) -> Self {
    setting(\.errorNote, .message(message.spans))
  }

  /// This field in the error state when `isError` is true, with no note.
  public func error(_ isError: Bool = true) -> Self {
    setting(\.errorNote, isError ? .flag : nil)
  }

  /// This field with `message` as a warning note and a ring on its control. Ignored while
  /// an error is set.
  public func warning(_ message: some SpansConvertible) -> Self {
    setting(\.warningNote, .message(message.spans))
  }

  /// This field in the warning state when `isWarning` is true, with no note.
  public func warning(_ isWarning: Bool = true) -> Self {
    setting(\.warningNote, isWarning ? .flag : nil)
  }

  /// This field with a required mark on its label.
  public func required(_ required: Bool = true) -> Self {
    setting(\.isRequired, required)
  }

  /// This field with a label column `width` wide in the row and grid looks.
  public func labelWidth(_ width: Extent) -> Self {
    setting(\.labelWidth, width)
  }
}
