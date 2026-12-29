import Synchronization
import TesseraCore

// MARK: - State

/// What the layout of a ``Message`` notes for the pointer and the cursor.
final class MessageNotes: Equatable, Sendable {
  /// The rows the message was last placed in, from its first. Its actions and reactions
  /// stand at the end of these, which is not the end of the node's frame where that is
  /// taller or shorter than what is drawn, as that of a message that is the whole screen
  /// is.
  private let placed = Mutex<Int?>(nil)

  var rows: Int? {
    get { placed.withLock { $0 } }
    set { placed.withLock { $0 = newValue } }
  }

  static func == (lhs: MessageNotes, rhs: MessageNotes) -> Bool {
    lhs === rhs
  }
}

/// An action or a reaction, as the cursor of a message holds it through a change of the
/// program's lists.
enum MessageCursor: Equatable, Sendable {
  case action(ActionName)
  case reaction(text: String)

  /// Whether pressing it takes something away: an action named `delete` or `remove`.
  var removes: Bool {
    switch self {
    case .action(let action): action == "delete" || action == "remove"
    case .reaction: false
    }
  }
}

/// What a ``Message`` keeps between frames: the reactions a person flipped, whether its
/// actions are in sight, and where the cursor stands.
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

  var copyConfirmation = CopyConfirmation()
  private var reactions: [MessageReaction] = []
  /// Whether a reaction is theirs, by a person's latest click. By its text, so two with
  /// the same text are one to a person.
  private var flips: [String: Bool] = [:]
  private var actions: [IconAct] = []
  private var reveal = MessageReveal.hover
  private var isPointerOver = false
  /// Whether a click keeps the actions until a press outside.
  private(set) var isPinned = false
  /// Whether the message itself has the keys, which brings its actions up.
  private(set) var isFocused = false
  private var cursor = Cursor.unset
  let notes = MessageNotes()

  var areActionsInSight: Bool {
    !actions.isEmpty && (reveal == .always || isPointerOver || isPinned || isFocused)
  }

  /// The actions and then the reactions, the order the cursor walks them in.
  private var cursorStops: [MessageCursor] {
    actions.map { .action($0.action) } + reactions.map { .reaction(text: $0.text) }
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
      if stops.indices.contains(place), stops[place] == part {
        return place
      }
      return stops.firstIndex(of: part)
    }
  }

  /// Where the cursor comes to a message that gets the keys: the first part whose press
  /// removes nothing.
  private var startingPlace: Int? {
    cursorStops.firstIndex { !$0.removes }
  }

  /// The part under the cursor, whether or not the message has the keys.
  var cursorPart: MessageItem.Part? {
    cursorPlace.map(part(at:))
  }

  package init() {}

  /// Two states are one whatever their notes, which follow the layout.
  package static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.copyConfirmation == rhs.copyConfirmation && lhs.reactions == rhs.reactions
      && lhs.flips == rhs.flips && lhs.actions == rhs.actions && lhs.reveal == rhs.reveal
      && lhs.isPointerOver == rhs.isPointerOver && lhs.isPinned == rhs.isPinned
      && lhs.isFocused == rhs.isFocused && lhs.cursor == rhs.cursor
  }

  private func part(at place: Int) -> MessageItem.Part {
    place < actions.count ? .action(place) : .reaction(place - actions.count)
  }

  /// The part `places` along from the cursor, which stands before the first while it is on
  /// none; `nil` past an end.
  func part(along places: Int) -> MessageItem.Part? {
    place(along: places).map(part(at:))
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

  /// A reaction as it is to be drawn: the program's, or with a person's own flip and the
  /// count moved by it.
  func reaction(at place: Int) -> MessageReaction {
    drawn(reactions[place])
  }

  /// `reaction`, which the program gives, as it is to be drawn.
  func drawn(_ reaction: MessageReaction) -> MessageReaction {
    var reaction = reaction
    let wasOn = reaction.on ?? false
    guard let isOn = flips[reaction.text], isOn != wasOn else {
      return reaction
    }
    reaction.on = isOn
    reaction.count = reaction.count.map { max(0, $0 + (isOn ? 1 : -1)) }
    return reaction
  }

  /// Brings the state in line with what the program now says of `message`.
  ///
  /// A flip is dropped once the program's `on` equals it, and when the reaction goes. With
  /// only two values, any other `on` is the one from before the click or the late answer to
  /// an earlier click, so neither undoes it.
  mutating func reconcile<Content: View, Avatar: View>(
    with message: Message<Content, Avatar>
  ) {
    actions = message.actions
    reveal = message.reveal ?? .hover
    reactions = message.reactions
    flips = flips.filter { isAwaited($0.value, of: $0.key) }
  }

  /// Whether the program has yet to take up a person's choice for the reactions of `text`.
  /// The first with that text answers for all: a `change` names only the text, so a
  /// program may answer at the first one alone.
  private func isAwaited(_ isOn: Bool, of text: String) -> Bool {
    reactions.first { $0.text == text }.map { ($0.on ?? false) != isOn } ?? false
  }
}

// MARK: - Events

/// What a message tells its program, or has its view do.
enum MessageReport: Equatable, Sendable {
  /// An action other than `copy` was used.
  case action(ActionName)
  /// A person added their reaction of this text, or took it back.
  case change(value: String, isOn: Bool)
  /// The text of the body goes to the clipboard. The program hears nothing.
  case copyBody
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
    move(to: actions.count + place)
    return flip(reaction: place)
  }

  mutating func click(action place: Int) -> MessageOutcome {
    guard areActionsInSight, actions.indices.contains(place) else {
      return click()
    }
    pin()
    move(to: place)
    return use(action: place)
  }

  mutating func pressOutside() {
    isPinned = false
  }

  private mutating func pin() {
    if !actions.isEmpty { isPinned = true }
  }

  private mutating func flip(reaction place: Int) -> MessageOutcome {
    let text = reactions[place].text
    let isOn = !(reaction(at: place).on ?? false)
    flips[text] = isAwaited(isOn, of: text) ? isOn : nil
    return .handled([.change(value: text, isOn: isOn)])
  }

  private mutating func use(action place: Int) -> MessageOutcome {
    let action = actions[place].action
    // Off a part that removes, so that no second press follows the one aimed at it.
    if MessageCursor.action(action).removes {
      cursor = .nothing
    }
    return .handled([action == .copy ? .copyBody : .action(action)])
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
      cursor = .on(stops[place], place: place)
    }
  }
}
