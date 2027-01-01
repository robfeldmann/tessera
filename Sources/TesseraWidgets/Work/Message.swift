@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// One turn of a conversation: who said it, when, the words, and what has become of them
/// since. The content is what was said, any views, and the `avatar` slot holds the writer's
/// picture.
///
/// ```swift
/// Message("Noor", time: "15:04") {
///   Text("The owl is out again.")
/// } avatar: {
///   Avatar("NL")
/// }
/// .actions { Button("Reply") { reply() } }
/// .copyable()
/// ```
///
/// A message on the ``MessageSide/trailing`` side, that of the person at the program,
/// stands at the right on a raised block; the others' stand plain under their avatar and
/// name, unless ``TesseraCore/View/messageStyle(_:)`` says otherwise. Reactions stand under
/// the body, then the status and the actions; in your own message the actions stand before
/// the status.
///
/// A message with something a key can press is one Tab stop, which brings its actions up.
/// Left and Right, or `h` and `l`, move a cursor over the actions and then the reactions,
/// Enter or Space presses what it is on, and `c` copies a ``copyable(_:)`` message. At an
/// end the arrow passes on, so messages in a `focusGroup()` are one Tab stop together and
/// are walked with the arrows.
public struct Message<Content: View, Avatar: View>: CopyNotingView,
  InteractiveKind, SizeAwareView, StyledView
{
  package static var role: String { "message" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("side", \.side),
      KindProp("author", \.author),
      KindProp("time", \.time),
      KindProp("continued", \.isContinued),
      KindProp("reactions", \.reactions),
      KindProp("actions", \.describedActions),
      KindProp("reveal", \.reveal),
      KindProp("status", \.status),
      KindProp("pending", \.isPending),
    ]
  }

  /// Which side the message is on; `nil` is the leading one.
  @_spi(Kinds) public var side: MessageSide?
  /// The name above the body.
  @_spi(Kinds) public var author: String?
  /// When it was said: above the body, or under your own.
  @_spi(Kinds) public var time: String?
  /// Whether the message continues the one before by the same author.
  @_spi(Kinds) public var isContinued = false
  /// The reaction chips.
  @_spi(Kinds) public var reactions: [MessageReaction] = []
  /// The buttons a host is asked to run, before those of the program.
  @_spi(Kinds) public var actions: [IconAct] = []
  /// When the actions show.
  @_spi(Kinds) public var reveal: MessageReveal?
  /// A short quiet line under the body.
  @_spi(Kinds) public var status: String?
  /// Whether delivery is not finished yet.
  @_spi(Kinds) public var isPending = false

  private var isCopyable = false
  private var programButtons: [AttachedButton] = []
  /// Where a person's reactions go; without one the reactions are only counted.
  private var reactionBinding: Binding<[MessageReaction]>?

  private var style = MessageStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()
  /// The look the message is sent as.
  package var variant: MessageVariant? { style.variant }
  package var viewState = MessageState()
  /// Where the graph last laid the message out.
  package var laidOut: LaidOutGeometry?

  private var onAction: ((ActionName) -> Void)?

  private let content: Content
  private let avatar: Avatar

  public var body: some View {
    EnvironmentReader { environment in
      var figures = figures(charset: environment.charset)
      if figures.actions.contains(where: \.isBusy) {
        figures.spinner = SpinnerFrames.braille.currentFrame(in: environment).text
      }
      var state = viewState
      state.pointer(isOver: environment.hoveredPart != nil)
      state.focus(environment.isFocused)
      let areActionsInSight = state.areActionsInSight
      return MessageLayout(figures: figures, notes: state.notes) {
        MessageBlock(isPainted: figures.isBlock && !figures.isPending)
          .layoutValue(key: MessagePartKey.self, value: .block)
        VStack(alignment: .leading, spacing: 0) { Slot("avatar", avatar) }
          .environment(\.hoveredPart, nil)
          .environment(\.avatarSize, .sm)
          // A status sign wider than the blank after the tile stands in the header row.
          .environment(
            \.avatarMarkColumns,
            figures.hasHeader
              ? nil : MessageFigures.avatarInset - MessageFigures.avatarColumns
          )
          .layoutValue(key: MessagePartKey.self, value: .avatar)
        MessageLines(figures: figures, isFooter: false)
          .layoutValue(key: MessagePartKey.self, value: .header)
        MessageBody(
          content: content,
          fill: figures.isBlock && !figures.isPending
            ? environment.styleRoles[.surface] : Style()
        )
        .layoutValue(key: MessagePartKey.self, value: .body)
        if figures.isPending {
          MessageShade().layoutValue(key: MessagePartKey.self, value: .overBody)
        } else if figures.isBlock {
          MessageFill().layoutValue(key: MessagePartKey.self, value: .overBody)
        }
        MessageLines(
          figures: figures, isFooter: true, areActionsInSight: areActionsInSight,
          hoveredAction: environment.hoveredPart,
          cursor: state.isFocused ? state.cursorPart : nil
        )
        .layoutValue(key: MessagePartKey.self, value: .footer)
      }
    }
  }

  /// A message by `author` at `time`, whose body is `content` and whose avatar is
  /// `avatar`.
  ///
  /// - Parameters:
  ///   - author: Who said it, above the body. With `nil` no name is written.
  ///   - time: When, as the program writes it. It stands after the name, or under your own,
  ///     where ``status(_:)`` or ``pending(_:)`` takes its place.
  ///   - side: ``MessageSide/trailing`` for what the person at the program said.
  ///   - content: What was said.
  ///   - avatar: The writer's picture, such as an ``Avatar``.
  public init(
    _ author: String? = nil,
    time: String? = nil,
    side: MessageSide = .leading,
    @ViewBuilder content: () -> Content,
    @ViewBuilder avatar: () -> Avatar
  ) {
    // The leading side is where a message stands that says nothing of it.
    self.side = side == .leading ? nil : side
    self.author = author
    self.time = time
    self.content = content()
    self.avatar = avatar()
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.messageStyle
    wording = environment.wording
  }

  /// This message as a follow-up from whoever wrote the previous one, drawn tight under it
  /// without name or picture.
  public func continued(_ continued: Bool = true) -> Self {
    setting(\.isContinued, continued)
  }

  /// This message with reaction chips that a person presses to add or take back their own.
  ///
  /// A press changes ``MessageReaction/isOn`` in the binding and moves the count, if there
  /// is one, by one. The chips draw what the binding reads, so a program that refuses the
  /// write leaves them as they were. Over a constant binding they are only counted, as
  /// with ``reactions(_:)-([MessageReaction])``.
  ///
  /// - Parameter reactions: The reactions, which are told apart by their text.
  public func reactions(_ reactions: Binding<[MessageReaction]>) -> Self {
    var copy = self
    copy.reactions = reactions.wrappedValue
    copy.reactionBinding = reactions
    return copy
  }

  /// This message with reactions that are counted and cannot be pressed.
  public func reactions(_ reactions: [MessageReaction]) -> Self {
    var copy = self
    copy.reactions = reactions
    copy.reactionBinding = nil
    return copy
  }

  /// This message with buttons under it.
  ///
  /// Each is a ``Button`` as anywhere else, with its title, icon, role, key, help, and
  /// being busy or disabled. A disabled one is dimmed and the cursor passes over it, and
  /// the cursor never starts on a destructive one. Its key presses it while the message is
  /// focused, once a press.
  ///
  /// ```swift
  /// Message("Noor") { Text("The owl is out again.") }
  ///   .actions {
  ///     Button("Reply") { reply() }.keyboardShortcut("r")
  ///     Button("Delete", role: .destructive) { remove() }
  ///   }
  /// ```
  ///
  /// - Parameters:
  ///   - visibility: When the buttons are in sight. Their row is kept either way, so
  ///     nothing moves when they appear.
  ///   - actions: The buttons, in order.
  public func actions<Actions: ButtonContent>(
    visibility: MessageActionsVisibility = .automatic,
    @ViewBuilder _ actions: () -> Actions
  ) -> Self {
    var copy = self
    copy.programButtons = _AttachedButtons(in: actions()).buttons
    copy.reveal = visibility == .visible ? .always : nil
    return copy
  }

  /// This message with a Copy button, before its other actions, that puts the words of the
  /// body on the clipboard, as `c` does while the message is focused.
  ///
  /// The words are those of the text views in the body, in reading order. A message
  /// whose body has none, such as one that is only a picture, has no button.
  public func copyable(_ copyable: Bool = true) -> Self {
    setting(\.isCopyable, copyable)
  }

  /// This message with a short quiet line `status` under it, such as `Edited` or
  /// `Delivered`. In your own message it takes the place of the time.
  public func status(_ status: String) -> Self {
    setting(\.status, status)
  }

  /// This message still on its way: its words are faded until it has arrived. In your own
  /// message a line that says so, or the ``status(_:)``, takes the place of the time.
  public func pending(_ pending: Bool = true) -> Self {
    setting(\.isPending, pending)
  }

  /// This message with the buttons `actions` a host runs, shown per `reveal`.
  package func actions(_ actions: [IconAct], reveal: MessageReveal? = nil) -> Self {
    var copy = self
    copy.actions = actions
    copy.reveal = reveal
    return copy
  }

  /// This message calling `action` with the act of a button of ``actions`` a host runs.
  /// The `copy` act puts the words of the body on the clipboard and is reported only when
  /// the body has none.
  package func onAction(_ action: @escaping (_ action: ActionName) -> Void) -> Self {
    setting(\.onAction, action)
  }
}

// MARK: - Buttons and reactions

extension Message {
  private var hasBody: Bool { Content.self != EmptyView.self }

  /// Whether the body has words for a Copy button: taken to have them until the first
  /// layout has looked.
  private var hasWordsToCopy: Bool { hasBody && !viewState.hasNoWords }

  /// Whether ``acts`` holds a button at all, and one that can be pressed: asked of every
  /// message on every frame, so told without building them.
  private var hasActs: Bool {
    (isCopyable && hasWordsToCopy) || actions.contains(where: isHeard)
      || programButtons.contains { $0.own != nil }
  }

  private var hasEnabledActs: Bool {
    (isCopyable && hasWordsToCopy) || actions.contains(where: isHeard)
      || programButtons.contains { $0.own.map { $0.disabled == nil } ?? false }
  }

  /// The buttons that something hears, in the order they are drawn.
  private var acts: [MessageAct] {
    var acts: [MessageAct] = []
    if isCopyable, hasWordsToCopy {
      acts.append(MessageAct(action: .copy, title: wording.message.copy))
    }
    for act in actions where isHeard(act) {
      let title =
        act.help
        ?? (act.action == .copy
          ? wording.message.copy
          : act.action.name.prefix(1).uppercased() + act.action.name.dropFirst())
      var drawn = MessageAct(action: act.action, title: title, icon: act.icon)
      drawn.removes = act.action == "delete" || act.action == "remove"
      acts.append(drawn)
    }
    for attached in programButtons {
      guard let button = attached.own else {
        continue
      }
      var act = MessageAct(
        action: attached.actionByPlace,
        title: button.title ?? (button.icon == nil ? button.ownHelp ?? "" : ""),
        icon: button.icon)
      act.spokenTitle = button.title ?? button.ownHelp ?? ""
      act.removes = button.role == .destructive
      act.isDisabled = button.disabled != nil
      act.isBusy = button.isBusy
      acts.append(act)
    }
    return acts
  }

  /// The reactions a person can press: none without somewhere for the press to go.
  private var pressableReactions: [MessageReaction] {
    reactionBinding?.isConstant == false ? reactions : []
  }

  /// The buttons as they are described, those of the program that can be pressed by a name
  /// for their place.
  private var describedActions: [IconAct] {
    (isCopyable && hasWordsToCopy ? [IconAct(.copy)] : []) + actions
      + programButtons.compactMap { attached in
        guard let button = attached.own, button.disabled == nil else {
          return nil
        }
        return IconAct(
          attached.actionByPlace, icon: button.icon, help: button.ownHelp ?? button.title)
      }
  }

  /// Whether a press on the button of a host's `act` goes anywhere.
  private func isHeard(_ act: IconAct) -> Bool {
    onAction != nil || (act.action == .copy && hasWordsToCopy)
  }

  /// Turns the person's reaction of `text` on or off; `false` where nothing takes it.
  private func set(reaction text: String, isOn: Bool) -> Bool {
    guard let reactionBinding, !reactionBinding.isConstant else {
      return false
    }
    // Read now, not at the time the view was made, so that a second press is not lost.
    var reactions = reactionBinding.wrappedValue
    guard let place = reactions.firstIndex(where: { $0.text == text }) else {
      return false
    }
    if reactions[place].isOn != isOn {
      reactions[place].isOn = isOn
      // A count at an end of `Int` stays in range.
      reactions[place].count = reactions[place].count.map { count in
        let (sum, overflows) = count.addingReportingOverflow(isOn ? 1 : -1)
        return overflows ? (isOn ? .max : 0) : max(0, sum)
      }
      reactionBinding.wrappedValue = reactions
    }
    return true
  }

  /// Runs the button of `act`.
  private func run(_ action: ActionName) -> EventDisposition {
    guard let act = acts.first(where: { $0.action == action }) else {
      return .ignored
    }
    // A button that cannot be pressed keeps the press from the views around it.
    guard !act.isDisabled, !act.isBusy else {
      return .handled
    }
    if let button = programButtons.first(where: { $0.actionByPlace == action })?.own {
      button.action?()
      return .handled
    }
    guard action != .copy, let onAction else {
      return .ignored
    }
    onAction(action)
    return .handled
  }
}

// MARK: - Figures

extension Message {
  /// What the message says around its body, in `charset`.
  private func figures(charset: Charset) -> MessageFigures {
    let isOwn = side == .trailing && variant != .flat
    let isOwnTime = isOwn ? time : nil
    return MessageFigures(
      isOwn: isOwn,
      isBlock: isOwn || variant == .bubble,
      isContinued: isContinued,
      isPending: isPending,
      author: author ?? "",
      time: time ?? "",
      status: isPending ? status ?? wording.message.sending : status ?? isOwnTime ?? "",
      reactions: reactions,
      arePressable: reactionBinding?.isConstant == false,
      actions: acts,
      copyDone: wording.message.copyDone,
      hasCopied: viewState.copyConfirmation.isShowing,
      charset: charset)
  }

  /// The place in the footer's list of the reaction, or the action, that `position` is on,
  /// in a message of `size`.
  private func part(
    at position: TerminalPosition, in size: TerminalSize, charset: Charset
  ) -> MessageItem.Part? {
    footerParts(in: size, charset: charset).first { $0.rect.contains(position) }?.part
  }

  /// The cells of each reaction and action under the body of a message of `size`.
  private func footerParts(
    in size: TerminalSize, charset: Charset
  ) -> [(part: MessageItem.Part, rect: Rect)] {
    let rows = figures(charset: charset).footer(in: size.columns)
    let top = (viewState.notes.rows ?? size.rows) - rows.count
    return rows.enumerated().flatMap { row, items in
      items.compactMap { item in
        switch item.part {
        case .action:
          (
            item.part,
            Rect(column: item.column, row: top + row, columns: item.width, rows: 1)
          )
        case .reaction where reactionBinding?.isConstant == false:
          (
            item.part,
            Rect(column: item.column, row: top + row, columns: item.width, rows: 1)
          )
        case .reaction, .author, .clock, .status, .time: nil
        }
      }
    }
  }
}

extension Message {
  package func noteMarkedWords(_ hasWords: Bool, in state: inout MessageState) {
    state.hasNoWords = !hasWords
  }

  package func noteCopy(_ state: inout MessageState, at now: Duration) {
    state.copyConfirmation.note(at: now)
  }

  package func tickRequirement(
    state: MessageState, in environment: EnvironmentValues
  ) -> TickRequirement {
    // The beats of a spinner also meet the end of what a copy says.
    if state.areActionsInSight, programButtons.contains(where: { $0.own?.isBusy == true })
    {
      return SpinnerFrames.braille.tickRequirement(in: environment)
    }
    return state.copyConfirmation.tickRequirement(in: environment)
  }
}

// MARK: - Keys

extension Message {
  /// Whether there is something to press or to copy.
  package var takesFocus: Bool {
    hasEnabledActs || !pressableReactions.isEmpty
  }

  /// A message has nothing to disable. Said here, so that the question, asked of every
  /// message on every frame, does not read through ``props``.
  package var isDisabled: Bool { false }

  /// A program that hears the actions copies what no view gives the words of; without one
  /// there is a Copy button only over words.
  package var readsMarkedWords: Bool {
    onAction == nil && hasBody && (isCopyable || actions.contains { $0.action == .copy })
  }

  /// The keys of the message while it has them itself: a view in its body that has them
  /// is not answered for. A part that a scroll view around the message, or a frame, has out
  /// of sight takes none, and the arrow goes on to what is around.
  package var keyBindings: [KeyDeclaration] {
    // A message wholly out of sight has no keys: none may act on what nobody sees.
    guard viewState.isFocused, laidOut?.visible.isEmpty != true else {
      return []
    }
    let parts = laidOut.map { footerParts(in: $0.size, charset: $0.charset) }
    func isInSight(_ part: MessageItem.Part) -> Bool {
      guard let laidOut, let parts else {
        return true
      }
      return parts.contains {
        $0.part == part && laidOut.visible.intersection($0.rect) != nil
      }
    }
    var keys: [KeyDeclaration] = []
    for (code, name, places) in [(KeyCode.left, "left", -1), (.right, "right", 1)]
    where viewState.part(along: places).map(isInSight) == true {
      keys += RowKeys.declarations(
        code, label: wording.legend.action, event: DescribedEvent(name: name),
        priority: 545)
    }
    let acts = acts
    let cursor = viewState.cursorPart.flatMap { isInSight($0) ? $0 : nil }
    var isCopyUnderCursor = false
    if case .action(let place)? = cursor {
      isCopyUnderCursor = acts[place].action == .copy
    }
    if let cursor, let label = pressLabel(of: cursor) {
      let enter = DescribedEvent(name: "enter")
      keys.append(
        KeyDeclaration(
          KeyPattern(.enter), label: label, event: enter, priority: 550, actsOnce: true))
      keys.append(
        KeyDeclaration(
          KeyPattern(.character(" ")), label: label, event: enter, priority: 550,
          isListed: false, actsOnce: true))
    }
    if let copy = acts.first(where: { $0.action == .copy }) {
      // Under the cursor, Enter already says it.
      keys.append(
        KeyDeclaration(
          KeyPattern(.character("c")), label: wording.legend.buttonTitle(copy.title),
          event: DescribedEvent(name: "copy"), priority: 530,
          isListed: !isCopyUnderCursor,
          confirmation: viewState.copyConfirmation.legend(
            wording.message.copyDone, in: wording)))
    }
    // A key the program names for a button is that button's, before the keys above.
    let shortcuts = programButtons.shortcutDeclarations(in: wording)
    let taken = shortcuts.map(\.key)
    return shortcuts + keys.filter { !taken.contains($0.key) }
  }

  /// What Enter would do to `part`; `nil` when nothing would take it up.
  private func pressLabel(of part: MessageItem.Part) -> String? {
    switch part {
    case .action(let place):
      let act = acts[place]
      guard !act.isBusy else {
        return nil
      }
      return act.spokenTitle.isEmpty
        ? wording.legend.press : wording.legend.buttonTitle(act.spokenTitle)
    case .reaction(let place):
      return reactions[place].isOn ? wording.message.takeBack : wording.message.react
    case .author, .clock, .status, .time:
      return nil
    }
  }
}

// MARK: - Events

extension Message {
  package var pointerEvents: PointerInterest {
    var interest: PointerInterest = pressableReactions.isEmpty ? [] : .presses
    // A press on an action keeps the actions in sight whatever `reveal` says, so a press
    // anywhere else must be able to let them go.
    if hasActs {
      interest.formUnion([.presses, .hover, .hoverWithin, .watchedPresses])
    }
    return interest
  }

  package func reconcile(
    _ state: inout MessageState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    state.reconcile(
      actions: acts, reveal: reveal ?? .hover, reactions: pressableReactions)
    state.focus(isFocused)
    // What it copies is read from the views in its body, so only the time ends it.
    state.copyConfirmation.expire(at: environment.now)
  }

  package func hoverPart(at pointer: PointerEvent) -> Int? {
    switch part(at: pointer.position, in: pointer.size, charset: pointer.charset) {
    case .action(let place)?: place
    default: -1
    }
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let acts = acts
    return footerParts(in: size, charset: charset).compactMap { part, rect in
      switch part {
      case .action(let place):
        let act = acts[place]
        // A button a host sent is named by its act, the rest by their words.
        let isHosts = actions.contains { $0.action == act.action }
        return DescribedPart(
          role: "action", label: isHosts ? act.action.name : act.spokenTitle, rect: rect)
      case .reaction(let place):
        return DescribedPart(
          role: "reaction", label: reactions[place].text, rect: rect,
          props: ["on": .bool(reactions[place].isOn)])
      case .author, .clock, .status, .time:
        return nil
      }
    }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press(.left) = pointer.kind else {
      return nil
    }
    let position = pointer.position
    let size = pointer.size
    // A press is told of beside the message too, and where a scroll view or a frame cuts
    // it off: nothing there is drawn to be pressed.
    let shown =
      laidOut?.visible
      ?? Rect(column: 0, row: 0, columns: size.columns, rows: size.rows)
    guard shown.contains(position) else {
      return viewState.isPinned ? DescribedEvent(name: "dismiss") : nil
    }
    switch part(at: position, in: size, charset: pointer.charset) {
    case .reaction(let place)?:
      return DescribedEvent(
        name: "change",
        value: .record([
          "on": .bool(!reactions[place].isOn), "value": .string(reactions[place].text),
        ]))
    case .action(let place)?
    where viewState.areActionsInSight || pointer.hoveredPart != nil:
      return DescribedEvent(name: "action", value: .name(acts[place].action.name))
    // The body, and a part that nothing would take up.
    default:
      let keepsActions = hasActs && reveal != .always && !viewState.isPinned
      let takesKeys = takesFocus && !viewState.isFocused
      return keepsActions || takesKeys ? DescribedEvent(name: "reveal") : nil
    }
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    if let (value, isOn) = flip(of: event) {
      return set(reaction: value, isOn: isOn) ? .handled : .ignored
    }
    guard let action = event.action(among: acts.map(\.action)), action != .copy else {
      return .ignored
    }
    return run(action)
  }

  package func receive(
    _ event: DescribedEvent, state: inout MessageState, asking host: inout HostRequests
  ) -> EventDisposition {
    if event.action == nil, let outcome = key(event.name, state: &state) {
      return tell(outcome, or: event, asking: &host)
    }
    // The view in the body is offered a press first. One that only shows the actions, or
    // lets them go, takes nothing, unless it moves the keys to the message.
    if event.action == nil, event.name == "reveal" {
      _ = state.click()
      return takesFocus && !state.isFocused ? .handled : .ignored
    }
    if event.action == nil, event.name == "dismiss" {
      state.pressOutside()
      return .ignored
    }
    if let (value, isOn) = flip(of: event) {
      let pressable = pressableReactions
      guard let place = pressable.firstIndex(where: { $0.text == value }) else {
        return .ignored
      }
      if pressable[place].isOn != isOn {
        _ = state.click(reaction: place)
      }
      return receive(event)
    }
    let acts = acts
    guard let action = event.action(among: acts.map(\.action)),
      let place = acts.firstIndex(where: { $0.action == action })
    else {
      return .ignored
    }
    // Naming the act is as good as a click on the message followed by one on the button.
    _ = state.click()
    return tell(state.click(action: place), or: event, asking: &host)
  }

  /// What the key named `name` does to `state`; `nil` for an event that is no key's.
  private func key(_ name: String, state: inout MessageState) -> MessageOutcome? {
    switch name {
    case "left": state.move(by: -1)
    case "right": state.move(by: 1)
    case "enter": state.press()
    case "copy": state.copy()
    default: nil
    }
  }

  /// Tells the program what `outcome` reports, and copies where it says to.
  private func tell(
    _ outcome: MessageOutcome, or event: DescribedEvent, asking host: inout HostRequests
  ) -> EventDisposition {
    for report in outcome.reports {
      switch report {
      case .copyBody:
        // Words that no view gives leave the program to copy them.
        if !host.copyMarkedText() {
          // With no words to copy, a click on it is one on the body.
          guard let onAction else {
            return takesFocus && !viewState.isFocused ? .handled : .ignored
          }
          onAction(.copy)
        }
      case .action(let action):
        guard run(action) == .handled else {
          return .ignored
        }
      case .flip(let text):
        let reaction = reactionBinding?.wrappedValue.first { $0.text == text }
        guard let reaction, set(reaction: text, isOn: !reaction.isOn) else {
          return .ignored
        }
      }
    }
    return outcome.isHandled ? .handled : .ignored
  }

  /// The reaction `event` flips and whether it is now on, `nil` for another event. An act
  /// named `change` is a button's, not a toggled reaction.
  private func flip(of event: DescribedEvent) -> (value: String, isOn: Bool)? {
    guard event.name == "change", event.action == nil,
      case .record(let fields)? = event.value, case .string(let value)? = fields["value"],
      case .bool(let isOn)? = fields["on"],
      pressableReactions.contains(where: { $0.text == value })
    else {
      return nil
    }
    return (value, isOn)
  }
}

// MARK: - Body

/// A message's body: the content in a column, on the fill of its block. The views in it do
/// not see the message's hover as theirs, and ``HostRequests/copyMarkedText()`` reads their
/// words.
private struct MessageBody<Content: View>: View, _CopiedRegionView {
  var content: Content
  var fill: Style

  var body: some View {
    VStack(alignment: .leading, spacing: 0) { Slot(content) }
      .environment(\.hoveredPart, nil)
      .kindStyle(fill)
  }
}

extension Message where Avatar == EmptyView {
  /// A message by `author` at `time`, whose body is `content` and that has no avatar.
  public init(
    _ author: String? = nil,
    time: String? = nil,
    side: MessageSide = .leading,
    @ViewBuilder content: () -> Content
  ) {
    self.init(author, time: time, side: side, content: content) {}
  }
}

extension Message where Content == EmptyView, Avatar == EmptyView {
  /// A message by `author` at `time`, with no body and no avatar.
  public init(
    _ author: String? = nil, time: String? = nil, side: MessageSide = .leading
  ) {
    self.init(author, time: time, side: side) {}
  }
}
