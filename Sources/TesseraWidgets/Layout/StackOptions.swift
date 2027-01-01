import TesseraCore
import TesseraLayout

extension StackOptions {
  /// These options of a stack along `axis`, with a named gap in place of theirs.
  func spaced(_ spacing: Spacing, along axis: Axis) -> Self {
    var copy = self
    copy.gap = spacing.cells(along: axis)
    copy.props["spacing"] = spacing.descriptionValue
    return copy
  }

  /// These options with each child offered the whole extent of the stack across it, at the
  /// start, described as stretched.
  func stretchingChildren() -> Self {
    var copy = self
    copy.alignment = .start
    copy.stretches = true
    copy.props["alignment"] = .name("stretch")
    return copy
  }

  /// These options with the children at the start, described as lined up on the text of
  /// their first lines, which only a host can do.
  func alignedToBaseline() -> Self {
    var copy = self
    copy.alignment = .start
    copy.stretches = false
    copy.props["alignment"] = .name("baseline")
    return copy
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

extension HStack {
  /// Creates a row of views a named space apart.
  ///
  /// - Parameters:
  ///   - alignment: Where a child shorter than the row sits in it, `nil` for its middle.
  ///   - spacing: The space between neighboring children.
  ///   - content: The children, from leading to trailing.
  public init(
    alignment: VerticalAlignment? = nil, spacing: Spacing,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      options: StackOptions(alignment, spacing: nil).spaced(spacing, along: .horizontal),
      content: content())
  }

  /// This row filling the width it is offered, with the width its children leave put where
  /// `justification` says.
  public func justify(_ justification: Justification) -> Self {
    Self(options: options.justified(justification), content: content)
  }

  /// This row told whether children that do not fit its width go on to another line. Half
  /// its spacing parts the lines, as a cell is twice as tall as wide.
  public func wrap(_ wrap: Bool = true) -> Self {
    Self(options: options.wrapping(wrap), content: content)
  }

  /// This row, whose children a host lines up on the text of their first lines. In cells
  /// they start at its top.
  @_spi(Kinds)
  public func alignedToBaseline() -> Self {
    Self(options: options.alignedToBaseline(), content: content)
  }

  /// This row, which offers each child its whole height, however little the child takes:
  /// the `stretch` a host lines children up by.
  @_spi(Kinds)
  public func stretchingChildren() -> Self {
    Self(options: options.stretchingChildren(), content: content)
  }
}

extension VStack {
  /// Creates a column of views a named space apart.
  ///
  /// - Parameters:
  ///   - alignment: Where a child narrower than the column sits in it, `nil` for its leading edge.
  ///   - spacing: The space between neighboring children.
  ///   - content: The children, from top to bottom.
  public init(
    alignment: HorizontalAlignment? = nil, spacing: Spacing,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      options: StackOptions(alignment, spacing: nil).spaced(spacing, along: .vertical),
      content: content())
  }

  /// This column with the height its children leave put where `justification` says. A
  /// column has rows to spare only when it is given a height, as by a `frame`; otherwise it
  /// is as tall as its children and this changes nothing.
  public func justify(_ justification: Justification) -> Self {
    Self(options: options.justified(justification), content: content)
  }

  /// This column, whose children a host lines up on the text of their first lines. In cells
  /// they start at its leading edge.
  @_spi(Kinds)
  public func alignedToBaseline() -> Self {
    Self(options: options.alignedToBaseline(), content: content)
  }

  /// This column, which offers each child its whole width, however little the child takes:
  /// the `stretch` a host lines children up by.
  @_spi(Kinds)
  public func stretchingChildren() -> Self {
    Self(options: options.stretchingChildren(), content: content)
  }
}
