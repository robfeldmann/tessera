import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// Plays one parsed scenario against an application in an ``ApplicationRegistry``.
///
/// A failing `expect`, `check`, or `shot` is recorded with the screen at that moment and the
/// run continues, so one run reports every failure. The run stops early only when the host
/// itself fails, because later statements would run against a broken session.
@MainActor
enum ScenarioPlayer {
  /// What a played scenario collected.
  private final class Outcome {
    var failures: [ScenarioFailure] = []
    var observations: [ScenarioObservation] = []
    var recorded: [GoldenChange] = []
    var trace: [TraceRecord] = []
    let onPicture: (@MainActor (ShotPicture) -> Void)?

    init(onPicture: (@MainActor (ShotPicture) -> Void)?) {
      self.onPicture = onPicture
    }
  }

  /// What `focus` and `expect focused` read from a locator: the focusable node it selects, or
  /// why none is.
  private enum FocusTarget {
    case failure(message: String, actual: String)
    case node(Projection.Node)
  }

  /// What a one-off command reads from an application: its screen, its node tree, and the
  /// projection both come from.
  struct Picture {
    var size: TerminalSize
    var rows: [String]
    var tree: [String]
    var projection: Projection

    /// What a press at the cell `picture(of:at:hitting:registry:)` was asked about
    /// reaches; `nil` when it was asked about none.
    var hit: HitReading?
  }

  /// The terminal `shot --svg` draws its picture in: true colour, reporting the dark
  /// theme's colours, so the picture shows the colours an application draws in a dark
  /// terminal.
  static let pictureTerminal = TerminalProfile(colors: .truecolor, theme: .dark)

  /// Plays `scenario` and reports it under `name`.
  ///
  /// With a `goldens` store, each `shot` is checked against its golden files or recorded;
  /// without one, a `shot` only observes. With `onPicture`, each `shot` also hands over its
  /// screen drawn as SVG.
  static func run(
    _ scenario: Scenario,
    name: String,
    registry: ApplicationRegistry,
    goldens: GoldenStore? = nil,
    onPicture: (@MainActor (ShotPicture) -> Void)? = nil
  ) async -> ScenarioReport {
    func setupFailure(
      _ line: SourceLine, verb: String, message: String
    ) -> ScenarioReport {
      ScenarioReport(
        scenario: name,
        failures: [
          ScenarioFailure(
            line: line.number, statement: line.text, verb: verb, message: message)
        ]
      )
    }

    let entry: ApplicationRegistry.Entry
    do {
      entry = try registry.entry(named: scenario.app)
    } catch {
      return setupFailure(scenario.appLine, verb: "harness", message: error.description)
    }

    let outcome = Outcome(onPicture: onPicture)
    do {
      try await entry.headless(scenario.viewport, scenario.terminal) { host in
        await play(scenario, on: host, goldens: goldens, into: outcome)
      }
    } catch let error as HostError {
      return setupFailure(
        scenario.sizeLine ?? scenario.appLine, verb: error.verb, message: error.message)
    } catch {
      return setupFailure(scenario.appLine, verb: "harness", message: "\(error)")
    }
    return ScenarioReport(
      scenario: name,
      failures: outcome.failures,
      observations: outcome.observations,
      recorded: outcome.recorded,
      trace: outcome.trace
    )
  }

  /// The screen and node tree of the app registered as `name`, at `viewport`, with no input.
  static func picture(
    of name: String,
    at viewport: Viewport,
    hitting position: TerminalPosition? = nil,
    registry: ApplicationRegistry
  ) async throws -> Picture {
    final class Box {
      var picture: Picture?
    }
    let box = Box()
    try await registry.entry(named: name).headless(viewport, TerminalProfile()) { host in
      let projection = host.projectionWithPressEvents
      box.picture = Picture(
        size: host.size,
        rows: host.screenRows.dropTrailingEmptyRows(),
        tree: treeLines(projection),
        projection: projection,
        hit: position.map { HitReading.read(at: $0, in: host) })
    }
    guard let picture = box.picture else {
      throw HostError(verb: "harness", message: "the application never started")
    }
    return picture
  }

  /// The screen of the app registered as `name`, at `viewport`, with no input, drawn as SVG
  /// in ``pictureTerminal``.
  ///
  /// The application runs afresh in that terminal, so the picture can differ from the
  /// text ``picture(of:at:hitting:registry:)`` reads, which comes from a terminal with no
  /// colour: an application may draw other glyphs when it has no colour to draw with.
  static func svg(
    of name: String, at viewport: Viewport, registry: ApplicationRegistry
  ) async throws -> String {
    final class Box {
      var svg: String?
    }
    let box = Box()
    try await registry.entry(named: name).headless(viewport, pictureTerminal) { host in
      box.svg = ScreenSVG.text(of: host.screen, theme: pictureTerminal.theme ?? .dark)
    }
    guard let svg = box.svg else {
      throw HostError(verb: "harness", message: "the application never started")
    }
    return svg
  }

  /// Plays `steps`, each one statement of a scenario's body, that the application `name` is
  /// registered to be read after.
  ///
  /// It throws at a step that is no such statement, that fails, or that leaves every cell and
  /// style of the screen as it was, and when the last step ends on the first screen: a
  /// picture taken after them would show the application as it started. The cursor does not
  /// count, since a picture leaves it out.
  static func take(_ steps: [String], of name: String, on host: any ScenarioHost)
    async throws
  {
    let start = host.screen.rows
    var before = start
    for step in steps {
      func error(_ message: String) -> HostError {
        HostError(verb: "harness", message: "app `\(name)`, step `\(step)`: \(message)")
      }
      let scenario: Scenario
      do {
        scenario = try ScenarioParser.parse(
          "app a\n\(step)", file: name, knownApps: ["a"])
      } catch let refusal as ScenarioParseError {
        throw error(refusal.message)
      }
      guard scenario.lines.count == 1 else {
        throw error("a step is one statement of a scenario's body")
      }
      let outcome = Outcome(onPicture: nil)
      await play(scenario, on: host, goldens: nil, into: outcome)
      if let failure = outcome.failures.first {
        throw error(failure.message)
      }
      let after = host.screen.rows
      guard after != before else {
        throw error("it changes nothing on the screen")
      }
      before = after
    }
    if !steps.isEmpty, before == start {
      throw HostError(
        verb: "harness",
        message: "app `\(name)`: its steps end on the screen it starts with")
    }
  }

  /// Plays every statement against `host`, stopping early when the host fails or the app
  /// finishes.
  ///
  /// A live host returns the moment the application reports `isFinished`, so nothing after
  /// that can happen in a terminal. The statement that finishes the application is the last
  /// one that runs, and the rest of its input is not delivered; the next statement, whatever it
  /// is, fails with a message that names the line that finished the application, and the run
  /// ends there.
  private static func play(
    _ scenario: Scenario,
    on host: any ScenarioHost,
    goldens: GoldenStore?,
    into outcome: Outcome
  ) async {
    defer {
      outcome.trace = host.records
    }
    var finisher: ScenarioLine?
    for line in scenario.lines {
      func failure(
        _ message: String, verb: String? = nil, expected: String? = nil,
        actual: String? = nil, showsScreen: Bool = true, rule: String? = nil,
        node: String? = nil
      ) -> ScenarioFailure {
        ScenarioFailure(
          line: line.number,
          statement: line.source,
          verb: verb ?? line.statement.verb,
          message: message,
          expected: expected,
          actual: actual,
          screen: showsScreen ? screenForReport(host.screenRows) : nil,
          rule: rule,
          node: node
        )
      }

      func deliver(_ events: [InputEvent]) async -> Bool {
        for event in events {
          do {
            try await host.send(event)
          } catch {
            outcome.failures.append(
              failure("the host could not deliver the event: \(error)", verb: "harness"))
            return false
          }
          if host.isFinished {
            finisher = line
            break
          }
        }
        return true
      }

      if host.isFinished {
        let cause =
          finisher.map {
            "the application finished at line \($0.number) (`\($0.source)`)"
          }
          ?? "the application had already finished when the scenario started"
        outcome.failures.append(
          failure("\(cause), and in a terminal nothing after it runs", showsScreen: false)
        )
        return
      }

      switch line.statement {
      case .resize(let columns, let rows):
        guard await deliver([.resize(TerminalSize(columns: columns, rows: rows))]) else {
          return
        }

      case .key(let key):
        guard await deliver([.key(key)]) else {
          return
        }

      case .type(let text):
        guard await deliver(text.map { .key(Key(code: .character($0))) }) else {
          return
        }

      case .paste(let text):
        guard await deliver([.paste(text)]) else {
          return
        }

      case .event(let locator, let name, let value):
        guard
          let target = eventTarget(
            locator: locator, event: name, host: host,
            fail: { outcome.failures.append(failure($0, actual: $1)) })
        else {
          continue
        }
        let event = DescribedEvent(name: name, value: value)
        let disposition: EventDisposition
        do {
          disposition = try await host.deliver(event, to: target.identity)
        } catch let error as EventDeliveryError {
          outcome.failures.append(
            failure("event `\(name)` was not delivered: \(error)", actual: target.path))
          continue
        } catch {
          outcome.failures.append(
            failure("the host could not deliver the event: \(error)", verb: "harness"))
          return
        }
        if host.isFinished {
          finisher = line
        }
        if disposition == .ignored {
          outcome.failures.append(
            failure(
              "`\(target.path)` (role \(target.role)) did not take the event `\(name)`"
                + (value.map { " with value \(DescriptionText.text($0))" } ?? ""),
              actual: "(ignored)"))
        }

      case .focus(let locator):
        let projection = host.projection
        switch focusableNode(locator, in: projection) {
        case .failure(let message, let actual):
          outcome.failures.append(failure(message, actual: actual))
        case .node(let node):
          guard
            let identity = host.diagnostics.nodes.first(where: {
              $0.identity.description == node.path
            })?.identity
          else {
            outcome.failures.append(
              failure("`\(node.path)` is no longer in the graph", actual: node.path))
            continue
          }
          do {
            if try await !host.focus(identity) {
              outcome.failures.append(
                failure(
                  "`\(node.path)` is not in the focus order, so no key reaches it: "
                    + "it is not visible",
                  actual:
                    "focus order [\(projection.focus.order.joined(separator: ", "))]"
                ))
            }
          } catch {
            outcome.failures.append(
              failure("the host could not deliver the event: \(error)", verb: "harness"))
            return
          }
        }

      case .click, .clickTwice, .wheel, .drag, .move:
        switch pointerPlan(for: line.statement, host: host) {
        case .failure(let message, let actual):
          outcome.failures.append(failure(message, actual: actual))
        case .step(let step):
          do {
            try await host.send(
              step.events[0], at: step.times.first,
              queued: Array(step.events.dropFirst()),
              queuedAt: Array(step.times.dropFirst()), advancesClock: false)
          } catch {
            outcome.failures.append(
              failure("the host could not deliver the event: \(error)", verb: "harness"))
            return
          }
          if host.isFinished {
            finisher = line
          }
        }

      case .bytes(let bytes):
        var parser = InputParser()
        let events = parser.feed(contentsOf: bytes) + parser.flush()
        guard await deliver(events) else {
          return
        }

      case .shot(let shotName):
        let screen = host.screen
        outcome.observations.append(
          ScenarioObservation(
            line: line.number, verb: "shot", name: shotName,
            lines: screenForReport(screen.textRows)))
        outcome.onPicture?(
          ShotPicture(
            name: shotName,
            svg: ScreenSVG.text(of: screen, theme: scenario.terminal.theme ?? .dark)))
        guard let goldens else {
          continue
        }
        switch goldens.check(shot: shotName, screen: screen) {
        case .matches:
          break
        case .recorded(let changes):
          outcome.recorded.append(contentsOf: changes)
        case .drifted(let message, let expected, let actual):
          outcome.failures.append(failure(message, expected: expected, actual: actual))
        case .unusable(let message):
          outcome.failures.append(failure(message, showsScreen: false))
        case .failed(let message):
          outcome.failures.append(failure(message, verb: "harness"))
        }

      case .tree:
        outcome.observations.append(
          ScenarioObservation(
            line: line.number, verb: "tree", name: nil,
            lines: treeLines(host.projection)))

      case .dump:
        outcome.observations.append(
          ScenarioObservation(
            line: line.number, verb: "dump", name: nil, lines: [],
            projection: host.projectionWithPressEvents))

      case .check(let rules):
        let ran = rules.isEmpty ? CheckRule.allCases : rules
        let violations = host.violations(of: ran)
        // A named rule is asked to hold, so a warning of it fails; a bare `check` reports
        // warnings and fails only on errors.
        let named = !rules.isEmpty
        var warnings: [String] = []
        for violation in violations {
          if violation.severity == CheckRule.Severity.warning.rawValue, !named {
            warnings.append(violation.text)
            continue
          }
          outcome.failures.append(
            failure(
              "\(violation.rule) at \(violation.node): \(violation.detail)",
              rule: violation.rule, node: violation.node))
        }
        outcome.observations.append(
          ScenarioObservation(
            line: line.number, verb: "check", name: nil,
            lines: ["ran \(ran.map(\.rawValue).joined(separator: ", "))"] + warnings))

      case .expectText(let row, let text):
        if let message = expectText(row: row, text: text, rows: host.screenRows) {
          outcome.failures.append(
            failure(message.text, expected: text, actual: message.actual))
        }

      case .expectScreen(let expectedRows):
        if let difference = screenDifference(
          expected: expectedRows, rows: host.screenRows)
        {
          outcome.failures.append(
            failure(
              difference.message, expected: difference.expected, actual: difference.actual
            ))
        }

      case .expectNode(let locator, let frame):
        if let difference = nodeDifference(locator: locator, frame: frame, host: host) {
          outcome.failures.append(
            failure(
              difference.message, expected: frame.description, actual: difference.actual))
        }

      case .expectNodeShown(let locator, let shown):
        if let difference = shownDifference(locator, shown, projection: host.projection) {
          outcome.failures.append(
            failure(
              difference.message, expected: "\(shown.rawValue)", actual: difference.actual
            ))
        }

      case .expectFocused(let locator):
        if let difference = focusDifference(locator, projection: host.projection) {
          outcome.failures.append(
            failure(
              difference.message, expected: locator?.description ?? "none",
              actual: difference.actual))
        }

      case .expectState(let locator, let key, let value):
        if let difference = stateDifference(
          locator, key: key, value: value, projection: host.projection)
        {
          outcome.failures.append(
            failure(
              difference.message, expected: "\(key)=\(value)", actual: difference.actual))
        }

      case .expectHit(let column, let row, let locator):
        if let difference = hitDifference(
          column: column, row: row, locator: locator, host: host)
        {
          outcome.failures.append(
            failure(
              difference.message, expected: locator.description, actual: difference.actual
            ))
        }

      case .expectMouseTracking(let expected):
        if let actual = trackingDifference(expected, host: host) {
          outcome.failures.append(
            failure(
              "the application asks the terminal for \(actual) pointer tracking",
              expected: "\(expected)", actual: actual))
        }

      case .expectClipboard(let text):
        if let difference = clipboardDifference(text, records: host.records) {
          outcome.failures.append(
            failure(
              difference.message, expected: Tokenizer.quoted(text),
              actual: difference.actual))
        }

      case .expectCell(let row, let column, let words):
        let screen = host.screen
        guard screen.rows.indices.contains(row), screen.rows[row].indices.contains(column)
        else {
          outcome.failures.append(
            failure(
              "cell \(row),\(column) is outside the \(screen.rows.count)-row screen",
              expected: words.joined(separator: " "), actual: "(no cell)"))
          continue
        }
        var cell = screen.rows[row][column]
        // A continuation cell shows the style of the wide grapheme it belongs to.
        if cell.isContinuation, column > 0 {
          cell = screen.rows[row][column - 1]
        }
        let style = ScreenGrid.style(of: cell.cell, palette: screen.palette)
        if let problem = CellStyleSpec.difference(words: words, style: style) {
          outcome.failures.append(
            failure(
              "cell \(row),\(column) (`\(cell.cell.character)`): \(problem)",
              expected: words.joined(separator: " "),
              actual: style.isEmpty ? "default" : style))
        }

      case .expectWireframe(let path, let reference, let locator):
        if let problem = wireframeProblem(
          path: path, reference: reference, locator: locator, host: host)
        {
          outcome.failures.append(
            failure(
              problem.message, expected: problem.expected, actual: problem.actual))
        }

      case .wait(let duration):
        do {
          try await moveClock(duration, on: host)
        } catch {
          outcome.failures.append(
            failure("the host could not draw the tick: \(error)", verb: "harness"))
          return
        }
        if host.isFinished {
          finisher = line
        }

      case .settle:
        do {
          if let difference = try await settle(host) {
            outcome.failures.append(
              failure(
                difference.message, expected: difference.expected,
                actual: difference.actual))
          }
        } catch {
          outcome.failures.append(
            failure("the host could not draw the tick: \(error)", verb: "harness"))
          return
        }
        if host.isFinished {
          finisher = line
        }

      case .expectTicks(let expected):
        if let difference = tickDifference(expected, on: host) {
          outcome.failures.append(
            failure(
              difference.message, expected: difference.expected, actual: difference.actual
            )
          )
        }

      case .expectCost(let bounds):
        if let difference = costDifference(bounds, record: host.lastRecord) {
          outcome.failures.append(
            failure(
              difference.message,
              expected: bounds.map(\.description).joined(separator: " "),
              actual: difference.actual, showsScreen: false))
        }
      }
    }
  }

  // MARK: Events

  /// The described node `locator` selects, or `nil` after reporting through `fail` why none
  /// can receive `event`.
  ///
  /// Only described nodes are candidates, so the label a kind shows in its own cells does
  /// not make the kind and its text ambiguous. A locator that matches no described node
  /// but matches a node drawn as cells fails saying so.
  private static func eventTarget(
    locator: Locator, event: String, host: any ScenarioHost,
    fail: (_ message: String, _ actual: String) -> Void
  ) -> (path: String, role: String, identity: NodeIdentity)? {
    let projection = host.projection
    func isDescribed(_ node: Projection.Node) -> Bool {
      node.props != nil && node.owner == nil
    }
    switch locator.resolve(in: projection, where: isDescribed) {
    case .none:
      if let nth = locator.nth {
        var unnumbered = locator
        unnumbered.nth = nil
        let described: [Projection.Node]
        switch unnumbered.resolve(in: projection, where: isDescribed) {
        case .none: described = []
        case .node(let node): described = [node]
        case .ambiguous(let matches): described = matches
        }
        if !described.isEmpty {
          fail(
            "nth=\(nth) is past the \(described.count) described nodes that match locator "
              + "`\(unnumbered.description)`; nth counts described nodes for `event`",
            described.map(\.path).joined(separator: ", "))
          return nil
        }
      }
      switch locator.resolve(in: projection) {
      case .node(let node):
        if let owner = node.owner {
          fail(
            "`\(node.path)` is a part of `\(owner)`, not a view that takes events; send "
              + "the event `\(event)` to the owner `\(owner)`",
            node.path)
          return nil
        }
        fail(
          "`\(node.path)` (\(node.type)) is drawn as cells, not as a described view, and "
            + "takes no events, so the event `\(event)` has no receiver",
          node.path)
        return nil
      case .ambiguous(let matches):
        if matches.allSatisfy({ $0.owner != nil }) {
          fail(
            "locator `\(locator.description)` matches \(matches.count) parts of views, "
              + "which take no events; send the event `\(event)` to the owner",
            matches.map(\.path).joined(separator: ", "))
          return nil
        }
        fail(
          "locator `\(locator.description)` matches \(matches.count) nodes, all drawn as "
            + "cells, and none a described view that takes the event `\(event)`",
          matches.map(\.path).joined(separator: ", "))
        return nil
      case .none:
        break
      }
      fail(
        "locator `\(locator.description)` matches no node, so the event `\(event)` has no "
          + "receiver",
        "(no node; types: \(distinctTypes(projection.nodes))"
          + "\(layoutsSuffix(projection.nodes)))")
      return nil
    case .ambiguous(let matches):
      fail(
        "locator `\(locator.description)` matches \(matches.count) described nodes; add nth=",
        matches.map(\.path).joined(separator: ", "))
      return nil
    case .node(let node):
      guard
        let role = node.role,
        let identity = host.diagnostics.nodes.first(where: {
          $0.identity.description == node.path
        })?.identity
      else {
        fail("`\(node.path)` is no longer in the graph", node.path)
        return nil
      }
      return (node.path, role, identity)
    }
  }

  // MARK: Focus

  /// The focusable node `locator` selects. Only focusable nodes are candidates, so the label
  /// a kind shows in its own cells does not make the kind and its text ambiguous, and `nth`
  /// counts focusable nodes. A locator that matches no focusable node but matches another
  /// fails saying that node takes no focus. A node that asks for focus and is not in the
  /// focus order, as a hidden one is not, is refused too. One a scroll view has scrolled away
  /// is in the order.
  ///
  /// `admitted`, the focused node, is a candidate as well and is accepted as it is: it keeps
  /// focus while it is out of sight, and a view can hold focus without being a Tab stop, as
  /// a menu bar does while its menu is open.
  private static func focusableNode(
    _ locator: Locator, in projection: Projection, admitting admitted: String? = nil
  ) -> FocusTarget {
    let isCandidate = { (node: Projection.Node) in node.focusable || node.path == admitted
    }
    switch locator.resolve(in: projection, where: isCandidate) {
    case .node(let node):
      guard node.path == admitted || projection.focus.order.contains(node.path) else {
        return .failure(
          message:
            "`\(node.path)` asks for focus and is not visible, so it is not in the focus "
            + "order",
          actual: "focus order [\(projection.focus.order.joined(separator: ", "))]")
      }
      return .node(node)
    case .ambiguous(let matches):
      return .failure(
        message:
          "locator `\(locator.description)` matches \(matches.count) focusable nodes; add nth=",
        actual: matches.map(\.path).joined(separator: ", "))
    case .none:
      switch locator.resolve(in: projection) {
      case .node(let node):
        let reason = node.inert == true ? "is inert" : "is not focusable"
        return .failure(
          message:
            "`\(node.path)` (\(node.type)) \(reason): it takes no focus and Tab does not "
            + "reach it",
          actual: node.path)
      case .ambiguous(let matches):
        return .failure(
          message:
            "locator `\(locator.description)` matches \(matches.count) nodes and none is "
            + "focusable",
          actual: matches.map(\.path).joined(separator: ", "))
      case .none:
        return .failure(
          message: "locator `\(locator.description)` matches no node",
          actual: "(no node; types: \(distinctTypes(projection.nodes))"
            + "\(layoutsSuffix(projection.nodes)); focus order "
            + "[\(projection.focus.order.joined(separator: ", "))])")
      }
    }
  }

  /// Why the node the graph focuses is not what `expect focused` says, or `nil` when it is:
  /// the node `locator` selects, or with `nil` no node at all. The focused node passes
  /// while it is out of sight and while it is no Tab stop.
  private static func focusDifference(_ locator: Locator?, projection: Projection)
    -> (message: String, actual: String)?
  {
    let focused = projection.focus.focused
    guard let locator else {
      return focused.map { ("a view holds focus", $0) }
    }
    switch focusableNode(locator, in: projection, admitting: focused) {
    case .failure(let message, let actual):
      return (message, actual)
    case .node(let node):
      return node.path == focused
        ? nil : ("`\(node.path)` does not hold focus", focused ?? "none")
    }
  }

  // MARK: State

  /// Why the state `key` of the node `locator` selects is not `value`, or `nil` when it is.
  /// Only nodes that hold state are candidates, so `nth` counts among them; a locator that
  /// matches only nodes with none fails saying so.
  private static func stateDifference(
    _ locator: Locator, key: String, value: String, projection: Projection
  ) -> (message: String, actual: String)? {
    let node: Projection.Node
    let holders = locator.resolve(in: projection) { $0.state != nil }
    switch holders {
    case .node(let found):
      node = found
    case .ambiguous(let matches):
      return (
        "locator `\(locator.description)` matches \(matches.count) nodes that hold state; "
          + "add nth=",
        matches.map(\.path).joined(separator: ", ")
      )
    case .none:
      switch locator.resolve(in: projection) {
      case .node(let found):
        return (
          "`\(found.path)` (\(found.type)) holds no state: its view names none",
          "(no state)"
        )
      case .ambiguous(let matches):
        return (
          "locator `\(locator.description)` matches \(matches.count) nodes and none holds "
            + "state",
          matches.map(\.path).joined(separator: ", ")
        )
      case .none:
        return (
          "locator `\(locator.description)` matches no node",
          "(no node; types: \(distinctTypes(projection.nodes))"
            + "\(layoutsSuffix(projection.nodes)))"
        )
      }
    }
    let state = node.state ?? [:]
    guard let actual = state[key] else {
      return ("`\(node.path)` holds no state `\(key)`", stateText(state))
    }
    return actual == value
      ? nil : ("state `\(key)` of `\(node.path)` is \(actual)", actual)
  }

  /// `{cursor=2, open=[a, b]}`: the entries of `state` by key.
  private static func stateText(_ state: [String: String]) -> String {
    let entries = state.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
    return "{\(entries.joined(separator: ", "))}"
  }

  // MARK: Expectations

  private static func expectText(row: Int?, text: String, rows: [String])
    -> (text: String, actual: String?)?
  {
    if let row {
      guard rows.indices.contains(row) else {
        return ("row \(row) is outside the \(rows.count)-row screen", nil)
      }
      return rows[row] == text ? nil : ("row \(row) text differs", rows[row])
    }
    return rows.contains { $0.contains(text) }
      ? nil : ("no screen row contains the text", "(not found in \(rows.count) rows)")
  }

  /// Why the last text `records` say the terminal was sent for its clipboard is not
  /// `expected`, or `nil` when it is; an empty `expected` is that it was sent none.
  private static func clipboardDifference(_ expected: String, records: [TraceRecord])
    -> (message: String, actual: String)?
  {
    let copies = records.lazy.compactMap(\.copied)
    guard let sent = copies.last(where: { $0.result == TraceRecord.Copied.sent }) else {
      guard !expected.isEmpty else {
        return nil
      }
      let denial = copies.last.map { ", and the last copy was not sent: \($0.result)" }
      return (
        "nothing was copied to the clipboard" + (denial ?? ""), Tokenizer.quoted("")
      )
    }
    guard let text = sent.text else {
      return (
        "the text copied may be a secret, so no record holds it", "(text left out)"
      )
    }
    return text == expected
      ? nil : ("the text copied to the clipboard differs", Tokenizer.quoted(text))
  }

  /// The first row where `rows` is not `expected`, once both lose their trailing spaces and
  /// trailing empty rows.
  private static func screenDifference(expected: [String], rows: [String])
    -> (message: String, expected: String, actual: String)?
  {
    func trimmed(_ rows: [String]) -> [String] {
      rows.map { row in
        var row = row
        while row.last == " " {
          row.removeLast()
        }
        return row
      }.dropTrailingEmptyRows()
    }
    let wanted = trimmed(expected)
    let actual = trimmed(rows)
    guard wanted != actual else {
      return nil
    }
    let row = wanted.firstDifference(from: actual) ?? min(wanted.count, actual.count)
    return (
      "screen differs at row \(row): expected \(wanted.count) rows, the screen has "
        + "\(actual.count)",
      row < wanted.count ? wanted[row] : "(no row \(row))",
      row < actual.count ? actual[row] : "(no row \(row))"
    )
  }

  private static func nodeDifference(
    locator: Locator, frame: FrameExpectation, host: any ScenarioHost
  ) -> (message: String, actual: String)? {
    let projection = host.projection
    switch locator.resolve(in: projection) {
    case .node(let node):
      let actual = FrameExpectation(
        column: node.frame.column, row: node.frame.row,
        columns: node.frame.columns, rows: node.frame.rows)
      return actual == frame
        ? nil : ("frame of `\(locator.description)` differs", actual.description)
    case .none:
      return (
        "locator `\(locator.description)` matches no node",
        "(no node; types: \(distinctTypes(projection.nodes))"
          + "\(layoutsSuffix(projection.nodes)))"
      )
    case .ambiguous(let matches):
      return (
        "locator `\(locator.description)` matches \(matches.count) nodes; add nth=",
        matches.map(\.path).joined(separator: ", ")
      )
    }
  }

  /// Why the node `locator` selects is not `shown`, or `nil` when it is: it shows a cell,
  /// or its clip cuts its frame.
  private static func shownDifference(
    _ locator: Locator, _ shown: NodeShown, projection: Projection
  ) -> (message: String, actual: String)? {
    switch locator.resolve(in: projection) {
    case .node(let node):
      let frame = node.frame.rect
      let cells = frame.intersection(node.clip.rect)
      let actual = "frame \(node.frame.text), clip \(node.clip.text)"
      switch shown {
      case .visible:
        return cells?.isEmpty == false
          ? nil : ("`\(locator.description)` shows no cell", actual)
      case .clipped:
        return !frame.isEmpty && cells != frame
          ? nil : ("the clip of `\(locator.description)` does not cut its frame", actual)
      }
    case .none:
      return (
        "locator `\(locator.description)` matches no node",
        "(no node; types: \(distinctTypes(projection.nodes))"
          + "\(layoutsSuffix(projection.nodes)))"
      )
    case .ambiguous(let matches):
      return (
        "locator `\(locator.description)` matches \(matches.count) nodes; add nth=",
        matches.map(\.path).joined(separator: ", ")
      )
    }
  }

  /// Why the screen, or the region of the node `locator` selects, is not the wireframe
  /// `reference` of the page at `path`, or `nil` when it is that picture cell for cell.
  private static func wireframeProblem(
    path: String, reference: String, locator: Locator?, host: any ScenarioHost
  ) -> (message: String, expected: String?, actual: String?)? {
    let wireframe: Wireframe
    do {
      wireframe = try Wireframe.page(at: path).wireframe(reference)
    } catch {
      return ("\(error)", nil, nil)
    }
    let name =
      "wireframe `\(path)` \(reference) (\(wireframe.columns)x\(wireframe.rowCount))"
    var origin = (column: 0, row: 0)
    if let locator {
      let projection = host.projection
      switch locator.resolve(in: projection) {
      case .node(let node):
        let size = "\(node.frame.columns)x\(node.frame.rows)"
        guard node.frame.columns == wireframe.columns,
          node.frame.rows == wireframe.rowCount
        else {
          return (
            "`\(locator.description)` is \(size), not the size of \(name)",
            "\(wireframe.columns)x\(wireframe.rowCount)", size
          )
        }
        origin = (node.frame.column, node.frame.row)
      case .none:
        return (
          "locator `\(locator.description)` matches no node",
          nil, "(no node; types: \(distinctTypes(projection.nodes))"
        )
      case .ambiguous(let matches):
        return (
          "locator `\(locator.description)` matches \(matches.count) nodes; add nth=",
          nil, matches.map(\.path).joined(separator: ", ")
        )
      }
    }
    guard
      let difference = wireframe.difference(
        from: host.screen, column: origin.column, row: origin.row,
        isWholeScreen: locator == nil)
    else {
      return nil
    }
    return (
      "\(locator == nil ? "the screen" : "the region at \(origin.column),\(origin.row)") "
        + "is not \(name): \(difference.message)",
      difference.expected, difference.actual
    )
  }

  /// The first bound the step's cost breaks, with every count so the next bound can be
  /// written from what the step took.
  private static func costDifference(_ bounds: [CostBound], record: TraceRecord?)
    -> (message: String, actual: String)?
  {
    guard let record else {
      return ("no step has run to take the cost of", "(no step)")
    }
    for bound in bounds {
      let count = record.cost.count(named: bound.counter) ?? 0
      let (isBroken, direction) =
        switch bound.side {
        case .maximum: (count > bound.limit, "above")
        case .minimum: (count < bound.limit, "below")
        }
      if isBroken {
        return (
          "step \(record.seq) (\(record.event.summary)) took \(count) \(bound.counter), "
            + "\(direction) the bound \(bound.limit)",
          record.cost.text
        )
      }
    }
    return nil
  }

  // MARK: Output

  /// Rows with trailing empty rows dropped, so a 500-row probe stays readable.
  static func screenForReport(_ rows: [String]) -> [String] {
    rows.dropTrailingEmptyRows()
  }

  static func distinctTypes(_ nodes: [Projection.Node]) -> String {
    var seen: [String] = []
    for node in nodes where !seen.contains(node.type) {
      seen.append(node.type)
    }
    return seen.joined(separator: ", ")
  }

  /// `; layouts: …` when some node has a layout algorithm, so a `layout=` locator that
  /// matched nothing shows what it could have named.
  static func layoutsSuffix(_ nodes: [Projection.Node]) -> String {
    var seen: [String] = []
    for layout in nodes.compactMap(\.layout) where !seen.contains(layout) {
      seen.append(layout)
    }
    return seen.isEmpty ? "" : "; layouts: \(seen.joined(separator: ", "))"
  }

  /// One line per node: indentation by depth, identity, type (with the layout algorithm of a
  /// container that has one), frame, clip if it differs from the frame, whether it takes or
  /// holds focus, and the state its view holds for itself. The focus order, the open layers
  /// and the names a layer could not open beside follow, when there are any.
  static func treeLines(_ projection: Projection) -> [String] {
    var lines = projection.inTreeOrder.map(treeLine)
    if !projection.focus.order.isEmpty || projection.focus.focused != nil {
      lines.append(
        "focus order=[\(projection.focus.order.joined(separator: ", "))] "
          + "focused=\(projection.focus.focused ?? "none")")
    }
    lines += projection.layers.enumerated().map { layerLine($1, number: $0 + 1) }
    lines += (projection.layerAnchorProblems ?? []).map { "\($0.owner) \($0.text)" }
    return lines
  }

  private static func layerLine(_ layer: Projection.Layer, number: Int) -> String {
    var line =
      "layer \(number) \(layer.policy)\(layer.inert == true ? " inert" : "")"
      + "\(layer.covered == true ? " covered" : "") "
      + "owner=\(layer.owner) root=\(layer.root) "
      + "frame=\(layer.frame?.text ?? "not drawn")"
    if let keyHolder = layer.keyHolder {
      line += " keys=\(keyHolder)"
    }
    if let returnTo = layer.returnTo {
      line += " returns=\(returnTo)"
    }
    return line
  }

  private static func treeLine(_ node: Projection.Node) -> String {
    let type = node.layout.map { "\(node.type)(\($0))" } ?? node.type
    var line =
      String(repeating: "  ", count: node.depth)
      + "\(node.path) \(type) frame=\(node.frame.text)"
    if node.owner != nil, let label = node.label {
      line += " label=\"\(label)\""
    }
    if node.clip != node.frame {
      line += " clip=\(node.clip.text)"
    }
    if node.focusable {
      line += " focusable"
    }
    if node.outOfSight == true {
      line += " out-of-sight"
    }
    if node.focused {
      line += " focused"
    }
    if let state = node.state {
      line += " state=\(stateText(state))"
    }
    return line
  }
}
