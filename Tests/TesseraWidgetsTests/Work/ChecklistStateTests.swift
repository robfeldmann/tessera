import Testing

@_spi(Kinds) @testable import TesseraWidgets

private func steps(_ statuses: WorkStatus?...) -> [ChecklistControlStep] {
  statuses.enumerated().map {
    ChecklistControlStep("step \($0.offset)", id: "s\($0.offset)", status: $0.element)
  }
}

private func phase(_ id: String, _ statuses: WorkStatus?...) -> ChecklistControlPhase {
  ChecklistControlPhase(
    id, title: id,
    items: statuses.enumerated().map {
      ChecklistControlStep("\(id) \($0.offset)", id: "\($0.offset)", status: $0.element)
    })
}

private let read = phase("read", .done, .done, .done)
private let mark = phase("mark", .done, .running, .ask, .pending)
private let send = phase("send", .pending, .cancelled)
private let work = [read, mark, send]

private func state(
  _ phases: [ChecklistControlPhase] = work, mode: ChecklistMode? = nil
) -> ChecklistState {
  var state = ChecklistState()
  state.reconcile(with: ChecklistControl(mode: mode, phases: phases))
  return state
}

private func update(
  _ state: inout ChecklistState, _ phases: [ChecklistControlPhase],
  mode: ChecklistMode? = nil
) {
  state.reconcile(with: ChecklistControl(mode: mode, phases: phases))
}

private func folds(_ state: ChecklistState, _ count: Int = 3) -> [Bool] {
  (0..<count).map(state.isFolded)
}

/// A capsule with its popover up.
private func popover(_ phases: [ChecklistControlPhase] = work) -> ChecklistState {
  var list = state(phases, mode: .hud)
  _ = list.press()
  return list
}

private let activated = ChecklistOutcome.handled([.activate])

@Suite
struct ChecklistFoldTests {
  @Test
  func `a phase is folded only while all its steps are done or cancelled`() {
    let list = state([
      phase("a", .done, .cancelled), phase("b", .done, .ask),
      phase("c", .done, nil),
    ])
    #expect(folds(list) == [true, false, false])
  }

  @Test
  func `a phase folds as its last step is finished and unfolds with a new one`() {
    var list = state([mark, send])
    update(&list, [phase("mark", .done, .done, .cancelled, .done), send])
    #expect(list.isFolded(0))
    update(&list, [phase("mark", .done, .done, .done, .done, .pending), send])
    #expect(!list.isFolded(0))
  }

  @Test
  func `what a phase's collapsed says goes before the rule`() {
    let list = state([read.collapsed(false), mark.collapsed()])
    #expect(folds(list, 2) == [false, true])
  }

  @Test
  func `a person's fold holds through finished steps and a new collapsed`() {
    var list = state([mark, send])
    _ = list.press()
    update(&list, [phase("mark", .pending).collapsed(false), send])
    #expect(list.isFolded(0))
    _ = list.press()
    update(&list, [phase("mark", .done).collapsed(), send])
    #expect(!list.isFolded(0))
  }

  @Test
  func `a phase's collapsed counts only when the phase first appears`() {
    var list = state([mark.collapsed(false), send])
    update(&list, [phase("mark", .done).collapsed(false), send.collapsed()])
    #expect(folds(list, 2) == [false, false])
    update(&list, [mark.collapsed(), send])
    #expect(!list.isFolded(0))
    let test = phase("test", .pending)
    update(&list, [mark, send, test.collapsed()])
    #expect(list.isFolded(2))
  }

  @Test
  func `a phase that goes takes its fold with it`() {
    var list = state([mark, send])
    _ = list.press()
    update(&list, [send])
    update(&list, [mark, send])
    #expect(!list.isFolded(0))
  }

  @Test
  func `a fold that was never changed stays with the rule`() {
    var list = state([mark, send])
    #expect(list.right() == .handled())
    update(&list, [phase("mark", .done), send])
    #expect(list.isFolded(0))
  }

  @Test
  func `a single phase without a title has no row and is never folded`() {
    var list = state([
      ChecklistControlPhase("only", items: steps(.done, .done)).collapsed()
    ])
    #expect(!list.hasPhaseRows)
    #expect(!list.isFolded(0))
    #expect(list.cursorPlace == nil)
    #expect(list.down() == .passed)
    #expect(list.press() == .passed)
    #expect(list.left() == .passed)
    #expect(list.click(phase: 0) == .passed)
  }

  @Test
  func `an untitled phase beside another has a row of its own`() {
    let list = state([ChecklistControlPhase("only", items: steps(.done)), send])
    #expect(list.hasPhaseRows)
    #expect(list.isFolded(0))
    #expect(list.cursorPlace == 0)
  }
}

@Suite
struct ChecklistCursorTests {
  @Test
  func `the cursor starts on the first phase`() {
    #expect(state().cursorPlace == 0)
  }

  @Test
  func `the cursor follows its phase when the list changes around it`() {
    var list = state()
    _ = list.down()
    update(&list, [send, phase("mark", .done)])
    #expect(list.cursorPlace == 1)
  }

  @Test
  func `the cursor goes to the nearest phase left above when its own goes`() {
    var list = state()
    _ = list.down()
    _ = list.down()
    update(&list, [read, phase("new", .pending)])
    #expect(list.cursorPlace == 0)
  }

  @Test
  func `the cursor goes below when no phase is left above its own`() {
    var list = state()
    _ = list.down()
    update(&list, [phase("new", .pending), send])
    #expect(list.cursorPlace == 1)
  }

  @Test
  func `the cursor goes above rather than below when phases are left on both sides`() {
    var list = state()
    _ = list.down()
    update(&list, [read, send])
    #expect(list.cursorPlace == 0)
  }

  @Test
  func `the cursor goes to the closest of the phases left above`() {
    let four = ["a", "b", "c", "d"].map { phase($0, .pending) }
    var list = state(four)
    _ = list.down()
    _ = list.down()
    update(&list, [four[0], four[1], four[3]])
    #expect(list.cursorPlace == 1)
  }

  @Test
  func `an open popover puts the cursor on the current step when its phases are new`() {
    var list = popover([])
    update(&list, [read, mark], mode: .hud)
    #expect(list.cursorPlace == 1)
    let replaced = [phase("a", .done), phase("b", .done), phase("c", .running)]
    update(&list, replaced, mode: .hud)
    #expect(list.cursorPlace == 2)
  }

  @Test
  func `a single phase with a title has a row that folds`() {
    var list = state([read])
    #expect(list.hasPhaseRows)
    #expect(list.cursorPlace == 0)
    #expect(list.isFolded(0))
    #expect(list.press() == .handled())
    #expect(!list.isFolded(0))
  }

  @Test
  func `the cursor starts over when every phase was replaced`() {
    var list = state()
    _ = list.down()
    update(&list, [phase("a", .pending), phase("b", .pending)])
    #expect(list.cursorPlace == 0)
  }

  @Test
  func `the cursor moves through two phases with the same id which share a fold`() {
    let twins = [phase("a", .pending), phase("a", .pending), phase("b", .pending)]
    var list = state(twins)
    #expect(list.down() == .handled())
    #expect(list.cursorPlace == 1)
    update(&list, twins + [send])
    #expect(list.cursorPlace == 1)
    _ = list.press()
    #expect(folds(list) == [true, true, false])
    #expect(list.down() == .handled())
    #expect(list.cursorPlace == 2)
    update(&list, [phase("a", .pending), phase("b", .pending)])
    #expect(list.cursorPlace == 1)
    #expect(list.isFolded(0))
  }

  @Test
  func `an empty list has no cursor and takes no key until phases come`() {
    var list = state([])
    #expect(list.cursorPlace == nil)
    #expect(list.count == ChecklistCount(finished: 0, total: 0))
    #expect(list.currentStep == nil)
    #expect(list.down() == .passed)
    #expect(list.press() == .passed)
    update(&list, work)
    #expect(list.cursorPlace == 0)
  }

  @Test
  func `a phase without steps keeps its row without a count and unfolded`() {
    var list = state([ChecklistControlPhase("later", title: "Later", items: []), send])
    #expect(list.count(ofPhase: 0) == nil)
    #expect(!list.isFolded(0))
    #expect(list.press() == .handled())
    #expect(list.isFolded(0))
  }

  @Test
  func `a list of phases without a single step has no rows`() {
    var list = state([
      ChecklistControlPhase("a", title: "a", items: []),
      ChecklistControlPhase("b", title: "b", items: []),
    ])
    #expect(!list.hasPhaseRows)
    #expect(list.down() == .passed)
    #expect(list.press() == .passed)
  }
}

@Suite
struct ChecklistCountTests {
  @Test
  func `cancelled steps count as finished in a phase and in all`() {
    let list = state()
    #expect(list.count(ofPhase: 1) == ChecklistCount(finished: 1, total: 4))
    #expect(list.count(ofPhase: 2) == ChecklistCount(finished: 1, total: 2))
    #expect(list.count == ChecklistCount(finished: 5, total: 9))
  }

  @Test
  func `the current step is the first active one even after a pending one`() {
    let list = state([send, mark])
    #expect(list.currentStep?.text.plainText == "mark 1")
  }

  @Test
  func `without an active step the current one is the first pending one`() {
    let list = state([phase("a", .done, .ask, nil), send])
    #expect(list.currentStep?.text.plainText == "a 2")
  }

  @Test
  func `a capsule whose steps are all taken away closes its popover`() {
    var list = state([send], mode: .hud)
    _ = list.press()
    #expect(list.isCapsuleOpen)
    update(&list, [])
    #expect(!list.isCapsuleOpen)
  }

  @Test
  func `with only asking steps left the current one is the first that asks`() {
    let asking = [read, phase("b", .done, .ask), phase("c", .ask)]
    var list = state(asking, mode: .hud)
    #expect(list.currentStep?.text.plainText == "b 1")
    #expect(list.press() == activated)
    #expect(list.cursorPlace == 1)
  }

  @Test
  func `with all steps done there is no current step and nothing is open`() {
    var list = state([read], mode: .reminder)
    #expect(list.currentStep == nil)
    #expect(list.count == ChecklistCount(finished: 3, total: 3))
    #expect(list.openSteps.isEmpty)
    #expect(list.press() == .passed)
    #expect(list.right() == .passed)
    #expect(list.clickReminder() == .passed)
    #expect(!list.isReminderOpen)
  }

  @Test
  func `a reminder lists the pending, running and asking steps in order`() {
    let open = state().openSteps.map(\.text.plainText)
    #expect(open == ["mark 1", "mark 2", "mark 3", "send 0"])
  }
}

@Suite
struct ChecklistKeyTests {
  @Test
  func `down and up move the cursor between phases`() {
    var list = state()
    #expect(list.down() == .handled())
    #expect(list.cursorPlace == 1)
    #expect(list.up() == .handled())
    #expect(list.cursorPlace == 0)
  }

  @Test
  func `down and up past the ends of the full list go on to the page`() {
    var list = state()
    #expect(list.up() == .passed)
    _ = list.down()
    _ = list.down()
    #expect(list.down() == .passed)
    #expect(list.cursorPlace == 2)
  }

  @Test
  func `down and up past the ends of the popover do nothing`() {
    var list = popover([send, mark])
    #expect(list.cursorPlace == 1)
    #expect(list.down() == .handled())
    #expect(list.up() == .handled())
    #expect(list.up() == .handled())
    #expect(list.cursorPlace == 0)
  }

  @Test
  func `enter or space folds and unfolds in the list and in the popover`() {
    for var list in [state(), popover()] {
      let was = list.isFolded(list.cursorPlace ?? -1)
      #expect(list.press() == .handled())
      #expect(list.isFolded(list.cursorPlace ?? -1) == !was)
      #expect(list.press() == .handled())
      #expect(list.isFolded(list.cursorPlace ?? -1) == was)
    }
  }

  @Test
  func `right unfolds and left folds and neither undoes itself`() {
    for var list in [state(), popover()] {
      let place = list.cursorPlace ?? -1
      for _ in 0..<2 {
        #expect(list.left() == .handled())
        #expect(list.isFolded(place))
      }
      for _ in 0..<2 {
        #expect(list.right() == .handled())
        #expect(!list.isFolded(place))
      }
    }
  }

  @Test
  func `a reminder opens and closes with enter, space, right and left`() {
    var list = state(mode: .reminder)
    #expect(!list.isReminderOpen)
    #expect(list.press() == .handled())
    #expect(list.isReminderOpen)
    #expect(list.press() == .handled())
    #expect(!list.isReminderOpen)
    #expect(list.right() == .handled())
    #expect(list.right() == .handled())
    #expect(list.isReminderOpen)
    #expect(list.left() == .handled())
    #expect(list.left() == .handled())
    #expect(!list.isReminderOpen)
    #expect(list.down() == .passed)
  }

  @Test
  func `enter on a capsule shows the popover on the current step's phase`() {
    var list = state([read, send, mark], mode: .hud)
    #expect(!list.isCapsuleOpen)
    #expect(list.press() == activated)
    #expect(list.isCapsuleOpen)
    #expect(list.cursorPlace == 2)
  }

  @Test
  func `the popover starts on the current step again each time it opens`() {
    var list = popover()
    _ = list.down()
    _ = list.escape()
    _ = list.press()
    #expect(list.cursorPlace == 1)
  }

  @Test
  func `the popover of a finished list starts on the first phase`() {
    let list = popover([read, phase("b", .done)])
    #expect(list.cursorPlace == 0)
  }

  @Test
  func `a capsule of no steps still opens and reports it`() {
    var list = state([], mode: .hud)
    #expect(list.press() == activated)
    #expect(list.press() == .handled())
    #expect(list.down() == .handled())
    #expect(list.left() == .handled())
  }

  @Test
  func `a capsule at rest takes no key of the list`() {
    var list = state(mode: .hud)
    #expect(list.down() == .passed)
    #expect(list.right() == .passed)
    #expect(list.left() == .passed)
    #expect(list.click(phase: 0) == .passed)
  }

  @Test
  func `escape closes the popover and is taken`() {
    var list = popover()
    #expect(list.escape() == .handled())
    #expect(!list.isCapsuleOpen)
  }

  @Test(arguments: [ChecklistMode.full, .hud, .reminder])
  func `escape without a popover goes on to the program`(mode: ChecklistMode) {
    var list = state(mode: mode)
    #expect(list.escape() == .passed)
  }

  @Test
  func `tab closes the popover and goes on`() {
    var list = popover()
    #expect(list.tab() == .passed)
    #expect(!list.isCapsuleOpen)
  }
}

@Suite
struct ChecklistMouseTests {
  @Test
  func `a click on a phase takes the cursor there and folds it`() {
    for var list in [state(), popover()] {
      #expect(list.click(phase: 2) == .handled())
      #expect(list.cursorPlace == 2)
      #expect(list.isFolded(2))
    }
  }

  @Test
  func `a click on a finished phase unfolds it`() {
    var list = state()
    #expect(list.click(phase: 0) == .handled())
    #expect(!list.isFolded(0))
  }

  @Test
  func `a click on the capsule shows the popover, then closes it`() {
    var list = state(mode: .hud)
    #expect(list.clickCapsule() == activated)
    #expect(list.isCapsuleOpen)
    #expect(list.cursorPlace == 1)
    #expect(list.clickCapsule() == activated)
    #expect(!list.isCapsuleOpen)
  }

  @Test
  func `a list without a capsule or a reminder takes no click on either`() {
    var list = state()
    #expect(list.clickCapsule() == .passed)
    #expect(list.clickReminder() == .passed)
    #expect(!list.isCapsuleOpen)
    #expect(!list.isReminderOpen)
  }

  @Test
  func `a click outside closes the popover and does no more`() {
    var list = popover()
    #expect(list.clickOutside() == .handled())
    #expect(!list.isCapsuleOpen)
    #expect(list.clickOutside() == .passed)
  }

  @Test
  func `a click on a reminder shows its steps, then hides them`() {
    var list = state(mode: .reminder)
    #expect(list.clickReminder() == .handled())
    #expect(list.isReminderOpen)
    #expect(list.clickReminder() == .handled())
    #expect(!list.isReminderOpen)
  }

  @Test
  func `a changed mode closes the capsule and an update does not`() {
    var list = popover()
    update(&list, [mark], mode: .hud)
    #expect(list.isCapsuleOpen)
    update(&list, [mark])
    #expect(!list.isCapsuleOpen)
    update(&list, [mark], mode: .hud)
    #expect(!list.isCapsuleOpen)
  }

  @Test
  func `an open reminder stays open through updates and other modes`() {
    var list = state(mode: .reminder)
    _ = list.press()
    update(&list, [read], mode: .reminder)
    update(&list, [mark])
    update(&list, [mark], mode: .reminder)
    #expect(list.isReminderOpen)
  }
}
