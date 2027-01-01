import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

private enum _PrimaryLayerKey: LayoutValueKey {
  static let defaultValue = false
}

/// Sizes by its primary children alone, laid out by ``_StackedLayout``, and lays every other
/// child over or under them, aligned in and clipped to the primaries' final bounds.
///
/// Children paint in source order, so the layers come first for a background and last for
/// an overlay.
private struct _LayeredLayout: Equatable, _DecoratingLayout, _FillingLayout {
  /// Where an overlay holds the view; a ``Background`` says which it is itself.
  static var decoratedIndex: Int { 0 }
  static var fitsOneLine: Bool { true }

  let alignment: Alignment
  /// The place of the primary children among the two.
  let primaryIndex: Int

  var _fillingIndex: Int? { primaryIndex }

  func _filledAxes(holding content: _FilledAxes) -> _FilledAxes { content }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    _StackedLayout().sizeThatFits(proposal, subviews: primaries(of: subviews))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let primaries = primaries(of: subviews)
    guard primaries.isEmpty == false else {
      return
    }
    let boundsProposal = proposal.placed(in: bounds.size)
    let final = Rect(
      origin: bounds.origin,
      size: _StackedLayout().sizeThatFits(boundsProposal, subviews: primaries)
    )
    _StackedLayout().placeSubviews(
      in: bounds, proposal: boundsProposal, subviews: primaries)
    for subview in subviews where subview[_PrimaryLayerKey.self] == false {
      let finalProposal = ProposedSize(width: final.size.columns, height: final.size.rows)
      let size = subview.sizeThatFits(finalProposal)
      let horizontal = _alignmentOffset(
        slack: max(final.size.columns - size.columns, 0),
        alignment: alignment.horizontal
      )
      let vertical = _alignmentOffset(
        slack: max(final.size.rows - size.rows, 0),
        alignment: alignment.vertical
      )
      subview.place(
        at: TerminalPosition(
          column: final.origin.column + horizontal,
          row: final.origin.row + vertical
        ),
        proposal: finalProposal,
        clip: final
      )
    }
  }

  private func primaries(of subviews: Subviews) -> Subviews {
    Subviews(subviews.filter { $0[_PrimaryLayerKey.self] })
  }
}

/// A view with a layer drawn beneath it.
///
/// The primary child alone decides the size: one is proposed the whole region, and several,
/// as a `ForEach` gives, stack top to bottom, flush leading, and decide it together. The
/// layer is proposed the primary's final bounds, aligned in them, clipped to them, and
/// painted first, so the primary paints over it and cells the layer leaves unwritten stay
/// as they were.
public struct Background<Primary: View, BackgroundLayer: View>: View {
  private let alignment: Alignment
  private let background: BackgroundLayer
  private let primary: Primary

  public var body: some View {
    let layout = _LayeredLayout(alignment: alignment, primaryIndex: 1)
    return layout {
      background
      primary
        .layoutValue(key: _PrimaryLayerKey.self, value: true)
    }
  }

  /// Creates a view that draws `background` beneath `content`.
  public init(
    alignment: Alignment = .topLeading,
    @ViewBuilder background: () -> BackgroundLayer,
    @ViewBuilder content: () -> Primary
  ) {
    self.alignment = alignment
    self.background = background()
    primary = content()
  }
}

extension Background: _DecoratedView {
  package var _decorated: (any View)? { primary }
}

extension View {
  /// Draws a layer beneath this view, which alone decides the size.
  public func background<BackgroundLayer: View>(
    alignment: Alignment = .topLeading,
    @ViewBuilder background: () -> BackgroundLayer
  ) -> some View {
    Background(alignment: alignment, background: background) {
      self
    }
  }

  /// Fills every cell of this view with `color`, those its padding adds included.
  ///
  /// The fill never changes the view's size, and the text in the view is drawn on it unless
  /// it has a background color of its own. A terminal without color shows no fill.
  public func background(_ color: Color) -> some View {
    filled(with: Style(background: color))
  }

  /// Draws a layer over this view, which alone decides the size.
  ///
  /// The layer is proposed the view's final bounds, aligned in them, and clipped to them;
  /// it paints after the view and leaves unwritten cells as the view drew them. Several
  /// views, as a `ForEach` gives, stack top to bottom, flush leading, and decide the size
  /// together, as under ``background(alignment:background:)``.
  public func overlay<Layer: View>(
    alignment: Alignment = .topLeading,
    @ViewBuilder _ overlay: () -> Layer
  ) -> some View {
    let layout = _LayeredLayout(alignment: alignment, primaryIndex: 0)
    let layer = overlay()
    return layout {
      layoutValue(key: _PrimaryLayerKey.self, value: true)
      layer
    }
  }
}

/// A fill in the colours of a role: what a region behind a view is painted in.
package struct RoleFill: Equatable, Sendable {
  private enum Weight: Equatable, Sendable {
    case faint
    case solid
  }

  private let role: StyleRole
  private let weight: Weight

  /// A tinted fill with the label in the role's colour.
  package static func faint(_ role: StyleRole) -> Self {
    Self(role: role, weight: .faint)
  }

  /// A solid fill with a readable bold label.
  package static func solid(_ role: StyleRole) -> Self {
    Self(role: role, weight: .solid)
  }

  /// The complete style this fill resolves to in `roles`.
  package func style(in roles: StyleRoles) -> Style {
    switch weight {
    case .faint: roles.faint(role)
    case .solid: roles.solid(role)
    }
  }
}

/// Paints a blank cell in one style over every cell of its region.
private struct _RegionFill: Equatable, LeafView {
  typealias Body = Never

  let style: Style

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.fill(
      Cell(style: environment.defaultStyle.merging(style)),
      in: Rect(origin: TerminalPosition(column: 0, row: 0), size: region.bounds.size)
    )
  }
}

extension View {
  /// Fills this view's final region with `fill` before it draws, and has the view's text
  /// inherit the fill's style.
  ///
  /// The fill takes the size of this view and never changes it.
  package func background(_ fill: RoleFill) -> some View {
    EnvironmentReader { environment in
      filled(with: fill.style(in: environment.styleRoles))
    }
  }

  private func filled(with style: Style) -> some View {
    self
      .style(style)
      .background {
        _RegionFill(style: style)
      }
  }
}

extension Background: _SpreadableView {
  package static var _heldType: _HeldType { .type(Primary.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    primary
  }

  package func _spread(over row: some View) -> any View {
    row.background(alignment: alignment) { background }
  }
}
