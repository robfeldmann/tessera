import TesseraCore

/// A picture, sent as a blob or built in, with its content drawn over it (`image`).
///
/// A click zooms a drawn picture into the surface's viewer. Bound its height with the
/// frame's maximum, and name its tooltip and the address the viewer offers to open with
/// the common modifiers.
@_spi(Kinds) public struct Image<Content: View>: KindView {
  package static var role: String { "image" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("blob", \.blob),
      KindProp("builtin", \.builtin),
      KindProp("alt", \.alt),
      KindProp("width", \.width),
      KindProp("height", \.height),
      KindProp("path", \.path),
    ]
  }

  /// The blob id of the picture: the SHA-256 the surface's blob reply returns.
  public var blob: String?
  /// The picture the surface ships, drawn instead of a blob.
  public var builtin: BuiltinImage?
  /// What the picture shows, in words: read aloud, standing in while there is no image to
  /// show, and used to title the viewer.
  public var alt: String?
  /// The picture's natural width in pixels, where the decoded one is wrong or unknown.
  public var width: Int?
  /// The picture's natural height in pixels, where the decoded one is wrong or unknown.
  public var height: Int?
  /// The file the zoom viewer may offer to open.
  public var path: String?

  private let content: Content

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
    // A carousel draws no ring round a picture that is its slide.
    .layoutValue(key: CarouselSlideEdgeKey.self, value: .picture)
  }

  /// The picture the blob id `blob` names, with `alt` as its accessible name, and
  /// `content` drawn over it.
  public init(blob: String, alt: String? = nil, @ViewBuilder content: () -> Content) {
    self.blob = blob
    self.alt = alt
    self.content = content()
  }

  /// The picture the surface ships, `builtin`, with `alt` as its accessible name, and
  /// `content` drawn over it.
  public init(
    builtin: BuiltinImage, alt: String? = nil, @ViewBuilder content: () -> Content
  ) {
    self.builtin = builtin
    self.alt = alt
    self.content = content()
  }

  /// This image with its natural size in pixels, where the decoded size is wrong or
  /// unknown.
  public func naturalSize(width: Int? = nil, height: Int? = nil) -> Self {
    setting(\.width, width).setting(\.height, height)
  }

  /// This image with the file `path` the zoom viewer may offer to open.
  public func path(_ path: String?) -> Self {
    setting(\.path, path)
  }
}

extension Image where Content == EmptyView {
  /// The picture the blob id `blob` names, with `alt` as its accessible name.
  public init(blob: String, alt: String? = nil) {
    self.init(blob: blob, alt: alt) {}
  }

  /// The picture the surface ships, `builtin`, with `alt` as its accessible name.
  public init(builtin: BuiltinImage, alt: String? = nil) {
    self.init(builtin: builtin, alt: alt) {}
  }
}
