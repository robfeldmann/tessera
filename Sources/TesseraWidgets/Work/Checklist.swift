import TesseraCore

/// A phased todo list (`checklist`): every phase with its items, a pill with the open
/// items in a popover, or a "still open" disclosure. It takes no children.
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
}
