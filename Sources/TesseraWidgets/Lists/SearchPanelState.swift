@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

// MARK: - State

/// What a ``SearchPanelControl`` keeps between frames: the rows it was sent, how its query narrows them,
/// and what it reported that the program has yet to answer.
package struct SearchPanelViewState: Equatable, Sendable {
  /// What the program last said about the rows, by which a new word of its is told from the
  /// same one again.
  struct Sent: Equatable {
    var items: [SearchPanelRow] = []
    var itemsAdd: [SearchPanelRow] = []
    var itemsDel: [String] = []
    var order: [SearchPanelOrder] = []
    var columns: [SearchPanelColumnRecord] = []
  }

  /// What a person made of a folder, and what the program said of it then.
  struct Fold: Equatable {
    var isOpen: Bool
    var sent: Bool
  }

  /// Why a row is selected in place of the program's.
  enum StandInCause {
    /// It is the first match of a query.
    case match
    /// A person moved to it before the program's went.
    case move
    /// It is next to the program's, which went.
    case rowWent
  }

  /// The question the program asks, and the row it is about.
  struct Question: Equatable {
    var sent: SearchPanelConfirm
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
  var catalog = SearchPanelCatalog.empty
  var listing = SearchPanelListing.empty
  /// The letters of each label of ``catalog``, which a query of the sheet's own is matched
  /// with; empty until there is one.
  var labels: [[String]] = []
  /// The text ``listing`` was matched with, empty when it lists every row.
  var sought = ""
  var hitsSent: [SearchPanelRowHits] = []
  var hits: [String: [SearchPanelHit]] = [:]

  /// The query, while the program does not say it.
  var query = ""
  var entry = TextEntryState(TextEntry(""))
  /// The query of the last frame.
  var shownQuery = ""

  /// The rows reported as selected that the program has not answered.
  private(set) var asked = Unanswered<String>()
  /// Whether the keys go on from the row in ``asked`` that was reported last. They go on
  /// from the one drawn once the program's own comes back or a question is answered, and
  /// what was reported before is still answered in turn.
  var followsAsked = false
  var selectionSent: String?
  /// The row selected in place of one that went, or for a query the program answered,
  /// until the program says which is.
  var standIn: String?
  /// Whether ``standIn`` was reported.
  var isStandInReported = false
  var standInCause = StandInCause.rowWent
  /// Where the selected row stood, so that another can take its place.
  var place = 0
  /// Whether the rows of the query last typed are still to come.
  var awaitsMatch = false
  /// The keys that moved the selection, or had no row to move it to.
  var keyMoves = 0
  /// The lines the list keeps while the query changes; `nil` before there are rows.
  var heldLines: Int?
  var stateSent: SearchPanelState?

  /// The part with focus. A sheet with no room for it gives its keys to the rows.
  var focus = SearchPanelFocus.list
  var focusSent: SearchPanelFocus?
  /// The scopes and the tabs reported as chosen that the program has not answered.
  var askedScope = Unanswered<String>()
  var scopeSent: String?
  var askedTab = Unanswered<String>()
  var tabSent: String?
  /// The chip the keys of the strip are on.
  var chip: String?
  /// Whether the keys of the strip are past that chip, on the control for those with no
  /// room.
  var isOnStripMore = false
  var chipSent: String?
  /// The folders a person opened or closed.
  var folds: [String: Fold] = [:]
  /// The menu that is open over the sheet.
  var menu: SearchPanelMenu?
  var question: Question?
  /// What is kept of the program the panel is written in.
  var program = SearchPanelProgramState()
}

extension SearchPanelViewState {
  /// The row drawn as selected.
  var selected: String? {
    [standIn, selectionSent].lazy.compactMap(\.self).first {
      listing.place(of: $0) != nil
    }
  }

  /// The row the keys move from and Enter chooses: the one reported last, though the
  /// program has not drawn it yet.
  var pending: String? {
    unansweredMove ?? selected
  }

  /// The listed row reported last, while the keys go on from it.
  var unansweredMove: String? {
    guard followsAsked, let last = asked.values.last, listing.place(of: last) != nil
    else {
      return nil
    }
    return last
  }

  /// Keeps `id`, reported as selected, until the program answers.
  mutating func ask(_ id: String, isFollowed: Bool = true) {
    asked.ask(id)
    followsAsked = isFollowed
  }

  /// Takes in what the program now has selected.
  mutating func answer(with selection: String?) {
    selectionSent = selection
    _ = asked.answers(selection)
    standIn = nil
  }

  /// Takes in the rows `sent`, whose `items` are the ones held when the program sends none.
  /// Answers whether they changed.
  mutating func adopt(_ sent: Sent, hasItems: Bool, wording: Wording) -> Bool {
    guard sent != self.sent else {
      if !catalog.isMeasured(in: wording) {
        catalog = SearchPanelCatalog(
          catalog.rows, order: sent.order, columns: sent.columns, wording: wording)
      }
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
    catalog = SearchPanelCatalog(
      rows, order: sent.order, columns: sent.columns, wording: wording)
    labels = []
    return true
  }

  /// Lists the rows of ``catalog`` that hold `text`, all of them when it is empty.
  mutating func list(_ text: String, layout: SearchPanelLayout) {
    let shape = SearchPanelShape(
      layout: layout,
      folds: folds.isEmpty ? program.expandedIDs : folds.mapValues(\.isOpen),
      isAllOpen: program.isSearched)
    guard listing.catalog != catalog || sought != text || listing.shape != shape else {
      return
    }
    sought = text
    guard !text.isEmpty else {
      listing = SearchPanelListing(catalog, matching: nil, shape: shape)
      return
    }
    if labels.isEmpty {
      labels = catalog.rows.map { PickerMenuList.letters(of: $0.label.plainText) }
    }
    listing = SearchPanelListing(
      catalog, matching: (PickerMenuList.letters(of: text), labels), shape: shape)
  }

  /// Forgets what a person made of the folders the program has said something else of.
  mutating func dropAnsweredFolds() {
    guard !folds.isEmpty else {
      return
    }
    var kept: [String: Fold] = [:]
    for row in catalog.rows {
      if let fold = folds[row.id], row.isOpen == fold.sent {
        kept[row.id] = fold
      }
    }
    folds = kept
  }
}

extension SearchPanelFocus {
  /// Its name in an event and in a description.
  var name: String { String(describing: self) }
}

// MARK: - Events

/// The described events of a ``SearchPanelControl``, which its sheet makes of keys and presses.
enum SearchPanelEvent: Equatable {
  case action(String)
  /// Chooses the row named, or the one the cursor is on.
  case activate(String?)
  /// Goes to a button of the question.
  case answer(SearchPanelAnswer)
  case clear
  case close
  /// Closes the folder the cursor is on, or goes to the one it is in.
  case collapse
  case confirm(isOK: Bool)
  /// Opens the folder the cursor is on, or goes into it.
  case expand
  /// Gives a part focus.
  case focus(SearchPanelFocus)
  /// Opens or closes a folder.
  case fold(String)
  /// A press that does nothing, or not before it is let go.
  case hold(String)
  /// Takes the strip's keys from the control for chips with no room to this chip.
  case leaveStripMore(String)
  /// Moves the selection by rows; past either end it stops there.
  case move(Int)
  /// Opens the menu of the parts with no room over a sheet of this size, on the rows with
  /// these ids: tabs, or for the head's control the ids of ``SearchPanelMenuRow``s.
  case openMenu(SearchPanelMenu.Kind, rows: [String], sheet: TerminalSize)
  case scope(String)
  case scroll(Int)
  case scrollScopes(Int)
  case select(String)
  /// Goes to the chip this many places on; `hasMore` says that a control for chips with
  /// no room stands after the last.
  case stepChip(Int, hasMore: Bool)
  case stepScope(Int)
  case stepTab(Int)
  case tab(String)
  /// Turns a chip on or off, the one the cursor is on when it is not named.
  case toggle(String?)

  var described: DescribedEvent {
    switch self {
    case .action(let id): DescribedEvent(name: "action", value: .string(id))
    case .answer(let answer):
      DescribedEvent(name: "answer", value: .bool(answer == .yes))
    case .activate(let id):
      DescribedEvent(name: "activate", value: id.map { .string($0) })
    case .clear: DescribedEvent(name: "clear")
    case .close: DescribedEvent(name: "close")
    case .collapse: DescribedEvent(name: "collapse")
    case .confirm(let isOK): DescribedEvent(name: "confirm", value: .bool(isOK))
    case .expand: DescribedEvent(name: "expand")
    case .focus(let part): DescribedEvent(name: "focus", value: .string(part.name))
    case .fold(let id): DescribedEvent(name: "fold", value: .string(id))
    case .hold(let name): DescribedEvent(name: "hold", value: .string(name))
    case .move(let rows): DescribedEvent(name: "move", value: .integer(rows))
    case .openMenu(let kind, let rows, let sheet):
      DescribedEvent(
        name: "openMenu",
        value: .record([
          "kind": .string(kind.rawValue), "rows": .list(rows.map { .string($0) }),
          "columns": .integer(sheet.columns), "height": .integer(sheet.rows),
        ]))
    case .leaveStripMore(let id):
      DescribedEvent(name: "leaveStripMore", value: .string(id))
    case .scope(let id): DescribedEvent(name: "scope", value: .string(id))
    case .scroll(let lines): DescribedEvent(name: "scroll", value: .integer(lines))
    case .scrollScopes(let lines):
      DescribedEvent(name: "scrollScopes", value: .integer(lines))
    case .select(let id): DescribedEvent(name: "select", value: .string(id))
    case .stepChip(let step, let hasMore):
      DescribedEvent(name: hasMore ? "stepStrip" : "stepChip", value: .integer(step))
    case .stepScope(let step): DescribedEvent(name: "stepScope", value: .integer(step))
    case .stepTab(let step): DescribedEvent(name: "stepTab", value: .integer(step))
    case .tab(let id): DescribedEvent(name: "tab", value: .string(id))
    case .toggle(let id): DescribedEvent(name: "toggle", value: id.map { .string($0) })
    }
  }

  /// The part the event is about, which gets focus; `nil` when it leaves focus where it is.
  var part: SearchPanelFocus? {
    switch self {
    case .activate, .clear, .collapse, .expand, .fold, .move, .select: .list
    case .focus(let part): part
    case .openMenu(.tabs, _, _): .tabs
    case .openMenu(.head, let rows, _):
      rows.contains { if case .scope = SearchPanelMenuRow($0) { true } else { false } }
        ? .scopes : .menu
    case .scope, .stepScope: .scopes
    case .stepTab, .tab: .tabs
    case .openMenu(.strip, _, _), .leaveStripMore, .stepChip, .toggle: .strip
    case .action, .answer, .close, .confirm, .hold, .scroll, .scrollScopes: nil
    }
  }

  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("activate", .string(let id)?): self = .activate(id)
    case ("answer", .bool(let isYes)?): self = .answer(isYes ? .yes : .keep)
    case ("activate", nil): self = .activate(nil)
    case ("clear", nil): self = .clear
    case ("close", nil): self = .close
    case ("collapse", nil): self = .collapse
    case ("confirm", .bool(let isOK)?): self = .confirm(isOK: isOK)
    case ("expand", nil): self = .expand
    case ("fold", .string(let id)?): self = .fold(id)
    case ("hold", .string(let name)?): self = .hold(name)
    case ("move", .integer(let rows)?): self = .move(rows)
    case ("scope", .string(let id)?): self = .scope(id)
    case ("scroll", .integer(let lines)?): self = .scroll(lines)
    case ("scrollScopes", .integer(let lines)?): self = .scrollScopes(lines)
    case ("select", .string(let id)?): self = .select(id)
    case ("stepChip", .integer(let step)?): self = .stepChip(step, hasMore: false)
    case ("stepStrip", .integer(let step)?): self = .stepChip(step, hasMore: true)
    case ("stepScope", .integer(let step)?): self = .stepScope(step)
    case ("stepTab", .integer(let step)?): self = .stepTab(step)
    case ("tab", .string(let id)?): self = .tab(id)
    case ("toggle", .string(let id)?): self = .toggle(id)
    case ("toggle", nil): self = .toggle(nil)
    default:
      guard let event = Self.partEvent(event) else {
        return nil
      }
      self = event
    }
  }

  /// The event that names a part of the sheet.
  private static func partEvent(_ event: DescribedEvent) -> Self? {
    switch (event.name, event.value) {
    case ("focus", .string(let name)?):
      return SearchPanelFocus.allCases.first { $0.name == name }.map { .focus($0) }
    case ("openMenu", .record(let fields)?):
      guard case .string(let name)? = fields["kind"],
        let kind = SearchPanelMenu.Kind(rawValue: name),
        case .list(let rows)? = fields["rows"],
        case .integer(let columns)? = fields["columns"],
        case .integer(let height)? = fields["height"]
      else {
        return nil
      }
      return .openMenu(
        kind,
        rows: rows.compactMap { row in
          if case .string(let id) = row { id } else { nil }
        }, sheet: TerminalSize(columns: columns, rows: height))
    case ("leaveStripMore", .string(let id)?):
      return .leaveStripMore(id)
    default:
      return nil
    }
  }
}

// MARK: - Face

extension SearchPanelControl {
  /// Whether there is a search field. A program's stays while the rows load or fail, so no
  /// letter typed then is lost and a search that failed can be changed.
  private var hasQuery: Bool {
    program != nil
      || (query != nil || placeholder != nil) && (state ?? .ready) == .ready
  }

  /// All the sheet draws.
  var face: SearchPanelFace {
    var face = SearchPanelFace()
    face.wording = wording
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
      if let asking = viewState.program.asking {
        face.isConfirmDanger = actions.first { $0.id == asking.action }?.isDanger == true
        face.isAskedByAction = true
        face.answer = asking.answer
      }
    }
    face.actions = shownActions(viewState)
    face.focus = viewState.focus
    face.canFold = canFold(viewState)
    face.canMove = program == nil || followsRows(viewState)
    face.canChoose = program == nil || canChoose(viewState)
    if program != nil {
      face.canGoIn = stepping(in: true, viewState) != nil
      face.canGoOut = stepping(in: false, viewState) != nil
      face.canSwitchScope =
        program?.scope?.isConstant == false
        && scopes.count { $0.disabled == nil && $0.id != scope } > 0
      face.canSwitchTab =
        program?.tab?.isConstant == false && tabs.contains { $0.id != tab }
    }
    face.preview = previewPlacement
    face.scopes = scopes
    face.scope = scope
    face.tabs = tabs
    face.tab = tab
    face.strip = strip
    face.chip = viewState.chip
    face.isOnStripMore = viewState.isOnStripMore
    face.menu = viewState.menu
    let query = queryText(viewState)
    switch face.state {
    case .failed: face.message = message
    case .loading: break
    case .ready:
      if hasQuery, !query.isEmpty {
        face.message = Spans([TextSpan(wording.searchPanel.noMatches(noun, query))])
        face.offersClear = true
      } else {
        face.message = empty ?? Spans([TextSpan(wording.searchPanel.none(noun))])
      }
    }
    if hasQuery {
      let count = viewState.listing.matchCount
      let all = total ?? viewState.catalog.rows.count
      face.query = QueryLine(
        entry: queryEntry(viewState), state: viewState.entry, placeholder: placeholder,
        count: face.state != .ready
          ? ""
          : all > count
            ? wording.searchPanel.matches(count, all)
            : wording.searchPanel.count(count))
    }
    return face
  }

  /// The action the sheet closes with, `nil` when Escape is its own.
  private func closingAction(_ state: SearchPanelViewState) -> SearchPanelButton? {
    actions.first { $0.closes && $0.disabled == nil && hasRow(for: $0, state) }
  }

  /// Whether there is a row for `action` of a program to act on, when it acts on one. A
  /// constant selection cannot be chosen.
  private func hasRow(for action: SearchPanelButton, _ state: SearchPanelViewState)
    -> Bool
  {
    guard action.needsRow == true else {
      return true
    }
    return (self.state ?? .ready) == .ready && !isBehind(state)
      && !(action.isEnter && program?.isInert == true)
      && state.listing.row(state.pending).map { $0.disabled == nil } == true
  }

  /// Whether Enter chooses the row the keys are on, rather than do an action or nothing.
  private func canChoose(_ state: SearchPanelViewState) -> Bool {
    program?.isActivated == true && followsRows(state)
      && !actions.contains(where: \.isEnter)
      && state.listing.row(state.pending).map { $0.disabled == nil } == true
  }

  /// Whether the sheet matches the query with the rows itself: the program sends neither a
  /// total nor what matched.
  private func matchesItself(_ state: SearchPanelViewState) -> Bool {
    total == nil && hits.isEmpty && !state.catalog.hasHits
  }

  private func queryText(_ state: SearchPanelViewState) -> String {
    program == nil ? query ?? state.query : state.query
  }

  /// The query as the text a person edits.
  private func queryEntry(_ state: SearchPanelViewState) -> TextEntry {
    var entry = TextEntry(queryText(state))
    entry.cursor = cursor
    return entry
  }

  /// The actions as the bar shows them: the one Enter does is about the selected row, so it
  /// is disabled while that row is, while there is none and while the rows load. That of an
  /// error is about the error.
  private func shownActions(_ state: SearchPanelViewState) -> [SearchPanelButton] {
    guard program == nil else {
      return actions.map { action in
        var action = action
        if !hasRow(for: action, state) {
          action.disabled = action.disabled ?? .yes
        }
        return action
      }
    }
    let isOff =
      switch self.state ?? .ready {
      case .failed: false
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
  private func isAsking(_ state: SearchPanelViewState) -> Bool {
    (program == nil ? confirm != nil : state.program.asking != nil)
      && state.question?.row != nil && (self.state ?? .ready) == .ready
  }

  /// Whether a question closed with its row and the program was not told.
  private func owesCancel(_ state: SearchPanelViewState) -> Bool {
    guard program == nil, confirm != nil, let question = state.question else {
      return false
    }
    return question.row == nil && !question.isCancelled && !question.isAnswered
  }
}

// MARK: - Reconciling

extension SearchPanelControl {
  package func reconcile(_ state: inout SearchPanelViewState, isFocused: Bool) {
    guard let program else {
      follow(&state)
      return
    }
    state.take(program)
    var current = self
    current.show(state.program, query: state.query)
    current.follow(&state)
  }

  /// Follows what the view says now.
  private func follow(_ state: inout SearchPanelViewState) {
    if state.stateSent != self.state {
      state.stateSent = self.state
      if program == nil {
        state.heldLines = nil
      }
    }
    let hasNewRows = state.adopt(
      SearchPanelViewState.Sent(
        items: items ?? state.sent.items, itemsAdd: itemsAdd, itemsDel: itemsDel,
        order: order, columns: columns), hasItems: items != nil, wording: wording)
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
    if hasNewRows {
      state.dropAnsweredFolds()
    }
    let last = state.listing
    let wasListed = last.place(of: selection) != nil
    list(&state)
    hold(&state, hasNewRows: hasNewRows, isSameQuery: isSameQuery)
    let isMatched =
      state.awaitsMatch
      && (program == nil ? hasNewRows || hasNewHits : followsRows(state))
    if isMatched {
      state.awaitsMatch = false
    }
    placeSelection(
      &state, hasNewRows: hasNewRows, wasListed: wasListed,
      hasNewMatches: isMatched
        && (program != nil || hasNewHits || state.listing.hasOtherMatches(than: last)))
    placeQuestion(&state)
    placeFocus(&state)
    placeMenu(&state)
  }

  /// Brings an open menu up to the program's data: its rows are those a sheet of the size
  /// it opened over has no room for, and its cursor is on an enabled one. A sheet of
  /// another size closes the menu on other rows, and so does one that has room for
  /// everything.
  private func placeMenu(_ state: inout SearchPanelViewState) {
    guard var menu = state.menu, let environment = laidOut?.environment else {
      return
    }
    var current = self
    current.viewState = state
    let plan = SearchPanelPlan(
      current.face.shown(in: menu.sheet, previewScrolls: false), size: menu.sheet,
      environment: environment)
    let rows = plan.menuRows(menu.kind)
    guard !rows.isEmpty else {
      return
    }
    var replaced = menu
    replaced.rows = rows
    let enabled = menuChoices(replaced, state)
    guard rows != menu.rows || menu.cursor.map(enabled.contains) != true else {
      return
    }
    menu.replace(rows: rows, enabled: enabled)
    state.menu = menu
  }

  /// Keeps the question on the row it was asked of, and closes it when that row goes or is
  /// the program's selection no more: no other text opens it on another row before the
  /// program is told. It waits while the sheet shows no rows.
  private func placeQuestion(_ state: inout SearchPanelViewState) {
    guard program == nil else {
      if let asking = state.program.asking, !stands(asking, state) {
        state.program.asking = nil
        state.question = nil
      }
      return
    }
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
    state.question = SearchPanelViewState.Question(
      sent: confirm, row: isHeld ? state.selected : nil)
    // No row takes the place of the one in question, which comes into sight.
    state.awaitsMatch = false
    state.keyMoves &+= 1
  }

  /// Whether what the question of a program is about is as it was: the same action would ask
  /// the same and can be done, and its row is still the selected one.
  private func stands(
    _ asking: SearchPanelProgramState.Asking, _ state: SearchPanelViewState
  ) -> Bool {
    guard let place = actions.firstIndex(where: { $0.id == asking.action }),
      actions[place].disabled == nil, hasRow(for: actions[place], state),
      namesakes(of: actions[place]) == asking.namesakes,
      program?.question?(place, asking.row) == asking.confirm.text
    else {
      return false
    }
    return state.program.names?.id(of: asking.row) == state.selected
      && state.question?.row == state.selected
  }

  private func list(_ state: inout SearchPanelViewState) {
    state.list(
      matchesItself(state) && hasQuery ? queryText(state) : "", layout: layout ?? .rows)
  }

  /// Follows what the program says of the parts around the rows.
  private func placeFocus(_ state: inout SearchPanelViewState) {
    if state.focusSent != focus {
      state.focusSent = focus
      state.focus = focus ?? state.focus
    }
    let isThere =
      switch state.focus {
      case .list: true
      case .menu:
        !tabs.isEmpty || strip?.items.isEmpty == false || !actions.isEmpty
      case .preview:
        previewPlacement != nil && previewPlacement != SearchPanelPreview.none
      case .scopes: !scopes.isEmpty
      case .strip: strip?.items.isEmpty == false
      case .tabs: !tabs.isEmpty
      }
    if !isThere {
      state.focus = .list
    }
    if state.scopeSent != scope {
      state.scopeSent = scope
      _ = state.askedScope.answers(scope)
    }
    if state.tabSent != tab {
      state.tabSent = tab
      _ = state.askedTab.answers(tab)
    }
    if state.chipSent != strip?.selection {
      state.chipSent = strip?.selection
      state.chip = strip?.selection ?? state.chip
      state.isOnStripMore = false
    }
    let chips = strip?.items ?? []
    if !chips.contains(where: { $0.id == state.chip }) {
      state.chip = chips.first?.id
    }
    if isAsking(state) || (self.state ?? .ready) != .ready {
      state.menu = nil
    }
  }

  /// Keeps the height the list opened with while the query changes, and takes that of rows
  /// that change without one.
  private func hold(
    _ state: inout SearchPanelViewState, hasNewRows: Bool, isSameQuery: Bool
  ) {
    guard !state.catalog.rows.isEmpty, (self.state ?? .ready) == .ready else {
      return
    }
    let listing = state.listing
    if listing.shape.layout == .tree {
      // A folder that opens or closes changes the height, a query does not.
      let count =
        listing.lines.count
        + (listing.startsWithGroup || listing.catalog.hasHeads ? 1 : 0)
      if state.heldLines == nil || state.shownQuery.isEmpty {
        state.heldLines = count
      } else if program != nil {
        // Matches in closed branches may take more lines than the branches did.
        state.heldLines = max(state.heldLines ?? 0, count)
      }
    } else if state.heldLines == nil
      || hasNewRows && isSameQuery && state.shownQuery.isEmpty
    {
      state.heldLines = state.catalog.lineCount(linesPerRow: listing.linesPerRow)
    }
  }

  /// Follows the program's selection, and gives the place of a row that went to another. A
  /// row the sheet's own query leaves out is not gone, and one that comes back is selected
  /// again if the program still says so.
  private func placeSelection(
    _ state: inout SearchPanelViewState, hasNewRows: Bool, wasListed: Bool,
    hasNewMatches: Bool
  ) {
    let isAnswered = state.selectionSent != selection
    if isAnswered {
      state.answer(with: selection)
    }
    guard program == nil || followsRows(state) else {
      return
    }
    let listing = state.listing
    if hasNewMatches {
      if !isAnswered, let first = listing.rows.first.map({ state.catalog.rows[$0].id }) {
        state.standIn = first == selection ? nil : first
        state.isStandInReported = false
        state.standInCause = .match
      }
    } else if hasNewRows, !wasListed, listing.place(of: selection) != nil,
      !keepsMatch(state)
    {
      if state.standIn != nil {
        state.standIn = nil
        state.followsAsked = state.followsAsked && state.standInCause == .move
      }
    } else if let went = state.standIn ?? selection, listing.place(of: went) == nil,
      hasNewRows, !listing.rows.isEmpty,
      state.sought.isEmpty || !state.catalog.rows.contains(where: { $0.id == went })
    {
      if let moved = state.unansweredMove {
        state.standIn = moved
        state.isStandInReported = true
        state.standInCause = .move
      } else {
        let place = listing.nearest(to: went) ?? min(state.place, listing.rows.count - 1)
        state.standIn = listing.row(at: place).id
        state.isStandInReported = false
        state.standInCause = .rowWent
      }
    }
    if program != nil, state.selected == nil, !listing.rows.isEmpty {
      // A program that leaves the selection where it was has not taken a move yet.
      if let moved = state.unansweredMove {
        state.standIn = moved
        state.standInCause = .move
      } else if state.sought.isEmpty, let selection,
        let branch = listing.nearest(to: selection)
      {
        // It stands in a closed branch, which is selected in its place.
        state.standIn = listing.row(at: branch).id
        state.standInCause = .rowWent
      } else {
        state.standIn = listing.row(at: listing.firstMatch ?? 0).id
        state.standInCause = .match
      }
      state.isStandInReported = state.standInCause == .move
    }
    if let place = listing.place(of: state.selected) {
      state.place = place
    }
  }

  /// Whether the selection of a program's panel goes with its rows: they are in sight and
  /// those of the search field, and the choice is not a constant.
  private func followsRows(_ state: SearchPanelViewState) -> Bool {
    (self.state ?? .ready) == .ready && !isBehind(state) && program?.isInert == false
  }

  /// Whether the first match of the query is still selected and listed. Rows that come after
  /// it leave it so, though the program's own is one of them.
  private func keepsMatch(_ state: SearchPanelViewState) -> Bool {
    state.standInCause == .match && !state.shownQuery.isEmpty
      && state.listing.place(of: state.standIn) != nil
  }
}

// MARK: - Input

extension SearchPanelFace {
  /// The keys the sheet declares, which the query leaves to it.
  private static var sheetKeys: [KeyPattern] {
    [
      KeyPattern(.up), KeyPattern(.down), KeyPattern(.pageUp), KeyPattern(.pageDown),
      KeyPattern(.home, modifiers: .control), KeyPattern(.end, modifiers: .control),
      KeyPattern(.enter), KeyPattern(.escape), KeyPattern(.tab),
      KeyPattern(.tab, modifiers: .shift),
    ]
  }

  /// The event by which `input` edits the query, `nil` when it is not for it.
  func edit(for input: InputEvent) -> DescribedEvent? {
    guard let query, menu == nil, confirm == nil else {
      return nil
    }
    if case .key(let key) = input, !edits(key) {
      return nil
    }
    return query.entry.event(for: input, state: query.state)
  }

  /// Whether `key` is for the query: with focus on another part only what types a letter
  /// is, and no letter that is an action's.
  private func edits(_ key: Key) -> Bool {
    let isTyping = focus == .list
    if Self.sheetKeys.contains(where: { $0.matches(key) })
      || actions.contains(where: { $0.takes(key, whileTyping: isTyping) })
    {
      return false
    }
    if case .character(let character) = key.code,
      key.modifiers.subtracting(.shift).isEmpty
    {
      return isTyping || character != " "
    }
    let isFold = key.code == .left || key.code == .right
    return isTyping
      && !(isFold && listing.shape.layout == .tree && query?.entry.text.isEmpty == true)
  }
}

extension SearchPanelControl {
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
    if viewState.focus != .list {
      described["focus"] = .name(viewState.focus.name)
    }
    if let menu = viewState.menu {
      described["menu"] = .name(menu.kind.rawValue)
    }
    return described
  }

  /// The layer hands what the sheet declines only to an owner that asks for input. The
  /// picker takes no cell of the page, so no press on it comes.
  package var pointerInterest: PointerInterest { viewState.isClosed ? [] : .presses }

  /// Tells a program at once of the row that took the place of another. A host is told with
  /// the next event.
  package var owedEvent: DescribedEvent? {
    guard program != nil, !viewState.isClosed, viewState.standIn != nil,
      !viewState.isStandInReported
    else {
      return nil
    }
    return DescribedEvent(name: "standIn")
  }

  /// What edits the query. The sheet declares every other key, and the layer keeps from the
  /// page what neither takes.
  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard !viewState.isClosed else {
      return nil
    }
    return face.edit(for: input)
  }

  package func receive(
    _ event: DescribedEvent, state: inout SearchPanelViewState
  ) -> EventDisposition {
    guard !state.isClosed else {
      return .ignored
    }
    if program != nil, event.name == "standIn", event.action == nil {
      reportStandIn(&state)
      return .handled
    }
    if owesCancel(state) {
      state.question?.isCancelled = true
      acted?("cancel")
    }
    // A surface draws its own controls, so its acts pass by a menu over the sheet.
    if state.menu != nil, event.action == nil {
      return receiveInMenu(event, &state)
    }
    guard
      let event = event.action == nil
        ? SearchPanelEvent(event) : sheetEvent(running: event, state)
    else {
      return event.action == nil ? edit(by: event, &state) : .ignored
    }
    if program != nil, isAsking(state) {
      // The question comes before the rows, and a click outside the panel answers no.
      switch event {
      case .close:
        answer(false, &state)
        return .handled
      case .answer(let answer):
        if state.program.asking?.answer != nil {
          state.program.asking?.answer = answer
        }
        return .handled
      case .action, .confirm: break
      default: return .handled
      }
    }
    if event != .close {
      reportStandIn(&state)
    }
    state.focus = event.part ?? state.focus
    switch event {
    case .action(let id):
      perform(id, &state)
    case .activate(let id):
      if let id, id != state.pending {
        // The rows moved between the presses of a click.
        select(id, &state)
      } else {
        enter(&state)
      }
    case .clear:
      guard program?.isQueryConstant != true else {
        break
      }
      queryEntry(state).expectClear(&state.entry)
      acted?("clear")
      if !queryText(state).isEmpty {
        report("", caret: 0, &state)
      }
    case .close:
      if let action = closingAction(state) {
        perform(action.id, &state)
      } else {
        state.isClosed = true
        closed?()
      }
    case .collapse, .expand:
      going(event == .expand, &state)
    case .confirm(let isOK):
      answer(isOK, &state)
    case .fold(let id):
      fold(id, &state)
    case .answer, .focus, .hold:
      break
    case .move(let rows):
      move(by: rows, &state)
    case .openMenu(let kind, let rows, let sheet):
      openMenu(kind, rows, sheet: sheet, &state)
    case .leaveStripMore(let id):
      state.chip = id
      state.isOnStripMore = false
    case .scroll, .scrollScopes:
      return .ignored
    case .select(let id):
      select(id, &state)
    case .scope, .stepChip, .stepScope, .stepTab, .tab, .toggle:
      choose(event, &state)
    }
    return .handled
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }

  /// What a surface's act asks of the sheet, `nil` for one that names nothing the sheet
  /// holds. While the sheet asks its question, the question's own act, `confirm` when it
  /// has none, is the yes answer, before any action. An action's id is an act, and so are
  /// a question's `ok` and `cancel` and the terminal's `scope`, `tab`, `toggle`, `strip`,
  /// `clear` and `close`; an action with one of those ids comes first.
  private func sheetEvent(
    running event: DescribedEvent, _ state: SearchPanelViewState
  ) -> SearchPanelEvent? {
    guard let action = event.action else {
      return nil
    }
    let asking = isAsking(state)
    if asking, let confirm, event.action(among: [confirm.action ?? "confirm"]) != nil {
      return .confirm(isOK: true)
    }
    if actions.contains(where: { $0.id == action.name }) {
      return .action(action.name)
    }
    var chosen: String?
    if case .string(let id)? = action.data {
      chosen = id
    }
    let isChip = strip?.items.contains { $0.id == chosen } == true
    switch action.name {
    case "ok" where asking: return .confirm(isOK: true)
    case "cancel" where asking: return .confirm(isOK: false)
    case "clear": return .clear
    case "close": return .close
    case "scope" where scopes.contains { $0.id == chosen && $0.disabled == nil }:
      return chosen.map(SearchPanelEvent.scope)
    case "tab" where tabs.contains { $0.id == chosen }:
      return chosen.map(SearchPanelEvent.tab)
    // A chip of the strip, else a folder.
    case "strip" where isChip, "toggle" where isChip:
      return chosen.map(SearchPanelEvent.toggle)
    case "toggle":
      let folds =
        state.listing.place(of: chosen).flatMap(state.listing.isOpen(at:)) != nil
      return folds ? chosen.map(SearchPanelEvent.fold) : nil
    default: return nil
    }
  }

  /// Does what Enter does on the row the cursor is on: the action that has the key, else
  /// the row is reported.
  private func enter(_ state: inout SearchPanelViewState) {
    if let action = actions.first(where: { $0.isEnter && $0.disabled == nil }),
      action.needsRow == false
    {
      perform(action.id, &state)
      return
    }
    guard program == nil || followsRows(state) else {
      return
    }
    guard (self.state ?? .ready) == .ready, let row = state.listing.row(state.pending),
      row.disabled == nil
    else {
      return
    }
    if let action = actions.first(where: { $0.isEnter && $0.disabled == nil }) {
      perform(action.id, &state)
    } else if !actions.contains(where: \.isEnter) {
      tellActivated(row.id, state)
    }
  }

  private func perform(
    _ id: String, byEnter: Bool = false, _ state: inout SearchPanelViewState
  ) {
    // A program is asked about the row the keys are on, which may not be drawn yet.
    let actions = program == nil ? shownActions(state) : actions
    guard let action = actions.first(where: { $0.id == id }),
      action.disabled == nil, hasRow(for: action, state)
    else {
      return
    }
    if state.program.asking != nil {
      state.program.asking = nil
      state.question = nil
    }
    if ask(id, byEnter: byEnter, &state) {
      return
    }
    state.isClosed = action.closes
    if state.question?.row == nil {
      // The action may ask again, in the same words, before a frame without the question.
      state.question = nil
    }
    tellActed(id, on: state.program.names?.key(of: state.pending))
  }

  /// Answers the question. `ok` names no row, so the one in question is reported right
  /// before it: a program that is late, or that moved its selection since the last frame,
  /// has that row selected when the `ok` comes.
  private func answer(_ isOK: Bool, _ state: inout SearchPanelViewState) {
    guard isAsking(state), let row = state.question?.row else {
      return
    }
    if let asking = state.program.asking {
      state.program.asking = nil
      state.question = nil
      if isOK {
        state.isClosed = actions.contains { $0.id == asking.action && $0.closes }
        tellActed(asking.action, on: asking.row)
      }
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
    state.ask(row, isFollowed: false)
    selected?(row)
    acted?("ok")
  }

  /// Reports the row that took the place of another. A frame has no way to report, so the
  /// next event does, before what it reports itself.
  private func reportStandIn(_ state: inout SearchPanelViewState) {
    guard let standIn = state.standIn, !state.isStandInReported else {
      return
    }
    state.isStandInReported = true
    state.ask(standIn)
    tellSelected(standIn, &state)
  }

  private func select(_ id: String, _ state: inout SearchPanelViewState) {
    guard program == nil || followsRows(state) else {
      return
    }
    state.awaitsMatch = false
    guard state.listing.place(of: id) != nil, id != state.pending else {
      return
    }
    state.standIn = nil
    state.ask(id)
    tellSelected(id, &state)
  }

  private func move(by rows: Int, _ state: inout SearchPanelViewState) {
    let count = state.listing.rows.count
    state.keyMoves &+= 1
    guard count > 0 else {
      return
    }
    let place: Int
    if let from = state.listing.place(of: state.pending) {
      // A step of `Int.max` goes to the last row.
      place = min(max(from + min(max(rows, -count), count), 0), count - 1)
    } else {
      place = rows > 0 ? 0 : count - 1
    }
    select(state.listing.row(at: place).id, &state)
  }

  /// Edits the query. A sheet that matches by itself selects the first match at once.
  private func edit(
    by event: DescribedEvent, _ state: inout SearchPanelViewState
  ) -> EventDisposition {
    guard hasQuery else {
      return .ignored
    }
    guard program?.isQueryConstant != true else {
      return .handled
    }
    state.focus = .list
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

  private func report(_ text: String, caret: Int, _ state: inout SearchPanelViewState) {
    state.keyMoves &+= 1
    edited?(text, caret)
    // The program's binding has the last word on the text.
    let text = program?.readQuery?() ?? text
    guard program == nil || text != state.query else {
      return
    }
    state.query = text
    guard matchesItself(state), program == nil || followsRows(state) else {
      state.awaitsMatch = program?.matched != nil || !text.isEmpty
      return
    }
    // By `text`: a query the program holds is still the one from before this edit.
    state.list(text, layout: layout ?? .rows)
    if !text.isEmpty, let first = state.listing.firstMatch {
      select(state.listing.row(at: first).id, &state)
    }
  }
}

// MARK: - Folders

extension SearchPanelControl {
  /// What a key does that goes into the row the cursor is on, or out of it.
  private enum Stepping {
    case fold(String)
    case select(String)
  }

  /// Whether a person can open and close folders. A query shows what it found in every
  /// folder, so none closes then.
  private func canFold(_ state: SearchPanelViewState) -> Bool {
    !state.listing.hasOwnMatches && !state.listing.shape.isAllOpen
      && program?.isExpandedConstant != true
  }

  /// Opens the folder the cursor is on, or goes to the first row in it; or closes it, or
  /// goes to the folder it is in. `nil` when there is none of that to do.
  private func stepping(in isIn: Bool, _ state: SearchPanelViewState) -> Stepping? {
    let listing = state.listing
    guard let place = listing.place(of: state.pending) else {
      return nil
    }
    if listing.isOpen(at: place) == !isIn, canFold(state) {
      return .fold(listing.row(at: place).id)
    }
    guard program == nil || followsRows(state) else {
      return nil
    }
    if isIn {
      return place + 1 < listing.rows.count && listing.parent(of: place + 1) == place
        ? .select(listing.row(at: place + 1).id) : nil
    }
    return listing.parent(of: place).map { .select(listing.row(at: $0).id) }
  }

  private func going(_ isIn: Bool, _ state: inout SearchPanelViewState) {
    guard state.listing.place(of: state.pending) != nil else {
      return
    }
    state.keyMoves &+= 1
    switch stepping(in: isIn, state) {
    case .fold(let id): fold(id, &state)
    case .select(let id): select(id, &state)
    case nil: break
    }
  }

  /// Opens or closes the folder `id`. A folder that closes over the selected row takes the
  /// selection.
  private func fold(_ id: String, _ state: inout SearchPanelViewState) {
    guard canFold(state), let place = state.listing.place(of: id),
      let isOpen = state.listing.isOpen(at: place),
      let sent = state.listing.row(at: place).isOpen
    else {
      return
    }
    let selected = state.pending
    if let program {
      state.expand(id, !isOpen, in: program)
    } else {
      state.folds[id] = SearchPanelViewState.Fold(isOpen: !isOpen, sent: sent)
    }
    toggled?(id)
    list(&state)
    if isOpen, let selected, state.listing.place(of: selected) == nil,
      program == nil || followsRows(state)
    {
      state.standIn = id
      state.isStandInReported = true
      state.standInCause = .rowWent
      state.ask(id)
      tellSelected(id, &state)
    }
  }
}

// MARK: - Parts

extension SearchPanelControl {
  /// The member of `ids` that is `step` places from `id`, no further than either end.
  private static func neighbour(of id: String?, by step: Int, in ids: [String]) -> String?
  {
    guard !ids.isEmpty else {
      return nil
    }
    guard let place = id.flatMap(ids.firstIndex) else {
      return step > 0 ? ids.first : ids.last
    }
    return ids[min(max(place + step, 0), ids.count - 1)]
  }

  /// The scope a step from `id` goes to, past those that are disabled. From one that is
  /// disabled itself, it is the nearest on that side.
  private func nextScope(from id: String?, by step: Int) -> String? {
    var ids = scopes.filter { $0.disabled == nil }.map(\.id)
    if let place = scopes.firstIndex(where: { $0.id == id }),
      scopes[place].disabled != nil
    {
      let side = step > 0 ? scopes[place...] : scopes[...place]
      ids = side.filter { $0.disabled == nil }.map(\.id)
    }
    return Self.neighbour(of: id, by: step, in: ids)
  }

  /// Reports the scope, the tab or the chip a person chose. Keys go on from the one
  /// reported last, though the program has not drawn it yet.
  private func choose(_ event: SearchPanelEvent, _ state: inout SearchPanelViewState) {
    let scopeIDs = scopes.filter { $0.disabled == nil }.map(\.id)
    // A program has the last word on what it was told, and is asked for it.
    let pendingScope =
      program.map { $0.scope?.read() } ?? state.askedScope.values.last ?? scope
    let pendingTab = program.map { $0.tab?.read() } ?? state.askedTab.values.last ?? tab
    switch event {
    case .scope(let id) where scopeIDs.contains(id) && id != pendingScope:
      if let program {
        program.scope?.write(id)
      } else {
        state.askedScope.ask(id)
      }
      scoped?(id)
    case .stepScope(let step):
      if let id = nextScope(from: pendingScope, by: step) {
        choose(.scope(id), &state)
      }
    case .tab(let id) where tabs.contains { $0.id == id } && id != pendingTab:
      if let program {
        program.tab?.write(id)
      } else {
        state.askedTab.ask(id)
      }
      tabbed?(id)
    case .stepTab(let step):
      if let id = Self.neighbour(of: pendingTab, by: step, in: tabs.map(\.id)) {
        choose(.tab(id), &state)
      }
    case .stepChip(let step, let hasMore):
      let ids = strip?.items.map(\.id) ?? []
      // The control for the chips with no room stands after the last one.
      let wasOnMore = hasMore && state.isOnStripMore
      state.isOnStripMore = hasMore && step > 0 && (wasOnMore || state.chip == ids.last)
      if !wasOnMore {
        state.chip = Self.neighbour(of: state.chip, by: step, in: ids)
      }
    case .toggle(let id):
      if let id = id ?? state.chip, strip?.items.contains(where: { $0.id == id }) == true
      {
        state.chip = id
        state.isOnStripMore = false
        toggled?(id)
      }
    default:
      break
    }
  }

  private func openMenu(
    _ kind: SearchPanelMenu.Kind, _ rows: [String], sheet: TerminalSize,
    _ state: inout SearchPanelViewState
  ) {
    var menu = SearchPanelMenu(kind: kind, rows: rows, sheet: sheet)
    let choices = menuChoices(menu, state)
    let chosen = scope.map { SearchPanelMenuRow.scope($0).id }
    menu.cursor = choices.first { kind == .head && $0 == chosen } ?? choices.first
    state.isOnStripMore = state.isOnStripMore || kind == .strip
    state.menu = menu
  }

  /// The ids of the rows of `menu` that can be chosen.
  private func menuChoices(_ menu: SearchPanelMenu, _ state: SearchPanelViewState)
    -> [String]
  {
    switch menu.kind {
    case .tabs:
      return tabs.map(\.id).filter(menu.rows.contains)
    case .head, .strip:
      let actions = shownActions(state)
      return menu.rows.filter { row in
        switch SearchPanelMenuRow(row) {
        case .scope(let id): scopes.contains { $0.id == id && $0.disabled == nil }
        case .tab(let id): tabs.contains { $0.id == id }
        case .chip(let id): strip?.items.contains { $0.id == id } == true
        case .action(let id): actions.contains { $0.id == id && $0.disabled == nil }
        case nil: false
        }
      }
    }
  }

  /// Does what the row `id` of the menu of `kind` stands for.
  private func chooseInMenu(
    _ id: String, of kind: SearchPanelMenu.Kind, byEnter: Bool,
    _ state: inout SearchPanelViewState
  ) {
    guard kind != .tabs else {
      choose(.tab(id), &state)
      return
    }
    switch SearchPanelMenuRow(id) {
    case .scope(let scope): choose(.scope(scope), &state)
    case .tab(let tab): choose(.tab(tab), &state)
    case .chip(let chip): choose(.toggle(chip), &state)
    case .action(let action): perform(action, byEnter: byEnter, &state)
    case nil: break
    }
  }

  /// Takes what the menu over the sheet and its keys send, which comes before all else.
  private func receiveInMenu(
    _ event: DescribedEvent, _ state: inout SearchPanelViewState
  ) -> EventDisposition {
    guard var menu = state.menu else {
      return .ignored
    }
    let choices = menuChoices(menu, state)
    var menuEvent = OwnedMenuEvent(event)
    let isByEnter = event.name == SearchPanelMenu.enterName
    if isByEnter, case .string(let id)? = event.value {
      menuEvent = .select(id)
    }
    switch menuEvent {
    case .consume?:
      return .handled
    case .move(let step)?:
      menu.move(step, enabled: choices)
    case .point(let id)?:
      menu.cursor = choices.contains(id) ? id : menu.cursor
    case .select(let id)?:
      state.menu = nil
      reportStandIn(&state)
      chooseInMenu(id, of: menu.kind, byEnter: isByEnter, &state)
      return .handled
    case .more?, .toggle?, nil:
      if event.name == "page", case .integer(let rows)? = event.value {
        menu.page(rows, enabled: choices)
      } else if [MenuEvent.close, MenuEvent.escape, MenuEvent.lost].contains(event) {
        state.menu = nil
        return .handled
      } else {
        return .ignored
      }
    }
    state.menu = menu
    return .handled
  }
}

extension SearchPanelButton {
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
