import TesseraCore

/// How a ``Skeleton`` draws, set with ``TesseraCore/View/skeletonStyle(_:)``.
@_spi(Kinds) public struct SkeletonStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case pulse
    case shimmer
    case wire
  }

  // swiftformat:sort:begin
  /// Blocks with a band of light passing over them.
  public static let automatic = Self(look: .automatic)
  /// Blocks that turn a step brighter every other second.
  public static let pulse = Self(look: .pulse)
  /// Blocks with a band of light passing over them.
  public static let shimmer = Self(look: .shimmer)
  /// Dashes where the blocks would be, which never move.
  public static let wire = Self(look: .wire)
  // swiftformat:sort:end

  let look: Look
}

private enum SkeletonStyleKey: EnvironmentKey {
  static var defaultValue: SkeletonStyle { .automatic }
}

extension EnvironmentValues {
  /// How the skeletons here draw.
  package var skeletonStyle: SkeletonStyle {
    get { self[SkeletonStyleKey.self] }
    set { self[SkeletonStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the skeletons in this view draw: one ``Skeleton``, or every one of a page
  /// that is loading.
  ///
  /// Each skeleton takes the style of the nearest `skeletonStyle(_:)` above it;
  /// ``SkeletonStyle/automatic`` is the default. A style is not part of a skeleton, so the
  /// modifiers that belong to ``Skeleton`` come before it.
  ///
  /// ```swift
  /// VStack {
  ///   Skeleton(.rows).rows(6)
  ///   Skeleton(.card)
  /// }
  /// .skeletonStyle(.pulse)
  /// ```
  @_spi(Kinds)
  public func skeletonStyle(_ style: SkeletonStyle) -> some View {
    environment(\.skeletonStyle, style)
  }
}
