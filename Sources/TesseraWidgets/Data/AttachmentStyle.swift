import TesseraCore

/// How an ``Attachment`` draws, set with ``TesseraCore/View/attachmentStyle(_:)``.
public struct AttachmentStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// The default, which draws as ``chip`` does.
  public static let automatic = Self(variant: nil)
  /// The type, the name, what is happening and the actions, on a row where they fit.
  public static let chip = Self(variant: .chip)
  /// The name and its buttons in a capsule, for files waiting to be sent.
  public static let pill = Self(variant: .pill)
  /// A picture, or else the type on a page with a folded corner, with the name under it.
  public static let tile = Self(variant: .tile)
  // swiftformat:sort:end

  /// What an attachment in this style is sent as, `nil` for nothing.
  let variant: AttachmentVariant?
}

private enum AttachmentStyleKey: EnvironmentKey {
  static var defaultValue: AttachmentStyle { .automatic }
}

extension EnvironmentValues {
  /// How the attachments here draw.
  package var attachmentStyle: AttachmentStyle {
    get { self[AttachmentStyleKey.self] }
    set { self[AttachmentStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the attachments in this view draw.
  ///
  /// Each attachment takes the style of the nearest `attachmentStyle(_:)` above it;
  /// ``AttachmentStyle/automatic`` is the default. A style is not part of an attachment,
  /// so the modifiers that belong to ``Attachment`` come before it.
  ///
  /// ```swift
  /// HStack(spacing: .sm) { tiles }
  ///   .wrap()
  ///   .attachmentStyle(.tile)
  /// ```
  public func attachmentStyle(_ style: AttachmentStyle) -> some View {
    environment(\.attachmentStyle, style)
  }
}
