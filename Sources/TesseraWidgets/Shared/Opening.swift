/// Whether something that folds, such as a preview, is open, between the program's word and
/// a person's.
struct Opening: Equatable, Sendable {
  private(set) var isOpen: Bool
  /// The program's `open` at the last pass.
  private var sent: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The choices the program does not hold yet.
  private var asked = Unanswered<Bool>()

  init(sent: Bool?) {  // swiftlint:disable:this discouraged_optional_boolean
    self.sent = sent
    isOpen = sent ?? false
  }

  /// Takes the program's `open`. A changed one wins over a person's choice, unless it is
  /// an earlier choice coming back while the program does not hold the latest. One that is
  /// no longer given changes nothing.
  mutating func take(_ open: Bool?) {
    // swiftlint:disable:previous discouraged_optional_boolean
    if open != sent {
      sent = open
      // No value answers nothing, and forgets what was asked.
      if !asked.answers(open), let open {
        isOpen = open
      }
    }
    // Once the program holds the latest choice none is waited for. An earlier one that
    // still comes is then followed like any other, so a slow program can open and shut
    // it once more before it settles.
    if sent == isOpen {
      asked = Unanswered()
    }
  }

  /// A person's choice. Answers whether it changed anything.
  mutating func choose(_ isOpen: Bool) -> Bool {
    guard isOpen != self.isOpen else {
      return false
    }
    self.isOpen = isOpen
    // A program that gives no `open` has none to send back late.
    if sent != nil {
      asked.ask(isOpen)
    }
    return true
  }
}
