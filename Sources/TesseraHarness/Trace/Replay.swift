import Foundation
import TesseraTerminalCore

/// Reruns a recorded trace as a scenario.
///
/// The trace names the events, so replaying it is delivering them again, in order, to a fresh
/// application at the size the recording started at, step for step: the events a recorded
/// step took from the queue behind its event are delivered again in one step, and a `tick`
/// moves the views' clock to the time it recorded. After every
/// step the replay compares its own record with the recorded one on what the recording
/// promises to hold on any terminal: which queued events the step delivered, who each key
/// went to, how focus moved, why the frame was drawn, which nodes and rows changed, which
/// state the kinds that own it changed, what text the step asked to put on the clipboard,
/// and what the step cost. The bytes a frame wrote and what became of the text are left
/// out, because they depend on the terminal the recording ran on. A step that differs is a
/// `replay` failure, and the run goes on to report the rest.
///
/// A mouse event replays at the cell, button, modifiers, and time the recording kept, so a
/// press that continued a click in the recording continues it in the replay. A trace that
/// holds an event the grammar cannot say (a mouse event recorded before trace version 4, or
/// one held with a modifier that has no name) cannot be replayed: it is refused before
/// anything runs, naming the step.
@MainActor
enum Replayer {
  /// What a replay collected.
  private final class Outcome {
    var failures: [ScenarioFailure] = []
    var observations: [ScenarioObservation] = []
    var steps: [TraceRecord] = []
  }

  /// Replays the trace in `text`, read from `file`, against the application `name`.
  static func replay(
    text: String, file: String, app name: String, registry: ApplicationRegistry
  ) async -> ScenarioReport {
    let recorded: [TraceRecord]
    do {
      recorded = try TraceFile.records(in: text)
    } catch let error as TraceFile.ReadError {
      return ScenarioReport(
        scenario: file,
        failures: [
          ScenarioFailure(
            line: error.line, statement: "", verb: "usage", message: error.message)
        ])
    } catch {
      return .failure(scenario: file, verb: "usage", message: "\(error)")
    }
    if let refusal = refusal(recorded) {
      return ScenarioReport(scenario: file, failures: [refusal])
    }

    var entry: ApplicationRegistry.Entry
    do {
      entry = try registry.entry(named: name)
    } catch {
      return .failure(scenario: file, verb: "harness", message: error.description)
    }
    guard let start = recorded.first?.event.inputEvent, case .resize(let size) = start
    else {
      return .failure(scenario: file, verb: "usage", message: "the trace holds no steps")
    }

    // The trace holds every step the recorded run took, those of its registration included.
    entry.instant = .zero
    entry.steps = []
    let outcome = Outcome()
    do {
      try await entry.headless(.custom(size), TerminalProfile()) { host in
        await play(recorded, on: host, into: outcome)
      }
    } catch let error as HostError {
      return .failure(scenario: file, verb: error.verb, message: error.message)
    } catch {
      return .failure(scenario: file, verb: "harness", message: "\(error)")
    }
    return ScenarioReport(
      scenario: file, failures: outcome.failures, observations: outcome.observations,
      trace: outcome.steps)
  }

  /// Delivers each recorded event to `host` and compares the step it took with the recording.
  private static func play(
    _ recorded: [TraceRecord], on host: any ScenarioHost, into outcome: Outcome
  ) async {
    defer {
      outcome.steps = host.records
    }
    func compare(_ replayed: TraceRecord?, with expected: TraceRecord) {
      guard let replayed,
        let difference = difference(expected: expected, replayed: replayed)
      else {
        return
      }
      outcome.failures.append(
        ScenarioFailure(
          line: expected.seq + 1,
          statement: "step \(expected.seq): \(expected.event.summary)",
          verb: "replay",
          message: difference.message,
          expected: difference.expected, actual: difference.actual,
          screen: host.screenRows.dropTrailingEmptyRows()))
    }

    compare(host.lastRecord, with: recorded[0])
    for expected in recorded.dropFirst() {
      if host.isFinished {
        outcome.failures.append(
          ScenarioFailure(
            line: expected.seq + 1,
            statement: "step \(expected.seq): \(expected.event.summary)",
            verb: "replay",
            message:
              "the application finished before step \(expected.seq), where the recording "
              + "kept going"))
        return
      }
      do {
        if let time = expected.event.tickTime {
          try await host.advance(to: time)
        } else if let event = expected.event.inputEvent {
          try await host.send(
            event,
            at: expected.event.at.map(PointerName.time(nanoseconds:)),
            queued: (expected.queued ?? []).compactMap(\.inputEvent),
            queuedAt: Self.times(of: expected),
            advancesClock: expected.advancesClock ?? false
          )
        } else {
          return
        }
      } catch {
        outcome.failures.append(
          ScenarioFailure(
            line: expected.seq + 1, statement: "step \(expected.seq)", verb: "harness",
            message: "the host could not deliver the event: \(error)"))
        return
      }
      compare(host.lastRecord, with: expected)
    }
    outcome.observations.append(
      ScenarioObservation(
        line: 0, verb: "replay", name: nil,
        lines: host.screenRows.dropTrailingEmptyRows()))
  }

  /// The time of each queued event of `record`: the recorded time of the event, or the time
  /// of the event before it when it has none, and none at all when no queued event has one.
  private static func times(of record: TraceRecord) -> [Duration] {
    let queued = record.queued ?? []
    guard queued.contains(where: { $0.at != nil }) else {
      return []
    }
    var last = record.event.at ?? 0
    return queued.map { event in
      last = event.at ?? last
      return PointerName.time(nanoseconds: last)
    }
  }

  /// The failure for a trace that cannot be replayed, or `nil` when every step can.
  private static func refusal(_ records: [TraceRecord]) -> ScenarioFailure? {
    guard let first = records.first else {
      return ScenarioFailure(
        line: 0, statement: "", verb: "usage", message: "the trace holds no steps")
    }
    guard first.seq == 0, case .resize? = first.event.inputEvent else {
      return ScenarioFailure(
        line: 1, statement: "", verb: "usage",
        message:
          "the first record must be step 0, the resize that tells the application its "
          + "starting size; it is step \(first.seq), \(first.event.summary)")
    }
    for (offset, record) in records.enumerated() {
      if record.seq != offset {
        return ScenarioFailure(
          line: offset + 1, statement: "", verb: "usage",
          message: "the steps are numbered 0, 1, 2, …; this one is \(record.seq)")
      }
      let input = record.event.tickTime == nil ? [record.event] : []
      for event in input + (record.queued ?? []) where event.inputEvent == nil {
        let reason =
          if record.version < 4 && event.detail?.hasPrefix("mouse") == true {
            "a mouse event recorded before trace version 4 keeps no cell or time, so "
              + "record the scenario again"
          } else if event.detail == "terminalReply" {
            "a live session records a terminal's reply when its colours change, which "
              + "replay cannot reproduce"
          } else {
            "replay delivers keys, pastes, resizes, focus changes, mouse events, and ticks"
          }
        return ScenarioFailure(
          line: offset + 1, statement: "step \(record.seq)", verb: "usage",
          message:
            "step \(record.seq) holds an event replay cannot deliver: "
            + "\(event.summary); \(reason)")
      }
    }
    return nil
  }

  /// The first way a replayed step differs from the recorded one, with both values.
  private static func difference(expected: TraceRecord, replayed: TraceRecord)
    -> (message: String, expected: String, actual: String)?
  {
    if expected.queued != replayed.queued {
      let summary = { (events: [TraceEvent]) in
        events.map(\.summary).joined(separator: ", ")
      }
      return (
        "the queued events the step delivered differ from the recording",
        summary(expected.queued ?? []), summary(replayed.queued ?? [])
      )
    }
    // A version 2 recording predates the routing record, so it promises none. The views
    // offered an event are there to read, not to compare: what the event came to is.
    if expected.version >= 3,
      expected.dispatch?.map(\.outcome) != replayed.dispatch?.map(\.outcome)
    {
      return (
        "the way the step routed its events differs from the recording",
        JSONText.string(for: expected.dispatch?.map(\.outcome) ?? []),
        JSONText.string(for: replayed.dispatch?.map(\.outcome) ?? [])
      )
    }
    if expected.version >= 3, expected.focus != replayed.focus {
      return (
        "the focus changes of the step differ from the recording",
        JSONText.string(for: expected.focus ?? []),
        JSONText.string(for: replayed.focus ?? [])
      )
    }
    if expected.version >= 5, expected.state != replayed.state {
      return (
        "the state changes of the step differ from the recording",
        JSONText.string(for: expected.state ?? []),
        JSONText.string(for: replayed.state ?? [])
      )
    }
    if expected.version >= 6,
      (expected.copied == nil) != (replayed.copied == nil)
        || expected.copied?.text != replayed.copied?.text
    {
      return (
        "the text the step asked to put on the clipboard differs from the recording",
        expected.copied.summary, replayed.copied.summary
      )
    }
    if expected.drew != replayed.drew {
      return (
        "the recording \(expected.drew ? "drew a frame" : "drew none") and the replay "
          + "\(replayed.drew ? "drew a frame" : "drew none")",
        "drew \(expected.drew)", "drew \(replayed.drew)"
      )
    }
    if expected.reasons != replayed.reasons {
      return (
        "the reasons differ from the recording", expected.reasons.joined(separator: ", "),
        replayed.reasons.joined(separator: ", ")
      )
    }
    if expected.nodes != replayed.nodes {
      return (
        "the changed nodes differ from the recording",
        JSONText.string(for: expected.nodes),
        JSONText.string(for: replayed.nodes)
      )
    }
    if expected.rows != replayed.rows {
      return (
        "the changed rows differ from the recording", "\(expected.rows)",
        "\(replayed.rows)"
      )
    }
    var recordedCost = expected.cost
    var replayedCost = replayed.cost
    recordedCost.bytes = 0
    replayedCost.bytes = 0
    if recordedCost != replayedCost {
      return (
        "the costs differ from the recording", expected.cost.text, replayed.cost.text
      )
    }
    return nil
  }
}

extension TraceRecord.Copied? {
  /// The text asked for in quotes, or that there was none or that the record leaves it out.
  fileprivate var summary: String {
    guard let self else {
      return "(nothing copied)"
    }
    return self.text.map(Tokenizer.quoted) ?? "(text left out of the record)"
  }
}

extension TraceRecord.Dispatch {
  /// What the event came to, without the list of views offered it.
  fileprivate var outcome: Self {
    var outcome = self
    outcome.path = []
    return outcome
  }
}
