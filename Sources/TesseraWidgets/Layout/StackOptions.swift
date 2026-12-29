import TesseraCore
@_spi(Kinds) import TesseraLayout

extension StackOptions {
  /// The options a stack along `axis` takes from the names a host knows. What is `nil` is
  /// not described, so a host draws it its own way.
  init(alignment: ItemAlignment?, spacing: Spacing?, along axis: Axis) {
    let start: FlexAlignment = axis == .horizontal ? .center : .start
    let across: FlexAlignment =
      switch alignment {
      case .center: .center
      case .end: .end
      case .baseline, .start, .stretch: .start
      case nil: start
      }
    var props: [String: DescriptionValue] = [:]
    props["alignment"] = alignment?.descriptionValue
    props["spacing"] = spacing?.descriptionValue
    self.init(
      alignment: across, gap: (spacing ?? .none).cells(along: axis), props: props)
    stretches = alignment == .stretch
  }

  /// These options with the children spread by `justification`.
  func justified(_ justification: Justification?) -> Self {
    var copy = self
    copy.justification = justification?.shared
    copy.props["justify"] = justification?.descriptionValue
    return copy
  }

  /// These options of a row, told whether its children go on to another line. The gap
  /// between lines is half the columns between children, as a cell is twice as tall as wide.
  func wrapping(_ wraps: Bool) -> Self {
    var copy = self
    copy.lineGap = wraps ? gap / 2 : nil
    copy.props["wrap"] = wraps ? .bool(true) : nil
    return copy
  }
}

@_spi(Kinds)
extension HStack {
  /// Creates a row of views that line up by `alignment`, with the surface's own gap.
  @_disfavoredOverload
  public init(alignment: ItemAlignment, @ViewBuilder content: () -> Content) {
    self.init(
      options: StackOptions(alignment: alignment, spacing: nil, along: .horizontal),
      content: content())
  }

  /// Creates a row of views `spacing` apart.
  ///
  /// - Parameters:
  ///   - alignment: How the children line up across the row, `nil` for its middle.
  ///   - spacing: The space between neighboring children, and between wrapped lines.
  ///   - content: The children, from leading to trailing.
  public init(
    alignment: ItemAlignment? = nil, spacing: Spacing, @ViewBuilder content: () -> Content
  ) {
    self.init(
      options: StackOptions(alignment: alignment, spacing: spacing, along: .horizontal),
      content: content())
  }

  /// This row with its children spread along the width it is offered.
  public func justify(_ justification: Justification) -> Self {
    Self(options: options.justified(justification), content: content)
  }

  /// This row told whether children that do not fit its width go on to another line.
  public func wrap(_ wrap: Bool = true) -> Self {
    Self(options: options.wrapping(wrap), content: content)
  }
}

@_spi(Kinds)
extension VStack {
  /// Creates a column of views that line up by `alignment`, with the surface's own gap.
  @_disfavoredOverload
  public init(alignment: ItemAlignment, @ViewBuilder content: () -> Content) {
    self.init(
      options: StackOptions(alignment: alignment, spacing: nil, along: .vertical),
      content: content())
  }

  /// Creates a column of views `spacing` apart.
  ///
  /// - Parameters:
  ///   - alignment: How the children line up across the column, `nil` for its leading edge.
  ///   - spacing: The space between neighboring children.
  ///   - content: The children, from top to bottom.
  public init(
    alignment: ItemAlignment? = nil, spacing: Spacing, @ViewBuilder content: () -> Content
  ) {
    self.init(
      options: StackOptions(alignment: alignment, spacing: spacing, along: .vertical),
      content: content())
  }

  /// This column with its children spread along the height it is offered.
  public func justify(_ justification: Justification) -> Self {
    Self(options: options.justified(justification), content: content)
  }
}
