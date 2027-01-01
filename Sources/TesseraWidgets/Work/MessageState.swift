import Synchronization
import TesseraCore

// MARK: - State

/// What the layout of a ``Message`` keeps for the pointer and the cursor.
final class MessagePlacement: Equatable, Sendable {
  /// The rows the message was last placed in, from its first. Its actions and reactions
  /// stand at the end of these, which is not the end of the node's frame where that is
  /// taller or shorter than what is drawn, as that of a message that is the whole screen
  /// is.
  private let placed = Mutex<Int?>(nil)

  var rows: Int? {
    get { placed.withLock { $0 } }
    set { placed.withLock { $0 = newValue } }
  }

  static func == (lhs: MessagePlacement, rhs: MessagePlacement) -> Bool {
    lhs === rhs
  }
}

/// An action or a reaction, as the cursor of a message holds it through a change of the
/// program's lists.
enum MessageCursor: Equatable, Sendable {
  case action(ActionName)
  case reaction(text: String)

  /// Whether pressing it takes something away: an action named `delete` or `remove`.
}

/// One button under a message, as it is drawn and pressed.
struct MessageAct: Equatable, Sendable {
  var action: ActionName
  /// Its words, empty for one that shows only its icon.
  var title: String
  var icon: IconName?
  /// The words for it in the key legend and the described parts.
  var spokenTitle: String
  /// Whether pressing it takes something away.
  var removes = false
  var isDisabled = false
  var isBusy = false

  init(action: ActionName, title: String, icon: IconName? = nil) {
    self.action = action
    self.title = title
    self.icon = icon
    self.spokenTitle = title
  }
}

/// What a ``Message`` keeps between frames: whether its actions are in sight, and where
/// the cursor stands.
///
/// A reaction or an action is named by its place in the program's list, from 0.
package struct MessageState: Equatable, Sendable {
  private enum Cursor: Equatable, Sendable {
    /// The message has not had the keys since it last lost them.
    case unset
    /// On no part, until an arrow puts it on one.
    case nothing
    /// On `part`, which stood at `place`, for two of the same name.
    case on(_ part: MessageCursor, place: Int)
  }

  private struct Stop {
    var cursor: MessageCursor
    var part: MessageItem.Part
    var removes = false
  }

  var copyConfirmation = CopyConfirmation()
  /// Whether the body was laid out and no view in it had words to copy.
  var hasNoWords = false
  private var reactions: [MessageReaction] = []
  private var actions: [MessageAct] = []
  private var reveal = MessageReveal.hover
  private var isPointerOver = false
  /// Whether a click keeps the actions until a press outside.
  private(set) var isPinned = false
  /// Whether the message itself has the keys, which brings its actions up.
  private(set) var isFocused = false
  private var cursor = Cursor.unset
  let placement = MessagePlacement()

  var areActionsInSight: Bool {
    !actions.isEmpty && (reveal == .always || isPointerOver || isPinned || isFocused)
  }

  /// The actions that can be pressed and then the reactions, the order the cursor walks
  /// them in.
  private var cursorStops: [Stop] {
    actions.enumerated().compactMap { place, act in
      act.isDisabled
        ? nil
        : Stop(cursor: .action(act.action), part: .action(place), removes: act.removes)
    }
      + reactions.enumerated().map {
        Stop(cursor: .reaction(text: $1.text), part: .reaction($0))
      }
  }

  /// The place of the cursor among ``cursorStops``; `nil` while it is on no part.
  private var cursorPlace: Int? {
    switch cursor {
    case .unset:
      return startingPlace
    case .nothing:
      return nil
    case .on(let part, let place):
      let stops = cursorStops
      if stops.indices.contains(place), stops[place].cursor == part {
        return place
      }
      return stops.firstIndex { $0.cursor == part }
    }
  }

  /// Where the cursor comes to a message that gets the keys: the first part whose press
  /// removes nothing.
  private var startingPlace: Int? {
    cursorStops.firstIndex { !$0.removes }
  }

  /// The part under the cursor, whether or not the message has the keys.
  var cursorPart: MessageItem.Part? {
    let stops = cursorStops
    return cursorPlace.map { stops[$0].part }
  }

  package init() {}

  /// Two states are one whatever their placement, which follows the layout.
  package static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.copyConfirmation == rhs.copyConfirmation && lhs.hasNoWords == rhs.hasNoWords
      && lhs.reactions == rhs.reactions
      && lhs.actions == rhs.actions && lhs.reveal == rhs.reveal
      && lhs.isPointerOver == rhs.isPointerOver && lhs.isPinned == rhs.isPinned
      && lhs.isFocused == rhs.isFocused && lhs.cursor == rhs.cursor
  }

  /// The part `places` along from the cursor, which stands before the first while it is on
  /// none; `nil` past an end.
  func part(along places: Int) -> MessageItem.Part? {
    let stops = cursorStops
    return place(along: places).map { stops[$0].part }
  }

  private func place(along places: Int) -> Int? {
    let place = (cursorPlace ?? -1) + places
    return cursorStops.indices.contains(place) ? place : nil
  }

  /// The message got the keys, or lost them. Losing them forgets where the cursor was.
  mutating func focus(_ isFocused: Bool) {
    if self.isFocused, !isFocused {
      cursor = .unset
    }
    self.isFocused = isFocused
    if isFocused, cursor == .unset {
      cursor = .nothing
      if let place = startingPlace {
        move(to: place)
      }
    }
  }

  /// Brings the state in line with what the program now says of the message.
  mutating func reconcile(
    actions: [MessageAct], reveal: MessageReveal, reactions: [MessageReaction]
  ) {
    self.actions = actions
    self.reveal = reveal
    self.reactions = reactions
  }
}

// MARK: - Events

/// What a message tells its program, or has its view do.
enum MessageReport: Equatable, Sendable {
  /// An action other than `copy` was used.
  case action(ActionName)
  /// The text of the body goes to the clipboard. The program hears nothing.
  case copyBody
  /// A person added their reaction of this text, or took it back.
  case flip(String)
}

/// What the pointer did to a message: what it reports, and whether the message took it.
struct MessageOutcome: Equatable, Sendable {
  static let passed = Self(reports: [], isHandled: false)

  var reports: [MessageReport]
  var isHandled: Bool

  static func handled(_ reports: [MessageReport]) -> Self {
    Self(reports: reports, isHandled: true)
  }
}

// MARK: - Mouse

extension MessageState {
  /// The pointer came over the message, or left it.
  mutating func pointer(isOver: Bool) {
    isPointerOver = isOver
  }

  /// A click on the message that is neither on a reaction nor on an action in sight. It
  /// goes on to the view in the body.
  mutating func click() -> MessageOutcome {
    pin()
    return .passed
  }

  mutating func click(reaction place: Int) -> MessageOutcome {
    guard reactions.indices.contains(place) else {
      return click()
    }
    pin()
    move(toPart: .reaction(place))
    return flip(reaction: place)
  }

  mutating func click(action place: Int) -> MessageOutcome {
    guard areActionsInSight, actions.indices.contains(place) else {
      return click()
    }
    pin()
    move(toPart: .action(place))
    return use(action: place)
  }

  mutating func pressOutside() {
    isPinned = false
  }

  private mutating func pin() {
    if !actions.isEmpty { isPinned = true }
  }

  private mutating func flip(reaction place: Int) -> MessageOutcome {
    .handled([.flip(reactions[place].text)])
  }

  private mutating func use(action place: Int) -> MessageOutcome {
    let act = actions[place]
    guard !act.isDisabled, !act.isBusy else {
      return .handled([])
    }
    // Off a part that removes, so that no second press follows the one aimed at it.
    if act.removes {
      cursor = .nothing
    }
    return .handled([act.action == .copy ? .copyBody : .action(act.action)])
  }
}

// MARK: - Keys

/// The keys do not pin the actions: focus keeps them in sight, and takes them away when it
/// leaves.
extension MessageState {
  /// Puts the cursor `places` along; at an end the key passes on.
  mutating func move(by places: Int) -> MessageOutcome {
    guard let place = place(along: places) else {
      return .passed
    }
    move(to: place)
    return .handled([])
  }

  /// Presses what the cursor is on.
  mutating func press() -> MessageOutcome {
    switch cursorPart {
    case .action(let place): return use(action: place)
    case .reaction(let place): return flip(reaction: place)
    default: return .passed
    }
  }

  /// Copies, as the `copy` action does, wherever the cursor is.
  mutating func copy() -> MessageOutcome {
    actions.firstIndex { $0.action == .copy }.map { use(action: $0) } ?? .passed
  }

  private mutating func move(to place: Int) {
    let stops = cursorStops
    if stops.indices.contains(place) {
      cursor = .on(stops[place].cursor, place: place)
    }
  }

  /// Puts the cursor on `part`, unless it cannot stand there.
  private mutating func move(toPart part: MessageItem.Part) {
    if let place = cursorStops.firstIndex(where: { $0.part == part }) {
      move(to: place)
    }
  }
}
