@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// Raw console output, escape codes and all, rendered the way a terminal renders it
/// (`ansi`). Color, text attributes and links apply, `\r` and backspace rewrite what came
/// before, and lines wrap again when the block changes width.
///
/// The string is handed to the surface unchanged.
@_spi(Kinds) public struct ANSIText: InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "ansi" }

  package static var cells: KindCells { .drawn }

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
  package var viewState = ANSITextState()
  /// The words of the environment the view sits in.
  var wording = Wording()
  package var laidOut: LaidOutGeometry?

  public var body: some View {
    EnvironmentReader { environment in
      ANSITextLeaf(
        drawing: ANSITextDrawing(
          state: viewState, isFocused: environment.isFocused,
          hovered: environment.hoveredPart.flatMap(ANSITextPart.init)))
    }
  }

  /// Output of `text`, with its escape sequences.
  public init(_ text: String) {
    self.text = text
  }

  /// This output wrapped at `columns` at the most, when the block is wider. Less than one
  /// column sets no limit.
  public func cols(_ columns: Int) -> Self {
    setting(\.cols, columns)
  }

  /// This output cut down to `lines` lines, with a row that counts the others and shows
  /// them when pressed, or by Enter or Space while the output has focus and the row is in
  /// view. The lines kept are the first ones, or the newest when ``follow(_:)`` is on.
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

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

extension ANSIText {
  private static let press = "press"
  private static let scroll = "scroll"

  package var takesFocus: Bool {
    viewState.overflows || viewState.hasLaidOutPreview
  }

  package var pointerEvents: PointerInterest {
    var events: PointerInterest = []
    // A press acts on the preview's row and the pill, and gives a view that scrolls the
    // focus wherever it lands.
    if viewState.previewHidden > 0 || viewState.overflows {
      events = [.hover, .presses]
    }
    if viewState.overflows {
      events.insert(.wheel)
    }
    return events
  }

  package var bodyReadsLaidOutSize: Bool {
    true
  }

  /// The row of a preview, for the scroll views around an output at its full height.
  ///
  /// An open preview that keeps its first lines has its row at the end. It names instead
  /// the line its row stood on and the one above, so that opening leaves the reader at the
  /// first line it adds, and output that arrives moves nothing. Folding changes what is
  /// named, which brings the row into sight.
  package var revealRect: Rect? {
    guard let laidOut, let limit = viewState.previewLines, viewState.previewHidden > 0,
      let plan = plan(), !plan.overflows
    else {
      return nil
    }
    let rows: Range<Int>
    if viewState.isOpen, !viewState.follows {
      let seam = plan.start(of: limit)
      rows = max(seam - 1, 0)..<seam + 1
    } else if let row = plan.previewRow {
      rows = row..<row + 1
    } else {
      return nil
    }
    return Rect(
      column: 0, row: rows.lowerBound, columns: laidOut.size.columns, rows: rows.count)
  }

  package var keyBindings: [KeyDeclaration] {
    guard takesFocus else {
      return []
    }
    let plan = plan()
    var declarations: [KeyDeclaration] = []
    // A row that a scroll view around the output has out of sight takes no key.
    if let row = plan?.previewRow, laidOut?.visible.rowRange.contains(row) == true {
      let label = viewState.isOpen ? wording.legend.hide : wording.legend.show
      let event = previewEvent()
      declarations = [
        KeyDeclaration(KeyPattern(.enter), label: label, event: event, priority: 520),
        KeyDeclaration(
          KeyPattern(.character(" ")), label: label, event: event, priority: 520,
          isListed: false),
      ]
    }
    guard viewState.overflows else {
      return declarations
    }
    // The legend names a page key that moves from here, and End while the pill shows.
    let isAway = viewState.follows && !viewState.isFollowing
    let movesDown = plan.map { $0.offset < $0.maximumOffset } ?? true
    let paging: ANSITextMove = movesDown || isAway ? .pageDown : .pageUp
    let keys: [(KeyCode, ANSITextMove)] = [
      (.up, .up), (.down, .down), (.pageUp, .pageUp), (.pageDown, .pageDown),
      (.home, .home), (.end, .end),
    ]
    return declarations
      + keys.flatMap { code, move in
        let isNewest = move == .end && isAway
        return RowKeys.declarations(
          code, label: isNewest ? wording.legend.newest : wording.legend.scroll,
          event: Self.event(move), priority: isNewest ? 510 : .standard,
          isListed: isNewest || move == paging)
      }
  }

  package var stateDescription: [String: DescriptionValue] {
    var description: [String: DescriptionValue] = [:]
    if viewState.previewLines != nil {
      description["open"] = .bool(viewState.isOpen)
    }
    if let plan = plan(), plan.overflows {
      description["content"] = .integer(plan.content)
      description["following"] = .bool(viewState.isFollowing)
      description["scroll"] = .integer(plan.offset)
      description["viewport"] = .integer(plan.viewport)
    }
    return description
  }

  private static func event(_ move: ANSITextMove) -> DescribedEvent {
    DescribedEvent(name: scroll, value: .string(move.rawValue))
  }

  /// Asks for the preview to be opened, or folded again.
  private func previewEvent() -> DescribedEvent {
    DescribedEvent(name: "preview", value: .record(["open": .bool(!viewState.isOpen)]))
  }

  package func reconcile(_ state: inout ANSITextState, isFocused: Bool) {
    state.reconcile(with: self, geometry: laidOut)
  }

  package func receive(_ event: DescribedEvent, state: inout ANSITextState)
    -> EventDisposition
  {
    switch (event.name, event.value) {
    case (Self.press, _):
      return .handled
    case ("preview", .record(let fields)?):
      guard state.previewLines != nil, case .bool(let isOpen)? = fields["open"] else {
        return .ignored
      }
      if state.setOpen(isOpen, in: laidOut) {
        _ = receive(event)
      }
      return .handled
    case (Self.scroll, .string(let name)?):
      guard let geometry = laidOut, let move = ANSITextMove(rawValue: name) else {
        return .ignored
      }
      let plan = state.plan(in: geometry)
      // A key that moves no row is left to the view around this one.
      return state.scroll(move, in: plan) ? .handled : .ignored
    default:
      return .ignored
    }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      let part = part(at: pointer)
      if part == .more {
        return previewEvent()
      }
      guard part != nil || viewState.overflows else {
        return nil
      }
      return DescribedEvent(name: Self.press, value: .integer(part?.rawValue ?? -1))
    case .release(.left), .release(nil):
      // The pill is let go of where it was pressed.
      guard pointer.isOnPressedView, part(at: pointer) == .pill,
        pointer.pressEvent?.value == .integer(ANSITextPart.pill.rawValue)
      else {
        return nil
      }
      return Self.event(.end)
    case .scroll(.up):
      return Self.event(.up)
    case .scroll(.down):
      return Self.event(.down)
    default:
      return nil
    }
  }

  package func hoverPart(at pointer: PointerEvent) -> Int? {
    part(at: pointer)?.rawValue
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let environment = laidOut?.environment ?? EnvironmentValues(charset: charset)
    var rows = viewState.rows
    let plan = ANSITextPlan(
      viewState, width: size.columns, height: size.rows,
      marks: environment.scrollIndicatorVisibility == .automatic, rows: &rows)
    let width = size.columns - (plan.marked ? 1 : 0)
    var parts: [DescribedPart] = []
    if let row = plan.previewRow {
      parts.append(
        DescribedPart(
          role: "codePreview", label: viewState.previewWords(in: wording),
          rect: Rect(column: 0, row: row, columns: width, rows: 1),
          props: ["open": .bool(viewState.isOpen)]))
    }
    let drawing = ANSITextDrawing(state: viewState, isFocused: false, hovered: nil)
    if let tag = drawing.pill(plan: plan, width: width, wording: wording) {
      parts.append(
        DescribedPart(
          role: "button", label: tag.label,
          rect: Rect(
            column: width - tag.columns, row: plan.viewport - 1, columns: tag.columns,
            rows: 1),
          props: ["new": .integer(viewState.newLines)]))
    }
    return parts
  }

  /// The plan of the view as it was last laid out.
  private func plan() -> ANSITextPlan? {
    guard let geometry = laidOut else {
      return nil
    }
    var state = viewState
    return state.plan(in: geometry)
  }

  private func part(at pointer: PointerEvent) -> ANSITextPart? {
    var rows = viewState.rows
    let plan = ANSITextPlan(
      viewState, width: pointer.size.columns, height: pointer.size.rows,
      marks: pointer.environment.scrollIndicatorVisibility == .automatic, rows: &rows)
    return ANSITextDrawing(state: viewState, isFocused: false, hovered: nil).part(
      at: pointer.position, plan: plan, size: pointer.size, in: pointer.environment)
  }
}

extension ANSIText: _CopyableTextView {
  /// The lines as they show, unwrapped: without the escape codes, and without what was
  /// written over.
  package var copyableText: String {
    var output = viewState.lines.output
    _ = output.update(to: text)
    return output.lines.map { $0.map(\.content).joined() }.joined(separator: "\n")
  }

  /// Read from the lines the view holds. One that holds none yet answers for its text,
  /// escape codes and all, rather than read it here.
  package var hasCopyableText: Bool {
    let output = viewState.lines.output
    guard !output.text.isEmpty else {
      return !text.isEmpty
    }
    return output.lines.count > 1 || !(output.lines.first?.isEmpty ?? true)
  }
}
