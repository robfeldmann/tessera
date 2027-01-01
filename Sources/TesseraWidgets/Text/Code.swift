@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// Source code, in the colors of a highlighter, with a gutter of line numbers, marks on
/// lines, folds and a copy button.
///
/// ```swift
/// Code(source)
///   .language("swift")
///   .lineNumbers()
/// ```
///
/// Given a ``path(_:)``, it carries a heading that names the file. A line too long for the
/// width scrolls sideways, over a bar that says how far, unless ``longLines(_:)`` wraps or
/// cuts it. Code takes the focus only while a key has something to do in it. An empty
/// source with no path draws nothing.
public struct Code: CopyNotingView, InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "code" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("language", \.language),
      KindProp("path", \.path),
      KindProp("numbers", \.showsNumbers),
      KindProp("start", \.start),
      KindProp("nums", \.nums),
      KindProp("marks", \.marks),
      KindProp("wrap", \.wraps),
      KindProp("preview", \.preview),
      KindProp("folds", \.folds),
      KindProp("overview", \.showsOverview),
      KindProp("scrollsSideways", \.scrollsSideways),
      KindProp("copyable", \.isCopyable),
      KindProp("top", \.top),
    ]
  }

  @_spi(Kinds) public var text: String
  /// The grammar that highlights the code, by language name or extension.
  @_spi(Kinds) public var language: String?
  /// The file the code is of.
  @_spi(Kinds) public var path: String?
  @_spi(Kinds) public var showsNumbers = false
  /// The number of the first line.
  @_spi(Kinds) public var start: Int?
  /// The number of each line, in place of counting from the first.
  @_spi(Kinds) public var nums: [Int] = []
  @_spi(Kinds) public var marks: [CodeMark] = []
  /// Whether long lines wrap instead of leaving the edge.
  @_spi(Kinds) public var wraps = false
  /// The lines shown before the rest is folded behind a button.
  @_spi(Kinds) public var preview: TextPreview?
  @_spi(Kinds) public var folds: [CodeFold] = []
  /// Whether the marks of the whole source show on the scroll mark of a block that has less
  /// height than rows.
  @_spi(Kinds) public var showsOverview = false
  // swiftlint:disable discouraged_optional_boolean
  /// Whether lines too long for the width scroll sideways, as they do without a value;
  /// `false` cuts them at the edge.
  @_spi(Kinds) public var scrollsSideways: Bool?
  // swiftlint:enable discouraged_optional_boolean
  @_spi(Kinds) public var isCopyable = false
  /// The number of the first line in view, as the program holds it.
  @_spi(Kinds) public var top: Int?

  /// What the block keeps for itself between events: what is open and how far it is
  /// scrolled. The graph holds it for the node and writes it before anything reads the
  /// view.
  package var viewState = CodeViewState()
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// Where the graph last laid the block out.
  package var laidOut: LaidOutGeometry?

  private var lineBinding: Binding<Int>?
  /// A place a kind that draws this code wants shown: see ``showing(_:)``.
  package private(set) var spot: CodeSpot?
  /// While a kind gives the same number, a new text is the same one being read, such as a
  /// line of it cut down: a person who moved the lines stays where they are.
  package var reading: Int?
  private var onFold: ((CodeFold, Bool) -> Void)?
  package var previewBinding: Binding<Bool>?

  /// The state is brought to the size the block has before the body draws it.
  package var bodyReadsLaidOutSize: Bool { true }

  /// Whether the button stands over the code: there is something to copy.
  package var hasCopyButton: Bool { isCopyable && !text.isEmpty }

  package var bodyReadsLaidOutSight: Bool { hasCopyButton }

  /// The language the highlighter is asked for: the one named, else the extension of the
  /// path's file, or its whole name when it has none.
  package var grammar: String? {
    if let language {
      return language
    }
    guard let name = path?.split(separator: "/").last else {
      return nil
    }
    guard let dot = name.lastIndex(of: "."), dot != name.startIndex else {
      return String(name)
    }
    return String(name[name.index(after: dot)...])
  }

  public var body: some View {
    EnvironmentReader { environment in
      VStack(alignment: .leading, spacing: 0) {
        if hasCopyButton {
          HStack(spacing: 1) {
            if let path {
              CodePath(path: path, fills: true)
            } else {
              Spacer()
            }
            let width = laidOut?.size.columns ?? .max
            CopyButton(
              label: wording.code.copy, done: wording.code.copyDone, text: text,
              confirmation: viewState.copyConfirmation.legend(
                wording.code.copyDone, in: wording),
              // The path keeps every cell it needs, and one stands between the two.
              room: width - 1 - (path.map { cellWidth(of: $0) } ?? 0),
              laidOut: laidOut, before: path == nil ? 1 : nil,
              isFocused: environment.isFocused && buttonStandsForBlock(seenRows))
          }
        } else if let path {
          CodePath(path: path, fills: false)
        }
        CodeRows(
          code: self, tabWidth: environment.codeTabWidth.cells(for: grammar),
          // Plain code takes no focus, but reads that of a view around it, a message's.
          isFocused: environment.isFocused && takesFocus,
          isShownByButton: !isButtonAway && buttonStandsForBlock(seenRows),
          hoveredRow: environment.hoveredPart)
      }
    }
  }

  /// Code of `text`.
  public init(_ text: String) {
    self.text = text
  }

  /// This code highlighted with the grammar named `language`, a language name or an
  /// extension; it wins over the grammar its path picks.
  public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This code as the contents of the file `path`. Absent a language, the file's name
  /// decides the highlighting, and a heading appears: the folder in `secondary`, then the
  /// name in `primary`.
  public func path(_ path: String) -> Self {
    setting(\.path, path)
  }

  /// This code with its line number gutter shown, or not. The lines keep the numbers that
  /// ``lineNumbers(from:)`` gave them, which marks and folds go by, shown or not.
  public func lineNumbers(_ lineNumbers: Bool = true) -> Self {
    setting(\.showsNumbers, lineNumbers)
  }

  /// This code with its line numbers shown, the first of them `first`.
  public func lineNumbers(from first: Int) -> Self {
    var copy = lineNumbers()
    copy.start = first
    copy.nums = []
    return copy
  }

  /// This code with its line numbers shown as `numbers` gives them, one for each line and
  /// every one larger than the last: useful for an excerpt. Where the numbers jump, a gap row
  /// separates the two lines. A list of the wrong length or out of order is not used, and the
  /// lines count from one.
  public func lineNumbers(_ numbers: [Int]) -> Self {
    var copy = lineNumbers()
    copy.start = nil
    copy.nums = numbers
    return copy
  }

  /// This code with `marks` on its lines, numbered as the gutter does.
  public func marks(_ marks: [CodeMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This code doing `longLines` with a line too long for its width. Absent this, it
  /// scrolls sideways.
  public func longLines(_ longLines: LongLines) -> Self {
    var copy = self
    copy.wraps = longLines == .wrap
    copy.scrollsSideways =
      switch longLines {
      case .cut: false
      case .scroll: true
      case .wrap: nil
      }
    return copy
  }

  /// This code showing only its first `lines` lines, then a row that says how many more
  /// there are and shows them when pressed. Zero or less turns this off.
  public func preview(lines: Int) -> Self {
    var copy = self
    copy.preview = TextPreview(lines: lines)
    copy.previewBinding = nil
    return copy
  }

  /// This code showing only its first `lines` lines while `isExpanded` is false, and all of
  /// them while it is true. A press of the row under them writes `isExpanded`.
  public func preview(lines: Int, isExpanded: Binding<Bool>) -> Self {
    var copy = self
    copy.preview = TextPreview(lines: lines, open: isExpanded.wrappedValue)
    copy.previewBinding = isExpanded
    return copy
  }

  /// This code with `folds` collapsed: each is a range of lines that takes a single row
  /// until a reader opens it. Give them in order, without overlap.
  public func folds(_ folds: [CodeFold]) -> Self {
    setting(\.folds, folds)
  }

  /// This code with the marks of the whole source on its scroll mark, or not. That column
  /// is a map of the whole file, so a mark does not line up with its line in view: it is
  /// meant for files much longer than the view. Beside its marks the thumb is `secondary`
  /// in place of `accent`, so that no mark reads as a second thumb.
  public func overview(_ overview: Bool = true) -> Self {
    setting(\.showsOverview, overview)
  }

  /// This code with a button over it that puts its whole source on the clipboard, or not.
  public func copyable(_ copyable: Bool = true) -> Self {
    setting(\.isCopyable, copyable)
  }

  /// This code, where it has less height than rows, scrolled so that the line numbered
  /// `line` is the first in view. Numbers are those of the gutter, shown or not, so code
  /// that ``lineNumbers(from:)`` starts at 40 begins at line 40.
  ///
  /// A changed `line` scrolls the code. A reader who scrolls, or whose press on a fold or
  /// the preview brings another line first, changes `line`. While `line` is the first in
  /// view it stays so when the text, its numbers or the size change.
  ///
  /// A number before the first line shows the top. A line too near the end to be first
  /// shows the end, and one past the last too: `line` keeps the number, and the code gets
  /// there once it has the rows, unless a reader moves first. A line in a closed fold or
  /// past the preview brings the row that stands for it, which stays closed.
  public func scrollPosition(line: Binding<Int>) -> Self {
    var copy = self
    copy.top = line.wrappedValue
    copy.lineBinding = line
    return copy
  }

  /// This code with `spot` in view when it appears, and again when the spot or the text
  /// changes: its line in the middle of the rows and, where the line runs past the edge,
  /// its column too.
  package func showing(_ spot: CodeSpot) -> Self {
    var copy = self
    copy.spot = spot
    return copy
  }

  /// This code calling `action` when a reader opens or closes one of its folds, with that
  /// fold as the program gave it and whether it is open now.
  public func onFold(
    _ action: @escaping (_ fold: CodeFold, _ isExpanded: Bool) -> Void
  ) -> Self {
    setting(\.onFold, action)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

extension Code: _StaysUnderPress {}

extension Code: _CopyableTextView {
  /// The whole source, as the button of ``copyable(_:)`` copies it: folded lines too, and
  /// long ones uncut.
  package var copyableText: String { text }
}

// MARK: - State

/// What a ``Code`` remembers: its rows, and the tokens its highlighter gave for them.
package struct CodeViewState: Equatable, Sendable {
  /// What the tokens were asked for.
  private struct Request: Equatable, Sendable {
    var text: String
    var language: String
    var highlighter: any SyntaxHighlighter

    static func == (lhs: Self, rhs: Self) -> Bool {
      lhs.language == rhs.language && lhs.text == rhs.text
        && lhs.highlighter.isSame(as: rhs.highlighter)
    }
  }

  package var code = CodeState()
  package private(set) var tokens: [SyntaxToken] = []
  var copyConfirmation = CopyConfirmation()
  private var request: Request?

  package init() {}

  /// Asks the highlighter for the tokens of `code` where it, the source or the language
  /// changed.
  mutating func highlight(_ code: Code, with highlighter: (any SyntaxHighlighter)?) {
    var asked: Request?
    if let highlighter, let language = code.grammar {
      asked = Request(text: code.text, language: language, highlighter: highlighter)
    }
    guard asked != request else {
      return
    }
    request = asked
    tokens =
      asked.map { $0.highlighter.tokens(for: $0.text, language: $0.language) } ?? []
  }
}

extension Code {
  package var stateDescription: [String: DescriptionValue] {
    let state = viewState.code
    var description: [String: DescriptionValue] = [
      "rows": .integer(state.rowCount),
      "sideways": .integer(state.sideways.offset),
      "sidewaysMaximum": .integer(state.sideways.maximum),
    ]
    if state.scrollsRows, let top = state.topNumber {
      description["top"] = .integer(top)
    }
    return description
  }

  package func reconcile(
    _ state: inout CodeViewState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    if !isFocused {
      state.code.forgetNamedRows()
    }
    state.copyConfirmation.expire(at: environment.now, of: text)
    state.highlight(self, with: environment.syntaxHighlighter)
    state.code.reconcile(
      with: self, tokens: state.tokens,
      tabWidth: environment.codeTabWidth.cells(for: grammar),
      width: laidOut?.size.columns ?? .max, height: laidOut?.size.rows)
  }
}

extension Code {
  package func noteCopy(_ state: inout CodeViewState, at now: Duration) {
    state.copyConfirmation.note(at: now, of: text)
  }

  package func tickRequirement(
    state: CodeViewState, in environment: EnvironmentValues
  ) -> TickRequirement {
    state.copyConfirmation.tickRequirement(in: environment)
  }
}

// MARK: - Events

extension Code {
  /// A press with nothing to do but give the block the focus: the graph moves the focus
  /// only for a press that is taken.
  private static var focusing: DescribedEvent { DescribedEvent(name: "focus") }

  package var takesFocus: Bool {
    hasCopyButton || viewState.code.takesFocus
  }

  /// The rows in sight: fewer than are in view where a scroll view around the block has a
  /// part of it out of sight.
  private var seenRows: Range<Int> {
    let state = viewState.code
    guard let lines = laidOut?.visible.rowRange else {
      return state.visibleRows
    }
    return state.rows(
      onLines: lines.lowerBound - state.headerRows..<lines.upperBound - state.headerRows)
  }

  /// Whether the row of the button is out of sight.
  private var isButtonAway: Bool {
    laidOut.map { $0.visible.size.rows == 0 || $0.visible.origin.row > 0 } ?? false
  }

  /// What the last press opened or closed, for a scroll view around a block as tall as its
  /// rows.
  package var revealRect: Rect? {
    let state = viewState.code
    guard let laidOut, !state.scrollsRows, let rows = state.namedRows else {
      return nil
    }
    return Rect(
      column: 0, row: state.headerRows + rows.lowerBound, columns: laidOut.size.columns,
      rows: rows.count)
  }

  package var pointerEvents: PointerInterest {
    [.hover, .presses, .wheel]
  }

  /// The keys that have somewhere to go, declared at an end too, where
  /// ``receive(_:state:asking:)`` leaves them to the views around.
  package var keyBindings: [KeyDeclaration] {
    let state = viewState.code
    var keys: [KeyDeclaration] = []
    func declare(
      _ code: KeyCode, _ label: String, _ event: DescribedEvent, isListed: Bool = false
    ) {
      keys += RowKeys.declarations(
        code, label: label, event: event, priority: .standard, isListed: isListed)
    }
    let seen = seenRows
    // A block out of sight leaves the arrows to the view that scrolls it away.
    if state.scrollsRows && !seen.isEmpty || state.hasSeveralOpenableRows(in: seen) {
      let label = state.scrollsRows ? wording.legend.scroll : wording.legend.move
      declare(.up, label, Self.cursor("up"), isListed: !state.scrollsRows)
      declare(.down, label, Self.cursor("down"), isListed: !state.scrollsRows)
    }
    if state.scrollsRows {
      let scroll = wording.legend.scroll
      declare(.pageUp, scroll, Self.scroll("pageUp"))
      declare(.pageDown, scroll, Self.scroll("pageDown"), isListed: true)
      declare(.home, scroll, Self.scroll("home"))
      declare(.end, scroll, Self.scroll("end"))
    }
    keys += state.sideways.keys(in: wording, hasOnlySpareRoom: state.scrollsRows)
    if let row = state.cursorRow(in: seen), let change = state.event(atRow: row) {
      let label =
        switch change {
        case .fold(_, let isOpen):
          isOpen ? wording.legend.openBranch : wording.legend.closeBranch
        case .preview(let isOpen): isOpen ? wording.legend.show : wording.legend.hide
        }
      keys.append(
        KeyDeclaration(
          KeyPattern(.enter), label: label, event: change.described, priority: 510))
      keys.append(
        KeyDeclaration(
          KeyPattern(.character(" ")), label: label, event: change.described,
          priority: 510, isListed: false))
    }
    if hasCopyButton {
      // The button lists it while it is in sight.
      keys.append(
        KeyDeclaration(
          KeyPattern(.character("c")),
          label: wording.legend.buttonTitle(wording.code.copy), event: Button.click,
          isListed: isButtonAway,
          confirmation: viewState.copyConfirmation.legend(
            wording.code.copyDone, in: wording)))
    }
    if !isButtonAway && buttonStandsForBlock(seen) {
      // The focus is drawn on the button, so the keys that press a button press it,
      // unless a default button or a key of the program's takes them.
      for code in [KeyCode.enter, .character(" ")] {
        keys.append(
          KeyDeclaration(
            KeyPattern(code), label: wording.legend.buttonTitle(wording.code.copy),
            event: Button.click,
            isListed: false, isFallback: true))
      }
    }
    return keys
  }

  private static func scroll(_ name: String) -> DescribedEvent {
    DescribedEvent(name: "scroll", value: .string(name))
  }

  /// An arrow, which moves the cursor where there is a row in view for it and else
  /// scrolls; the wheel only scrolls.
  private static func cursor(_ way: String) -> DescribedEvent {
    DescribedEvent(name: "cursor", value: .string(way))
  }

  /// The row at `position`, of the rows and not of the block, and whether the scroll mark
  /// is there; `nil` over the header and the bar.
  private func row(at position: TerminalPosition, in size: TerminalSize)
    -> (row: Int, isScrollMark: Bool)?
  {
    let state = viewState.code
    let rows = state.visibleRows
    let row = position.row - state.headerRows
    guard rows.indices.contains(rows.lowerBound + row), row >= 0 else {
      return nil
    }
    return (
      rows.lowerBound + row, state.scrollsRows && position.column == size.columns - 1
    )
  }

  /// The row of a fold or of the preview's rest under the pointer.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    guard let place = row(at: pointer.position, in: pointer.size), !place.isScrollMark
    else {
      return nil
    }
    return viewState.code.event(atRow: place.row) == nil ? nil : place.row
  }

  /// What a press on a fold, the preview's row or a mark in the overview does.
  private func pressed(at pointer: PointerEvent) -> DescribedEvent? {
    let state = viewState.code
    guard let place = row(at: pointer.position, in: pointer.size) else {
      return nil
    }
    if place.isScrollMark {
      return state.overviewMark(inCell: place.row - state.visibleRows.lowerBound).map {
        DescribedEvent(name: "mark", value: .integer($0.mark.line))
      }
    }
    return state.event(atRow: place.row)?.described
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let state = viewState.code
    switch pointer.kind {
    case .press(.left):
      return pressed(at: pointer) ?? (takesFocus ? Self.focusing : nil)
    case .scroll(.up) where state.scrollsRows:
      return Self.scroll("up")
    case .scroll(.down) where state.scrollsRows:
      return Self.scroll("down")
    case .scroll(let direction):
      return state.sideways.event(for: direction)
    default:
      return nil
    }
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let state = viewState.code
    let rows = state.visibleRows
    let width = max(size.columns - (state.scrollsRows ? 1 : 0), 0)
    return rows.compactMap { row in
      let rect = Rect(
        column: 0, row: state.headerRows + row - rows.lowerBound, columns: width, rows: 1)
      switch state.event(atRow: row) {
      case .fold(let fold, let opens):
        return DescribedPart(
          role: "codeFold", label: state.words(ofFoldRow: row, wording: wording) ?? "",
          rect: rect,
          props: ["from": .integer(fold.from), "open": .bool(!opens)])
      case .preview(let opens):
        return DescribedPart(
          role: "codePreview",
          label: state.words(ofPreviewRow: row, wording: wording) ?? "", rect: rect,
          props: ["open": .bool(!opens)])
      case nil:
        guard case .line(let index, part: 0) = state.row(at: row),
          state.mark(onRow: row) != nil
        else {
          return nil
        }
        return DescribedPart(
          role: "codeMark", label: String(state.number(of: index)), rect: rect,
          props: ["line": .integer(state.number(of: index))], press: .nowhere)
      }
    }
  }

  /// Takes a `fold` event, which names its fold by its first line, `from`; a `preview`;
  /// a `cursor` move up or down, which scrolls where no row in sight is that way; a
  /// `scroll` one step; a `mark`, which brings its line into view; a `top`, the first
  /// line in view; and the click of the button that copies.
  package func receive(
    _ event: DescribedEvent, state: inout CodeViewState, asking host: inout HostRequests
  ) -> EventDisposition {
    if event == Button.click, hasCopyButton {
      host.copy(text)
      return .handled
    }
    if event == Self.focusing {
      return .handled
    }
    if let change = CodeEvent(event, folds: folds) {
      let row = state.code.top
      let number = state.code.topNumber
      guard state.code.apply(change) else {
        return .ignored
      }
      // Where the rows stopped short of the program's line, a press that leaves the same
      // line first leaves the program its number.
      if state.code.topNumber != number {
        reportLine(&state.code, movedFrom: row, numbered: number)
      }
      switch change {
      case .fold(let fold, let isOpen): onFold?(fold, isOpen)
      case .preview(let isOpen): previewBinding?.wrappedValue = isOpen
      }
      return .handled
    }
    if let disposition = state.code.moveSideways(event) {
      return disposition
    }
    let row = state.code.top
    let number = state.code.topNumber
    guard scroll(&state.code, by: event, seen: seenRows) else {
      return .ignored
    }
    reportLine(&state.code, movedFrom: row, numbered: number)
    return .handled
  }

  /// Tells the program the first line in view after a reader moved the rows from `row`,
  /// where the line numbered `number` came first. A move within a wrapped line keeps that
  /// number, and is told of only where the program holds another one.
  private func reportLine(
    _ state: inout CodeState, movedFrom row: Int, numbered number: Int?
  ) {
    guard state.top != row, let line = state.topNumber,
      line != number || line != lineBinding?.wrappedValue ?? line
    else {
      return
    }
    state.ask(top: line)
    lineBinding?.wrappedValue = line
  }

  /// Whether no row in sight shows the block's focus: none under a cursor, no scroll mark
  /// and no bar. The button that copies shows it then.
  private func buttonStandsForBlock(_ seen: Range<Int>) -> Bool {
    let state = viewState.code
    guard hasCopyButton, state.cursorRow(in: seen) == nil,
      !state.scrollsRows || seen.isEmpty
    else {
      return false
    }
    guard state.hasBar, let lines = laidOut?.visible.rowRange else {
      return !state.hasBar
    }
    return !lines.contains(state.headerRows + state.visibleRows.count)
  }

  /// Moves the rows as `event` says, and answers whether it had anywhere to go.
  private func scroll(
    _ state: inout CodeState, by event: DescribedEvent, seen: Range<Int>
  ) -> Bool {
    switch (event.name, event.value) {
    case ("cursor", .string("down")?):
      state.moveCursor(down: true, in: seen) || state.down()
    case ("cursor", .string("up")?): state.moveCursor(down: false, in: seen) || state.up()
    case ("mark", .integer(let number)?): state.reveal(numbered: number)
    case ("scroll", .string("down")?): state.down()
    case ("scroll", .string("end")?): state.end()
    case ("scroll", .string("home")?): state.home()
    case ("scroll", .string("pageDown")?): state.pageDown()
    case ("scroll", .string("pageUp")?): state.pageUp()
    case ("scroll", .string("up")?): state.up()
    case ("top", .integer(let number)?): state.scroll(toNumber: number)
    default: false
    }
  }
}

extension CodeEvent {
  /// The event a press sends, which names a fold by its first line.
  fileprivate var described: DescribedEvent {
    switch self {
    case .fold(let fold, let isOpen):
      DescribedEvent(
        name: "fold",
        value: .record(["from": .integer(fold.from), "open": .bool(isOpen)]))
    case .preview(let isOpen):
      DescribedEvent(name: "preview", value: .record(["open": .bool(isOpen)]))
    }
  }

  fileprivate init?(_ event: DescribedEvent, folds: [CodeFold]) {
    guard case .record(let fields)? = event.value,
      case .bool(let isOpen)? = fields["open"]
    else {
      return nil
    }
    switch event.name {
    case "fold":
      // Of the folds that start on one line the longest has the row.
      guard case .integer(let from)? = fields["from"],
        let fold = folds.filter({ $0.from == from }).max(by: { $0.to < $1.to })
      else {
        return nil
      }
      self = .fold(fold, isOpen: isOpen)
    case "preview":
      self = .preview(isOpen: isOpen)
    default:
      return nil
    }
  }
}

/// A character of a ``Code``: the line as the gutter numbers it, and which of its
/// characters, from 1.
package struct CodeSpot: Equatable, Sendable {
  package let line: Int
  package let column: Int
  /// Whether the rows stay where they are when the line is already in view.
  package var leavesLineInView = false
}

// MARK: - Cells

/// The path over a ``Code``: its folders, which are what is cut, and its file's name.
private struct CodePath: Equatable, LeafView {
  var path: String
  /// Whether it takes all the width there is, so that what follows stands at the end.
  var fills: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let natural = cellWidth(of: path)
    let width = proposal.width.map { fills ? $0 : min($0, natural) } ?? natural
    return TerminalSize(columns: max(width, 0), rows: min(proposal.height ?? 1, 1))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let name = path.lastIndex(of: "/").map(path.index(after:)) ?? path.startIndex
    var line = RowLine()
    line.append(String(path[..<name]), environment.styleRoles[.secondary])
    line.append(String(path[name...]), environment.styleRoles[.primary])
    region.write(
      line.truncated(
        to: region.bounds.size.columns, mark: environment.charset.truncationMark,
        cut: .start),
      row: 0)
  }
}

/// The rows of a ``Code``, its scroll mark and its bar.
private struct CodeRows: Equatable, LeafView {
  /// The program's values and the state in them. Its closures play no part here.
  var code: Code
  var tabWidth: Int
  var isFocused: Bool
  /// Whether the button over the rows is in sight and drawn as the block's focus.
  var isShownByButton: Bool
  var hoveredRow: Int?

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.code.viewState == rhs.code.viewState && lhs.tabWidth == rhs.tabWidth
      && lhs.isFocused == rhs.isFocused && lhs.isShownByButton == rhs.isShownByButton
      && lhs.hoveredRow == rhs.hoveredRow
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    var placed = code.viewState.code
    let header = placed.headerRows
    let rows = placed.size(
      of: code, tokens: code.viewState.tokens, tabWidth: tabWidth,
      width: proposal.width, height: proposal.height.map { $0 + header },
      wording: environment.wording)
    // The header and the rows are as wide as each other, so the scroll mark is at the
    // edge of the block: the edge of the width offered where the rows scroll.
    let natural = max(rows.columns, code.path.map { cellWidth(of: $0) } ?? 0)
    let scrolls = proposal.height.map { rows.rows - header > $0 } ?? false
    let columns = proposal.width.map {
      code.hasCopyButton || scrolls ? $0 : min(natural, $0)
    }
    return TerminalSize(
      columns: columns ?? natural,
      rows: min(rows.rows - header, proposal.height ?? .max))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    var placed = code.viewState.code
    let whole = TerminalSize(columns: size.columns, rows: size.rows + placed.headerRows)
    if !placed.isPlaced(in: whole) {
      placed.reconcile(
        with: code, tokens: code.viewState.tokens, tabWidth: tabWidth,
        width: whole.columns, height: whole.rows)
    }
    let drawing = CodeDrawing(state: placed, environment: environment)
    let rows = placed.visibleRows
    let rowWidth = size.columns - (placed.scrollsRows ? 1 : 0)
    // A block in a scroll view is as tall as its file, and only what is in sight is built.
    if let seen = region.visibleBounds {
      let first = max(seen.origin.row, 0)
      let end = min(seen.origin.row + seen.size.rows, rows.count)
      let cursor =
        isFocused
        ? placed.cursorRow(in: placed.rows(onLines: first..<max(end, first))) : nil
      for line in stride(from: first, to: end, by: 1) {
        let row = rows.lowerBound + line
        var drawn = drawing.row(row, isHovered: row == hoveredRow)
        if row == cursor {
          drawn = drawn.under(
            environment.styleRoles.currentRowFill(isFocused: true), to: rowWidth)
        }
        region.write(drawn, row: line)
      }
      // Where nothing else in sight shows the focus, the left edge of the rows does.
      let isBarInSight =
        placed.hasBar && seen.rowRange.contains(rows.count)
      if isFocused, !isShownByButton, cursor == nil, !placed.scrollsRows, !isBarInSight,
        end > first
      {
        region.with(Rect(column: 0, row: first, columns: 1, rows: end - first)) {
          $0.underfill(environment.styleRoles.currentRowFill(isFocused: true))
        }
      }
    }
    if placed.scrollsRows {
      for (line, cell) in drawing.scrollMark(isFocused: isFocused).enumerated() {
        region.write(
          cell.text, at: TerminalPosition(column: size.columns - 1, row: line),
          style: cell.style)
      }
    }
    if placed.hasBar {
      region.write(
        placed.sideways.bar(
          isFocused: isFocused, on: environment.defaultStyle.background, in: environment),
        row: rows.count, column: placed.gutter)
    }
  }
}

extension RowLine {
  /// This line on `fill`, which goes under its styles and on to `width` cells.
  fileprivate func under(_ fill: Style, to width: Int) -> Self {
    var line = Self()
    for run in runs {
      line.append(run.text, fill.merging(run.style))
    }
    return line.padded(to: width, style: fill)
  }
}

extension RenderRegion {
  /// Writes `line` from `column` of `row` on.
  mutating func write(_ line: RowLine, row: Int, column: Int = 0) {
    var column = column
    for run in line.runs {
      write(run.text, at: TerminalPosition(column: column, row: row), style: run.style)
      column += cellWidth(of: run.text)
    }
  }
}
