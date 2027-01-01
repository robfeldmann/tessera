import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// How a program answers a picker that asks before it removes a row.
private struct Manner: Sendable, CustomTestStringConvertible {
  enum Selecting: CaseIterable {
    /// Selects the row it is told of, listed or not.
    case takesAny
    case takesListed
    case refuses
  }

  static let all = [false, true].flatMap { isLate in
    [false, true].flatMap { ignoresCancel in
      [false, true].flatMap { namesRow in
        Selecting.allCases.flatMap { selecting in
          [false, true].map { keepsSelection in
            Self(
              isLate: isLate, ignoresCancel: ignoresCancel, namesRow: namesRow,
              selecting: selecting, keepsSelection: keepsSelection)
          }
        }
      }
    }
  }

  /// Whether it takes what it is told later, one report at a time.
  var isLate = false
  var ignoresCancel = false
  /// Whether the question names the row the program has selected.
  var namesRow = true
  var selecting = Selecting.takesAny
  /// Whether its selection stays on a row it took away itself.
  var keepsSelection = false

  var testDescription: String {
    [
      isLate ? "late" : "prompt", ignoresCancel ? "ignores cancel" : "",
      namesRow ? "names the row" : "fixed text", "\(selecting)",
      keepsSelection ? "keeps its selection" : "",
    ].filter { !$0.isEmpty }.joined(separator: ", ")
  }
}

/// The rows of a program and what it says of them.
private struct Pets: Hashable {
  static let all = ["ant", "bee", "cat", "dog"]
  private static let items = Dictionary(
    uniqueKeysWithValues: all.map {
      ($0, SearchPanelRow(Spans(stringLiteral: $0), id: $0))
    })
  private static let question = SearchPanelConfirm("Remove it?")
  private static let questions = Dictionary(
    uniqueKeysWithValues: all.map {
      ($0, SearchPanelConfirm("Remove \(Spans(stringLiteral: $0))?"))
    })
  private static let actions = [
    SearchPanelButton("Remove", id: "remove").keyboardShortcut("ctrl", "d"),
    SearchPanelButton("Refresh", id: "refresh").keyboardShortcut("ctrl", "r"),
  ]

  var ids = all
  var selection = "bee"
  var isAsking = false
  var isLoading = false

  func picker(_ manner: Manner) -> SearchPanelControl<EmptyView> {
    var picker = SearchPanelControl(
      items: ids.compactMap { Self.items[$0] }, selection: selection
    )
    .actions(Self.actions)
    if isLoading {
      picker = picker.state(.loading)
    }
    if isAsking {
      picker = picker.confirm(manner.namesRow ? Self.questions[selection] : Self.question)
    }
    return picker
  }

  /// Takes `id` away. The selection goes to the next row, else the one before.
  mutating func remove(_ id: String, keepingSelection: Bool = false) {
    guard let place = ids.firstIndex(of: id) else {
      return
    }
    ids.remove(at: place)
    if selection == id, !keepingSelection, !ids.isEmpty {
      selection = ids[min(place, ids.count - 1)]
    }
  }
}

/// A picker and its program, some way into an order of steps.
private struct Walk {
  enum Step: Hashable {
    /// A key, and whether a frame is drawn before the next step.
    case key(Key, isDrawn: Bool)
    case programHandles, programRemovesRow, rowComesBack, loading, programSelects

    enum Key: CaseIterable {
      case ask, down, enter, escape, press, refresh
    }

    static let all =
      [true, false].flatMap { isDrawn in
        Key.allCases.map { Self.key($0, isDrawn: isDrawn) }
      } + [.programHandles, .programRemovesRow, .rowComesBack, .loading, .programSelects]
  }

  enum Report: Hashable {
    case select(String)
    case ask, cancel
    /// With the row the question was drawn on.
    case ok(String?)

    var selected: String? {
      if case .select(let row) = self { row } else { nil }
    }

    var isOK: Bool {
      if case .ok = self { true } else { false }
    }
  }

  struct Removal: Hashable {
    var row: String
    var question: String?
  }

  struct Point: Hashable {
    var pets: Pets
    var shown: Pets
    var queue: [Report]
    var questioned: String?
    var removed: [Removal]
    var moved: String?
    var isUnclear: Bool
    var misled: String?
    var state: SearchPanelViewState

    func hash(into hasher: inout Hasher) {
      hasher.combine(pets)
      hasher.combine(shown)
      hasher.combine(queue)
      hasher.combine(questioned)
      hasher.combine(moved)
      hasher.combine(isUnclear)
      hasher.combine(misled)
      hasher.combine(state.asked.values)
      hasher.combine(state.followsAsked)
      hasher.combine(state.standInCause)
      hasher.combine(state.standIn)
      hasher.combine(state.isStandInReported)
      hasher.combine(state.question?.row)
      hasher.combine(state.question?.isAnswered)
      hasher.combine(state.question?.isCancelled)
      hasher.combine(state.place)
    }
  }

  let manner: Manner
  private(set) var pets = Pets()
  /// The program as it was at the last frame.
  private var shown = Pets()
  private var state = SearchPanelViewState()
  private(set) var queue: [Report] = []
  private(set) var questioned: String?
  /// The row drawn selected at the last frame.
  private var drawn: String?
  /// The row a person moved to last, until the program answers.
  private var moved: String?
  /// Whether the program passed over ``moved``, or went to a row by itself with reports on
  /// their way. A picker cannot tell either from an answer, so Enter may take the row drawn.
  private var isUnclear = false
  /// The row Enter activated in place of the one it should.
  private(set) var misled: String?
  /// The rows an `ok` took away, each with the row its question was drawn on.
  private(set) var removed: [Removal] = []
  private(set) var steps: [Step] = []

  /// What decides all that can follow.
  var point: Point {
    var state = state
    // These follow from the rows that were sent, and are equal only to themselves.
    state.catalog = .empty
    state.listing = .empty
    return Point(
      pets: pets, shown: shown, queue: queue, questioned: questioned, removed: removed,
      moved: moved, isUnclear: isUnclear && (moved != nil || hasSelects), misled: misled,
      state: state)
  }

  private var hasSelects: Bool {
    queue.contains { $0.selected != nil }
  }

  /// Whether an `ok` is on its way, and the program may not select the row in question again
  /// before it takes it. An `ok` names no row, so no picker can keep it off a row that such a
  /// program goes to by itself.
  private var isTooLate: Bool {
    guard let place = queue.firstIndex(where: \.isOK) else {
      return false
    }
    return manner.selecting == .refuses || place == 0
  }

  init(_ manner: Manner) {
    self.manner = manner
    draw()
  }

  /// The walk after `step`, `nil` when the step does nothing here or no rule can hold for it.
  func after(_ step: Step) -> Self? {
    var next = self
    next.removed = []
    next.steps.append(step)
    switch step {
    case .key(let key, let isDrawn):
      guard let event = event(of: key) else {
        return nil
      }
      next.receive(event)
      if isDrawn {
        next.draw()
      }
      return next
    case .programHandles:
      guard !queue.isEmpty else {
        return nil
      }
      next.handle()
    case .programRemovesRow:
      let row = questioned ?? pets.selection
      guard pets.ids.count > 1, pets.ids.contains(row), !isTooLate,
        manner.selecting != .takesListed || !queue.contains(where: \.isOK)
      else {
        return nil
      }
      next.pets.remove(row, keepingSelection: manner.keepsSelection)
      next.isUnclear = isUnclear || next.pets.selection != pets.selection
    case .rowComesBack:
      guard pets.ids != Pets.all else {
        return nil
      }
      next.pets.ids = Pets.all
    case .loading:
      next.pets.isLoading.toggle()
    case .programSelects:
      let place = pets.ids.firstIndex(of: pets.selection) ?? -1
      guard !isTooLate else {
        return nil
      }
      next.pets.selection = pets.ids[(place + 1) % pets.ids.count]
      next.isUnclear = true
    }
    next.draw()
    return next
  }

  /// What `key` does on the last frame.
  private func event(of key: Step.Key) -> SearchPanelEvent? {
    switch key {
    case .ask: questioned == nil ? .action("remove") : nil
    case .refresh: questioned == nil ? .action("refresh") : nil
    case .down: questioned == nil && !shown.isLoading ? .move(1) : nil
    case .enter:
      if questioned != nil {
        .confirm(isOK: true)
      } else {
        shown.isLoading ? nil : .activate(nil)
      }
    case .escape: questioned == nil ? nil : .confirm(isOK: false)
    case .press:
      questioned == nil && !shown.isLoading
        ? .activate(shown.ids[shown.ids.count - 1]) : nil
    }
  }

  private mutating func receive(_ event: SearchPanelEvent) {
    var reports: [Report] = []
    var activated: String?
    let question = questioned
    _ = shown.picker(manner)
      .onActivate { activated = $0 }
      .onSelect { reports.append(.select($0)) }
      .onAction {
        switch $0 {
        case "remove": reports.append(.ask)
        case "ok": reports.append(.ok(question))
        case "cancel": reports.append(.cancel)
        default: break
        }
      }
      .receive(event.described, state: &state)
    forgetLooks()
    follow(event, selected: reports.lazy.compactMap(\.selected).last, activated)
    queue += reports
    if !manner.isLate {
      handleAll()
    }
  }

  /// Keeps where a person moved to, and checks that Enter activates that row or the one drawn
  /// selected.
  private mutating func follow(
    _ event: SearchPanelEvent, selected: String?, _ activated: String?
  ) {
    if let selected {
      let isMove =
        switch event {
        case .activate(.some), .move: true
        default: false
        }
      moved = isMove && selected != drawn ? selected : nil
      isUnclear = isUnclear && hasSelects
    }
    guard case .activate(nil) = event, !shown.isLoading else {
      return
    }
    let expected = moved.flatMap { shown.ids.contains($0) ? $0 : nil } ?? drawn
    if activated != expected, !isUnclear || activated != drawn {
      misled = "Enter activates \(activated ?? "none"), not \(expected ?? "none")"
    }
  }

  private mutating func handleAll() {
    while !queue.isEmpty {
      handle()
    }
  }

  private mutating func handle() {
    switch queue.removeFirst() {
    case .select(let id):
      switch manner.selecting {
      case .takesAny: pets.selection = id
      case .takesListed: pets.selection = pets.ids.contains(id) ? id : pets.selection
      case .refuses: break
      }
      isUnclear = isUnclear || id == moved && pets.selection != id
    case .ask: pets.isAsking = true
    case .cancel: pets.isAsking = pets.isAsking && manner.ignoresCancel
    case .ok(let question):
      if pets.ids.count > 1, pets.ids.contains(pets.selection) {
        removed.append(Removal(row: pets.selection, question: question))
        isUnclear = true
        pets.remove(pets.selection)
      }
      pets.isAsking = false
    }
  }

  /// Drops what the lines of the list follow and no question does, which would tell apart
  /// walks that go on the same.
  private mutating func forgetLooks() {
    state.keyMoves = 0
    state.heldLines = nil
  }

  private mutating func draw() {
    var picker = pets.picker(manner)
    picker.reconcile(&state, isFocused: true)
    forgetLooks()
    shown = pets
    drawn = state.selected
    if pets.selection == moved {
      moved = nil
    }
    questioned = nil
    if pets.isAsking {
      picker.viewState = state
      questioned = picker.face.questioned
    }
  }

  /// The rows an `ok` took away once the program has caught up with `steps`.
  func removals(after steps: [Step]) -> [String] {
    var (walk, rows) = (self, [String]())
    for step in steps {
      guard let next = walk.after(step) else {
        Issue.record("\(step) does nothing after \(walk.steps)")
        return rows
      }
      walk = next
      rows += walk.removed.map(\.row)
    }
    walk.removed = []
    walk.handleAll()
    return rows + walk.removed.map(\.row)
  }

  /// What goes wrong when the program catches up from here, and a person then asks about its
  /// row and answers, if anything.
  func problem() -> String? {
    if let misled {
      return misled
    }
    var next = self
    next.handleAll()
    if let wrong = next.removed.first(where: { $0.row != $0.question }) {
      return "removed \(wrong.row), asked about \(wrong.question ?? "none")"
    }
    next.pets.isLoading = false
    next.draw()
    if next.questioned != nil {
      next.receive(.confirm(isOK: false))
      next.handleAll()
      next.draw()
    }
    let row = next.pets.selection
    guard next.pets.ids.count > 1, next.pets.ids.contains(row) else {
      return nil
    }
    if next.questioned == nil {
      next.receive(.action("remove"))
      next.handleAll()
      next.draw()
    }
    let asked = next.pets.selection
    guard next.questioned == asked else {
      return "asks no more about \(asked)"
    }
    next.removed = []
    next.receive(.confirm(isOK: true))
    next.handleAll()
    return next.removed.map(\.row) == [asked] ? nil : "ok does not remove \(asked)"
  }
}

private let ask = Walk.Step.key(.ask, isDrawn: true)
private let down = Walk.Step.key(.down, isDrawn: true)
private let enter = Walk.Step.key(.enter, isDrawn: true)
private let refresh = Walk.Step.key(.refresh, isDrawn: true)

@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel question in every order` {
  /// Every order of this many steps is tried. Orders that come to the same picker and
  /// program go on as one.
  private static let length = 6

  @Test
  func `ok comes for the row in question or not at all`() {
    let (late, fixed) = (Manner(isLate: true), Manner(namesRow: false))
    let lateFixed = Manner(isLate: true, namesRow: false)
    let keeps = Manner(keepsSelection: true)
    let lateKeeps = Manner(isLate: true, keepsSelection: true)
    let reload: [Walk.Step] = [
      ask, .loading, .programRemovesRow, .rowComesBack, .loading, enter,
    ]
    let cases: [(Manner, [Walk.Step], [String])] = [
      // The program is asked, and has yet to take the row a person went to.
      (late, [ask, down, .programHandles, enter], ["bee"]),
      (lateFixed, [ask, down, .programHandles, enter], ["bee"]),
      (lateFixed, [ask, down, .programHandles, .programHandles, enter], []),
      // The row is missing from half a reload.
      (keeps, reload, ["bee"]),
      (fixed, reload, []),
      // The row goes, and another action comes before the program takes the `cancel`.
      (lateKeeps, [ask, .programHandles, .programRemovesRow, refresh, enter], []),
      (lateKeeps, [ask, .programHandles, .programRemovesRow, ask, enter], []),
      // The program goes to another row by itself.
      (fixed, [ask, .programSelects, enter], []),
      // Enter comes twice before the program closes the question.
      (late, [ask, .programHandles, enter, enter], ["bee"]),
    ]
    for (manner, steps, rows) in cases {
      #expect(Walk(manner).removals(after: steps) == rows, "\(manner): \(steps)")
    }
  }

  @Test(arguments: Manner.all)
  private func
    `ok takes away only the row in question, and a question can be asked again`(
      _ manner: Manner
    )
  {
    var ends = [Walk(manner)]
    var seen: Set = [ends[0].point]
    for _ in 0..<Self.length {
      var next: [Walk] = []
      for end in ends {
        for walk in Walk.Step.all.lazy.compactMap(end.after) {
          guard seen.insert(walk.point).inserted else {
            continue
          }
          next.append(walk)
          if let problem = walk.problem() {
            Issue.record("\(walk.steps) \(problem)")
            return
          }
        }
      }
      ends = next
    }
  }
}
