import Tessera
@_spi(Kinds) import TesseraWidgets

// Every named option of the kind layer is spelled on the wire by the name of its Swift
// case, so a conformance is the whole decoder; `TableSortDirection` is the one that is not.
extension AgentStatus: WireCases {}
extension TesseraWidgets.Alignment: WireCases {}
extension AppIcon: WireCases {}
extension AttachmentState: WireCases {}
extension AttachmentVariant: WireCases {}
extension AvatarSize: WireCases {}
extension AvatarVariant: WireCases {}
extension BlockState: WireCases {}
extension BreadcrumbVariant: WireCases {}
extension BuiltinImage: WireCases {}
extension ButtonVariant: WireCases {}
extension ButtonsVariant: WireCases {}
extension CalendarVariant: WireCases {}
extension CalendarWeekStart: WireCases {}
extension CardVariant: WireCases {}
extension CarouselVariant: WireCases {}
extension ChecklistItemStatus: WireCases {}
extension ChecklistMode: WireCases {}
extension ControlSize: WireCases {}
extension DiffMode: WireCases {}
extension EditorVariant: WireCases {}
extension EffortLevel: WireCases {}
extension ElType: WireCases {}
extension ElapsedFormat: WireCases {}
extension EmptyVariant: WireCases {}
extension FieldVariant: WireCases {}
extension Justification: WireCases {}
extension KVLayout: WireCases {}
extension Mark: WireCases {}
extension MenuAlign: WireCases {}
extension MenuVariant: WireCases {}
extension MenubarVariant: WireCases {}
extension MessageReveal: WireCases {}
extension MessageSide: WireCases {}
extension MessageVariant: WireCases {}
extension MeterSize: WireCases {}
extension MeterStyle: WireCases {}
extension NavVariant: WireCases {}
extension OtpState: WireCases {}
extension OtpVariant: WireCases {}
extension OverlayAnchorSide: WireCases {}
extension OverlaySide: WireCases {}
extension OverlayVariant: WireCases {}
extension PagerVariant: WireCases {}
extension PickerFocus: WireCases {}
extension PickerFormat: WireCases {}
extension PickerLayout: WireCases {}
extension PickerNode: WireCases {}
extension PickerPreview: WireCases {}
extension PickerSize: WireCases {}
extension PickerState: WireCases {}
extension PrefsChoiceStyle: WireCases {}
extension QuestionsVariant: WireCases {}
extension RuleVariant: WireCases {}
extension ScrollBar: WireCases {}
extension ScrollStick: WireCases {}
extension ScrollVariant: WireCases {}
extension SegSide: WireCases {}
extension SelectVariant: WireCases {}
extension ShimmerMode: WireCases {}
extension SkeletonShape: WireCases {}
extension SkeletonVariant: WireCases {}
extension SliderFormat: WireCases {}
extension SliderVariant: WireCases {}
extension Spacing: WireCases {}
extension SpanEffect: WireCases {}
extension SpinnerStyle: WireCases {}
extension SplitDir: WireCases {}
extension SplitVariant: WireCases {}
extension StacktraceVariant: WireCases {}
extension SuggestionsVariant: WireCases {}
extension SwitchVariant: WireCases {}
extension TableVariant: WireCases {}
extension TabsVariant: WireCases {}
extension TextCite: WireCases {}
extension TextMeasure: WireCases {}
extension TextWrap: WireCases {}
extension Tone: WireCases {}
extension ToolApproval: WireCases {}
extension ToolConfirm: WireCases {}
extension ToolFrame: WireCases {}
extension ToolTargetKind: WireCases {}
extension TraceVariant: WireCases {}
extension Truncation: WireCases {}
extension WorkStatus: WireCases {}

extension TableSortDirection: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("asc"): self = .ascending
    case .string("desc"): self = .descending
    default: throw .expected("`asc` or `desc`", got: wire)
    }
  }
}
