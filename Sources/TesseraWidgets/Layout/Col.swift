import TesseraCore
import TesseraLayout

/// Children stacked top to bottom (`col`).
@_spi(Kinds) public struct Col<Content: View>: KindView, _ArrangingView {
  package static var role: String { "col" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("spacing", \.spacing),
      KindProp("alignment", \.alignment),
      KindProp("justify", \.justification),
      KindProp("wrap", \.wraps),
    ]
  }

  /// The space between the children.
  public var spacing: Spacing?
  /// How the children line up across the main axis.
  public var alignment: Alignment?
  /// How the children spread along the main axis.
  public var justification: Justification?
  /// The `wrap` property. A column lays out the same either way: only a ``Row`` continues
  /// onto further lines.
  public var wraps = false

  private let content: Content

  public var body: some View {
    let options = StackOptions(alignment: alignment, spacing: spacing, along: .vertical)
      .justified(justification)
    return VStack(options: options, content: Slot(FieldRows(content, gap: options.gap)))
  }

  /// A column of `content`, lined up across it by `alignment`, the surface's own gap apart.
  public init(alignment: Alignment? = nil, @ViewBuilder content: () -> Content) {
    self.alignment = alignment
    self.content = content()
  }

  /// A column of `content`, lined up across it by `alignment`, `spacing` apart.
  public init(
    alignment: Alignment? = nil,
    spacing: Spacing,
    @ViewBuilder content: () -> Content
  ) {
    self.init(alignment: alignment, content: content)
    self.spacing = spacing
  }

  /// This view with its children spread along it by `justification`. A column takes its
  /// content's height, so they spread once something gives it a height: its own least
  /// height, its `grow` inside a column, or a row that stretches it.
  public func justify(_ justification: Justification) -> Self {
    setting(\.justification, justification)
  }

  /// This column with `wrap` set, which changes nothing in how it lays out: only a ``Row``
  /// continues onto further lines.
  public func wrap(_ wrap: Bool = true) -> Self {
    setting(\.wraps, wrap)
  }
}

extension Col: ButtonHosting {
  func _visitHostedChildren(_ visit: (any View) -> Void) {
    visitHosted(content, visit)
  }
}
