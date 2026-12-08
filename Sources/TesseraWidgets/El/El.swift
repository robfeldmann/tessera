import TesseraCore

/// An HTML element of an allowed tag, its text, then its children (`el`); an `input` of
/// type checkbox or radio is a control that flips when clicked.
///
/// A tag outside the allowed list draws as a `div` and is reported as unknown. A control
/// holds no text and no children: its label sits beside it inside a `label` element.
@_spi(Kinds) public struct El<Content: View>: KindView {
  package static var role: String { "el" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("tag", \.tag),
      KindProp("class", \.className),
      KindProp("text", \.text),
      KindProp("type", \.type),
      KindProp("name", \.name),
      KindProp("value", \.value),
      KindProp("checked", \.isChecked),
      KindProp("disabled", \.isDisabled),
    ]
  }

  /// The element's tag.
  public var tag: String
  /// The space-separated class names for the program's style sheets.
  public var className: String?
  /// The plain text drawn before the children.
  public var text: String?
  /// The control's type, for an `input`.
  public var type: ElType?
  /// The control's name in its form's values and its radio group, for an `input`.
  public var name: String?
  /// The value the control reports, for an `input`.
  public var value: String?
  /// Whether the control is drawn checked.
  public var isChecked = false
  /// Whether the control is drawn dimmed and never flips.
  public var isDisabled = false

  private let content: Content

  package var descriptionLabel: String? { tag }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// An element of the tag `tag` with the plain text `text`, then `content`.
  public init(
    _ tag: String,
    text: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.tag = tag
    self.text = text
    self.content = content()
  }

  /// This element with the classes `names`, space-separated; names starting `sf` are the
  /// terminal's and it drops them.
  public func `class`(_ names: String?) -> Self {
    setting(\.className, names)
  }
}

extension El where Content == EmptyView {
  /// A control of `type` named `name` with the value `value`, drawn unchecked.
  public init(type: ElType, name: String? = nil, value: String? = nil) {
    self.init("input") {}
    self.type = type
    self.name = name
    self.value = value
  }

  /// This control drawn checked.
  public func checked(_ checked: Bool = true) -> Self {
    setting(\.isChecked, checked)
  }

  /// This control drawn dimmed and never flipping, and left out of its form's values.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.isDisabled, disabled)
  }
}
