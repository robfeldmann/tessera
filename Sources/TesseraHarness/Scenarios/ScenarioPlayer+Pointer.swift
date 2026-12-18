import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

extension ScenarioPlayer {
  /// The events of one pointer statement, delivered as one host step, and the time of each
  /// when the statement asks for times, and none otherwise.
  struct PointerStep {
    var events: [InputEvent]
    var times: [Duration]
  }

  /// A pointer statement made ready to deliver, or why it cannot be.
  enum PointerPlan {
    case step(PointerStep)
    case failure(message: String, actual: String)
  }

  /// The cell a target names.
  enum PointerResolution {
    case cell(TerminalPosition)
    case failure(message: String, actual: String)
  }

  /// The gap between the two clicks of a `double-click`, inside the graph's click interval.
  static let doubleClickGap: Duration = .milliseconds(100)

  /// The pause before an untimed `double-click` so it does not continue an earlier click.
  static let untimedDoubleClickLead: Duration = .seconds(1)

  /// The step a `click`, `double-click`, `wheel`, or `drag` plays.
  ///
  /// `clock` is the time the last pointer event of the scenario carried, so an untimed
  /// `double-click` starts later than an earlier click and does not continue it.
  static func pointerPlan(
    for statement: Statement, host: any ScenarioHost, clock: inout Duration
  ) -> PointerPlan {
    func mouse(_ kind: MouseEventKind, at position: TerminalPosition) -> InputEvent {
      .mouse(MouseEvent(kind: kind, position: position))
    }

    switch statement {
    case .click(let button, let target, let time):
      switch resolve(target, host: host) {
      case .failure(let message, let actual):
        return .failure(message: message, actual: actual)
      case .cell(let position):
        let events = [
          mouse(.press(button), at: position), mouse(.release(button), at: position),
        ]
        return .step(timed(events, at: time, clock: &clock))
      }

    case .clickTwice(let button, let target, let time):
      switch resolve(target, host: host) {
      case .failure(let message, let actual):
        return .failure(message: message, actual: actual)
      case .cell(let position):
        let click = [
          mouse(.press(button), at: position), mouse(.release(button), at: position),
        ]
        let first = time ?? clock + untimedDoubleClickLead
        let second = first + doubleClickGap
        clock = second
        return .step(
          PointerStep(events: click + click, times: [first, first, second, second]))
      }

    case .wheel(let direction, let count, let target, let time):
      switch resolve(target, host: host) {
      case .failure(let message, let actual):
        return .failure(message: message, actual: actual)
      case .cell(let position):
        let events = Array(
          repeating: mouse(.scroll(direction), at: position), count: count)
        return .step(timed(events, at: time, clock: &clock))
      }

    case .drag(let button, let from, let to, let time):
      switch (resolve(from, host: host), resolve(to, host: host)) {
      case (.failure(let message, let actual), _), (_, .failure(let message, let actual)):
        return .failure(message: message, actual: actual)
      case (.cell(let start), .cell(let end)):
        let events = [
          mouse(.press(button), at: start), mouse(.drag(button), at: end),
          mouse(.release(button), at: end),
        ]
        return .step(timed(events, at: time, clock: &clock))
      }

    default:
      preconditionFailure("`\(statement.verb)` is not a pointer statement")
    }
  }

  /// `events` all at `time`, or with no times when the statement gives none.
  private static func timed(
    _ events: [InputEvent], at time: Duration?, clock: inout Duration
  ) -> PointerStep {
    guard let time else {
      return PointerStep(events: events, times: [])
    }
    clock = time
    return PointerStep(events: events, times: Array(repeating: time, count: events.count))
  }

  /// The cell `target` names: the cell itself when it is on screen, or for a selector a cell
  /// of the selected view where a press hits it.
  ///
  /// The view's centre is tried first, then each cell of its clip in row order. A press at a
  /// cell hits the view when the view holds the cell, that is, is on the chain of views
  /// there. A view hit nowhere fails, naming what covers its centre.
  static func resolve(_ target: PointerTarget, host: any ScenarioHost)
    -> PointerResolution
  {
    switch target {
    case .cell(let column, let row):
      let size = host.size
      guard column < size.columns, row < size.rows else {
        return .failure(
          message:
            "cell \(column),\(row) is outside the \(size.columns)x\(size.rows) screen",
          actual: "no cell")
      }
      return .cell(TerminalPosition(column: column, row: row))

    case .node(let locator):
      let projection = host.projection
      let node: Projection.Node
      switch locator.resolve(in: projection) {
      case .node(let found):
        node = found
      case .ambiguous(let matches):
        return .failure(
          message:
            "locator `\(locator.description)` matches \(matches.count) nodes; add nth=",
          actual: matches.map(\.path).joined(separator: ", "))
      case .none:
        return .failure(
          message:
            "locator `\(locator.description)` matches no node, so there is nothing to "
            + "press",
          actual: "(no node; types: \(distinctTypes(projection.nodes))"
            + "\(layoutsSuffix(projection.nodes)))")
      }

      let clip = node.clip
      guard !clip.isEmpty else {
        return .failure(
          message: "`\(node.path)` (\(node.type)) shows no cells, so no press reaches it",
          actual: "frame \(node.frame.text), clip \(clip.text)")
      }
      let centre = TerminalPosition(
        column: node.frame.column + node.frame.columns / 2,
        row: node.frame.row + node.frame.rows / 2)
      let first = clip.rect.contains(centre) ? centre : clip.rect.origin
      func holds(_ position: TerminalPosition) -> Bool {
        host.hitPath(at: position).contains { $0.description == node.path }
      }
      if holds(first) {
        return .cell(first)
      }
      for row in clip.row..<(clip.row + clip.rows) {
        for column in clip.column..<(clip.column + clip.columns) {
          let position = TerminalPosition(column: column, row: row)
          if position != first, holds(position) {
            return .cell(position)
          }
        }
      }
      return .failure(
        message: "no press reaches `\(node.path)` "
          + "(\(node.type)\(node.label.map { " \"\($0)\"" } ?? "")): "
          + covering(first, host: host),
        actual: "frame \(node.frame.text), clip \(clip.text)")
    }
  }

  /// What a press at `position` hits instead, for a failure.
  private static func covering(_ position: TerminalPosition, host: any ScenarioHost)
    -> String
  {
    guard let top = HitReading.read(at: position, in: host).reaches else {
      return "nothing is hit at \(position.column),\(position.row)"
    }
    return "at \(position.column),\(position.row), its centre, \(top.named) covers it"
  }

  /// Why a press at `column`,`row` does not reach the view `locator` selects as the
  /// innermost described view there, or `nil` when it does.
  static func hitDifference(
    column: Int, row: Int, locator: Locator, host: any ScenarioHost
  ) -> (message: String, actual: String)? {
    let projection = host.projection
    let node: Projection.Node
    switch locator.resolve(in: projection) {
    case .node(let found):
      node = found
    case .ambiguous(let matches):
      return (
        "locator `\(locator.description)` matches \(matches.count) nodes; add nth=",
        matches.map(\.path).joined(separator: ", ")
      )
    case .none:
      return (
        "locator `\(locator.description)` matches no node",
        "(no node; types: \(distinctTypes(projection.nodes))"
          + "\(layoutsSuffix(projection.nodes)))"
      )
    }
    let size = host.size
    guard column < size.columns, row < size.rows else {
      return (
        "cell \(column),\(row) is outside the \(size.columns)x\(size.rows) screen",
        "no cell"
      )
    }
    let reading = HitReading.read(
      at: TerminalPosition(column: column, row: row), in: host)
    guard let reached = reading.reaches else {
      return ("a press at \(column),\(row) reaches no view", "nothing")
    }
    guard reached.path == node.path else {
      return (
        "a press at \(column),\(row) reaches `\(reached.path)`, not `\(node.path)`",
        reached.line
      )
    }
    return nil
  }

  /// Why the pointer reporting is not `expected`, or `nil` when it is.
  static func trackingDifference(_ expected: PointerTracking, host: any ScenarioHost)
    -> String?
  {
    let actual = host.pointerTracking
    return actual == expected ? nil : "\(actual)"
  }
}
