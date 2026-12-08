import TesseraCore

/// Buttons drawn as one control (`buttons`): joined, split, or a toolbar well.
@_spi(Kinds) public struct Buttons<Content: View>: KindView {
  package static var role: String { "buttons" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("controlSize", \.controlSize),
      KindProp("label", \.label),
    ]
  }

  /// How the buttons are drawn together.
  public var variant: ButtonsVariant?
  /// The size of every button, winning over their own.
  public var controlSize: ControlSize?
  /// The group's accessible name.
  public var label: String?

  private let content: Content

  package var descriptionLabel: String? { label }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// The buttons `content` as one control named `label`.
  public init(label: String? = nil, @ViewBuilder content: () -> Content) {
    self.label = label
    self.content = content()
  }

  /// These buttons drawn as `variant`.
  public func variant(_ variant: ButtonsVariant) -> Self {
    setting(\.variant, variant)
  }

  /// These buttons all at `size`, winning over their own.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }
}
