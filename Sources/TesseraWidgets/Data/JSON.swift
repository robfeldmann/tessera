import Synchronization
@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A JSON text to explore (`json`): objects and arrays are branches a reader can open and
/// close, as in a web inspector.
///
/// ```swift
/// JSON(text: reply)
///   .expanded(depth: 2)
/// ```
///
/// Each value has a row: its key, then the value, which stands whole where the row holds all
/// of it. A longer one has a chevron, shows its start, and unfolds: an object or a list into
/// its entries, a string into its wrapped text. `v` and `^` move a cursor over the values,
/// `->` unfolds or goes to the first entry, `<-` folds or goes to the value that holds this
/// one, and `Enter` and `Space` fold or unfold. A click on a chevron or a double click on a
/// row folds, and a turn of the wheel scrolls three rows and leaves the cursor where it is.
/// The view keeps its folds, cursor and scroll itself and sends nothing to the program.
///
/// JSON values have no identity, so the cursor and the folds belong to places: when the text
/// changes, they stay with the key or the position in a list where they were.
///
/// The view is as wide as it is offered and as tall as its rows unless it is offered less
/// height, where it scrolls to keep the cursor in view, beside a scroll mark.
///
/// A text that is not JSON has no tree. The view says where the first mistake is and what it
/// is, then shows the text with its lines numbered and that one marked. Where the view
/// has less height than the lines, the marked one is in view; in a view that gives it all of
/// its height, such as a ``ScrollView``, the text starts at its top. A line too long to be
/// shown whole is cut to the stretch around the mistake. A text of nothing but blanks draws
/// nothing.
///
/// A program that shows a text while it arrives, such as a reply from a model, says with
/// ``partial(_:)`` that more is coming. A partial text that parses draws as its tree; one that
/// does not is shown as its numbered lines, with no word of a mistake. When the program says
/// it is complete and it still does not parse, the mistake is named, under the text where
/// the text was shown arriving, so that no line of it moves for the words.
public struct JSON: InteractiveKind, SizeAwareView, StyledView {
  /// What the tree was made from, and what was made of it. Each is made when it is first
  /// read and then kept, and every copy of the view reads what was kept. A node keeps the
  /// one of a text while the program gives a text of the same bytes, so a body that runs
  /// again parses nothing.
  package final class Source: Equatable, Sendable {
    fileprivate enum Origin: Sendable {
      case text(String)
      case value(JSONValue)
    }

    private struct Made {
      var tree: Result<JSONTree, JSONTree.Failure>?
      var value: JSONValue?
      var measures = JSONMeasures()
    }

    fileprivate let origin: Origin

    private let made = Mutex<Made>(Made())

    fileprivate var tree: Result<JSONTree, JSONTree.Failure> {
      made.withLock { made in
        if let tree = made.tree {
          return tree
        }
        let tree: Result<JSONTree, JSONTree.Failure>
        switch origin {
        case .text(let text):
          JSON.onParse?()
          tree = Result { () throws(JSONTree.Failure) in try JSONTree(text: text) }
        case .value(let value):
          tree = .success(JSONTree(value))
        }
        made.tree = tree
        return tree
      }
    }

    fileprivate var value: JSONValue {
      let text: String
      switch origin {
      case .value(let value):
        return value
      case .text(let written):
        text = written
      }
      // Read before the lock is taken: the tree takes it too.
      let tree = tree
      return made.withLock { made in
        if let value = made.value {
          return value
        }
        let value: JSONValue =
          if case .success(let tree) = tree {
            JSONValue(tree, at: 0)
          } else {
            .string(text)
          }
        made.value = value
        return value
      }
    }

    fileprivate init(_ origin: Origin) {
      self.origin = origin
    }

    package static func == (lhs: Source, rhs: Source) -> Bool {
      lhs === rhs
    }

    /// The size a view of this tree measured with these folds and words, else what `make`
    /// reads from every row, which is then kept.
    func measured(
      _ measure: JSONMeasures.Measure, unfolded: Set<Int>, lines: Wording.Lines,
      _ make: () -> Int
    ) -> Int {
      let kept = made.withLock { made -> Int? in
        guard
          made.measures.unfolded == unfolded,
          made.measures.lines.map(lines.countsTextLines(as:)) == true
        else {
          made.measures = JSONMeasures(unfolded: unfolded, lines: lines)
          return nil
        }
        return made.measures.sizes[measure]
      }
      if let kept {
        return kept
      }
      let size = make()
      made.withLock { $0.measures.sizes[measure] = size }
      return size
    }
  }

  /// Told of each parse of a text, for a test that counts them.
  @TaskLocal package static var onParse: (@Sendable () -> Void)?

  package static var role: String { "json" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("open", \.open),
      KindProp("partial", \.isPartial),
    ]
  }

  private var source: Source

  /// What the node keeps between events: the value it read, its folds, cursor and scroll.
  package var viewState = JSONViewState()
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// Where the graph last laid the view out: its size and the part of it on screen.
  package var laidOut: LaidOutGeometry?

  /// What is read: the node's source, else the view's own.
  private var read: Source { viewState.source ?? source }

  /// The value the tree shows. A tree of a text reads it: a key an object has twice keeps
  /// its last value, a number is a whole one where it fits, and a text that is not JSON is
  /// the value of a string.
  package var value: JSONValue {
    get { read.value }
    set {
      source = Source(.value(newValue))
      viewState.source = nil
    }
  }

  /// The tree as it is drawn: a text keeps the order of its keys, a key an object has
  /// twice, and the spelling of its numbers.
  package var content: Result<JSONTree, JSONTree.Failure> {
    read.tree
  }

  /// The depth down to which objects and arrays are already open when the tree appears.
  package var open: Int?

  /// Whether more of the text is coming. See ``partial(_:)``.
  package var isPartial = false

  /// The state keeps the rows as the last layout placed them, so it is brought up to date
  /// when their size changes.
  package var bodyReadsLaidOutSize: Bool { true }

  /// The tree takes the focus. Where there is none there is nothing of the view's own to
  /// take it: the text of a mistake is a ``Code``, which takes it when it scrolls.
  package var takesFocus: Bool {
    if case .success = content { true } else { false }
  }

  package var keyBindings: [KeyDeclaration] {
    let state = laid(viewState)
    guard let tree = state.tree, !state.lines.isEmpty else {
      return []
    }
    let fit = JSONLayout(tree: tree, width: state.width, wording: wording).fit
    var keys: [KeyDeclaration] = []
    func key(
      _ code: KeyCode, _ label: String, _ event: JSONEvent, _ priority: KeyLegendPriority,
      isListed: Bool = true
    ) {
      keys += RowKeys.declarations(
        code, label: label, event: event.described, priority: priority,
        isListed: isListed)
    }
    // A key is declared only where it does something, so that the views around the tree
    // take it elsewhere. A move changes the cursor and the scroll, so trying one on a copy
    // copies no rows.
    let onScreen = linesOnScreen(of: state)
    func move(
      _ code: KeyCode, _ label: String, _ move: JSONEvent.Move,
      _ priority: KeyLegendPriority,
      isListed: Bool = true
    ) {
      var tried = state
      if tried.apply(.move(move), fit: fit, onScreen: onScreen) {
        key(code, label, .move(move), priority, isListed: isListed)
      }
    }
    move(.up, wording.legend.move, .up, 550)
    move(.down, wording.legend.move, .down, 550)
    move(.home, "first", .first, 510, isListed: false)
    move(.end, "last", .last, 510, isListed: false)
    move(.pageUp, wording.legend.page, .pageUp, 530)
    move(.pageDown, wording.legend.page, .pageDown, 530)
    let folds = state.hasChevron(state.cursor, fit: fit)
    if state.canEnter(fit: fit) {
      key(.right, wording.legend.openBranch, .move(.right), 520)
    }
    if state.canLeave(fit: fit) {
      let isFolding = folds && state.unfolded.contains(state.cursor)
      key(
        .left, isFolding ? wording.legend.openBranch : wording.legend.out, .move(.left),
        520
      )
    }
    if folds {
      key(.enter, "toggle", .toggle, 520, isListed: false)
      key(.character(" "), "toggle", .toggle, 520, isListed: false)
    }
    return keys
  }

  package var pointerEvents: PointerInterest {
    takesFocus ? [.hover, .presses, .wheel] : []
  }

  package var stateDescription: [String: DescriptionValue] {
    let state = laid(viewState)
    guard let tree = state.tree, !state.lines.isEmpty else {
      return ["content": .integer(0)]
    }
    let layout = JSONLayout(tree: tree, width: state.width, wording: wording)
    let open = state.unfolded.sorted().filter {
      !state.span(of: $0).isEmpty && layout.folds($0)
    }
    return [
      "content": .integer(state.lines.count),
      "cursor": .string(tree.path(of: state.cursor).description),
      "open": .list(open.map { .string(tree.path(of: $0).description) }),
      "scroll": .integer(state.offset),
      "viewport": .integer(min(laidOut?.size.rows ?? .max, state.lines.count)),
    ]
  }

  public var body: some View {
    EnvironmentReader { environment in
      if case .failure(let failure) = content, failure.reason != .blank {
        JSONText(
          failure: isPartial ? nil : failure, text: copyableText,
          isExplainedBelow: viewState.isSeenArriving, reading: viewState.reading)
      } else {
        JSONLeaf(drawing: drawing(viewState, isFocused: environment.isFocused))
      }
    }
  }

  /// A tree of `value`, its objects and arrays folded.
  @_spi(Kinds) public init(_ value: JSONValue) {
    source = Source(.value(value))
  }

  /// A tree of the JSON `text`, such as a server's reply or a file. Its keys stand in the
  /// order they are written and its numbers as they are spelled. A byte order mark at its
  /// start is skipped.
  public init(text: String) {
    source = Source(.text(text))
  }

  /// This view with the first `depth` levels of objects and arrays unfolded: 1 unfolds
  /// those among the entries of the value at the top, 2 those inside them as well. Without
  /// it, all are folded, and the entries of the top value show either way.
  ///
  /// The folds are the reader's from then on. A different `depth` starts them over.
  public func expanded(depth: Int) -> Self {
    setting(\.open, depth)
  }

  /// This view told that more of its text is coming when `partial` is true: a text that
  /// does not parse yet is shown with no word of a mistake. It is said of the text of
  /// ``init(text:)``.
  public func partial(_ partial: Bool = true) -> Self {
    setting(\.isPartial, partial)
  }

  package func reconcile(_ state: inout JSONViewState, isFocused: Bool) {
    // Bytes, not `String`'s equality: the tree keeps the text's own spelling.
    switch (source.origin, state.source?.origin) {
    case (.text(let text), .text(let kept)?):
      // One scan: a text that goes on from the kept one and is as long is that text.
      let goesOn = text.utf8.starts(with: kept.utf8)
      state.isSeenArriving = isPartial || goesOn && state.isSeenArriving
      if !goesOn {
        state.reading += 1
      }
      if !goesOn || text.utf8.count != kept.utf8.count {
        state.source = source
      }
    case (.text, _):
      state.isSeenArriving = state.isSeenArriving || isPartial
      state.source = source
    case (.value(let value), .value(let kept)?) where kept == value:
      state.isSeenArriving = false
    case (.value, _):
      state.isSeenArriving = false
      state.source = source
    }
    // Before the first layout there is no width to lay the rows out in. Rows that return
    // after a text with none wait for the next one too: the size is that text's, and
    // scrolling to the cursor in it would move them.
    let returns =
      state.rows.failure != nil && (try? (state.source ?? source).tree.get()) != nil
    if laidOut != nil, !returns {
      state.rows = laid(state)
    }
  }

  package func receive(
    _ event: DescribedEvent, state: inout JSONViewState
  ) -> EventDisposition {
    guard let event = JSONEvent(event) else {
      return .ignored
    }
    var rows = laid(state)
    guard let tree = rows.tree else {
      return .ignored
    }
    let handled = rows.apply(
      event, fit: JSONLayout(tree: tree, width: rows.width, wording: wording).fit,
      onScreen: linesOnScreen(of: rows))
    state.rows = rows
    return handled ? .handled : .ignored
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    var state = laid(viewState, size: pointer.size)
    switch pointer.kind {
    case .press(.left), .release(.left), .release(nil):
      break
    case .scroll(let direction):
      guard state.lines.count > pointer.size.rows, direction == .up || direction == .down
      else {
        return nil
      }
      guard state.wheel(isDown: direction == .down) else {
        return nil
      }
      let rows = ListScroll.wheelRows
      return JSONEvent.scroll(direction == .down ? rows : -rows).described
    default:
      return nil
    }
    guard let line = line(at: pointer.position, of: state, in: pointer.size),
      let tree = state.tree
    else {
      return nil
    }
    let value = state.lines[line]
    let layout = JSONLayout(tree: tree, width: state.width, wording: wording)
    let chevron = layout.chevronColumn(level: tree.level(of: value))
    let folds = layout.folds(value)
    let isChevron =
      folds && line == state.span(of: value).lowerBound
      && (chevron..<chevron + JSONLayout.indent).contains(pointer.position.column)
    let activation = pointer.environment.rowActivation
    if case .release = pointer.kind {
      // Under `firstPress` the release of a single press on a row folds it, when the press
      // brought the cursor there, whatever moved since; a press on a chevron folded then.
      guard activation == .firstPress, pointer.clickCount == 1, folds, !isChevron,
        pointer.pressEvent == JSONEvent.cursor(value).described
      else {
        return nil
      }
      return JSONEvent.fold(value).described
    }
    // Only the second press of a double press folds under `secondPress`; any later press of
    // a click only brings the cursor.
    if isChevron || (folds && pointer.clickCount == 2 && activation == .secondPress) {
      return JSONEvent.fold(value).described
    }
    return JSONEvent.cursor(value).described
  }

  package func drawsHover(in environment: EnvironmentValues) -> Bool {
    environment.rowHover
  }

  /// The index of the row under the pointer, outside the scroll mark's column.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    line(at: pointer.position, of: laid(viewState, size: pointer.size), in: pointer.size)
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let state = laid(viewState, size: size)
    guard let tree = state.tree, !state.lines.isEmpty else {
      return []
    }
    let layout = JSONLayout(tree: tree, width: state.width, wording: wording)
    let width = rowsWidth(of: state, in: size)
    var parts: [DescribedPart] = []
    let first = state.offset
    for line in first..<min(first + size.rows, state.lines.count) {
      let value = state.lines[line]
      guard line == state.span(of: value).lowerBound else {
        continue
      }
      let row = line - first
      let level = tree.level(of: value)
      let chevron = layout.chevronColumn(level: level)
      let keyColumn = chevron + JSONLayout.indent
      let folds = layout.folds(value)
      let isOpen = folds && state.unfolded.contains(value)
      let label: String =
        switch tree.nodes[value].key {
        case .index(let index): String(index)
        case .name(let name): name
        case nil: ""
        }
      let path = tree.path(of: value).description
      parts.append(
        DescribedPart(
          role: "jsonRow", label: label,
          rect: Rect(column: 0, row: row, columns: width, rows: 1),
          props: [
            "depth": .integer(level), "open": .bool(isOpen), "path": .string(path),
          ],
          press: .cell(
            TerminalPosition(column: keyColumn < width ? keyColumn : 0, row: row))))
      if folds {
        parts.append(
          DescribedPart(
            role: "jsonFold", label: label,
            rect: Rect(column: chevron, row: row, columns: JSONLayout.indent, rows: 1),
            props: ["open": .bool(isOpen), "path": .string(path)],
            press: .cell(TerminalPosition(column: chevron, row: row))))
      }
    }
    return parts
  }

  private func drawing(_ state: JSONViewState, isFocused: Bool) -> JSONDrawing {
    let source = state.source ?? source
    return JSONDrawing(
      source: source, content: source.tree, open: open ?? 0, state: state.rows,
      isFocused: isFocused, wording: wording)
  }

  /// The rows of `state` as they are laid out in `size`, or as the last layout placed them,
  /// or before the first layout all of them at the width of no offer.
  private func laid(_ state: JSONViewState, size: TerminalSize? = nil) -> JSONState {
    let size = size ?? laidOut?.size
    return drawing(state, isFocused: false)
      .laid(width: size?.columns ?? JSONDrawing.unofferedWidth, height: size?.rows)
  }

  /// The lines of `state` the last layout put on screen, fewer than the view holds where a
  /// scroll view around it cuts them; nil before the first layout.
  private func linesOnScreen(of state: JSONState) -> Range<Int>? {
    guard let geometry = laidOut else {
      return nil
    }
    let visible = geometry.visible
    let held = min(geometry.size.rows, state.lines.count)
    let first = min(max(visible.origin.row, 0), held)
    let end = max(min(visible.origin.row + visible.size.rows, held), first)
    return state.offset + first..<state.offset + end
  }

  /// The cells the rows take, one less beside a scroll mark.
  private func rowsWidth(of state: JSONState, in size: TerminalSize) -> Int {
    state.lines.count > size.rows && size.columns >= JSONDrawing.markCells
      ? size.columns - 1 : size.columns
  }

  /// The index in the lines of the row at `position`, nil beside the rows.
  private func line(
    at position: TerminalPosition, of state: JSONState, in size: TerminalSize
  ) -> Int? {
    let line = state.offset + position.row
    guard (0..<size.rows).contains(position.row), line < state.lines.count,
      (0..<rowsWidth(of: state, in: size)).contains(position.column)
    else {
      return nil
    }
    return line
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

extension JSON {
  /// The cursor's row, the width of the view, while it is in view; nil before the first
  /// layout and while the wheel moved it out of view.
  package var revealRect: Rect? {
    guard let size = laidOut?.size else {
      return nil
    }
    let state = laid(viewState)
    let row = state.span(of: state.cursor).lowerBound - state.offset
    guard !state.lines.isEmpty, (0..<size.rows).contains(row) else {
      return nil
    }
    return Rect(column: 0, row: row, columns: Int.max, rows: 1)
  }
}

/// What a ``JSON``'s node keeps.
package struct JSONViewState: Equatable, Sendable {
  /// The value as it was last given, with what was read of it: nil until the first value.
  package fileprivate(set) var source: JSON.Source?
  /// The folds, the cursor and the scroll.
  package var rows = JSONState()
  /// Whether the text was shown while more of it was coming, and is still that text or
  /// goes on from it.
  package fileprivate(set) var isSeenArriving = false
  /// Goes up with every text that does not go on from the one before it.
  fileprivate(set) var reading = 0

  package init() {}
}

/// What a key or the pointer asks of a ``JSON``.
enum JSONEvent: Equatable, Sendable {
  /// A press on a row: the cursor to the value at an index.
  case cursor(Int)
  /// A press on a chevron, or a double press on a row: the cursor to the value at an index,
  /// and it folded or unfolded.
  case fold(Int)
  case move(Move)
  /// A turn of the wheel: the rows scrolled that many down, or up when negative.
  case scroll(Int)
  /// `Enter` and `Space`: the cursor's value folded or unfolded.
  case toggle

  /// A key that moves, or that opens or closes by the way it points.
  enum Move: String, Sendable {
    case down, first, last, left, pageDown, pageUp, right, up
  }

  var described: DescribedEvent {
    switch self {
    case .cursor(let value): DescribedEvent(name: "cursor", value: .integer(value))
    case .fold(let value): DescribedEvent(name: "fold", value: .integer(value))
    case .move(let move): DescribedEvent(name: "move", value: .name(move.rawValue))
    case .scroll(let rows): DescribedEvent(name: "scroll", value: .integer(rows))
    case .toggle: DescribedEvent(name: "toggle")
    }
  }

  /// The event `event` describes, none for one the view does not take.
  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("cursor", .integer(let value)?): self = .cursor(value)
    case ("fold", .integer(let value)?): self = .fold(value)
    case ("move", .name(let name)?):
      guard let move = Move(rawValue: name) else {
        return nil
      }
      self = .move(move)
    case ("scroll", .integer(let rows)?): self = .scroll(rows)
    case ("toggle", nil): self = .toggle
    default: return nil
    }
  }
}

extension JSONState {
  /// Takes `event`, and returns whether it was consumed. `onScreen` is the lines on screen
  /// where a scroll view cuts the view's own, nil when all it holds are.
  mutating func apply(_ event: JSONEvent, fit: Fit, onScreen: Range<Int>? = nil) -> Bool {
    switch event {
    case .cursor(let value): press(value)
    case .fold(let value): pressFold(value, fit: fit)
    case .move(.down): moveDown()
    case .move(.first): moveToFirst()
    case .move(.last): moveToLast()
    case .move(.left): left(fit: fit)
    case .move(.pageDown): pageDown(onScreen: onScreen)
    case .move(.pageUp): pageUp(onScreen: onScreen)
    case .move(.right): right(fit: fit)
    case .move(.up): moveUp()
    case .scroll(let rows): wheel(isDown: rows > 0)
    case .toggle: toggle(fit: fit)
    }
  }
}

extension JSON: _CopyableTextView {
  /// The source of what is drawn: a text as it is written, without its byte order mark,
  /// whether it is JSON or not, and a value written as JSON. A text of blanks draws nothing
  /// and gives no words.
  package var copyableText: String {
    switch (content, read.origin) {
    case (.failure(let failure), _) where failure.reason == .blank:
      ""
    case (.success(let tree), .value):
      tree.text
    case (_, .text(let text)):
      text.unicodeScalars.first == "\u{FEFF}"
        ? String(text.unicodeScalars.dropFirst()) : text
    case (.failure, .value):
      // A value is always JSON.
      ""
    }
  }
}

extension JSONValue {
  /// What `tree` holds at `index`.
  fileprivate init(_ tree: JSONTree, at index: Int) {
    switch tree.nodes[index].value {
    case .array:
      self = .array(tree.children(of: index).map { Self(tree, at: $0) })
    case .bool(let bool):
      self = .bool(bool)
    case .null:
      self = .null
    case .number(let spelling):
      if let integer = Int(spelling) {
        self = .integer(integer)
      } else if let number = Double(spelling), number.isFinite {
        self = .number(number)
      } else {
        self = .null
      }
    case .object:
      var fields: [String: Self] = [:]
      for child in tree.children(of: index) {
        guard case .name(let name)? = tree.nodes[child].key else {
          continue
        }
        fields[name] = Self(tree, at: child)
      }
      self = .object(fields)
    case .string(let string):
      self = .string(string)
    }
  }
}
