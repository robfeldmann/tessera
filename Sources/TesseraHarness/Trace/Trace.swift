import Foundation
import TesseraCore
import TesseraTerminal
import TesseraTerminalCore
import TesseraTerminalInput

/// What one step cost: the work the library did to take one event to one frame.
///
/// The counts are deterministic, so a scenario can bound them with `expect cost`. They are the
/// library's work and not a promise: a change that makes the library do less work lowers
/// them, so bound them with `<=` and never assert an exact number.
package struct StepCost: Codable, Equatable, Sendable {
  /// The counters `expect cost` accepts, in the order the grammar lists them.
  package static let names = ["bodies", "bytes", "measures", "placements", "renders"]

  /// View bodies evaluated while updating the graph.
  package var bodies: Int

  /// Bytes the frame wrote to the terminal; 0 when nothing was drawn.
  package var bytes: Int

  /// Measurements the layout pass took.
  package var measures: Int

  /// Placements the layout pass made.
  package var placements: Int

  /// Leaf nodes the render pass painted.
  package var renders: Int

  /// `bodies=3 bytes=10 …`, every counter, for the message that shows what a bound met.
  package var text: String {
    Self.names.map { "\($0)=\(count(named: $0) ?? 0)" }.joined(separator: " ")
  }

  /// The value of the counter `name`, or `nil` when no counter has that name.
  package func count(named name: String) -> Int? {
    switch name {
    case "bodies": bodies
    case "bytes": bytes
    case "measures": measures
    case "placements": placements
    case "renders": renders
    default: nil
    }
  }
}

/// The event a step delivered, in the words the scenario grammar uses.
///
/// A key, a paste, and a resize are the grammar's own words. A focus change of the terminal
/// window has no scenario statement, but a live session receives it, so it is recorded as
/// `focusGained` or `focusLost` and replays like the others. A described event, which a
/// scenario's `event` statement sends to one node, is recorded as `event` with the node that
/// received it; it is not input, so `replay` refuses it by name. A mouse event is recorded
/// as `mouse` with its kind, button or wheel direction, cell, modifiers, and the time it
/// arrived on the host's input clock, which is what the graph counts double clicks by, so
/// it replays as it happened. An event neither the grammar nor replay can deliver (a terminal
/// reply, a mouse event with a modifier that has no name) is
/// recorded as `other`, so the trace stays complete and `replay` can refuse it by name. A
/// scenario's `focus` statement moves focus to one node without input, so it is recorded as
/// `focus` with the node that took it, and `replay` refuses it by name too. A key or a paste
/// that carried a secret is `other` as well, and says neither the key nor the text.
///
/// A step that only moved the views' clock, which a scenario's `wait` and `settle` take and
/// a live host takes when a view's instant comes, is recorded as `tick` with the time it
/// moved to. It is not input, and `replay` moves the clock to that time again.
package struct TraceEvent: Codable, Equatable, Sendable {
  /// The number pad keys a ``keypad`` names.
  private static let keypads: [KeyCode.Keypad] = [
    .add, .begin, .decimal, .delete, .divide, .down, .eight, .end, .enter, .equal, .five,
    .four, .home, .insert, .left, .multiply, .nine, .one, .pageDown, .pageUp, .right,
    .separator, .seven, .six, .subtract, .three, .two, .up, .zero,
  ]

  /// `key`, `paste`, `resize`, `focusGained`, `focusLost`, `mouse`, `event`, `focus`,
  /// `tick`, or `other`.
  package var type: String

  /// For a key, its name as a `key` statement spells it.
  package var key: String?
  /// For a key the terminal also reported as typed with Shift, that key's name.
  package var shifted: String?
  /// For a key the terminal also reported as it is on a US layout, that key's name.
  package var base: String?
  /// For a number pad key, which ``key`` spells as the key it stands for, its name.
  package var keypad: String?

  /// For a key that was not a plain press, `repeat` or `release`; for a mouse event,
  /// `press`, `release`, `drag`, `move`, or `scroll`.
  package var kind: String?

  /// For a mouse press, drag, or release, the button, `left`, `middle`, or `right`; a
  /// release that reports no button leaves it out.
  package var button: String?

  /// For a mouse scroll, the direction of the wheel, `up`, `down`, `left`, or `right`.
  package var direction: String?

  /// For a mouse event, the cell as `COLUMN,ROW`.
  package var position: String?

  /// For a mouse event with modifiers held, their names joined with `+`, as `Ctrl+Shift`.
  package var modifiers: String?

  /// For an event that arrived with a time, the time in whole nanoseconds on the host's
  /// input clock, which the graph counts double clicks by; absent when the host gave none,
  /// and every press then counts as a single click. For a `tick`, the time the views' clock
  /// moved to.
  package var at: Int?

  /// For a paste, the pasted text.
  package var text: String?

  /// For a resize, the new size as `WxH`.
  package var size: String?

  /// For `other`, what the event was.
  package var detail: String?

  /// For an `event` or a `focus`, the identity path of the node that received it.
  package var node: String?

  /// For an `event`, its name.
  package var name: String?

  /// For an `event` that carries a value, the value as a projection writes a prop: `"b"`,
  /// `2`, `name(top)`.
  package var value: String?

  /// The event to deliver again, or `nil` for `other` and for a record that does not parse.
  package var inputEvent: InputEvent? {
    switch type {
    case "key":
      guard let key, let parsed = try? KeyName.parse(key) else {
        return nil
      }
      var event = parsed
      if let keypad, let code = Self.keypads.first(where: { "\($0)" == keypad }) {
        event.code = .keypad(code)
      }
      event.shiftedCode = shifted.flatMap { try? KeyName.parse($0).code }
      event.baseLayoutCode = base.flatMap { try? KeyName.parse($0).code }
      switch kind {
      case "repeat": event.kind = .repeat
      case "release": event.kind = .release
      default: break
      }
      return .key(event)
    case "paste":
      return text.map(InputEvent.paste)
    case "resize":
      return size.flatMap { ScenarioParser.parseDimensions($0) }.map {
        .resize(TerminalSize(columns: $0.0, rows: $0.1))
      }
    case "focusGained":
      return .focusGained
    case "focusLost":
      return .focusLost
    case "mouse":
      return mouseEvent.map(InputEvent.mouse)
    default:
      return nil
    }
  }

  /// The time a `tick` moved the views' clock to, or `nil` for every other record.
  package var tickTime: Duration? {
    type == "tick" ? at.map(PointerName.time(nanoseconds:)) : nil
  }

  /// The mouse event a `mouse` record spells, or `nil` when a field is missing or unknown.
  private var mouseEvent: MouseEvent? {
    guard let position = position.flatMap(PointerName.cell) else {
      return nil
    }
    let held: Modifiers
    if let modifiers {
      guard let parsed = PointerName.parseModifiers(modifiers) else {
        return nil
      }
      held = parsed
    } else {
      held = []
    }
    let pressed = button.flatMap { PointerName.buttons[$0] }
    let eventKind: MouseEventKind
    switch (kind, pressed) {
    case ("press", let pressed?): eventKind = .press(pressed)
    case ("drag", let pressed?): eventKind = .drag(pressed)
    case ("release", _): eventKind = .release(pressed)
    case ("move", _): eventKind = .move
    case ("scroll", _):
      guard let wheel = direction.flatMap({ PointerName.directions[$0] }) else {
        return nil
      }
      eventKind = .scroll(wheel)
    default: return nil
    }
    return MouseEvent(kind: eventKind, position: position, modifiers: held)
  }

  /// ` @ 1500ms` for an event that has a time, and nothing for one that has none.
  private var timeSuffix: String {
    at.map { " @ \(PointerName.text(nanoseconds: $0))" } ?? ""
  }

  /// The event as a statement reads, for a failure that names the step. Pasted text is
  /// quoted with the escapes a scenario reads, so a report prints no control character.
  package var summary: String {
    summary(quoting: Tokenizer.quoted)
  }

  /// The event as a ``TraceRecord/Dispatch`` stores it, for two recordings to compare:
  /// ``summary`` with the pasted text as it is.
  var dispatchSummary: String {
    summary { "\"\($0)\"" }
  }

  /// The record of focus moved to the node at `node` by a `focus` statement.
  package init(focus node: NodeIdentity) {
    type = "focus"
    self.node = node.description
  }

  /// The record of the views' clock moving to `time`.
  package init(tick time: Duration) {
    type = "tick"
    at = PointerName.nanoseconds(time)
  }

  /// The record of described event `event` delivered to the node at `node`, without its value
  /// when it carries a secret.
  package init(_ event: DescribedEvent, node: NodeIdentity) {
    type = "event"
    self.node = node.description
    name = event.name
    value = event.isSecret ? nil : event.value.map(DescriptionText.text)
  }

  /// The record of `event`, which arrived at `time` on the host's input clock when the host
  /// keeps one. Every event keeps its time, so a queue that mixes keys and mouse events
  /// replays with each event at the time it had. A key or a paste that carries a secret, as
  /// `isSecret` says, keeps nothing of what was typed.
  package init(_ event: InputEvent, at time: Duration? = nil, isSecret: Bool = false) {
    type = "other"
    at = time.map(PointerName.nanoseconds)
    switch event {
    case .key where isSecret:
      detail = "a key typed into a secret"
    case .paste where isSecret:
      detail = "a paste into a secret"
    case .key(let key):
      // A name spells no lock key, number pad key or base-layout code, so it spells the key
      // as an application gets it.
      if let name = KeyName.name(of: key.applied) {
        type = "key"
        self.key = name
        // What the graph matches a release to its press by, which the name leaves out.
        shifted = key.shiftedCode.flatMap { KeyName.name(of: Key(code: $0)) }
        base = key.baseLayoutCode.flatMap { KeyName.name(of: Key(code: $0)) }
        if case .keypad(let pad) = key.code {
          keypad = "\(pad)"
        }
        switch key.kind {
        case .press: break
        case .repeat: kind = "repeat"
        case .release: kind = "release"
        }
      } else {
        detail = "key \(KeyName.describe(key))"
      }
    case .paste(let text):
      type = "paste"
      self.text = text
    case .resize(let size):
      type = "resize"
      self.size = "\(size.columns)x\(size.rows)"
    case .focusGained:
      type = "focusGained"
    case .focusLost:
      type = "focusLost"
    case .mouse(let mouse):
      let held = PointerName.modifiers(mouse.modifiers)
      if mouse.modifiers.isEmpty
        || held.flatMap(PointerName.parseModifiers) == mouse.modifiers
      {
        type = "mouse"
        modifiers = held
        position = "\(mouse.position.column),\(mouse.position.row)"
        switch mouse.kind {
        case .drag(let pressed):
          kind = "drag"
          button = PointerName.name(of: pressed)
        case .move:
          kind = "move"
        case .press(let pressed):
          kind = "press"
          button = PointerName.name(of: pressed)
        case .release(let released):
          kind = "release"
          button = released.map(PointerName.name)
        case .scroll(let wheel):
          kind = "scroll"
          direction = PointerName.name(of: wheel)
        }
      } else {
        detail = "mouse with a modifier that has no name"
      }
    case .colorReport, .colorSchemeChanged, .kittyGraphicsResponse,
      .kittyKeyboardEnhancementFlags, .primaryDeviceAttributes, .privateModeStatus:
      detail = "terminalReply"
    case .unknown:
      detail = "unknown"
    }
  }

  /// The event as a statement, with pasted text written by `quote`.
  private func summary(quoting quote: (String) -> String) -> String {
    switch type {
    case "key": "key \(key ?? "?")\(kind.map { " (\($0))" } ?? "")\(timeSuffix)"
    case "paste": "paste \(text.map(quote) ?? "")\(timeSuffix)"
    case "resize": "resize \(size ?? "?")\(timeSuffix)"
    case "focusGained": "focus gained\(timeSuffix)"
    case "focusLost": "focus lost\(timeSuffix)"
    case "tick": "tick\(timeSuffix)"
    case "mouse":
      "mouse \([kind, button ?? direction].compactMap(\.self).joined(separator: " ")) "
        + "\(position ?? "?")\(modifiers.map { " held \($0)" } ?? "")\(timeSuffix)"
    case "event":
      "event \(name ?? "?") on \(node ?? "?")\(value.map { " \($0)" } ?? "") (not replayable)"
    case "focus": "focus on \(node ?? "?") (not replayable)"
    default: "\(detail ?? "other") (not replayable)"
    }
  }
}

extension InputEvent {
  /// Whether this is the terminal answering or telling the session something, rather than
  /// input from the user or a change to the screen.
  var isTerminalReply: Bool {
    switch self {
    case .colorReport, .colorSchemeChanged, .kittyGraphicsResponse,
      .kittyKeyboardEnhancementFlags, .primaryDeviceAttributes, .privateModeStatus:
      true
    case .focusGained, .focusLost, .key, .mouse, .paste, .resize, .unknown:
      false
    }
  }
}

/// One step of a run, as the trace records it: the event, why the frame was drawn, what it
/// changed, and what it cost.
///
/// A record is one line of the trace file, a sorted-key JSON object. "Why did this redraw?" is
/// read from `reasons`: the library's invalidation reasons for the pass, which are value-free
/// and bounded. The record carries a `version` and is not part of the 1.0 promise.
package struct TraceRecord: Codable, Equatable, Sendable {
  /// What the graph did with one input event it routed to its views: who was offered it, and
  /// who took it.
  package struct Dispatch: Codable, Equatable, Sendable {
    /// The input event, as ``TraceEvent/summary`` says it, with pasted text as it is.
    package var event: String

    /// `handled`, or `ignored` when the event went on to the application.
    package var disposition: String

    /// The identity path of the view that took the event; absent when none did, when the
    /// graph itself moved focus, and when an open layer only kept the event.
    package var handledBy: String?

    /// Where in the routing the event was taken: for a key `inputCapture`, `companion` (a
    /// view beside the focused one in an open layer, or the layer's owner), `focused`,
    /// `ancestor`, `declared`, or `program` (a key the program declares); for a paste
    /// `inputCapture`, `focused`, or `ancestor`; for a mouse event `hit`, `ancestor`,
    /// `captured`, `outside`, `label` (a press on a view's label), `near` (a button the
    /// press landed one row beside), or `hover` (a move no view took);
    /// `focusMove` for Tab or Shift-Tab, an arrow in a focus group, or a press, that the
    /// graph took by moving focus;
    /// `layer` for an event an open layer kept from the page and the program, or was asked
    /// to close by, and for the drag and the release after a press it kept; `release` for
    /// the release of a key whose press the graph took, which no view took; absent when it
    /// was ignored.
    package var stage: String?

    /// The described event the view received, as `name` or `name value`; absent when no view
    /// took the event.
    package var described: String?

    /// The identity paths of every view offered the event, in the order offered.
    package var path: [String]
  }

  /// One change of focus the step made.
  package struct FocusMove: Codable, Equatable, Sendable {
    /// The identity path of the view that held focus; absent when none did.
    package var from: String?

    /// The identity path of the view that holds focus now; absent when none does.
    package var to: String?

    /// `arrow`, `click`, `default`, `layer closed`, `layer opened`, `pane collapsed`,
    /// `pane reopened`, `programmatic`, `removed`, `screen returned`, `screen shown`, or
    /// `tab`.
    package var cause: String
  }

  /// One change of the state a view holds for itself, as the projection's node `state`
  /// writes it.
  package struct StateChange: Codable, Equatable, Sendable {
    /// The identity path of the node whose view holds the state.
    package var node: String

    /// The name of the state, such as `cursor`.
    package var key: String

    /// The value before the step; absent when the view named no such state.
    package var from: String?

    /// The value after the step; absent when the view names no such state now.
    package var to: String?
  }

  /// What a view asked the host to put on the clipboard, and what became of it.
  package struct Copied: Codable, Equatable, Sendable {
    /// The text, as a paste keeps its own; absent when the view that asked, or one that
    /// holds it, describes itself as holding a secret before or after the step, and when
    /// that view is in the tree at neither time, which can then not say.
    package var text: String?

    /// `sent` when the terminal was sent the text, which is all a host can know: a terminal
    /// may ignore it. Otherwise why it was not: `disabledByConfiguration`,
    /// `missingUserIntent`, `nestedTerminal`, `payloadTooLarge`, or `selectionNotAllowed`
    /// when the session's policy denied it, and `failed` when the write itself failed.
    package var result: String
  }

  /// The nodes a step changed, by identity path.
  package struct NodeChanges: Codable, Equatable, Sendable {
    /// Nodes that did not exist before the step.
    package var added: [String]

    /// Nodes that existed and whose type, geometry, or requirements differ.
    package var changed: [String]

    /// Nodes the step removed.
    package var removed: [String]
  }

  /// The schema version the record carries. A version 1 record has no ``queued``, so a
  /// version 1 reader would take a step's first event for all of its events; it refuses
  /// this version instead. A version 2 record has no ``dispatch`` and no ``focus``. A
  /// version 3 record keeps a mouse event as `other`, with no cell, button, or time, so it
  /// cannot be replayed. A version 4 record has no ``state``, a version 5 record has no
  /// ``copied``, and a version 6 record has no `tick` event and no ``advancesClock``.
  package static let currentVersion = 7

  /// The schema versions a trace file is read in: a version 1 trace reads as one in which
  /// no step delivered queued events.
  package static let readableVersions = 1...currentVersion

  package var version: Int

  /// The step's number: 0 is the first frame, and every step adds one.
  package var seq: Int

  /// The event the step delivered.
  package var event: TraceEvent

  // swiftlint:disable discouraged_optional_collection
  /// The events that were already queued behind ``event`` and that the step delivered after
  /// it, in order, before drawing its one frame; `nil` when there were none, so the line of
  /// a step that delivered one event leaves the key out.
  package var queued: [TraceEvent]?

  /// What the graph did with each key, paste, or mouse event of the step, in the order
  /// they were delivered: ``event`` first, then ``queued``. Absent when the step routed
  /// none, so the line of a resize or a described event leaves the key out.
  package var dispatch: [Dispatch]?

  /// The focus changes the step made, oldest first, including focus given by default and
  /// focus moving on because the update removed, hid, disabled, or made inert the focused
  /// view; absent when there were none.
  package var focus: [FocusMove]?

  /// The changes of the state views hold for themselves that the step made, in tree order
  /// and by key, for the nodes that existed before and after it; absent when there were
  /// none. A node the step added or removed is in ``nodes`` and not here.
  package var state: [StateChange]?
  // swiftlint:enable discouraged_optional_collection

  /// What the step put on the clipboard, or was kept from putting there; absent when no view
  /// asked. A step that delivered several events holds the last text asked for, which is the
  /// one written; one the session refuses never replaces one it accepts.
  package var copied: Copied?

  /// `true` on a step of a live session whose event times moved the views' clock, so that a
  /// replay moves it too; absent otherwise.
  package var advancesClock: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  /// Whether the step drew a frame; a step that leaves the graph clean draws none.
  package var drew: Bool

  /// The invalidation reasons of the pass, in the library's fixed order.
  package var reasons: [String]

  /// The nodes the step changed.
  package var nodes: NodeChanges

  /// The rows of the screen whose text changed, counted from 0.
  package var rows: [Int]

  /// The work the step took.
  package var cost: StepCost

  /// The line of a trace file: compact sorted-key JSON with no trailing newline.
  package var line: String {
    JSONText.string(for: self)
  }

  package init(
    seq: Int, event: TraceEvent, drew: Bool, reasons: [String], nodes: NodeChanges,
    rows: [Int], cost: StepCost
  ) {
    version = Self.currentVersion
    self.seq = seq
    self.event = event
    self.drew = drew
    self.reasons = reasons
    self.nodes = nodes
    self.rows = rows
    self.cost = cost
  }
}

extension TraceRecord.Dispatch {
  /// The dispatch that `record` describes, without what was typed when it `isSecret`.
  init(_ record: DispatchRecord, isSecret: Bool) {
    event = TraceEvent(record.event, isSecret: isSecret).dispatchSummary
    disposition =
      switch record.disposition {
      case .handled: "handled"
      case .ignored: "ignored"
      }
    handledBy = record.handler?.description
    stage = record.stage?.name
    described = record.describedEvent.map { event in
      guard !isSecret, let value = event.value else {
        return event.name
      }
      return "\(event.name) \(DescriptionText.text(value))"
    }
    path = record.path.map(\.description)
  }
}

extension TraceRecord.Copied {
  /// The ``result`` of a text the terminal was sent.
  static let sent = "sent"

  /// The copy of `text`, `nil` for one a record leaves out, that the session answered with
  /// `result`, `nil` for a write that failed.
  init(text: String?, result: ClipboardWriteResult?) {
    self.text = text
    self.result =
      switch result {
      case .sent: Self.sent
      case .denied(.disabledByConfiguration): "disabledByConfiguration"
      case .denied(.missingUserIntent): "missingUserIntent"
      case .denied(.nestedTerminalRequiresExplicitPassthrough): "nestedTerminal"
      case .denied(.payloadTooLarge): "payloadTooLarge"
      case .denied(.selectionNotAllowed): "selectionNotAllowed"
      case nil: "failed"
      }
  }
}

extension TraceRecord.FocusMove {
  init(_ change: FocusChange) {
    from = change.from?.description
    to = change.to?.description
    cause =
      switch change.cause {
      case .arrow: "arrow"
      case .click: "click"
      case .defaultFocus: "default"
      case .layerClosed: "layer closed"
      case .layerOpened: "layer opened"
      case .paneCollapsed: "pane collapsed"
      case .paneReopened: "pane reopened"
      case .programmatic: "programmatic"
      case .removed: "removed"
      case .screenReturned: "screen returned"
      case .screenShown: "screen shown"
      case .tab: "tab"
      }
  }
}

extension TraceRecord.StateChange {
  /// The state changes between two node lists, for the nodes that are in both.
  static func changes(from before: [NodeDiagnostics], to after: [NodeDiagnostics])
    -> [Self]
  {
    let old = Dictionary(
      before.map { ($0.identity.description, $0.viewState) }
    ) { first, _ in first }
    var changes: [Self] = []
    for node in after {
      let path = node.identity.description
      guard let previous = old[path], previous != node.viewState else {
        continue
      }
      for key in Set(previous.keys).union(node.viewState.keys).sorted() {
        let from = previous[key].map(DescriptionText.text)
        let to = node.viewState[key].map(DescriptionText.text)
        if from != to {
          changes.append(Self(node: path, key: key, from: from, to: to))
        }
      }
    }
    return changes
  }
}

extension TraceRecord.NodeChanges {
  /// The difference between two node lists, by identity: what appeared, what disappeared, and
  /// what kept its identity and changed what it is or where it sits.
  init(from before: [NodeDiagnostics], to after: [NodeDiagnostics]) {
    let old = Dictionary(
      before.map { ($0.identity.description, $0) }
    ) { first, _ in first }
    var seen: Set<String> = []
    var added: [String] = []
    var changed: [String] = []
    for node in after {
      let path = node.identity.description
      seen.insert(path)
      guard let previous = old[path] else {
        added.append(path)
        continue
      }
      if previous.viewType != node.viewType || previous.frame != node.frame
        || previous.clip != node.clip || previous.measuredSize != node.measuredSize
        || previous.proposal != node.proposal
        || previous.environmentOverrides != node.environmentOverrides
        || previous.handlerKinds != node.handlerKinds
        || previous.requestedTerminalRequirements != node.requestedTerminalRequirements
      {
        changed.append(path)
      }
    }
    self.init(
      added: added, changed: changed,
      removed: before.map(\.identity.description).filter { !seen.contains($0) })
  }
}

extension TraceRecord {
  /// The record for one step, from what the driver saw before and after it.
  init(
    seq: Int,
    event: TraceEvent,
    drew: Bool,
    statistics: GraphStatistics,
    bytes: Int,
    nodes: TraceRecord.NodeChanges,
    rowsBefore: [String],
    rowsAfter: [String],
    dispatch: [Dispatch] = [],
    focus: [FocusMove] = [],
    state: [StateChange] = []
  ) {
    let count = max(rowsBefore.count, rowsAfter.count)
    // A row that does not exist reads as an empty one, so the rows a first frame leaves blank
    // are not changes.
    let changed = (0..<count).filter { row in
      (row < rowsBefore.count ? rowsBefore[row] : "")
        != (row < rowsAfter.count ? rowsAfter[row] : "")
    }
    self.init(
      seq: seq,
      event: event,
      drew: drew,
      reasons: statistics.invalidationReasons.values.map(\.rawValue),
      nodes: nodes,
      rows: changed,
      cost: StepCost(
        bodies: statistics.bodyEvaluations, bytes: bytes,
        measures: statistics.measurements,
        placements: statistics.placements, renders: statistics.renderedNodes))
    self.dispatch = dispatch.isEmpty ? nil : dispatch
    self.focus = focus.isEmpty ? nil : focus
    self.state = state.isEmpty ? nil : state
  }
}

extension DispatchStage {
  /// The name the trace and the projection write for the stage.
  var name: String {
    switch self {
    case .ancestor: "ancestor"
    case .captured: "captured"
    case .companion: "companion"
    case .declared: "declared"
    case .focused: "focused"
    case .focusMove: "focusMove"
    case .hit: "hit"
    case .held: "held"
    case .hover: "hover"
    case .inputCapture: "inputCapture"
    case .label: "label"
    case .layer: "layer"
    case .near: "near"
    case .outside: "outside"
    case .program: "program"
    case .release: "release"
    }
  }
}
