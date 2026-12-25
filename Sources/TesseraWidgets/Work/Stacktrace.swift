import TesseraCore

/// Where an error happened (`stacktrace`): what was thrown, then the chain of calls, the
/// deepest one at the top. The looks are a framed report, a list next to the source of the
/// chosen call, and bare fixed-width text. It has no children.
@_spi(Kinds) public struct Stacktrace: KindView {
  package static var role: String { "stacktrace" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("error", \.error),
      KindProp("frames", \.frames),
      KindProp("selected", \.selected),
      KindProp("language", \.language),
      KindProp("variant", \.variant),
    ]
  }

  /// The error the head shows.
  public var error: StackError?
  /// The stack, innermost first.
  public var frames: [StackFrame] = []
  /// The index of the selected frame.
  public var selected: Int?
  /// The language the excerpts are highlighted as.
  public var language: String?
  /// The trace's look.
  public var variant: StacktraceVariant?

  private var onActivate: ((Int) -> Void)?
  private var onSelect: ((Int) -> Void)?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A stack trace in `variant` of `error` and `frames`, with the frame `selected` lit and
  /// excerpts highlighted as `language`.
  public init(
    variant: StacktraceVariant? = nil,
    error: StackError? = nil,
    frames: [StackFrame] = [],
    selected: Int? = nil,
    language: String? = nil
  ) {
    self.variant = variant
    self.error = error
    self.frames = frames
    self.selected = selected
    self.language = language
  }

  /// This trace calling `action` with the number of the frame a reader activates, as with a
  /// double click, to open its file at its line.
  public func onActivate(_ action: @escaping (_ frame: Int) -> Void) -> Self {
    setting(\.onActivate, action)
  }

  /// This trace calling `action` with the number of the frame a reader selects.
  public func onSelect(_ action: @escaping (_ frame: Int) -> Void) -> Self {
    setting(\.onSelect, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    let handler =
      switch event.name {
      case "activate": onActivate
      case "select": onSelect
      default: ((Int) -> Void)?.none
      }
    let frame: Int? =
      switch event.value {
      case .integer(let number)?: number
      case .string(let number)?: Int(number)
      default: nil
      }
    // A click that comes after the program shortened the trace names no frame.
    guard let handler, let frame, frames.indices.contains(frame) else {
      return .ignored
    }
    handler(frame)
    return .handled
  }
}
