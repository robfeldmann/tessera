import TesseraCore

/// Raw console output, escape codes and all, rendered the way a terminal renders it
/// (`ansi`). Color, text attributes and links apply, `\r` and backspace rewrite what came
/// before, and lines wrap again when the block changes width.
///
/// The string is handed to the surface unchanged.
@_spi(Kinds) public struct Ansi: KindView {
  package static var role: String { "ansi" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("cols", \.cols),
      KindProp("preview", \.preview),
      KindProp("follow", \.follows),
    ]
  }

  /// The output, with its escape sequences.
  public var text: String
  /// The most columns a line takes before it wraps.
  public var cols: Int?
  /// The lines shown before the rest is folded behind a button.
  public var preview: TextPreview?
  /// Whether the output keeps its tail in view.
  public var follows = false

  private var onPreview: ((Bool) -> Void)?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// Output of `text`, with its escape sequences.
  public init(_ text: String) {
    self.text = text
  }

  /// This output wrapped at `columns` at the most, when the block is wider.
  public func cols(_ columns: Int) -> Self {
    setting(\.cols, columns)
  }

  /// This output cut down to `lines` lines, faded where it stops and with a button to see
  /// all of it. The lines kept are the first ones, or the newest when ``follow(_:)`` is on.
  /// With `open` true the rest shows; a change of it is followed at any time.
  public func preview(
    lines: Int,
    open: Bool? = nil  // swiftlint:disable:this discouraged_optional_boolean
  ) -> Self {
    setting(\.preview, TextPreview(lines: lines, open: open))
  }

  /// This output calling `action` with whether the lines past its preview show, when a
  /// reader presses the row that shows or folds them.
  public func onPreview(_ action: @escaping (_ isOpen: Bool) -> Void) -> Self {
    setting(\.onPreview, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard preview.map({ $0.lines > 0 }) == true, let onPreview, event.name == "preview",
      case .record(let fields)? = event.value, case .bool(let isOpen)? = fields["open"]
    else {
      return .ignored
    }
    onPreview(isOpen)
    return .handled
  }

  /// This output following what is newest, or not. When its height is limited, it stays at
  /// the end as text arrives, unless the user scrolls elsewhere.
  public func follow(_ follow: Bool = true) -> Self {
    setting(\.follows, follow)
  }
}
