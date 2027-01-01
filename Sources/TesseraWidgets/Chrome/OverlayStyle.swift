import TesseraCore

/// How an ``Overlay`` docked to a side sits against its edge, set with
/// ``TesseraCore/View/overlayStyle(_:)``. An overlay that is not docked looks the same in
/// each.
@_spi(Kinds) public struct OverlayStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case edge
    case inset
  }

  // swiftformat:sort:begin
  /// Flush with the edge.
  public static let automatic = Self(look: .automatic)

  /// The look of ``automatic``, sent to a described surface by name.
  public static let edge = Self(look: .edge)

  /// Floating off the edge with rounded corners.
  public static let inset = Self(look: .inset)
  // swiftformat:sort:end

  let look: Look
}

private enum OverlayStyleKey: EnvironmentKey {
  static var defaultValue: OverlayStyle { .automatic }
}

extension EnvironmentValues {
  /// How the overlays here draw.
  package var overlayStyle: OverlayStyle {
    get { self[OverlayStyleKey.self] }
    set { self[OverlayStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the overlays in this view draw: one overlay, or all those of a screen.
  ///
  /// Each overlay takes the style of the nearest `overlayStyle(_:)` above it;
  /// ``OverlayStyle/automatic`` is the default. A style on an overlay reaches the overlays
  /// its own views open too. A style is not part of an overlay, so the modifiers that
  /// belong to ``Overlay`` come before it.
  ///
  /// ```swift
  /// Overlay("Logs", side: .trailing) { LogLines() }
  ///   .onDismiss { isShowingLogs = false }
  ///   .overlayStyle(.inset)
  /// ```
  @_spi(Kinds)
  public func overlayStyle(_ style: OverlayStyle) -> some View {
    environment(\.overlayStyle, style)
  }
}
