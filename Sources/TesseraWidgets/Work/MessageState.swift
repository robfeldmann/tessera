import TesseraCore

// MARK: - State

/// What a ``Message`` keeps between frames: the reactions a person flipped, and whether its
/// actions are in sight.
///
/// A reaction or an action is named by its place in the program's list, from 0.
package struct MessageState: Equatable, Sendable {
  /// What a person did to the reactions of one text.
  private struct Flip: Equatable, Sendable {
    /// Whether the reaction is theirs, by their latest click.
    var isOn: Bool
    /// The clicks the program has not answered.
    var asked = Unanswered<Bool>()
  }

  private var reactions: [MessageReaction] = []
  /// By a reaction's text, so two with the same text are one to a person.
  private var flips: [String: Flip] = [:]
  private var actions: [IconAct] = []
  private var reveal = MessageReveal.hover
  private var isPointerOver = false
  /// Whether a click keeps the actions until a press outside.
  private var isPinned = false

  var areActionsInSight: Bool {
    !actions.isEmpty && (reveal == .always || isPointerOver || isPinned)
  }

  package init() {}

  /// A reaction as it is to be drawn: the program's, or with a person's own flip and the
  /// count moved by it.
  func reaction(at place: Int) -> MessageReaction {
    var reaction = reactions[place]
    let wasOn = reaction.on ?? false
    guard let isOn = flips[reaction.text]?.isOn, isOn != wasOn else {
      return reaction
    }
    reaction.on = isOn
    reaction.count = max(0, (reaction.count ?? 0) + (isOn ? 1 : -1))
    return reaction
  }

  /// Brings the state in line with what the program now says of `message`.
  ///
  /// A flip is dropped when the program changes that `on`, unless the change is the late
  /// answer to an earlier click, and when the reaction goes.
  mutating func reconcile<Content: View, Avatar: View>(
    with message: Message<Content, Avatar>
  ) {
    actions = message.actions
    reveal = message.reveal ?? .hover
    guard message.reactions != reactions else {
      return
    }
    let old = reactions
    reactions = message.reactions
    for (text, var flip) in flips {
      // Of two reactions with one text, the first speaks for both.
      guard let now = reactions.first(where: { $0.text == text }) else {
        flips[text] = nil
        continue
      }
      let isOn = now.on ?? false
      guard isOn != old.first(where: { $0.text == text })?.on ?? false else { continue }
      // Clicks alternate, so an `on` that changes to the latest choice can still be the
      // answer to an earlier one: only the last click's answer settles the flip.
      let isEarlier = flip.asked.answers(isOn) && !flip.asked.values.isEmpty
      flips[text] = isEarlier ? flip : nil
    }
  }
}

// MARK: - Events

/// What a message tells its program, or has its view do.
enum MessageReport: Equatable, Sendable {
  /// An action other than `copy` was used.
  case action(Act)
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
    let text = reactions[place].text
    let isOn = !(reaction(at: place).on ?? false)
    var flip = flips[text] ?? Flip(isOn: isOn)
    flip.isOn = isOn
    // Once the kind draws, ask only where the message has a `change` handler: a program
    // without one never answers.
    flip.asked.ask(isOn)
    flips[text] = flip
    return .handled([.change(value: text, isOn: isOn)])
  }

  mutating func click(action place: Int) -> MessageOutcome {
    guard areActionsInSight, actions.indices.contains(place) else {
      return click()
    }
    pin()
    let act = actions[place].act
    return .handled([act == .copy ? .copyBody : .action(act)])
  }

  mutating func pressOutside() {
    isPinned = false
  }

  private mutating func pin() {
    if !actions.isEmpty { isPinned = true }
  }
}
