import TesseraCore
import TesseraLayout

/// Children side by side (`row`).
@_spi(Kinds) public struct Row<Content: View>: KindView, _ArrangingView {
  package static var role: String { "row" }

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
  /// Whether a child that no longer fits on the line begins a new one.
  public var wraps = false

  private let content: Content

  public var body: some View {
    HStack(
      options: StackOptions(alignment: alignment, spacing: spacing, along: .horizontal)
        .justified(justification).wrapping(wraps),
      content: Slot(content))
  }

  /// A row of `content`, lined up across it by `alignment`, the surface's own gap apart.
  public init(alignment: Alignment? = nil, @ViewBuilder content: () -> Content) {
    self.alignment = alignment
    self.content = content()
  }

  /// A row of `content`, lined up across it by `alignment`, `spacing` apart.
  public init(
    alignment: Alignment? = nil,
    spacing: Spacing,
    @ViewBuilder content: () -> Content
  ) {
    self.init(alignment: alignment, content: content)
    self.spacing = spacing
  }

  /// This view with its children spread along it by `justification`.
  public func justify(_ justification: Justification) -> Self {
    setting(\.justification, justification)
  }

  /// This row told whether children that exceed its width carry on to another line.
  public func wrap(_ wrap: Bool = true) -> Self {
    setting(\.wraps, wrap)
  }
}

extension Row: ButtonHosting {
  func _visitHostedChildren(_ visit: (any View) -> Void) {
    visitHosted(content, visit)
  }
}
