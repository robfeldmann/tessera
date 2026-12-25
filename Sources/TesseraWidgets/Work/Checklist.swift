import TesseraCore

/// Progress through a to-do list grouped into phases (`checklist`). It can show everything,
/// or shrink to a small label that pops up what remains, or to a foldable "still open"
/// group. It takes no children.
@_spi(Kinds) public struct Checklist: KindView {
  package static var role: String { "checklist" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("phases", \.phases),
      KindProp("mode", \.mode),
      KindProp("note", \.note),
    ]
  }

  /// The phases, in order.
  public var phases: [ChecklistPhase] = []
  /// How the checklist presents itself.
  public var mode: ChecklistMode?
  /// Text after the count of a reminder.
  public var note: Spans?

  private var onActivate: ((String) -> Void)?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A checklist of `phases` in `mode`.
  public init(mode: ChecklistMode? = nil, phases: [ChecklistPhase] = []) {
    self.mode = mode
    self.phases = phases
  }

  /// This checklist with `note` after the count of a reminder.
  public func note(_ note: some SpansConvertible) -> Self {
    setting(\.note, note.spans)
  }

  /// This checklist calling `action` when a reader opens or closes the popover of the
  /// ``ChecklistMode/hud`` capsule, with the item `hud`. Folding a phase reports nothing.
  public func onActivate(_ action: @escaping (_ item: String) -> Void) -> Self {
    setting(\.onActivate, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    // Only the capsule activates, and `hud` is its one item.
    guard let onActivate, mode == .hud, event.name == "activate",
      event.value == .string("hud")
    else {
      return .ignored
    }
    onActivate("hud")
    return .handled
  }
}
