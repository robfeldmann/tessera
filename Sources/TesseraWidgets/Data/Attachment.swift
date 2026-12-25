import TesseraCore

/// A file attached to a message or a composer: its name, its type, its size and its upload
/// state (`attachment`).
///
/// A click opens the address the common modifier names, else its path. The × of a
/// removable attachment, the retry an error adds and each of its actions run an act.
@_spi(Kinds) public struct Attachment: KindView {
  package static var role: String { "attachment" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("name", \.name),
      KindProp("variant", \.variant),
      KindProp("fileExtension", \.fileExtension),
      KindProp("mime", \.mime),
      KindProp("size", \.size),
      KindProp("meta", \.meta),
      KindProp("blob", \.blob),
      KindProp("path", \.path),
      KindProp("state", \.state),
      KindProp("progress", \.progress),
      KindProp("error", \.error),
      KindProp("removable", \.isRemovable),
      KindProp("actions", \.actions),
    ]
  }

  /// The file's name, also its tooltip and accessible name.
  public var name: String
  /// How the attachment draws.
  public var variant: AttachmentVariant?
  /// The extension it shows and uses for its file family; by default the name's, else the
  /// MIME type's.
  public var fileExtension: String?
  /// The file's media type, used to classify it if its extension does not tell what it is.
  public var mime: String?
  /// The size in bytes.
  public var size: Int?
  /// The meta line at rest, in place of the extension and size.
  public var meta: String?
  /// The blob id of the thumbnail of an image file.
  public var blob: String?
  /// The file a click opens when there is no address.
  public var path: String?
  /// How the upload stands.
  public var state: AttachmentState?
  /// The progress while busy, from 0 to 1.
  public var progress: Double?
  /// What went wrong. In the error state it replaces the meta line and is added to the
  /// tooltip.
  public var error: String?
  /// Whether it has a × that runs the `remove` act.
  public var isRemovable = false
  /// The icon buttons before the ×, in order.
  public var actions: [IconAct] = []

  private var onAction: ((Act) -> Void)?

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
  }

  /// The file `name`, `size` bytes long, of the MIME type `mime`.
  public init(_ name: String, size: Int? = nil, mime: String? = nil) {
    self.name = name
    self.size = size
    self.mime = mime
  }

  /// This attachment's look.
  public func variant(_ variant: AttachmentVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This attachment with `ext` as the extension it shows and uses for its file family; a
  /// leading dot is dropped.
  public func fileExtension(_ ext: String?) -> Self {
    setting(\.fileExtension, ext)
  }

  /// This attachment with `meta` as its meta line at rest.
  public func meta(_ meta: String?) -> Self {
    setting(\.meta, meta)
  }

  /// This attachment with the image blob id `blob` as its thumbnail.
  public func blob(_ blob: String?) -> Self {
    setting(\.blob, blob)
  }

  /// This attachment with the file `path` a click opens when it has no address.
  public func path(_ path: String?) -> Self {
    setting(\.path, path)
  }

  /// This attachment as `state`. While busy its name shimmers and a progress line shows; a
  /// failed one gets a red border.
  public func state(_ state: AttachmentState) -> Self {
    setting(\.state, state)
  }

  /// This attachment `progress` of the way through, for the busy states; values outside 0
  /// to 1 are clamped. With `nil` the progress line keeps moving, to show work whose end is
  /// not known.
  public func progress(_ progress: Double?) -> Self {
    setting(\.progress, progress)
  }

  /// This attachment with `message` to report a failure: shown as the meta line, and
  /// appended to the tooltip, while the state is the error one.
  public func error(_ message: String?) -> Self {
    setting(\.error, message)
  }

  /// This attachment with a × that runs the `remove` act when `removable` is true.
  public func removable(_ removable: Bool = true) -> Self {
    setting(\.isRemovable, removable)
  }

  /// This attachment with the icon buttons `actions` before its ×, in order.
  public func actions(_ actions: [IconAct]) -> Self {
    setting(\.actions, actions)
  }

  /// This attachment calling `action` with the act a reader runs: `remove` for the × of a
  /// removable one, `retry` for the Retry of a failed one, or that of one of its actions.
  public func onAction(_ action: @escaping (_ act: Act) -> Void) -> Self {
    setting(\.onAction, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard let onAction else {
      return .ignored
    }
    var acts = actions.map(\.act)
    if isRemovable {
      acts.append("remove")
    }
    if state == .error {
      acts.append("retry")
    }
    guard let act = event.act(among: acts) else {
      return .ignored
    }
    onAction(act)
    return .handled
  }
}
