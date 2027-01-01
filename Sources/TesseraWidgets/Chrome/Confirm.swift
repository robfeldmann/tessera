@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalInput

/// A question in the dock that waits for an answer (`confirm`): a strip that asks before a
/// change, with a button that makes the change and a Cancel button.
///
/// The confirm takes the keyboard while it shows. One of its two buttons is highlighted:
/// Left and Right move the highlight to the button on that side, Tab and Shift-Tab move it
/// to the other button, and Enter presses the highlighted one. The confirming button's key,
/// `y` unless the program gives another, confirms, and Esc cancels, wherever the
/// highlight is. A key held down answers once. An Enter that comes soon after another does
/// nothing where the terminal reports no key releases, so the Enter that opened the question,
/// held, does not answer it: see <doc:HeldKeysAndClicks>. Every other key is taken and does
/// nothing, so nothing under the confirm moves while it asks; Ctrl-C alone passes, as it
/// passes every view that takes the keys.
/// Left and Right stop at the ends. A press outside the confirm cancels it, as Esc does,
/// and is taken, so the press reaches nothing under it; the wheel is taken too, over the
/// confirm and outside it.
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
/// A screen shows one confirm at a time: with two, the keys go to the later one, and a
/// click on either one's button is a press outside the other, which cancels it.
///
/// The strip is a ``Status`` of two segments, the question after its icon and the two
/// buttons, with a rule above them. Where the whole question does not fit beside the
/// buttons, the question takes a row of its own above the buttons, in place of the rule,
/// so the confirm takes two rows at every width; a question wider than the row is cut on
/// its row with an ellipsis. The buttons keep their size and keys, and the fill covers both
/// rows. The highlight belongs to the confirm and starts again when the question or the
/// tone changes; a button anywhere else still takes no focus.
@_spi(Kinds) public struct Confirm: InteractiveKind, StatefulView, StyledView {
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
  public var question: Spans
  /// The title of the button that makes the change.
  public var action: String
  /// The keys of the chord that confirms, drawn on the confirming button.
  public var keys: [String] = ["y"]
  /// Whether the change destroys something: the error tone, a `danger` button, and the
  /// highlight starting on Cancel.
  public var isDestructive = false

  private var confirmed: (() -> Void)?
  private var cancelled: (() -> Void)?

  /// The highlighted button, which the graph holds per node.
  package var viewState = ConfirmState()
  /// The words of the environment the view sits in.
  var wording = Wording()

  private var tone: Tone {
    isDestructive ? .error : .accent
  }

  public var body: some View {
    EnvironmentReader { environment in
      Status {
        StatusItem(question, icon: .warning)
          .tone(tone)
        StatusItem {
          HStack(alignment: .top, spacing: 1) {
            choice(.confirm, in: environment)
            choice(.cancel, in: environment)
          }
        }
      }
      .filled(.faint(tone.role))
      .stacking()
    }
  }

  /// A confirm that asks `question` before the change its `action` button makes.
  public init(_ question: some SpansConvertible, action: String) {
    self.question = question.spans
    self.action = action
  }

  /// This confirm asking before a change that destroys something when `destructive` is
  /// true.
  public func destructive(_ destructive: Bool = true) -> Self {
    setting(\.isDestructive, destructive)
  }

  /// This confirm confirming on the key `key`.
  ///
  /// `key` must name one key the confirm can read, a named key such as `f5` or a single
  /// character, and not one it keeps for itself: Left, Right, Tab, Enter or Esc.
  public func keyboardShortcut(_ key: String) -> Self {
    precondition(
      !Self.refuses(key),
      "A confirm cannot confirm on \"\(key)\": it keeps the key or cannot read it.")
    return setting(\.keys, [key])
  }

  /// This confirm calling `perform` when the change is confirmed.
  public func onConfirm(_ perform: @escaping () -> Void) -> Self {
    var copy = self
    copy.confirmed = perform
    return copy
  }

  /// This confirm calling `perform` when it is cancelled, by Cancel, Esc or a press
  /// outside it.
  public func onCancel(_ perform: @escaping () -> Void) -> Self {
    var copy = self
    copy.cancelled = perform
    return copy
  }

  /// The button `choice` stands for, after the cursor while it is highlighted.
  private func choice(_ choice: ConfirmChoice, in environment: EnvironmentValues)
    -> some View
  {
    let cursor = GlyphMark.cursor.glyph(in: environment.charset).text
    let mark = viewState.highlighted == choice ? cursor : " "
    return HStack(alignment: .top, spacing: 1) {
      TextRows(mark).style(environment.styleRoles[.focus])
        .frame(width: 1)
      switch choice {
      case .confirm:
        Button(action, role: isDestructive ? .destructive : .primary) { confirmed?() }
          .solid()
          .keyboardShortcut(keys)
      case .cancel:
        Button(wording.confirm.cancel) { cancelled?() }
          .ownStyle(.plain)
          .keyboardShortcut("esc")
      }
    }
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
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

  /// Whether the confirm takes the keys: always while it shows.
  package var capturesKeys: Bool {
    true
  }

  /// The keys that move the highlight and press a button; the buttons draw their own keys,
  /// so the legend leaves those out.
  package var keyBindings: [KeyDeclaration] {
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
    if let key = KeyPattern(chord: keys) {
      declarations.append(
        KeyDeclaration(
          key, label: wording.legend.buttonTitle(action),
          event: ConfirmEvent.confirm.described,
          priority: 530, isDrawn: true, actsOnce: true))
    }
    declarations.append(
      KeyDeclaration(
        KeyPattern(.escape), label: wording.legend.cancel,
        event: ConfirmEvent.cancel.described,
        priority: 530, isDrawn: true))
    return declarations
  }

  /// The presses outside the confirm, which cancel it, and the wheel anywhere, which it
  /// takes; a press on a button is the button's.
  package var pointerEvents: PointerInterest {
    [.outsidePresses, .outsideWheel, .wheel]
  }

  package var stateDescription: [String: DescriptionValue] {
    ["highlighted": .string(viewState.highlighted.rawValue)]
  }

  /// Whether the confirm refuses `key` as its confirming key: a key it cannot read, or one
  /// it keeps for itself.
  static func refuses(_ key: String) -> Bool {
    guard let pattern = KeyPattern(chord: [key]) else {
      return true
    }
    return reservedKeys.contains(pattern)
  }

  package func makeViewState() -> ConfirmState {
    ConfirmState(
      highlighted: isDestructive ? .cancel : .confirm,
      ask: ConfirmState.Ask(question: question, isDestructive: isDestructive))
  }

  package func reconcile(_ state: inout ConfirmState, isFocused: Bool) {
    if state.ask != ConfirmState.Ask(question: question, isDestructive: isDestructive) {
      state = makeViewState()
    }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press where !pointer.isInside: ConfirmEvent.cancel.described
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
      answer(state.highlighted)
    case .confirm:
      answer(.confirm)
    case .cancel:
      answer(.cancel)
    case .wheel:
      break
    }
    return .handled
  }

  private func answer(_ choice: ConfirmChoice) {
    switch choice {
    case .confirm: confirmed?()
    case .cancel: cancelled?()
    }
  }
}

/// One of a confirm's two buttons.
package enum ConfirmChoice: String, Equatable, Sendable {
  case cancel
  case confirm
}

/// What a confirm holds for itself: the highlighted button, and the ask it was placed
/// for, so a new question or tone places it again.
package struct ConfirmState: Equatable, Sendable {
  /// A question and its tone.
  package struct Ask: Equatable, Sendable {
    var question: Spans
    var isDestructive: Bool
  }

  package var highlighted = ConfirmChoice.confirm
  var ask: Ask?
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
