import Tessera
@_spi(Kinds) import TesseraWidgets

// Every named option of the kind layer is spelled on the wire by the name of its Swift
// case, so a conformance is the whole decoder; the ones that are not are written out below.
extension AttachmentState: WireCases {}
extension AvatarSize: WireCases {}
extension BuiltinImage: WireCases {}
extension CalendarWeekStart: WireCases {}
extension ChecklistItemStatus: WireCases {}
extension ChecklistMode: WireCases {}
extension ControlSize: WireCases {}
extension DiffMode: WireCases {}
extension ElapsedFormat: WireCases {}
extension Justification: WireCases {}
extension Mark: WireCases {}
extension MenuAlign: WireCases {}
extension MessageReveal: WireCases {}
extension MessageSide: WireCases {}
extension MeterSize: WireCases {}
extension OneTimeCodeFieldState: WireCases {}
extension OverlayAnchorSide: WireCases {}
extension OverlaySide: WireCases {}
extension SearchPanelFocus: WireCases {}
extension SearchPanelFormat: WireCases {}
extension SearchPanelLayout: WireCases {}
extension SearchPanelNode: WireCases {}
extension SearchPanelPreview: WireCases {}
extension SearchPanelSize: WireCases {}
extension RuleKind: WireCases {}
extension SegSide: WireCases {}
extension SkeletonShape: WireCases {}
extension SliderFormat: WireCases {}
extension Spacing: WireCases {}
extension SpanEffect: WireCases {}
extension TextCite: WireCases {}
extension TextMeasure: WireCases {}
extension Tone: WireCases {}

extension SearchPanelState: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("error"): self = .failed
    case .string("loading"): self = .loading
    case .string("ready"): self = .ready
    default: throw .expected("`error`, `loading` or `ready`", got: wire)
    }
  }
}

extension TextWrap: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("char"): self = .character
    case .string("none"): self = .none
    case .string("word"): self = .word
    default: throw .expected("`char`, `none` or `word`", got: wire)
    }
  }
}

extension TruncationMode: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("start"): self = .head
    case .string("middle"): self = .middle
    case .string("end"): self = .tail
    default: throw .expected("`start`, `middle` or `end`", got: wire)
    }
  }
}

extension WorkStatus: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("ask"): self = .ask
    case .string("cancelled"): self = .cancelled
    case .string("done"): self = .done
    case .string("error"): self = .failed
    case .string("pending"): self = .pending
    case .string("running"): self = .running
    default:
      throw .expected(
        "`ask`, `cancelled`, `done`, `error`, `pending` or `running`", got: wire)
    }
  }
}

extension HorizontalAlignment: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("start"): self = .leading
    case .string("center"): self = .center
    case .string("end"): self = .trailing
    default: throw .expected("`start`, `center` or `end`", got: wire)
    }
  }
}

extension Axis: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("row"): self = .horizontal
    case .string("col"): self = .vertical
    default: throw .expected("`row` or `col`", got: wire)
    }
  }
}

extension TableSortDirection: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("asc"): self = .ascending
    case .string("desc"): self = .descending
    default: throw .expected("`asc` or `desc`", got: wire)
    }
  }
}
