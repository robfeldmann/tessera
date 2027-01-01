@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput

/// A question along the bottom of the window that waits for an answer: a strip that asks
/// before a change, with a button that makes the change and a Cancel button.
///
/// ```swift
/// Confirm("Delete the branch?", isPresented: $asking, action: "Delete", role: .destructive) {
///   delete()
/// }
/// ```
///
/// It goes in a layer on the bottom edge of the window, above every modal overlay already
/// open, so where you write it in the tree it occupies no cells. Present it with a binding,
/// which is `false` again once it is answered or cancelled. An answer runs the action, or
/// ``onCancel(_:)``, whatever the binding does with that. A confirm written without one
/// asks for as long as it is in the tree: once answered it is closed, until it leaves the
/// tree or asks something else.
///
/// The confirm takes the keyboard while it shows, and gives focus back to the view that had
/// it. One of its two buttons is highlighted: Left and Right move the highlight to the
/// button on that side, Tab and Shift-Tab move it to the other button, and Enter presses
/// the highlighted one. The confirming button's key, `y` unless the program gives another,
/// confirms, and Esc cancels, wherever the highlight is. A key held down answers once. An
/// Enter that comes soon after another does nothing where the terminal reports no key
/// releases, so the Enter that opened the question, held, does not answer it: see
/// <doc:HeldKeysAndClicks>. Every other key is taken and does nothing, so nothing under the
/// confirm moves while it asks; Ctrl-C alone passes, as it passes every view that takes
/// the keys. Left and Right stop at the ends. A press outside the confirm cancels it, as
/// Esc does, and is taken, so the press reaches nothing under it; the wheel is taken too,
/// over the confirm and outside it. A press that comes soon after another, on a button or
/// outside, answers nothing, so the double click that opened the question does not answer
/// it. A destructive confirm's key also waits where the terminal reports no key releases.
///
/// Where the views around the confirm are disabled, the confirming button is disabled with
/// them and its keys do nothing: the confirm still shows, blocks the page, and answers no.
///
/// An ordinary ask has the accent tone and a `primary` confirming button, a solid accent
/// chip, and the highlight starts on that button. A destructive ask has the error tone and
/// a `danger` button drawn as a solid `destructive` chip, and the highlight starts on
/// Cancel, so Enter alone never destroys. The question's and the buttons' rows take the
/// tone's faint fill. With no colour the row is reverse video and the confirming button
/// draws without it, bold between brackets. The highlighted button has the `focus` cursor
/// before it, `❯` or `>` in ASCII, and the other a blank cell; the cursor alone marks it,
/// so the two differ without colour.
///
/// The strip is a ``Status`` of two segments, the question after its icon and the two
/// buttons, with a rule above them. Where the whole question does not fit beside the
/// buttons, it takes rows of its own above them, in place of the rule, and wraps. Where the
/// two buttons do not fit one row, they take a row each, and then drop their keys and wrap
/// their labels. Where the window has too few rows, the question is cut with `…` and the
/// buttons stay. The highlight starts again when the question, the item or the tone
/// changes, and after an answer. A confirm with neither a question nor an action is not presented.
public struct Confirm: InteractiveKind, StatefulView, StyledView {
  package static var role: String { "confirm" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("question", \.question),
      KindProp("action", \.action),
      KindProp("keyboardShortcut", \.keys),
      KindProp("destructive", \.isDestructive),
    ]
  }

  /// The question.
  package var question: Spans
  /// The title of the button that makes the change.
  package var action: String
  /// The keys of the chord that confirms, drawn on the confirming button.
  package var keys: [String] = ["y"]
  /// Whether the change destroys something: the error tone, a `danger` button, and the
  /// highlight starting on Cancel.
  package var isDestructive: Bool
  /// Whether the confirm is open, when the program presents it with a binding.
  private var presented: Binding<Bool>?
  private let confirmed: (() -> Void)?
  private var cancelled: (() -> Void)?
  /// What the confirm is about, when it is presented for an item.
  private var itemID: AnyHashable?

  /// The highlighted button, which the graph holds per node.
  package var viewState = ConfirmState()

  /// The words of the environment the view sits in.
  var wording = Wording()
  /// Whether the views around let the change be made. Where they do not, the confirm can
  /// only be cancelled.
  private var isEnabled = true

  private var tone: Tone { isDestructive ? .error : .accent }

  private var ask: ConfirmState.Ask {
    ConfirmState.Ask(question: question, isDestructive: isDestructive, item: itemID)
  }

  private var isOpen: Bool {
    isOpen(after: viewState.record)
  }

  public var body: some View {
    EnvironmentReader { environment in
      EmptyView().layer(
        isOpen: isOpen,
        policy: .exclusive,
        placement: .screen(.bottom),
        // The legend lists the confirm's own Escape, as Cancel.
        closes: false,
        asksQuestion: true,
        answersWhileDisabled: true,
        closeEvent: { reason in
          switch reason {
          case .escape, .outsidePress: ConfirmEvent.cancel.described
          // A question whose place in the tree is hidden has no answer.
          case .anchorHidden, .press: DescribedEvent(name: "hidden")
          }
        },
        content: {
          // A confirm about another item is another strip.
          strip(in: environment).id(itemID)
        }
      )
    }
  }

  /// A confirm that asks `question` before the change its `action` button makes, calling
  /// `perform` when it is confirmed. With `isPresented` it is open while that is `true`.
  /// The `destructive` role says the change destroys something.
  public init(
    _ question: some SpansConvertible, isPresented: Binding<Bool>? = nil, action: String,
    role: ButtonRole? = nil, perform: @escaping () -> Void
  ) {
    self.question = question.spans
    presented = isPresented
    self.action = action
    isDestructive = role == .destructive
    confirmed = perform
  }

  /// A confirm about the value of `item`, open while it has one, that asks `question` of
  /// it and calls `perform` with it when it is confirmed. Every answer sets `item` to
  /// `nil`.
  public init<Item: Identifiable, Question: SpansConvertible>(
    item: Binding<Item?>, action: String, role: ButtonRole? = nil,
    question: (Item) -> Question, perform: @escaping (Item) -> Void
  ) {
    self.init(
      item.wrappedValue.map { question($0).spans } ?? "".spans, about: item,
      action: action, role: role, perform: perform)
  }

  /// A confirm about the value of `item`, open while it has one, that asks `question`
  /// whatever the value and calls `perform` with it when it is confirmed. Every answer
  /// sets `item` to `nil`.
  public init<Item: Identifiable>(
    _ question: some SpansConvertible, item: Binding<Item?>, action: String,
    role: ButtonRole? = nil, perform: @escaping (Item) -> Void
  ) {
    self.init(question.spans, about: item, action: action, role: role, perform: perform)
  }

  private init<Item: Identifiable>(
    _ question: Spans, about item: Binding<Item?>, action: String, role: ButtonRole?,
    perform: @escaping (Item) -> Void
  ) {
    let value = item.wrappedValue
    self.question = question
    presented = _isPresented(item)
    itemID = value.map { AnyHashable($0.id) }
    self.action = action
    isDestructive = role == .destructive
    // The item as it was asked about: answering takes it from the binding first.
    confirmed = value.map { value in { perform(value) } }
  }

  /// This confirm confirming on the key `first`, or on the chord of `first` and `more`.
  ///
  /// The chord must be one the confirm can read, a named key such as `f5` or a single
  /// character, and not one it keeps for itself: Left, Right, Tab, Enter or Esc.
  public func keyboardShortcut(_ first: String, _ more: String...) -> Self {
    keyboardShortcut([first] + more)
  }

  /// This confirm confirming on the chord `keys`, under the same rule.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    precondition(
      !Self.refuses(keys),
      "A confirm cannot confirm on \"\(keys.joined(separator: "-"))\": it keeps the key "
        + "or cannot read it.")
    return setting(\.keys, keys)
  }

  /// This confirm calling `perform` when it is cancelled, by Cancel, Esc or a press
  /// outside it. The answer runs it whatever the binding does; a program that sets the
  /// binding itself answers nothing and runs neither this nor the confirming action.
  public func onCancel(_ perform: @escaping () -> Void) -> Self {
    var copy = self
    copy.cancelled = perform
    return copy
  }

  /// Whether the confirm asks, given the answers of `record`.
  private func isOpen(after record: ConfirmRecord) -> Bool {
    guard !question.plainText.isEmpty || !action.isEmpty else {
      return false
    }
    return presented?.wrappedValue ?? (record.answered != ask)
  }

  private func strip(in environment: EnvironmentValues) -> some View {
    Status {
      StatusItem(question, icon: .warning).tone(tone).wrapping()
      StatusItem {
        _ConfirmButtonsLayout {
          choice(.confirm, in: environment)
          choice(.cancel, in: environment)
        }
        .environment(\.wrapsButtonLabels, true)
      }
    }
    .filled(.faint(tone.role))
    .stacking()
    // Cancel is the way out, so it works where the rest is disabled.
    .environment(\.restoresEnabled, true)
  }

  /// The button that is highlighted, given the one the person moved to.
  private func highlighted(_ choice: ConfirmChoice) -> ConfirmChoice {
    isEnabled ? choice : .cancel
  }

  /// The button `choice` stands for, after the cursor while it is highlighted.
  private func choice(
    _ choice: ConfirmChoice, in environment: EnvironmentValues
  ) -> some View {
    let cursor = GlyphMark.cursor.glyph(in: environment.charset).text
    let mark = highlighted(viewState.highlighted) == choice ? cursor : " "
    return HStack(alignment: .top, spacing: 1) {
      TextRows(mark).style(environment.styleRoles[.focus]).frame(width: 1)
      switch choice {
      case .confirm:
        Button(action, role: isDestructive ? .destructive : .primary) {
          answer(.confirm, in: viewState.record)
        }
        .disabled(!isEnabled)
        .solid()
        .keyboardShortcut(keys)
        // The confirm declares both keys itself, and takes each once a press.
        .setting(\.bindsKey, false)
        .setting(\.answersQuestion, true)
      case .cancel:
        Button(wording.confirm.cancel) { answer(.cancel, in: viewState.record) }
          .ownStyle(.plain)
          .keyboardShortcut("esc")
          .setting(\.bindsKey, false)
          .setting(\.answersQuestion, true)
      }
    }
  }

  /// Closes the confirm and calls what the program gave for `choice`.
  private func answer(_ choice: ConfirmChoice, in record: ConfirmRecord) {
    // A second answer that arrives before the next frame finds the confirm closed.
    guard isOpen(after: record), choice == highlighted(choice) else {
      return
    }
    record.answered = ask
    record.count += 1
    presented?.wrappedValue = false
    switch choice {
    case .confirm: confirmed?()
    case .cancel: cancelled?()
    }
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
    isEnabled = environment.isEnabled
  }
}

// MARK: - Layout

/// A confirm's two buttons: one row with a blank cell between them where both fit it
/// whole, and else a row each, where one too long for its row wraps its label. Where the
/// rows offered cannot hold both, the later button keeps its own and the earlier label is
/// cut to the rest.
private struct _ConfirmButtonsLayout: Layout, Equatable {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let sizes = sizes(in: proposal, subviews: subviews)
    return isStacked(proposal.width, subviews: subviews)
      ? TerminalSize(
        columns: sizes.map(\.columns).max() ?? 0, rows: sizes.map(\.rows).reduce(0, +))
      : TerminalSize(
        columns: sizes.map(\.columns).reduce(max(sizes.count - 1, 0), +),
        rows: sizes.map(\.rows).max() ?? 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let width = bounds.size.columns
    let isStacked = isStacked(width, subviews: subviews)
    var column = bounds.origin.column
    var row = bounds.origin.row
    let offer = ProposedSize(width: width, height: bounds.size.rows)
    for (subview, size) in zip(subviews, sizes(in: offer, subviews: subviews)) {
      subview.place(
        at: TerminalPosition(column: column, row: row),
        proposal: ProposedSize(width: size.columns, height: size.rows))
      if isStacked {
        row += size.rows
      } else {
        column += size.columns + 1
      }
    }
  }

  private func isStacked(_ width: Int?, subviews: Subviews) -> Bool {
    guard let width else {
      return false
    }
    let ideal = ProposedSize(width: nil, height: nil)
    let natural = subviews.map { $0.sizeThatFits(ideal).columns }
    return natural.reduce(max(natural.count - 1, 0), +) > width
  }

  private func sizes(in proposal: ProposedSize, subviews: Subviews) -> [TerminalSize] {
    let stacked = isStacked(proposal.width, subviews: subviews)
    let offered = ProposedSize(width: stacked ? proposal.width : nil, height: nil)
    var sizes = subviews.map { $0.sizeThatFits(offered) }
    guard stacked, let height = proposal.height, let first = sizes.first else {
      return sizes
    }
    let rest = sizes.dropFirst().map(\.rows).reduce(0, +)
    sizes[0] = TerminalSize(
      columns: first.columns, rows: min(first.rows, max(height - rest, 1)))
    return sizes
  }
}

// MARK: - Interaction

extension Confirm {
  /// The keys that move the highlight, press it and cancel, which no program's key may
  /// take.
  private static let reservedKeys = [
    KeyPattern(.left), KeyPattern(.right), KeyPattern(.tab), KeyPattern(.enter),
    KeyPattern(.escape),
  ]

  /// The keys that move the highlight and press a button; the buttons draw their own keys,
  /// so the legend leaves those out.
  package var keyBindings: [KeyDeclaration] {
    guard isOpen else {
      return []
    }
    var declarations = [
      KeyDeclaration(
        KeyPattern(.left), label: wording.legend.move,
        event: ConfirmEvent.highlight(.confirm).described, priority: 510),
      KeyDeclaration(
        KeyPattern(.right), label: wording.legend.move,
        event: ConfirmEvent.highlight(.cancel).described, priority: 510, isListed: false),
      KeyDeclaration(
        KeyPattern(.tab), label: wording.legend.next, event: ConfirmEvent.other.described,
        isListed: false),
      KeyDeclaration(
        KeyPattern(.tab, modifiers: .shift), label: wording.legend.next,
        event: ConfirmEvent.other.described, isListed: false),
      KeyDeclaration(
        KeyPattern(.enter), label: wording.legend.press,
        event: ConfirmEvent.press.described,
        priority: 520, actsOnce: true, waitsForPause: true),
    ]
    if isEnabled, let key = KeyPattern(chord: keys) {
      declarations.append(
        KeyDeclaration(
          key, label: wording.legend.buttonTitle(action),
          event: ConfirmEvent.confirm.described,
          priority: 530, isDrawn: true, actsOnce: true,
          // A key held down where no release says so confirms nothing that destroys.
          waitsForPause: isDestructive))
    }
    declarations.append(
      KeyDeclaration(
        KeyPattern(.escape), label: wording.legend.cancel,
        event: ConfirmEvent.cancel.described,
        priority: 530, isDrawn: true))
    return declarations
  }

  /// The wheel, which the confirm takes and does nothing with.
  package var pointerEvents: PointerInterest { [.wheel] }

  package var stateDescription: [String: DescriptionValue] {
    ["highlighted": .string(viewState.highlighted.rawValue)]
  }

  /// Whether the confirm refuses the chord as its confirming key: a key it cannot read, or one
  /// it keeps for itself.
  static func refuses(_ keys: [String]) -> Bool {
    guard let pattern = KeyPattern(chord: keys) else {
      return true
    }
    return reservedKeys.contains(pattern)
  }

  package func makeViewState() -> ConfirmState {
    ConfirmState(highlighted: isDestructive ? .cancel : .confirm, ask: ask)
  }

  package func reconcile(_ state: inout ConfirmState, isFocused: Bool) {
    let record = state.record
    let isNewAsk = state.ask != ask
    if isNewAsk || presented != nil {
      // An answer closes a confirm with no binding only while it asks the same thing.
      record.answered = nil
    }
    if isNewAsk || state.answers != record.count || presented?.wrappedValue == false {
      state = makeViewState()
      state.record = record
      state.answers = record.count
    }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .scroll: ConfirmEvent.wheel.described
    default: nil
    }
  }

  package func receive(_ event: DescribedEvent, state: inout ConfirmState)
    -> EventDisposition
  {
    guard let event = ConfirmEvent(event) else {
      return .ignored
    }
    switch event {
    case .highlight(let choice):
      state.highlighted = choice
    case .other:
      state.highlighted = state.highlighted == .confirm ? .cancel : .confirm
    case .press:
      answer(highlighted(state.highlighted), in: state.record)
    case .confirm:
      answer(.confirm, in: state.record)
    case .cancel:
      answer(.cancel, in: state.record)
    case .wheel:
      break
    }
    return .handled
  }

}

/// One of a confirm's two buttons.
package enum ConfirmChoice: String, Equatable, Sendable {
  case cancel
  case confirm
}

/// What a confirm holds for itself: the highlighted button, the ask it was placed for, so
/// a new question or tone places it again, and the record of its answers.
package struct ConfirmState: Equatable, Sendable {
  /// A question and its tone.
  package struct Ask: Equatable, Sendable {
    var question: Spans
    var isDestructive: Bool
    /// The identity of the item asked about. Nothing writes what it holds.
    nonisolated(unsafe) var item: AnyHashable?
  }

  package var highlighted = ConfirmChoice.confirm
  var ask: Ask?
  /// The answers the highlight has been placed again for.
  var answers = 0
  var record = ConfirmRecord()

  package static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.highlighted == rhs.highlighted && lhs.ask == rhs.ask && lhs.answers == rhs.answers
      && lhs.record === rhs.record
  }
}

/// The answers a confirm has taken. A button's action writes it, which reaches no view
/// state, so it is a reference.
final class ConfirmRecord: @unchecked Sendable {
  /// What was asked when the confirm was answered.
  var answered: ConfirmState.Ask?
  /// How often it was answered.
  var count = 0
}

/// The described events a confirm takes.
enum ConfirmEvent: Equatable {
  /// Cancels, whatever is highlighted.
  case cancel
  /// Confirms, whatever is highlighted.
  case confirm
  /// Highlights a button.
  case highlight(ConfirmChoice)
  /// Highlights the button that is not highlighted.
  case other
  /// Presses the highlighted button.
  case press
  /// The wheel turned, which the confirm takes and does nothing with.
  case wheel

  var described: DescribedEvent {
    switch self {
    case .highlight(let choice):
      DescribedEvent(name: "highlight", value: .string(choice.rawValue))
    case .other: DescribedEvent(name: "other")
    case .press: DescribedEvent(name: "press")
    case .confirm: DescribedEvent(name: "confirm")
    case .cancel: DescribedEvent(name: "cancel")
    case .wheel: DescribedEvent(name: "wheel")
    }
  }

  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("highlight", .string(let raw)?):
      guard let choice = ConfirmChoice(rawValue: raw) else {
        return nil
      }
      self = .highlight(choice)
    case ("other", nil): self = .other
    case ("press", nil): self = .press
    case ("confirm", nil): self = .confirm
    case ("cancel", nil): self = .cancel
    case ("wheel", nil): self = .wheel
    default: return nil
    }
  }
}
