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

  /// The time an untimed `double-click` plays its first click at: a day before time 0, the
  /// earliest an `at TIME` can name.
  ///
  /// The graph counts a press with the click before it when the two are on one cell and at
  /// most its click interval apart, in time order. The scenario's own times start at 0, so a
  /// click before the `double-click` is a day later than its first press and cannot be
  /// continued by it, and a timed click after it is a day later than its second press and
  /// cannot continue it. After an untimed `double-click`, the count starts again.
  static let untimedDoubleClickStart: Duration = .zero - PointerName.longestTime

  /// The step a `click`, `double-click`, `drag`, `move`, or `wheel` plays.
  static func pointerPlan(for statement: Statement, host: any ScenarioHost) -> PointerPlan
  {
    func mouse(
      _ kind: MouseEventKind, at position: TerminalPosition, _ modifiers: Modifiers
    ) -> InputEvent {
      .mouse(MouseEvent(kind: kind, position: position, modifiers: modifiers))
    }

    switch statement {
    case .click(let button, let held, let target, let time):
      switch resolve(target, host: host) {
      case .failure(let message, let actual):
        return .failure(message: message, actual: actual)
      case .cell(let position):
        let events = [
          mouse(.press(button), at: position, held),
          mouse(.release(button), at: position, held),
        ]
        return .step(timed(events, at: time))
      }

    case .clickTwice(let button, let held, let target, let time):
      switch resolve(target, host: host) {
      case .failure(let message, let actual):
        return .failure(message: message, actual: actual)
      case .cell(let position):
        let click = [
          mouse(.press(button), at: position, held),
          mouse(.release(button), at: position, held),
        ]
        let first = time ?? untimedDoubleClickStart
        let second = first + doubleClickGap
        return .step(
          PointerStep(events: click + click, times: [first, first, second, second]))
      }

    case .wheel(let direction, let held, let count, let target, let time):
      switch resolve(target, host: host) {
      case .failure(let message, let actual):
        return .failure(message: message, actual: actual)
      case .cell(let position):
        let events = Array(
          repeating: mouse(.scroll(direction), at: position, held), count: count)
        return .step(timed(events, at: time))
      }

    case .move(let held, let target, let time):
      switch resolve(target, host: host) {
      case .failure(let message, let actual):
        return .failure(message: message, actual: actual)
      case .cell(let position):
        return .step(timed([mouse(.move, at: position, held)], at: time))
      }

    case .drag(let button, let held, let from, let to, let time):
      switch (resolve(from, host: host), resolve(to, host: host)) {
      case (.failure(let message, let actual), _), (_, .failure(let message, let actual)):
        return .failure(message: message, actual: actual)
      case (.cell(let start), .cell(let end)):
        let events = [
          mouse(.press(button), at: start, held), mouse(.drag(button), at: end, held),
          mouse(.release(button), at: end, held),
        ]
        return .step(timed(events, at: time))
      }

    default:
      preconditionFailure("`\(statement.verb)` is not a pointer statement")
    }
  }

  /// `events` all at `time`, or with no times when the statement gives none.
  private static func timed(_ events: [InputEvent], at time: Duration?) -> PointerStep {
    guard let time else {
      return PointerStep(events: events, times: [])
    }
    return PointerStep(events: events, times: Array(repeating: time, count: events.count))
  }

  /// The cell `target` names: the cell itself when it is on screen, or for a selector a cell
  /// of the selected view where a press hits it.
  ///
  /// The view's centre is tried first, then each cell of its clip in row order. A press at a
  /// cell hits the view when the view holds the cell, that is, is on the chain of views
  /// there. A view hit nowhere fails, naming what covers the first cell tried.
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
      func holds(_ position: TerminalPosition) -> Bool {
        host.hitPath(at: position).contains {
          $0.description == (node.owner ?? node.path)
        }
      }
      // A part names the cell a press on it lands on, since another target may lie in its
      // cells: only that cell is pressed.
      if node.owner != nil, node.press == nil {
        return .failure(
          message: "`\(node.path)` has no cell of its own to press: the other targets of "
            + "`\(node.owner ?? "")` cover all its cells",
          actual: "frame \(node.frame.text), clip \(clip.text)")
      }
      if let press = node.press {
        let cell = TerminalPosition(column: press.column, row: press.row)
        guard clip.rect.contains(cell) else {
          return .failure(
            message:
              "the press cell of `\(node.path)` is not shown, so no press reaches it",
            actual: "press \(cell.column),\(cell.row), clip \(clip.text)")
        }
        guard holds(cell) else {
          return .failure(
            message: "no press reaches `\(node.path)` "
              + "(\(node.type)\(node.label.map { " \"\($0)\"" } ?? "")): "
              + covering(cell, named: "the cell its press lands on", host: host),
            actual: "frame \(node.frame.text), clip \(clip.text)")
        }
        return .cell(cell)
      }
      let centre = TerminalPosition(
        column: node.frame.column + node.frame.columns / 2,
        row: node.frame.row + node.frame.rows / 2)
      let centreShows = clip.rect.contains(centre)
      let first = centreShows ? centre : clip.rect.origin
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
          + covering(
            first, named: centreShows ? "its centre" : "its first visible cell",
            host: host),
        actual: "frame \(node.frame.text), clip \(clip.text)")
    }
  }

  /// What a press at `position` hits instead, for a failure.
  private static func covering(
    _ position: TerminalPosition, named cell: String, host: any ScenarioHost
  ) -> String {
    let reading = HitReading.read(at: position, in: host)
    if let closes = reading.closes {
      return "a press at \(position.column),\(position.row), \(cell), closes "
        + "\(closes.layerName) and reaches nothing"
    }
    if let blocker = reading.blockedBy {
      return "a press at \(position.column),\(position.row), \(cell), lands on the inert "
        + "layer of \(blocker.layerName) and reaches nothing"
    }
    guard let top = reading.under else {
      return "nothing is hit at \(position.column),\(position.row)"
    }
    return "at \(position.column),\(position.row), \(cell), \(top.named) covers it"
  }

  /// Why a press at `column`,`row` does not reach the view `locator` selects, as the
  /// innermost described view there or as the button it presses from the row beside it, or
  /// `nil` when it does.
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
    if node.owner != nil,
      !node.clip.rect.contains(TerminalPosition(column: column, row: row))
    {
      return (
        "cell \(column),\(row) is not a cell of `\(node.path)`",
        "frame \(node.frame.text), clip \(node.clip.text)"
      )
    }
    let reading = HitReading.read(
      at: TerminalPosition(column: column, row: row), in: host)
    guard let reached = reading.reaches else {
      let closing =
        reading.closes.map { "closes \($0.layerName) and " }
        ?? reading.blockedBy.map { "lands on the inert layer of \($0.layerName) and " }
        ?? ""
      return ("a press at \(column),\(row) \(closing)reaches no view", "nothing")
    }
    guard reached.path == (node.owner ?? node.path) else {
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
