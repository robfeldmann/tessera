import TesseraCore

/// Children stacked top to bottom (`col`).
package struct Col<Content: View>: KindView {
  package static var role: String { "col" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("gap", \.spacing),
      KindProp("align", \.alignment),
      KindProp("justify", \.justification),
      KindProp("wrap", \.wraps),
    ]
  }

  /// The space between the children.
  package var spacing: Spacing?
  /// How the children line up across the main axis.
  package var alignment: Alignment?
  /// How the children spread along the main axis.
  package var justification: Justification?
  /// Whether the children flow onto more lines when they do not fit.
  package var wraps = false

  private let content: Content

  package var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
    }
  }

  /// A column of `content`, lined up across it by `alignment`, the surface's own gap apart.
  package init(alignment: Alignment? = nil, @ViewBuilder content: () -> Content) {
    self.alignment = alignment
    self.content = content()
  }

  /// A column of `content`, lined up across it by `alignment`, `spacing` apart.
  package init(
    alignment: Alignment? = nil,
    spacing: Spacing,
    @ViewBuilder content: () -> Content
  ) {
    self.init(alignment: alignment, content: content)
    self.spacing = spacing
  }

  /// This view with its children spread along it by `justification`.
  package func justify(_ justification: Justification) -> Self {
    setting(\.justification, justification)
  }

  /// This view with its children flowing onto more lines when they do not fit.
  package func wrap(_ wrap: Bool = true) -> Self {
    setting(\.wraps, wrap)
  }
}
