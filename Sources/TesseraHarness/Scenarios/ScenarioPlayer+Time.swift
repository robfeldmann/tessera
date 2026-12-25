import TesseraCore

extension ScenarioPlayer {
  /// Why a `settle` or an `expect ticks` does not hold.
  struct TickDifference {
    var message: String
    var expected: String
    var actual: String
  }

  /// How far `settle` moves the views' clock before it gives up.
  static let settleLimit: Duration = .seconds(60)

  /// Moves the views' clock on by `duration`: one step to each instant the views in sight ask
  /// for on the way, and one to the end. A tick that finishes the application ends it, as
  /// it ends a live program.
  static func moveClock(_ duration: Duration, on host: any ScenarioHost) async throws {
    let end = host.time + duration
    while !host.isFinished, let tick = host.nextTick, tick < end {
      try await host.advance(to: tick)
    }
    if !host.isFinished {
      try await host.advance(to: end)
    }
  }

  /// Moves the views' clock from one instant the views ask for to the next until none of them
  /// asks for a tick that comes to an end or a tick finishes the application, and answers
  /// why when that takes longer than ``settleLimit``.
  static func settle(_ host: any ScenarioHost) async throws -> TickDifference? {
    let limit = host.time + settleLimit
    while !host.isFinished, let tick = host.nextTick {
      let ending = host.tickRequirements.filter(\.isBounded)
      guard !ending.isEmpty else {
        break
      }
      guard tick <= limit else {
        return TickDifference(
          message:
            "the views did not settle within \(settleLimit.components.seconds)s of "
            + "the clock: a view still asks for a tick that comes to an end",
          expected: "no tick that comes to an end",
          actual: text(of: ending))
      }
      try await host.advance(to: tick)
    }
    return nil
  }

  /// Why the earliest tick the views in sight ask for is not `expected`, or `nil` when it is.
  /// An interval is compared without the instant it ends at.
  static func tickDifference(_ expected: TickRequirement, on host: any ScenarioHost)
    -> TickDifference?
  {
    let requirements = host.tickRequirements
    let now = host.time
    let next = host.nextTick
    let earliest = requirements.filter { $0.next(after: now) == next }
    let holds =
      switch expected {
      case .at:
        earliest.contains(expected)
      case .every(let interval, _):
        earliest.contains {
          if case .every(let found, _) = $0 { found == interval } else { false }
        }
      case .none:
        requirements.isEmpty
      }
    guard !holds else {
      return nil
    }
    let clock = "at \(text(of: now)) on the clock"
    let message =
      if requirements.isEmpty {
        "no view asks for a tick \(clock)"
      } else if expected == .none {
        "a view asks for a tick \(clock)"
      } else {
        "the earliest tick asked for \(clock) is not `\(text(of: expected))`"
      }
    return TickDifference(
      message: message, expected: text(of: expected),
      actual: earliest.isEmpty ? "none" : text(of: earliest))
  }

  /// `requirements` as `expect ticks` spells them, each once, in the order given.
  private static func text(of requirements: [TickRequirement]) -> String {
    var spelled: [String] = []
    for requirement in requirements {
      let next = text(of: requirement)
      if !spelled.contains(next) {
        spelled.append(next)
      }
    }
    return spelled.joined(separator: ", ")
  }

  private static func text(of requirement: TickRequirement) -> String {
    switch requirement {
    case .at(let instant): "at \(text(of: instant))"
    case .every(let interval, nil): "every \(text(of: interval))"
    case .every(let interval, let end?):
      "every \(text(of: interval)) until \(text(of: end))"
    case .none: "none"
    }
  }

  private static func text(of time: Duration) -> String {
    PointerName.text(nanoseconds: PointerName.nanoseconds(time))
  }
}
