import TesseraCore
import TesseraTerminalInput

// MARK: - State

/// What a ``Picker`` keeps between frames: the rows it was sent, how its query narrows them,
/// and what it reported that the program has yet to answer.
package struct PickerViewState: Equatable, Sendable {
  /// What the program last said about the rows, by which a new word of its is told from the
  /// same one again.
  struct Sent: Equatable {
    var items: [PickerItem] = []
    var itemsAdd: [PickerItem] = []
    var itemsDel: [String] = []
    var order: [PickerOrder] = []
    var columns: [PickerColumn] = []
  }

  /// The question the program asks, and the row it is about.
  struct Question: Equatable {
    var sent: PickerConfirm
    /// The row that was selected when it was asked; `nil` once it is that no more, which
    /// closes the question.
    var row: String?
    /// Whether it was answered with `ok`, which it takes once, however long the program
    /// takes to close it.
    var isAnswered = false
    /// Whether the program was told that the question closed with its row.
    var isCancelled = false
  }

  /// Whether a person closed the sheet.
  package var isClosed = false
  var sent = Sent()
  var catalog = PickerCatalog.empty
  var listing = PickerListing.empty
  /// The letters of each label of ``catalog``, which a query of the sheet's own is matched
  /// with; empty until there is one.
  var labels: [[String]] = []
  /// The text ``listing`` was matched with, empty when it lists every row.
  var sought = ""
  var hitsSent: [PickerRowHits] = []
  var hits: [String: [PickerHit]] = [:]

  /// The query, while the program does not say it.
  var query = ""
  var entry = TextEntryState(TextEntry(""))
  /// The query of the last frame.
  var shownQuery = ""

  /// The rows reported as selected that the program has not answered.
  var asked = Unanswered<String>()
  var selectionSent: String?
  /// The row selected in place of one that went, or for a query the program answered,
  /// until the program says which is.
  var standIn: String?
  /// Whether ``standIn`` was reported.
  var isStandInReported = false
  /// Where the selected row stood, so that another can take its place.
  var place = 0
  /// Whether the rows of the query last typed are still to come.
  var awaitsMatch = false
  /// The keys that moved the selection, or had no row to move it to.
  var keyMoves = 0
  /// The lines the list keeps while the query changes; `nil` before there are rows.
  var heldLines: Int?
  var stateSent: PickerState?
  var question: Question?
}

extension PickerViewState {
  /// The row drawn as selected.
  var selected: String? {
    [standIn, selectionSent].lazy.compactMap(\.self).first {
      listing.place(of: $0) != nil
    }
  }

  /// The row the keys move from and Enter chooses: the one reported last, though the
  /// program has not drawn it yet.
  var pending: String? {
    if let last = asked.values.last, listing.place(of: last) != nil {
      return last
    }
    return selected
  }

  /// Takes in the rows `sent`, whose `items` are the ones held when the program sends none.
  /// Answers whether they changed.
  mutating func adopt(_ sent: Sent, hasItems: Bool) -> Bool {
    guard sent != self.sent else {
      return false
    }
    var rows = catalog.rows
    if hasItems, sent.items != self.sent.items || rows.isEmpty {
      rows = sent.items
    }
    let gone = Set(sent.itemsDel)
    if !gone.isEmpty {
      rows.removeAll { gone.contains($0.id) }
    }
    if !sent.itemsAdd.isEmpty {
      var places = Dictionary(
        rows.indices.map { (rows[$0].id, $0) }
      ) { first, _ in first }
      for item in sent.itemsAdd {
        if let place = places[item.id] {
          rows[place] = item
        } else {
          places[item.id] = rows.count
          rows.append(item)
        }
      }
    }
    self.sent = sent
    catalog = PickerCatalog(rows, order: sent.order, columns: sent.columns)
    labels = []
    return true
  }

  /// Lists the rows of ``catalog`` that hold `text`, all of them when it is empty.
  mutating func list(_ text: String) {
    guard listing.catalog != catalog || sought != text else {
      return
    }
    sought = text
    guard !text.isEmpty else {
      listing = PickerListing(catalog, matching: nil, linesPerRow: 1)
      return
    }
    if labels.isEmpty {
      labels = catalog.rows.map { SelectList.letters(of: $0.label.plainText) }
    }
    listing = PickerListing(
      catalog, matching: (SelectList.letters(of: text), labels), linesPerRow: 1)
  }
}

// MARK: - Events

/// The described events of a ``Picker``, which its sheet makes of keys and presses.
enum PickerEvent: Equatable {
  case action(String)
  /// Chooses the row named, or the one the cursor is on.
  case activate(String?)
  case clear
  case close
  case confirm(isOK: Bool)
  /// A press that does nothing, or not before it is let go.
  case hold(String)
  /// Moves the selection by rows; past either end it stops there.
  case move(Int)
  case scroll(Int)
  case select(String)

  var described: DescribedEvent {
    switch self {
    case .action(let id): DescribedEvent(name: "action", value: .string(id))
    case .activate(let id):
      DescribedEvent(name: "activate", value: id.map { .string($0) })
    case .clear: DescribedEvent(name: "clear")
    case .close: DescribedEvent(name: "close")
    case .confirm(let isOK): DescribedEvent(name: "confirm", value: .bool(isOK))
    case .hold(let name): DescribedEvent(name: "hold", value: .string(name))
    case .move(let rows): DescribedEvent(name: "move", value: .integer(rows))
    case .scroll(let lines): DescribedEvent(name: "scroll", value: .integer(lines))
    case .select(let id): DescribedEvent(name: "select", value: .string(id))
    }
  }

  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("action", .string(let id)?): self = .action(id)
    case ("activate", .string(let id)?): self = .activate(id)
    case ("activate", nil): self = .activate(nil)
    case ("clear", nil): self = .clear
    case ("close", nil): self = .close
    case ("confirm", .bool(let isOK)?): self = .confirm(isOK: isOK)
    case ("hold", .string(let name)?): self = .hold(name)
    case ("move", .integer(let rows)?): self = .move(rows)
    case ("scroll", .integer(let lines)?): self = .scroll(lines)
    case ("select", .string(let id)?): self = .select(id)
    default: return nil
    }
  }
}

// MARK: - Face

extension Picker {
  private var hasQuery: Bool {
    (query != nil || placeholder != nil) && (state ?? .ready) == .ready
  }

  /// The action the sheet closes with, `nil` when Escape is its own.
  private var closingAction: PickerAction? {
    actions.first { $0.closes && $0.disabled == nil }
  }

  /// All the sheet draws.
  var face: PickerFace {
    var face = PickerFace()
    face.size = size ?? .md
    face.title = title
    face.subtitle = subtitle
    face.icon = icon
    face.state = state ?? .ready
    face.listing = viewState.listing
    face.selected = viewState.selected
    face.current = Set(current)
    face.hits = viewState.hits
    face.heldLines = viewState.heldLines
    face.keyMoves = viewState.keyMoves
    if isAsking(viewState) {
      face.confirm = confirm
      face.questioned = viewState.question?.row
    }
    face.actions = shownActions(viewState)
    let query = queryText(viewState)
    switch face.state {
    case .error: face.message = message
    case .loading: break
    case .ready:
      let noun = noun ?? "rows"
      if hasQuery, !query.isEmpty {
        face.message = Spans("No \(noun) match \(query)")
        face.offersClear = true
      } else {
        face.message = empty ?? Spans("No \(noun) yet")
      }
    }
    if hasQuery {
      let count = viewState.listing.rows.count
      let all = total ?? viewState.catalog.rows.count
      face.query = SelectQueryField(
        entry: queryEntry(viewState), state: viewState.entry, placeholder: placeholder,
        count: all > count
          ? "\(PagerFigures.grouped(count)) of \(PagerFigures.grouped(all))"
          : PagerFigures.grouped(count))
    }
    return face
  }

  /// Whether the sheet matches the query with the rows itself: the program sends neither a
  /// total nor what matched.
  private func matchesItself(_ state: PickerViewState) -> Bool {
    total == nil && hits.isEmpty && !state.catalog.hasHits
  }

  private func queryText(_ state: PickerViewState) -> String {
    query ?? state.query
  }

  /// The query as the text a person edits.
  private func queryEntry(_ state: PickerViewState) -> TextEntry {
    var entry = TextEntry(queryText(state))
    entry.cursor = cursor
    return entry
  }

  /// The actions as the bar shows them: the one Enter does is about the selected row, so it
  /// is disabled while that row is, while there is none and while the rows load. That of an
  /// error is about the error.
  private func shownActions(_ state: PickerViewState) -> [PickerAction] {
    let isOff =
      switch self.state ?? .ready {
      case .error: false
      case .loading: true
      case .ready: state.listing.row(state.selected).map { $0.disabled != nil } ?? true
      }
    guard isOff else {
      return actions
    }
    return actions.map { action in
      var action = action
      if action.isEnter {
        action.disabled = action.disabled ?? .yes
      }
      return action
    }
  }

  /// Whether a question stands in a row, to be answered before the rows take anything.
  private func isAsking(_ state: PickerViewState) -> Bool {
    confirm != nil && state.question?.row != nil && (self.state ?? .ready) == .ready
  }

  /// Whether a question closed with its row and the program was not told.
  private func owesCancel(_ state: PickerViewState) -> Bool {
    guard confirm != nil, let question = state.question else {
      return false
    }
    return question.row == nil && !question.isCancelled && !question.isAnswered
  }
}

// MARK: - Reconciling

extension Picker {
  package func reconcile(_ state: inout PickerViewState, isFocused: Bool) {
    if state.stateSent != self.state {
      state.stateSent = self.state
      state.heldLines = nil
    }
    let hasNewRows = state.adopt(
      PickerViewState.Sent(
        items: items ?? state.sent.items, itemsAdd: itemsAdd, itemsDel: itemsDel,
        order: order, columns: columns), hasItems: items != nil)
    let hasNewHits = state.hitsSent != hits
    if hasNewHits {
      state.hitsSent = hits
      state.hits = Dictionary(
        hits.map { ($0.id, $0.hits) }
      ) { first, _ in first }
    }
    queryEntry(state).reconcile(&state.entry, isFocused: true)
    let text = queryText(state)
    let isSameQuery = text == state.shownQuery
    state.shownQuery = text
    let isOwn = matchesItself(state)
    let last = state.listing
    let wasListed = last.place(of: selection) != nil
    state.list(isOwn && hasQuery ? text : "")
    hold(&state, hasNewRows: hasNewRows, isSameQuery: isSameQuery, isOwn: isOwn)
    let isMatched = state.awaitsMatch && (hasNewRows || hasNewHits)
    if isMatched {
      state.awaitsMatch = false
    }
    placeSelection(
      &state, hasNewRows: hasNewRows, wasListed: wasListed,
      hasNewMatches: isMatched
        && (hasNewHits || state.listing.hasOtherMatches(than: last)))
    placeQuestion(&state)
  }

  /// Keeps the question on the row it was asked of, and closes it when that row goes or is
  /// the program's selection no more: no other text opens it on another row before the
  /// program is told. It waits while the sheet shows no rows.
  private func placeQuestion(_ state: inout PickerViewState) {
    guard let confirm else {
      state.question = nil
      return
    }
    guard (self.state ?? .ready) == .ready else {
      return
    }
    let isHeld = state.selectionSent == state.selected
    if !isHeld || state.question?.row != state.selected {
      state.question?.row = nil
    }
    guard state.question?.sent != confirm, !owesCancel(state) else {
      return
    }
    if !isHeld, state.isStandInReported {
      // The program has yet to take the row it was told took the place of its own.
      return
    }
    state.question = PickerViewState.Question(
      sent: confirm, row: isHeld ? state.selected : nil)
    // No row takes the place of the one in question, which comes into sight.
    state.awaitsMatch = false
    state.keyMoves &+= 1
  }

  /// Keeps the height the list opened with while the query changes, and takes that of rows
  /// that change without one.
  private func hold(
    _ state: inout PickerViewState, hasNewRows: Bool, isSameQuery: Bool, isOwn: Bool
  ) {
    guard !state.catalog.rows.isEmpty, (self.state ?? .ready) == .ready else {
      return
    }
    if state.heldLines == nil || hasNewRows && isSameQuery && state.shownQuery.isEmpty {
      state.heldLines = state.catalog.lineCount(linesPerRow: 1)
    }
  }

  /// Follows the program's selection, and gives the place of a row that went to another. A
  /// row the sheet's own query leaves out is not gone, and one that comes back is selected
  /// again if the program still says so.
  private func placeSelection(
    _ state: inout PickerViewState, hasNewRows: Bool, wasListed: Bool,
    hasNewMatches: Bool
  ) {
    let isAnswered = state.selectionSent != selection
    if isAnswered {
      state.selectionSent = selection
      _ = state.asked.answers(selection)
      state.standIn = nil
    }
    let listing = state.listing
    if hasNewMatches {
      if !isAnswered, let first = listing.rows.first.map({ state.catalog.rows[$0].id }) {
        state.standIn = first == selection ? nil : first
        state.isStandInReported = false
      }
    } else if hasNewRows, !wasListed, listing.place(of: selection) != nil {
      state.standIn = nil
    } else if let went = state.standIn ?? selection, listing.place(of: went) == nil,
      hasNewRows, !listing.rows.isEmpty,
      state.sought.isEmpty || !state.catalog.rows.contains(where: { $0.id == went })
    {
      let place = min(state.place, listing.rows.count - 1)
      state.standIn = listing.row(at: place).id
      state.isStandInReported = false
    }
    if let place = listing.place(of: state.selected) {
      state.place = place
    }
  }
}

// MARK: - Input

extension Picker {
  /// The keys the sheet declares, which the query leaves to it.
  private static var sheetKeys: [KeyPattern] {
    [
      KeyPattern(.up), KeyPattern(.down), KeyPattern(.pageUp), KeyPattern(.pageDown),
      KeyPattern(.home, modifiers: .control), KeyPattern(.end, modifiers: .control),
      KeyPattern(.enter), KeyPattern(.escape), KeyPattern(.tab),
      KeyPattern(.tab, modifiers: .shift),
    ]
  }

  package var stateDescription: [String: DescriptionValue] {
    var described: [String: DescriptionValue] = ["closed": .bool(viewState.isClosed)]
    guard !viewState.isClosed else {
      return described
    }
    if hasQuery {
      described.merge(queryEntry(viewState).stateDescription(viewState.entry)) { $1 }
      described["query"] = .string(queryText(viewState))
    }
    if let selected = viewState.selected {
      described["selected"] = .string(selected)
    }
    return described
  }

  /// The layer hands what the sheet declines only to an owner that asks for input. The
  /// picker takes no cell of the page, so no press on it comes.
  package var pointerInterest: PointerInterest { viewState.isClosed ? [] : .presses }

  /// What edits the query. The sheet declares every other key, and the layer keeps from the
  /// page what neither takes.
  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard !viewState.isClosed, hasQuery, !isAsking(viewState) else {
      return nil
    }
    if case .key(let key) = input,
      Self.sheetKeys.contains(where: { $0.matches(key) })
        || actions.contains(where: { $0.takes(key, whileTyping: true) })
    {
      return nil
    }
    return queryEntry(viewState).event(for: input, state: viewState.entry)
  }

  package func receive(
    _ event: DescribedEvent, state: inout PickerViewState
  ) -> EventDisposition {
    guard !state.isClosed else {
      return .ignored
    }
    if owesCancel(state) {
      state.question?.isCancelled = true
      acted?("cancel")
    }
    guard let event = PickerEvent(event) else {
      return edit(by: event, &state)
    }
    if event != .close {
      reportStandIn(&state)
    }
    switch event {
    case .action(let id):
      act(id, &state)
    case .activate(let id):
      if let id, id != state.pending {
        // The rows moved between the presses of a click.
        select(id, &state)
      } else {
        enter(&state)
      }
    case .clear:
      acted?("clear")
      if !queryText(state).isEmpty {
        report("", caret: 0, &state)
      }
    case .close:
      if let action = closingAction {
        act(action.id, &state)
      } else {
        state.isClosed = true
        closed?()
      }
    case .confirm(let isOK):
      answer(isOK, &state)
    case .hold:
      break
    case .move(let rows):
      move(by: rows, &state)
    case .scroll:
      return .ignored
    case .select(let id):
      select(id, &state)
    }
    return .handled
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }

  /// Does what Enter does on the row the cursor is on: the action that has the key, else
  /// the row is reported.
  private func enter(_ state: inout PickerViewState) {
    guard (self.state ?? .ready) == .ready, let row = state.listing.row(state.pending),
      row.disabled == nil
    else {
      return
    }
    if let action = actions.first(where: { $0.isEnter && $0.disabled == nil }) {
      act(action.id, &state)
    } else if !actions.contains(where: \.isEnter) {
      activated?(row.id)
    }
  }

  private func act(_ id: String, _ state: inout PickerViewState) {
    guard let action = shownActions(state).first(where: { $0.id == id }),
      action.disabled == nil
    else {
      return
    }
    state.isClosed = action.closes
    if state.question?.row == nil {
      // The action may ask again, in the same words, before a frame without the question.
      state.question = nil
    }
    acted?(id)
  }

  /// Answers the question. `ok` names no row, so the one in question is reported right
  /// before it: a program that is late, or that moved its selection since the last frame,
  /// has that row selected when the `ok` comes.
  private func answer(_ isOK: Bool, _ state: inout PickerViewState) {
    guard isAsking(state), let row = state.question?.row else {
      return
    }
    guard isOK else {
      acted?("cancel")
      return
    }
    guard state.question?.isAnswered == false else {
      return
    }
    state.question?.isAnswered = true
    selected?(row)
    acted?("ok")
  }

  /// Reports the row that took the place of another. A frame has no way to report, so the
  /// next event does, before what it reports itself.
  private func reportStandIn(_ state: inout PickerViewState) {
    guard let standIn = state.standIn, !state.isStandInReported else {
      return
    }
    state.isStandInReported = true
    state.asked.ask(standIn)
    selected?(standIn)
  }

  private func select(_ id: String, _ state: inout PickerViewState) {
    state.awaitsMatch = false
    guard state.listing.place(of: id) != nil, id != state.pending else {
      return
    }
    state.standIn = nil
    state.asked.ask(id)
    selected?(id)
  }

  private func move(by rows: Int, _ state: inout PickerViewState) {
    let count = state.listing.rows.count
    state.keyMoves &+= 1
    guard count > 0 else {
      return
    }
    let place: Int
    if let from = state.listing.place(of: state.pending) {
      place = min(max(from + min(max(rows, -count), count), 0), count - 1)
    } else {
      place = rows > 0 ? 0 : count - 1
    }
    select(state.listing.row(at: place).id, &state)
  }

  /// Edits the query. A sheet that matches by itself selects the first match at once.
  private func edit(
    by event: DescribedEvent, _ state: inout PickerViewState
  ) -> EventDisposition {
    guard hasQuery else {
      return .ignored
    }
    switch queryEntry(state).receive(event, state: &state.entry) {
    case .changed(let text):
      report(
        text, caret: TextEditState.characters(before: state.entry.edit.cursor, in: text),
        &state)
      return .handled
    case .handled, .submitted:
      return .handled
    case .ignored:
      return .ignored
    }
  }

  private func report(_ text: String, caret: Int, _ state: inout PickerViewState) {
    state.query = text
    state.keyMoves &+= 1
    edited?(text, caret)
    guard matchesItself(state) else {
      state.awaitsMatch = !text.isEmpty
      return
    }
    state.list(text)
    if !text.isEmpty, let first = state.listing.rows.first {
      select(state.catalog.rows[first].id, &state)
    }
  }
}

extension PickerAction {
  /// Whether its key is Enter, so that it takes the place of choosing the row.
  var isEnter: Bool { KeyPattern(chord: keys) == KeyPattern(.enter) }

  /// Whether `key` is its key, a single letter only when none is being typed.
  func takes(_ key: Key, whileTyping isTyping: Bool) -> Bool {
    pattern(whileTyping: isTyping)?.matches(key) == true
  }

  /// Its key, `nil` for a single character while a text is being typed.
  func pattern(whileTyping isTyping: Bool) -> KeyPattern? {
    guard let pattern = KeyPattern(chord: keys) else {
      return nil
    }
    if isTyping, case .character = pattern.code,
      pattern.modifiers.subtracting(.shift).isEmpty
    {
      return nil
    }
    return pattern
  }
}
