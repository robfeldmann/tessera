@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// Where an error happened: what was thrown, then the chain of calls, the deepest one at the
/// top, with the source of the chosen call.
///
/// ```swift
/// Stacktrace(
///   StackError(type: "TypeError", message: "no lamp"), frames: calls, selection: $frame
/// )
/// .onActivate { openEditor(calls[$0]) }
/// ```
///
/// A person chooses a call with the arrows or a click, and folds or unfolds a run of library
/// calls; `c` copies the whole trace. ``onActivate(_:)`` hears a double click and Enter.
/// ``TesseraCore/View/stacktraceStyle(_:)`` sets the look. A trace with no error and no
/// calls draws nothing.
public struct Stacktrace: CopyNotingView, InteractiveKind, KindView, SizeAwareView,
  StyledView
{
  package static var role: String { "stacktrace" }

  package static var cells: KindCells { .drawn }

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
  @_spi(Kinds) public var error: StackError?
  /// The stack, innermost first.
  @_spi(Kinds) public var frames: [StackFrame] = []
  /// The number of the chosen frame, as the program states it.
  @_spi(Kinds) public var selected: Int?
  /// The language the excerpts are highlighted as.
  @_spi(Kinds) public var language: String?
  /// Writes a person's choice to the program's selection; `nil` for a trace made without
  /// one, which keeps the choice itself.
  private var write: ((Int?) -> Void)?
  /// Whether the selection is a constant, so that no other call can be chosen.
  private(set) var isFixed = false
  /// The rows, the choice and the open runs. The graph holds them for the node and writes
  /// them before anything reads the view.
  package var viewState = StacktraceState()

  /// Where the graph last laid the trace out.
  package var laidOut: LaidOutGeometry?

  /// The placed source and the window of the list are brought to the size the trace has.
  package var bodyReadsLaidOutSize: Bool { true }

  private var style = StacktraceStyle.automatic
  /// The words of the environment the view sits in.
  private(set) var wording = Wording()
  private var onActivate: ((Int) -> Void)?
  private var onSelect: ((Int) -> Void)?

  var look: StacktraceStyle.Look { style.look }

  /// The look a trace is sent as, `nil` for the default one.
  package var variant: StacktraceVariant? {
    switch look {
    case .frames: nil
    case .mono: .mono
    case .split: .split
    }
  }

  /// Whether the program hears of a choice, and so may answer it with ``selected``.
  var answersSelection: Bool { onSelect != nil }

  /// Whether the program's selection says which call is chosen.
  var isBound: Bool { write != nil }

  public var body: some View {
    EnvironmentReader { environment in
      if isEmpty {
        return AnyView(EmptyView())
      }
      let rows = StacktraceRows(trace: self, isFocused: environment.isFocused)
      let isDone = viewState.copyConfirmation.isShowing
      // Where the button stands matters only once it has more to say.
      let place = isDone ? placement(in: environment) : nil
      let copy = CopyButton(
        label: environment.wording.stacktrace.copy,
        done: environment.wording.stacktrace.copyDone,
        text: viewState.copyText,
        confirmation: viewState.copyConfirmation.legend(
          environment.wording.stacktrace.copyDone, in: environment.wording),
        room: place?.copyRoom ?? .max,
        laidOut: laidOut,
        after: place?.copyAfter ?? 0)
      if look == .frames {
        // The rows scroll, so a card short of rows offers them what it has.
        let scrolled = rows.layoutValue(key: ScrollsRowsKey.self, value: true)
        return AnyView(
          Card(title(in: environment), content: { scrolled }, end: { copy })
            .inset()
            .cardStyle(.automatic))
      }
      return AnyView(
        StacktraceCopyLayout(trace: self, environment: environment) {
          rows
          copy
        })
    }
  }

  /// Whether there is neither an error nor a call, so that nothing is drawn.
  private var isEmpty: Bool {
    frames.isEmpty && (error?.type ?? "").isEmpty && (error?.message ?? "").isEmpty
  }

  /// A stack trace of `error` and `frames`, innermost first, that keeps the chosen call
  /// itself. The first call that is not a library's starts chosen.
  public init(_ error: StackError? = nil, frames: [StackFrame] = []) {
    self.error = error
    self.frames = frames
  }

  /// A stack trace of `error` and `frames`, innermost first, with the call numbered
  /// `selection` chosen.
  ///
  /// The call a person chooses is written to `selection`. While it holds `nil`, or a number
  /// past the calls, the first call that is not a library's is chosen. A constant binding
  /// leaves the choice as it is.
  public init(
    _ error: StackError? = nil, frames: [StackFrame], selection: Binding<Int?>
  ) {
    self.init(error, frames: frames)
    selected = selection.wrappedValue
    write = { selection.wrappedValue = $0 }
    isFixed = selection.isConstant
  }

  /// The function of `frame`, or what `words` call one with no name.
  static func name(of frame: StackFrame, in words: Wording.Stacktrace) -> String {
    frame.function.flatMap { $0.isEmpty ? nil : $0 } ?? words.anonymous
  }

  /// The file of `frame` with its line and column, as far as it states them.
  static func place(of frame: StackFrame) -> String? {
    guard var place = frame.file, !place.isEmpty else {
      return nil
    }
    if let line = frame.line {
      place += ":\(line)"
      if let column = frame.column {
        place += ":\(column)"
      }
    }
    return place
  }

  /// The layout at the width the trace was last given.
  private func placement(in environment: EnvironmentValues) -> StacktraceLayout? {
    laidOut.map {
      StacktraceLayout(trace: self, width: $0.size.columns, environment: environment)
    }
  }

  /// This trace calling `action` with the number of the frame a person activates, with a
  /// double click or Enter, to open its file at its line.
  public func onActivate(_ action: @escaping (_ frame: Int) -> Void) -> Self {
    setting(\.onActivate, action)
  }

  /// This trace highlighting its excerpts as `language`. Without one, each call's file name
  /// picks the grammar.
  public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This trace calling `action` with the number of the frame a person chooses, for a
  /// program that answers with ``selected``, possibly late: an answer to an earlier choice
  /// does not take back a later one.
  package func onSelect(_ action: @escaping (_ frame: Int) -> Void) -> Self {
    setting(\.onSelect, action)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.stacktraceStyle
    wording = environment.wording
  }

  private func title(in environment: EnvironmentValues) -> Spans {
    Spans([
      TextSpan(
        StacktraceLayout.title(of: error, in: environment),
        style: environment.styleRoles[.error].merging(Style(attributes: .bold)))
    ])
  }

  /// The source of the frame `number` as the block of code it draws as; `nil` without one.
  /// The line that failed is marked, and the grammar is the one named, else the one the
  /// file's name picks.
  func excerpt(of number: Int) -> Code? {
    guard frames.indices.contains(number), let source = frames[number].source,
      !source.lines.isEmpty
    else {
      return nil
    }
    // Each element is one line: the break it may still carry at its end goes, and one in
    // its middle would push the marked line down.
    let lines =
      source.lines.contains { $0.contains(where: \.isNewline) }
      ? source.lines.map { line in
        let trimmed = line.last?.isNewline == true ? line.dropLast() : Substring(line)
        return String(trimmed.map { $0.isNewline ? " " : $0 })
      }
      : source.lines
    var code = Code(lines.joined(separator: "\n")).longLines(.wrap)
      .lineNumbers(from: source.firstLine ?? 1)
    var file = Code("")
    file.language = language
    file.path = frames[number].file
    if let grammar = file.grammar {
      code = code.language(grammar)
    }
    if let line = source.failedLine ?? frames[number].line {
      code = code.marks([CodeMark(line: line, tone: .error)])
    }
    return code
  }
}

// MARK: - State

extension Stacktrace: _StaysUnderPress {
  /// A press on a call may bring its row into sight; one on words moves nothing.
  package var staysUnderPress: Bool {
    viewState.isPressedOnWords
  }
}

extension Stacktrace {
  package var stateDescription: [String: DescriptionValue] {
    var description: [String: DescriptionValue] = [
      "rows": .integer(viewState.rows.count)
    ]
    if let chosen = viewState.chosen {
      description["chosen"] = .integer(chosen)
    }
    if let place = viewState.cursorPlace {
      description["cursor"] = .integer(place)
    }
    return description
  }

  package func reconcile(
    _ state: inout StacktraceState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    state.reconcile(with: self)
    state.isFocused = isFocused
    state.copyConfirmation.expire(at: environment.now, of: state.copyText)
    // Only the chosen call's source shows, so only it is highlighted.
    let source = look == .mono ? nil : state.chosen.flatMap { excerpt(of: $0) }
    state.highlighted.highlight(source ?? Code(""), with: environment.syntaxHighlighter)
    guard let laidOut else {
      return
    }
    var trace = self
    trace.viewState = state
    let (layout, _) = trace.layout(in: laidOut.size, environment: environment)
    state.kept = layout.kept
    state.scroll = ListScroll(offset: layout.first)
  }
}

extension Stacktrace {
  package func noteCopy(_ state: inout StacktraceState, at now: Duration) {
    state.copyConfirmation.note(at: now, of: state.copyText)
  }

  package func tickRequirement(
    state: StacktraceState, in environment: EnvironmentValues
  ) -> TickRequirement {
    state.copyConfirmation.tickRequirement(in: environment)
  }
}

// MARK: - Events

extension Stacktrace {
  package var takesFocus: Bool {
    !viewState.rows.isEmpty
  }

  package var pointerEvents: PointerInterest {
    [.presses, .wheel]
  }

  /// The first press can fold a run, or choose a call whose source wraps to another
  /// height, and a trace that ends its page then stands elsewhere.
  package var keepsClick: Bool { true }

  package var keyBindings: [KeyDeclaration] {
    guard !isEmpty else {
      return []
    }
    var keys: [KeyDeclaration] = []
    func declare(
      _ code: KeyCode, _ name: String, label: String, priority: KeyLegendPriority = 530,
      isListed: Bool, actsOnce: Bool = false
    ) {
      keys += RowKeys.declarations(
        code, label: label, event: DescribedEvent(name: name), priority: priority,
        isListed: isListed
      ).map { declaration in
        var declaration = declaration
        declaration.actsOnce = actsOnce
        return declaration
      }
    }
    if !viewState.rows.isEmpty {
      declare(.up, "up", label: wording.legend.move, priority: 545, isListed: true)
      declare(.down, "down", label: wording.legend.move, priority: 545, isListed: true)
      declare(.home, "home", label: "first", isListed: false)
      declare(.end, "end", label: "last", isListed: false)
      // On a run Enter folds or unfolds it, and on a frame it activates it for the
      // program that hears. A program with no word for that gets no hint for it.
      let foldsRun: String? =
        if case .run(_, _, let isOpen)? = viewState.cursorRow {
          isOpen ? wording.legend.fold : wording.legend.unfold
        } else {
          nil
        }
      let enter = foldsRun ?? (onActivate == nil ? nil : wording.legend.open)
      if let enter {
        declare(
          .enter, "enter", label: enter, priority: 550, isListed: !enter.isEmpty,
          actsOnce: true)
      }
      declare(
        .character(" "), "space", label: foldsRun ?? wording.legend.fold,
        isListed: false, actsOnce: true)
      declare(.left, "left", label: wording.legend.fold, isListed: false)
      declare(.right, "right", label: wording.legend.unfold, isListed: false)
    }
    // The button lists it while it is in sight.
    keys.append(
      KeyDeclaration(
        KeyPattern(.character("c")),
        label: wording.legend.buttonTitle(wording.stacktrace.copy), event: Button.click,
        isListed: isButtonAway,
        confirmation: viewState.copyConfirmation.legend(
          wording.stacktrace.copyDone, in: wording)))
    return keys
  }

  /// Whether the button is out of sight, scrolled away inside the trace or with it.
  private var isButtonAway: Bool {
    guard let laidOut else {
      return false
    }
    guard laidOut.visible.size.rows > 0 else {
      return true
    }
    // A card has the button on its top edge, over the rows that scroll.
    guard look != .frames else {
      return laidOut.visible.origin.row > 0
    }
    // The other looks have no edge, so the layout's rows are the view's.
    let row = layout(in: laidOut.size, environment: laidOut.environment).layout.copyRow
    return row.map { !laidOut.visible.rowRange.contains($0) } ?? true
  }

  /// The cells of the cursor's row, for the scroll views around.
  package var revealRect: Rect? {
    guard let laidOut, let place = viewState.cursorPlace else {
      return nil
    }
    let (layout, origin) = layout(in: laidOut.size, environment: laidOut.environment)
    let rect = layout.reveal(of: place)
    return Rect(
      column: origin.column, row: origin.row + rect.origin.row,
      columns: rect.size.columns, rows: rect.size.rows)
  }

  /// The layout of the trace in a view of `size`, and the cell its rows start at.
  private func layout(
    in size: TerminalSize, environment: EnvironmentValues
  ) -> (layout: StacktraceLayout, origin: TerminalPosition) {
    let edge = look == .frames ? 1 : 0
    return (
      StacktraceLayout(
        trace: self, width: size.columns - 2 * edge, height: size.rows - 2 * edge,
        environment: environment),
      TerminalPosition(column: edge, row: edge)
    )
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let (layout, origin) = layout(in: pointer.size, environment: pointer.environment)
    switch pointer.kind {
    // A trace with all its rows in sight leaves the wheel to the page.
    case .scroll(.up) where layout.overflows:
      return DescribedEvent(name: "scroll", value: .integer(-ListScroll.wheelRows))
    case .scroll(.down) where layout.overflows:
      return DescribedEvent(name: "scroll", value: .integer(ListScroll.wheelRows))
    // A third press or later is not sent, or it would activate again.
    case .press(.left) where pointer.clickCount <= 2:
      break
    default:
      return nil
    }
    let place = layout.place(
      at: TerminalPosition(
        column: pointer.position.column - origin.column,
        row: pointer.position.row - origin.row))
    // A trace that scrolls takes the focus, and so its keys, from a press on any line.
    if place == nil, pointer.clickCount == 1, layout.overflows {
      return DescribedEvent(name: "focus")
    }
    return DescribedEvent(
      name: pointer.clickCount == 2 ? "press2" : "press",
      value: place.map { .integer($0) })
  }

  package func activates(by event: DescribedEvent) -> Bool {
    event.name == "press" && event.value != nil
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    var environment = laidOut?.environment ?? EnvironmentValues()
    environment.charset = charset
    let (layout, origin) = layout(in: size, environment: environment)
    return viewState.rows.enumerated().compactMap { place, row in
      guard layout.shows(place) else {
        return nil
      }
      let rect = layout.rect(of: place)
      let line = Rect(
        column: origin.column, row: origin.row + rect.origin.row,
        columns: rect.size.columns, rows: 1)
      switch row {
      case .frame(let number, _):
        return DescribedPart(
          role: "stackFrame",
          label: Self.name(of: frames[number], in: wording.stacktrace), rect: line,
          props: ["frame": .integer(number), "chosen": .bool(number == viewState.chosen)])
      case .run(let first, let count, let isOpen):
        return DescribedPart(
          role: "stackRun", label: wording.stacktrace.libraryFrames(count), rect: line,
          props: ["frame": .integer(first), "open": .bool(isOpen)])
      }
    }
  }

  /// Takes the keys and presses of a trace, and a `select` or `activate` that names a frame.
  package func receive(
    _ event: DescribedEvent, state: inout StacktraceState, asking host: inout HostRequests
  ) -> EventDisposition {
    let number: Int? =
      switch event.value {
      case .integer(let value)?: value
      case .string(let value)?: Int(value)
      default: nil
      }
    if event.name == "scroll" {
      return scroll(by: number ?? 0, state: &state)
    }
    // A press on the words or the source, and copying, choose no call, so the list stays
    // where the wheel put it.
    let keepsWindow =
      event.name == "focus" || event.name == Button.click.name
      || number == nil && event.name.hasPrefix("press")
    if !keepsWindow {
      state.wheeled = false
    }
    state.isPressedOnWords = false
    let outcome: StacktraceOutcome
    switch event.name {
    case Button.click.name: outcome = state.copy()
    case "activate":
      // A click that comes after the program shortened the trace names no frame.
      guard let number, frames.indices.contains(number), onActivate != nil else {
        return .ignored
      }
      outcome = .handled([.activate(number)])
    case "down": outcome = state.down()
    case "end": outcome = state.end()
    case "enter": outcome = state.enter(activates: onActivate != nil)
    case "focus":
      _ = state.clickCode()
      outcome = .handled()
    case "home": outcome = state.home()
    case "left": outcome = state.left()
    case "press": outcome = number.map { state.click(row: $0) } ?? state.clickCode()
    case "press2": outcome = state.secondPress(row: number)
    case "right": outcome = state.right()
    case "select": outcome = number.map { state.select($0) } ?? .passed
    case "space": outcome = state.space()
    case "up": outcome = state.up()
    default: return .ignored
    }
    for report in outcome.reports {
      switch report {
      case .activate(let frame): onActivate?(frame)
      case .copy(let text): host.copy(text)
      case .select(let frame):
        write?(frame)
        onSelect?(frame)
      }
    }
    // A press on the words chooses nothing, but gives a trace without the focus its keys.
    state.isPressedOnWords =
      (event.name == "focus" || !outcome.isHandled && event.name.hasPrefix("press"))
      && takesFocus
      && !state.isFocused
    return outcome.isHandled || state.isPressedOnWords ? .handled : .ignored
  }

  /// Moves the window of the list `rows` rows. At an end the wheel goes on to the page.
  private func scroll(
    by rows: Int, state: inout StacktraceState
  ) -> EventDisposition {
    guard let laidOut else {
      return .ignored
    }
    var trace = self
    trace.viewState = state
    let (layout, _) = trace.layout(in: laidOut.size, environment: laidOut.environment)
    let scroll = ListScroll(offset: layout.first)
      .scrolled(by: rows, count: layout.listRows, visible: layout.viewport)
    guard scroll.offset != layout.first else {
      return .ignored
    }
    state.scroll = scroll
    state.wheeled = true
    return .handled
  }
}
