import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Whether a scroll view draws a ``ScrollIndicator`` where its content overflows.
public struct ScrollIndicatorVisibility: Equatable, Hashable, Sendable {
  private enum Storage: Equatable, Hashable, Sendable {
    case automatic
    case hidden
    case visible
  }

  /// The scroll view draws an indicator along each axis its content overflows.
  public static let automatic = Self(storage: .automatic)

  /// The scroll view draws no indicator and keeps its whole frame for its content.
  public static let hidden = Self(storage: .hidden)

  /// The scroll view draws an indicator along each axis its content overflows, and a host
  /// that draws the bar itself keeps it in place.
  @_spi(Kinds) public static let visible = Self(storage: .visible)

  private let storage: Storage
}

private enum ScrollIndicatorVisibilityKey: EnvironmentKey {
  static let defaultValue: ScrollIndicatorVisibility? = nil
}

extension EnvironmentValues {
  /// What the nearest scroll view draws along an axis its content overflows.
  package var scrollIndicatorVisibility: ScrollIndicatorVisibility {
    get { askedScrollIndicatorVisibility ?? .automatic }
    set { askedScrollIndicatorVisibility = newValue }
  }

  /// The visibility a `scrollIndicators(_:)` above asks for; `nil` where none does.
  package var askedScrollIndicatorVisibility: ScrollIndicatorVisibility? {
    get { self[ScrollIndicatorVisibilityKey.self] }
    set { self[ScrollIndicatorVisibilityKey.self] = newValue }
  }
}

extension View {
  /// Sets whether the scroll views in this view draw an indicator where their content
  /// overflows.
  ///
  /// Each scroll view reads the value of the nearest `scrollIndicators(_:)` above it;
  /// ``ScrollIndicatorVisibility/automatic`` is the default.
  public func scrollIndicators(_ visibility: ScrollIndicatorVisibility) -> some View {
    environment(\.scrollIndicatorVisibility, visibility)
  }
}

/// The layout value that marks a scroll view's own indicator among its subviews, and says
/// which axis it lies along.
package enum ScrollMarkAxisKey: LayoutValueKey {
  package static let defaultValue: Axis? = nil
}

/// The indicator a scroll view draws along one axis, read from the port of the view's
/// node as it is when the frame is drawn, since what it shows is only known once the
/// view has laid out.
struct ScrollMark: Equatable, LeafView, _LayoutValueProvider {
  typealias Body = Never

  let axis: Axis
  let port: () -> ScrollPort?

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.axis == rhs.axis
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    ScrollIndicator(axis: axis, contentExtent: 0, viewportExtent: 0, effectiveOffset: 0)
      .sizeThatFits(proposal, state: &state, environment: environment)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    guard let port = port() else {
      return
    }
    let indicator =
      switch axis {
      case .vertical:
        ScrollIndicator(
          axis: .vertical, contentExtent: port.contentSize.rows,
          viewportExtent: port.viewportSize.rows, effectiveOffset: port.offset.row)
      case .horizontal:
        ScrollIndicator(
          axis: .horizontal, contentExtent: port.contentSize.columns,
          viewportExtent: port.viewportSize.columns, effectiveOffset: port.offset.column)
      }
    indicator.render(in: &region, state: &state, environment: environment)
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(ScrollMarkAxisKey.self) ? axis : nil
  }
}
