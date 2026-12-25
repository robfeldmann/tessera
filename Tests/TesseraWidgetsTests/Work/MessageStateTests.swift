import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private typealias Note = Message<EmptyView, EmptyView>

private let acts = [IconAct(.copy), IconAct("reply")]

private func like(_ count: Int?, on: Bool = false) -> MessageReaction {
  MessageReaction("+1", count: count).on(on)
}

private func state(
  _ reactions: [MessageReaction] = [], actions: [IconAct] = [],
  reveal: MessageReveal? = nil
) -> MessageState {
  var state = MessageState()
  update(&state, reactions, actions: actions, reveal: reveal)
  return state
}

private func update(
  _ state: inout MessageState, _ reactions: [MessageReaction],
  actions: [IconAct] = [], reveal: MessageReveal? = nil
) {
  state.reconcile(
    with: Note().reactions(reactions).actions(actions, reveal: reveal))
}

/// The count and whether it is the person's, as drawn.
private func drawn(_ state: MessageState, _ place: Int = 0) -> [Int] {
  let reaction = state.reaction(at: place)
  return [reaction.count ?? 0, reaction.on == true ? 1 : 0]
}

private func changed(_ isOn: Bool) -> MessageOutcome {
  .handled([.change(value: "+1", isOn: isOn)])
}

@Suite
struct MessageReactionTests {
  @Test
  func `a click adds your reaction and a second takes it back`() {
    var message = state([like(2)])
    #expect(message.click(reaction: 0) == changed(true))
    #expect(drawn(message) == [3, 1])
    #expect(message.click(reaction: 0) == changed(false))
    #expect(drawn(message) == [2, 0])
  }

  @Test
  func `taking back a reaction that is yours lowers its count, never below none`() {
    var message = state([like(1, on: true)])
    #expect(message.click(reaction: 0) == changed(false))
    #expect(drawn(message) == [0, 0])
    var uncounted = state([like(nil, on: true)])
    _ = uncounted.click(reaction: 0)
    #expect(drawn(uncounted) == [0, 0])
  }

  @Test
  func `your flip stays while the program leaves that on alone`() {
    var message = state([like(2)])
    _ = message.click(reaction: 0)
    update(&message, [like(5)])
    #expect(drawn(message) == [6, 1])
  }

  @Test
  func `the program's answer is drawn as it stands and settles your flip`() {
    var message = state([like(2)])
    _ = message.click(reaction: 0)
    update(&message, [like(3, on: true)])
    #expect(drawn(message) == [3, 1])
    update(&message, [like(2)])
    #expect(drawn(message) == [2, 0])
  }

  @Test
  func `two quick clicks answered one by one end on the program's value`() {
    var message = state([like(2)])
    _ = message.click(reaction: 0)
    #expect(message.click(reaction: 0) == changed(false))
    // No redraw since the clicks: the second put the choice back where the program is.
    update(&message, [like(3, on: true)])
    #expect(drawn(message) == [3, 1])
    update(&message, [like(2)])
    #expect(drawn(message) == [2, 0])
  }

  @Test
  func `late answers to two quick clicks show for a moment and end on the program's`() {
    var message = state([like(2)])
    _ = message.click(reaction: 0)
    _ = message.click(reaction: 0)
    // A redraw before the program has heard of either click.
    update(&message, [like(2)])
    update(&message, [like(3, on: true)])
    #expect(drawn(message) == [3, 1])
    update(&message, [like(2)])
    #expect(drawn(message) == [2, 0])
  }

  @Test
  func `two quick clicks answered in one redraw leave the program's next change drawn`() {
    var message = state([like(2)])
    _ = message.click(reaction: 0)
    _ = message.click(reaction: 0)
    update(&message, [like(2)])
    #expect(drawn(message) == [2, 0])
    update(&message, [like(3, on: true)])
    #expect(drawn(message) == [3, 1])
  }

  @Test
  func `a reaction that goes away and comes back has forgotten your flip`() {
    var message = state([like(2)])
    _ = message.click(reaction: 0)
    update(&message, [])
    update(&message, [like(2)])
    #expect(drawn(message) == [2, 0])
  }

  @Test
  func `two reactions with the same text are flipped as one`() {
    var message = state([like(2), MessageReaction("ok"), like(7)])
    #expect(message.click(reaction: 2) == changed(true))
    #expect(drawn(message, 0) == [3, 1])
    #expect(drawn(message, 1) == [0, 0])
    #expect(drawn(message, 2) == [8, 1])
    update(&message, [like(2), like(8, on: true)])
    #expect(drawn(message, 0) == [3, 1])
    #expect(message.click(reaction: 0) == changed(false))
    #expect(drawn(message, 1) == [8, 1])
  }

  @Test
  func `a program that answers the first of two same reactions settles the flip`() {
    var message = state([like(2), like(5)])
    _ = message.click(reaction: 1)
    update(&message, [like(3, on: true), like(5)])
    #expect(drawn(message, 1) == [5, 0])
    update(&message, [like(2), like(5)])
    #expect(drawn(message, 0) == [2, 0])
  }

  @Test
  func `a reaction without a count stays without one when clicked`() {
    var message = state([like(nil)])
    _ = message.click(reaction: 0)
    #expect(message.reaction(at: 0).count == nil)
    #expect(message.reaction(at: 0).on == true)
  }
}

@Suite
struct MessageActionTests {
  @Test
  func `the pointer brings the actions and takes them away`() {
    var message = state(actions: acts)
    #expect(!message.areActionsInSight)
    message.pointer(isOver: true)
    #expect(message.areActionsInSight)
    message.pointer(isOver: false)
    #expect(!message.areActionsInSight)
  }

  @Test
  func `a click keeps the actions until a press outside and goes on to the body`() {
    var message = state(actions: acts)
    message.pointer(isOver: true)
    #expect(message.click() == .passed)
    message.pointer(isOver: false)
    update(&message, [like(1)], actions: acts)
    #expect(message.areActionsInSight)
    message.pressOutside()
    #expect(!message.areActionsInSight)
  }

  @Test
  func `a click on a reaction keeps the actions too`() {
    var message = state([like(1)], actions: acts)
    _ = message.click(reaction: 0)
    #expect(message.areActionsInSight)
  }

  @Test
  func `without actions neither the pointer nor a click shows any`() {
    var message = state()
    message.pointer(isOver: true)
    #expect(message.click() == .passed)
    #expect(!message.areActionsInSight)
    message.pointer(isOver: false)
    update(&message, [], actions: acts)
    #expect(!message.areActionsInSight)
  }

  @Test
  func `reveal at always keeps the actions in sight until it says otherwise`() {
    var message = state(actions: acts, reveal: .always)
    #expect(message.areActionsInSight)
    message.pressOutside()
    #expect(message.areActionsInSight)
    update(&message, [], actions: acts, reveal: .hover)
    #expect(!message.areActionsInSight)
    update(&message, [], reveal: .always)
    #expect(!message.areActionsInSight)
  }

  @Test
  func `a reveal that is no longer said goes back to the pointer`() {
    var message = state(actions: acts, reveal: .always)
    update(&message, [], actions: acts)
    #expect(!message.areActionsInSight)
  }

  @Test
  func `a click on an action keeps the actions too`() {
    var message = state(actions: acts)
    message.pointer(isOver: true)
    _ = message.click(action: 1)
    message.pointer(isOver: false)
    #expect(message.areActionsInSight)
  }

  @Test
  func `actions that go and come back are still held by the click`() {
    var message = state(actions: acts)
    _ = message.click()
    update(&message, [])
    #expect(!message.areActionsInSight)
    update(&message, [], actions: acts)
    #expect(message.areActionsInSight)
  }

  @Test
  func `actions that go and come back under the pointer show again`() {
    var message = state(actions: acts)
    message.pointer(isOver: true)
    update(&message, [])
    update(&message, [], actions: acts)
    #expect(message.areActionsInSight)
  }

  @Test
  func `the copy action copies the body and any other is reported by name`() {
    var message = state(actions: acts, reveal: .always)
    #expect(message.click(action: 0) == .handled([.copyBody]))
    #expect(message.click(action: 1) == .handled([.action("reply")]))
  }

  @Test
  func `a click where a hidden action stands only brings the actions`() {
    var message = state(actions: acts)
    #expect(message.click(action: 1) == .passed)
    #expect(message.areActionsInSight)
    #expect(message.click(action: 1) == .handled([.action("reply")]))
  }
}
