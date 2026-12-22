import Testing

@testable import TesseraWidgets

private func asked(_ values: Int...) -> Unanswered<Int> {
  var unanswered = Unanswered<Int>()
  for value in values {
    unanswered.ask(value)
  }
  return unanswered
}

@Suite(.timeLimit(.minutes(1)))
struct UnansweredTests {
  @Test
  func `keeps the last eight values asked for`() {
    #expect(asked(1, 2, 3, 4, 5, 6, 7, 8, 9).values == [2, 3, 4, 5, 6, 7, 8, 9])
  }

  @Test
  func `an answer forgets the values asked before it`() {
    var unanswered = asked(1, 2, 3)

    let isAsked = unanswered.answers(2)

    #expect(isAsked)
    #expect(unanswered.values == [3])
  }

  @Test(arguments: [9, nil])
  func `a value of the program's own forgets them all`(value: Int?) {
    var unanswered = asked(1, 2, 3)

    let isAsked = unanswered.answers(value)

    #expect(!isAsked)
    #expect(unanswered.values.isEmpty)
  }

  @Test
  func `asking for the newest value again pushes no older one out`() {
    #expect(asked(1, 2, 2, 2, 2, 2, 2, 2, 2, 2).values == [1, 2])
  }
}
