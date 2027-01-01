@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// One turn of a conversation (`message`): who said it, when, the words, and what has become
/// of them since. The content is what was said, any views, and the `avatar` slot holds the
/// writer's picture.
///
/// A message on the ``side(_:)`` of the person at the program stands at the right on a
/// raised block; the others' stand plain under their avatar and name, unless
/// ``TesseraCore/View/messageStyle(_:)`` says otherwise. Reactions stand under the body, then
/// the status and the actions; in your own message the actions stand before the status.
///
/// A message with something a key can press is one Tab stop, which brings its actions up.
/// Left and Right, or `h` and `l`, move a cursor over the actions and then the reactions,
/// Enter or Space presses what it is on, and `c` copies where there is a `copy` action. At
/// an end the arrow passes on, so messages in a `focusGroup()` are walked with the arrows
/// alone.
///
/// Messages above an `Input` come first in the focus order: put
/// ``TesseraCore/View/prefersDefaultFocus(_:)`` on the `Input` to start there.
///
/// A click on a reaction flips it and tells ``onChange(_:)``; the pointer over the message,
/// or a click on it, shows the actions, which tell ``onAction(_:)``.
@_spi(Kinds)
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
      KindProp("actions", \.actions),
      KindProp("reveal", \.reveal),
      KindProp("status", \.status),
      KindProp("pending", \.isPending),
    ]
  }

  /// Which side the message is on.
  public var side: MessageSide?
  /// The name above the body.
  public var author: String?
  /// When it was said: above the body, or under your own.
  public var time: String?
  /// Whether the message continues the one before by the same author.
  public var isContinued = false
  /// The reaction chips.
  public var reactions: [MessageReaction] = []
  /// Quiet buttons that the pointer brings up, unless ``reveal`` keeps them up.
  public var actions: [IconAct] = []
  /// When the actions show.
  public var reveal: MessageReveal?
  /// A short quiet line under the body.
  public var status: String?
  /// Whether delivery is not finished yet.
  public var isPending = false

  private var style = MessageStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()
  /// The look the message is sent as.
  package var variant: MessageVariant? { style.variant }
  package var viewState = MessageState()
  /// Where the graph last laid the message out.
  package var laidOut: LaidOutGeometry?

  private var onAction: ((ActionName) -> Void)?
  private var onChange: ((String, Bool) -> Void)?

  private let content: Content
  private let avatar: Avatar

  public var body: some View {
    EnvironmentReader { environment in
      let figures = figures(charset: environment.charset)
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

  /// A message on `side` by `author` at `time`, whose body is `content` and whose avatar is
  /// `avatar`.
  public init(
    side: MessageSide? = nil,
    author: String? = nil,
    time: String? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder avatar: () -> Avatar
  ) {
    self.side = side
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

  /// This message with reaction chips.
  public func reactions(_ reactions: [MessageReaction]) -> Self {
    setting(\.reactions, reactions)
  }

  /// This message with quiet buttons shown per `reveal`.
  public func actions(_ actions: [IconAct], reveal: MessageReveal? = nil) -> Self {
    var copy = self
    copy.actions = actions
    copy.reveal = reveal
    return copy
  }

  /// This message with a short quiet line `status` under it.
  public func status(_ status: String) -> Self {
    setting(\.status, status)
  }

  /// This message still on its way: its words are faded until it has arrived.
  public func pending(_ pending: Bool = true) -> Self {
    setting(\.isPending, pending)
  }

  /// This message calling `action` with the act of the action button a reader uses. The
  /// `copy` act puts the words of the body on the clipboard and is reported only when the
  /// body has none.
  public func onAction(_ action: @escaping (_ action: ActionName) -> Void) -> Self {
    setting(\.onAction, action)
  }

  /// This message calling `action` with a reaction chip's text when a reader flips it, and
  /// whether their reaction is now on.
  public func onChange(_ action: @escaping (_ value: String, _ isOn: Bool) -> Void)
    -> Self
  {
    setting(\.onChange, action)
  }
}

// MARK: - Figures

extension Message {
  /// What the message says around its body, in `charset`.
  private func figures(charset: Charset) -> MessageFigures {
    let isOwn = side == .end && variant != .flat
    let isOwnTime = isOwn ? time : nil
    return MessageFigures(
      isOwn: isOwn,
      isBlock: isOwn || variant == .bubble,
      isContinued: isContinued,
      isPending: isPending,
      author: author ?? "",
      time: time ?? "",
      status: isPending ? status ?? wording.message.sending : status ?? isOwnTime ?? "",
      reactions: reactions.map(viewState.drawn),
      actions: actions,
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
        case .action, .reaction:
          (
            item.part,
            Rect(column: item.column, row: top + row, columns: item.width, rows: 1)
          )
        case .author, .clock, .status, .time: nil
        }
      }
    }
  }
}

extension Message {
  package func noteCopy(_ state: inout MessageState, at now: Duration) {
    state.copyConfirmation.note(at: now)
  }

  package func tickRequirement(
    state: MessageState, in environment: EnvironmentValues
  ) -> TickRequirement {
    state.copyConfirmation.tickRequirement(in: environment)
  }
}

// MARK: - Keys

extension Message {
  /// Whether there is something to press or to copy.
  package var takesFocus: Bool {
    (onAction != nil && !actions.isEmpty) || (onChange != nil && !reactions.isEmpty)
      || (Content.self != EmptyView.self && actions.contains { $0.action == .copy })
  }

  package var readsMarkedWords: Bool {
    viewState.isFocused && onAction == nil && actions.contains { $0.action == .copy }
  }

  /// Whether a press on `copy` does anything: there are words in the body, or a program to
  /// ask for them.
  private var canCopy: Bool {
    onAction != nil || laidOut?.hasMarkedWords ?? true
  }

  /// The keys of the message while it has them itself: a view in its body that has them
  /// is not answered for. A part that a scroll view around the message, or a frame, has out
  /// of sight takes none, and the arrow goes on to what is around.
  package var keyBindings: [KeyDeclaration] {
    guard viewState.isFocused else {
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
    let cursor = viewState.cursorPart.flatMap { isInSight($0) ? $0 : nil }
    var isCopyUnderCursor = false
    if case .action(let place)? = cursor {
      isCopyUnderCursor = actions[place].action == .copy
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
    if canCopy, let copy = actions.first(where: { $0.action == .copy }) {
      // Under the cursor, Enter already says it.
      keys.append(
        KeyDeclaration(
          KeyPattern(.character("c")), label: wording.legend.buttonTitle(copy.title),
          event: DescribedEvent(name: "copy"), priority: 530,
          isListed: !isCopyUnderCursor,
          confirmation: viewState.copyConfirmation.legend(
            wording.message.copyDone, in: wording)))
    }
    return keys
  }

  /// What Enter would do to `part`; `nil` when nothing would take it up.
  private func pressLabel(of part: MessageItem.Part) -> String? {
    switch part {
    case .action(let place):
      let action = actions[place]
      let isTaken = action.action == .copy ? canCopy : onAction != nil
      return isTaken ? wording.legend.buttonTitle(action.title) : nil
    case .reaction(let place):
      guard onChange != nil else {
        return nil
      }
      let isOn = viewState.drawn(reactions[place]).on ?? false
      return isOn ? wording.message.takeBack : wording.message.react
    case .author, .clock, .status, .time:
      return nil
    }
  }
}

// MARK: - Events

extension Message {
  package var pointerEvents: PointerInterest {
    var interest: PointerInterest = reactions.isEmpty ? [] : .presses
    // A press on an action keeps the actions in sight whatever `reveal` says, so a press
    // anywhere else must be able to let them go.
    if !actions.isEmpty {
      interest.formUnion([.presses, .hover, .hoverWithin, .watchedPresses])
    }
    return interest
  }

  package func reconcile(
    _ state: inout MessageState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    state.reconcile(with: self)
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
    footerParts(in: size, charset: charset).compactMap { part, rect in
      switch part {
      case .action(let place):
        DescribedPart(role: "action", label: actions[place].action.name, rect: rect)
      case .reaction(let place):
        DescribedPart(
          role: "reaction", label: reactions[place].text, rect: rect,
          props: ["on": .bool(viewState.drawn(reactions[place]).on ?? false)])
      case .author, .clock, .status, .time:
        nil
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
    case .reaction(let place)? where onChange != nil:
      let reaction = viewState.drawn(reactions[place])
      return DescribedEvent(
        name: "change",
        value: .record([
          "on": .bool(!(reaction.on ?? false)), "value": .string(reaction.text),
        ]))
    case .action(let place)?
    where (viewState.areActionsInSight || pointer.hoveredPart != nil)
      && (onAction != nil || actions[place].action == .copy):
      return DescribedEvent(name: "action", value: .name(actions[place].action.name))
    // The body, and a part that nothing would take up.
    default:
      let keepsActions = !actions.isEmpty && reveal != .always && !viewState.isPinned
      let takesKeys = takesFocus && !viewState.isFocused
      return keepsActions || takesKeys ? DescribedEvent(name: "reveal") : nil
    }
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    if let (value, isOn) = flip(of: event) {
      guard let onChange else {
        return .ignored
      }
      onChange(value, isOn)
      return .handled
    }
    guard let onAction, let action = event.action(among: actions.map(\.action)),
      action != .copy
    else {
      return .ignored
    }
    onAction(action)
    return .handled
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
      guard onChange != nil,
        let place = reactions.firstIndex(where: { $0.text == value })
      else {
        return .ignored
      }
      if (state.drawn(reactions[place]).on ?? false) != isOn {
        _ = state.click(reaction: place)
      }
      return receive(event)
    }
    guard let action = event.action(among: actions.map(\.action)),
      let place = actions.firstIndex(where: { $0.action == action })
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
        guard let onAction else {
          return .ignored
        }
        onAction(action)
      case .change(let value, let isOn):
        guard let onChange else {
          return .ignored
        }
        onChange(value, isOn)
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
      reactions.contains(where: { $0.text == value })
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
  /// A message on `side` by `author` at `time`, whose body is `content` and that has no
  /// avatar.
  public init(
    side: MessageSide? = nil,
    author: String? = nil,
    time: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(side: side, author: author, time: time, content: content) {}
  }
}

extension Message where Content == EmptyView, Avatar == EmptyView {
  /// A message on `side` by `author` at `time`, with no body and no avatar.
  public init(side: MessageSide? = nil, author: String? = nil, time: String? = nil) {
    self.init(side: side, author: author, time: time) {}
  }
}
