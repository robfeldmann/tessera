import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

private enum _PrimaryLayerKey: LayoutValueKey {
  static let defaultValue = false
}

/// Sizes by its primary child alone and lays every other child over or under it, aligned in
/// and clipped to the primary's final bounds.
///
/// Children paint in source order, so the layers come first for a background and last for
/// an overlay.
private struct _LayeredLayout: Equatable, Layout {
  let alignment: Alignment

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.first { $0[_PrimaryLayerKey.self] }?.sizeThatFits(proposal)
      ?? TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let primary = subviews.first(where: { $0[_PrimaryLayerKey.self] }) else {
      return
    }
    let boundsProposal = ProposedSize(
      width: bounds.size.columns,
      height: bounds.size.rows
    )
    let final = Rect(origin: bounds.origin, size: primary.sizeThatFits(boundsProposal))
    for subview in subviews {
      if subview[_PrimaryLayerKey.self] {
        subview.place(at: bounds.origin, proposal: boundsProposal)
        continue
      }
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
}

/// A view with a layer drawn beneath it.
///
/// The primary child alone decides the size; several primary children stack top to bottom,
/// flush leading, and the stack is the primary. The layer is proposed the primary's final
/// bounds, aligned in them, clipped to them, and painted first, so the primary paints over
/// it and cells the layer leaves unwritten stay as they were.
public struct Background<Primary: View, BackgroundLayer: View>: View {
  private let alignment: Alignment
  private let background: BackgroundLayer
  private let primary: Primary

  public var body: some View {
    let layout = _LayeredLayout(alignment: alignment)
    return layout {
      background
      VStack(alignment: .leading, spacing: 0) {
        primary
      }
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

  /// Draws a layer over this view, which alone decides the size.
  ///
  /// The layer is proposed the view's final bounds, aligned in them, and clipped to them;
  /// it paints after the view and leaves unwritten cells as the view drew them. Several
  /// views, as a `ForEach` gives, stack top to bottom, flush leading, and the stack decides
  /// the size, as under ``background(alignment:background:)``.
  public func overlay<Layer: View>(
    alignment: Alignment = .topLeading,
    @ViewBuilder _ overlay: () -> Layer
  ) -> some View {
    let layout = _LayeredLayout(alignment: alignment)
    let layer = overlay()
    return layout {
      VStack(alignment: .leading, spacing: 0) {
        self
      }
      .layoutValue(key: _PrimaryLayerKey.self, value: true)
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

  let fill: RoleFill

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
      Cell(
        style: environment.defaultStyle.merging(fill.style(in: environment.styleRoles))),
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
      self
        .style(fill.style(in: environment.styleRoles))
        .background {
          _RegionFill(fill: fill)
        }
    }
  }
}
