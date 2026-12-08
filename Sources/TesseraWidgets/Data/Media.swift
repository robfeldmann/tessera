import TesseraCore

/// A file named by its path, shown in the surface's media viewer: raster images, SVG, 3D
/// models, PDF, video and audio (`media`).
///
/// Nothing is sent but the path. Bound its height with the frame's maximum.
@_spi(Kinds) public struct Media: KindView {
  package static var role: String { "media" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("path", \.path),
      KindProp("rev", \.rev),
      KindProp("compare", \.compare),
    ]
  }

  /// The file: absolute, or relative to the pane's working directory.
  public var path: String
  /// The version git stores, instead of the file on disk: a commit-ish, or `:0` for the
  /// index.
  public var rev: String?
  /// An id of the program's own: media of one surface with the same one pan and zoom
  /// together, as a before and after pair does.
  public var compare: String?

  package var descriptionLabel: String? { path }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
  }

  /// The file at `path`, or the version git stores at `rev`, panning and zooming together
  /// with the media of the same `compare`.
  public init(_ path: String, rev: String? = nil, compare: String? = nil) {
    self.path = path
    self.rev = rev
    self.compare = compare
  }
}
