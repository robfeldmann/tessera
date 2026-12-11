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
      KindProp("attributes", \.attributes),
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
  /// The element's other attributes by name, such as `data-state`, `aria-live`, `role`,
  /// `colspan` or `rowspan`, each a string, a number or a flag.
  public var attributes: [String: JSONValue] = [:]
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

  /// This element with the attribute `name` set to `value`, or removed when `value` is
  /// `nil`. Only `data-*`, `aria-*`, `role`, `colspan` and `rowspan` are drawn.
  public func attribute(_ name: String, _ value: JSONValue?) -> Self {
    var copy = self
    copy.attributes[name] = value
    return copy
  }

  /// This element with the attribute `name` set to the string `value`.
  public func attribute(_ name: String, _ value: String) -> Self {
    attribute(name, .string(value))
  }

  /// This element with the attribute `name` set to the integer `value`.
  public func attribute(_ name: String, _ value: Int) -> Self {
    attribute(name, .integer(value))
  }

  /// This element with the attribute `name` set to the number `value`.
  public func attribute(_ name: String, _ value: Double) -> Self {
    attribute(name, .number(value))
  }

  /// This element with the attribute `name` set to the flag `value`.
  public func attribute(_ name: String, _ value: Bool) -> Self {
    attribute(name, .bool(value))
  }

  /// This element with the attribute `data-<name>` set to `value`, or removed when `value`
  /// is `nil`.
  public func data(_ name: String, _ value: JSONValue?) -> Self {
    attribute("data-" + name, value)
  }

  /// This element with the attribute `data-<name>` set to the string `value`.
  public func data(_ name: String, _ value: String) -> Self {
    data(name, .string(value))
  }

  /// This element with the attribute `data-<name>` set to the integer `value`.
  public func data(_ name: String, _ value: Int) -> Self {
    data(name, .integer(value))
  }

  /// This element with the attribute `data-<name>` set to the number `value`.
  public func data(_ name: String, _ value: Double) -> Self {
    data(name, .number(value))
  }

  /// This element with the attribute `data-<name>` set to the flag `value`.
  public func data(_ name: String, _ value: Bool) -> Self {
    data(name, .bool(value))
  }

  /// This element with the attribute `aria-<name>` set to `value`, or removed when `value`
  /// is `nil`.
  public func aria(_ name: String, _ value: JSONValue?) -> Self {
    attribute("aria-" + name, value)
  }

  /// This element with the attribute `aria-<name>` set to the string `value`.
  public func aria(_ name: String, _ value: String) -> Self {
    aria(name, .string(value))
  }

  /// This element with the attribute `aria-<name>` set to the integer `value`.
  public func aria(_ name: String, _ value: Int) -> Self {
    aria(name, .integer(value))
  }

  /// This element with the attribute `aria-<name>` set to the number `value`.
  public func aria(_ name: String, _ value: Double) -> Self {
    aria(name, .number(value))
  }

  /// This element with the attribute `aria-<name>` set to the flag `value`.
  public func aria(_ name: String, _ value: Bool) -> Self {
    aria(name, .bool(value))
  }

  /// This element with the ARIA role `role` in place of its tag's own, or its tag's own
  /// when `role` is `nil`.
  public func ariaRole(_ role: String?) -> Self {
    attribute("role", role.map(JSONValue.string))
  }

  /// This table cell spanning `count` columns.
  public func colspan(_ count: Int) -> Self {
    attribute("colspan", count)
  }

  /// This table cell spanning `count` rows.
  public func rowspan(_ count: Int) -> Self {
    attribute("rowspan", count)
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
