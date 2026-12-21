import Foundation

/// Runs scenario files against the applications in an ``ApplicationRegistry``.
///
/// A scenario is a text file of statements, one per line; `tessera help run` lists them. The
/// runner is the Swift entry point to what `tessera run` does on the command line, so an app's
/// tests and its command line run the same scenarios the same way:
///
/// ```swift
/// @Test @MainActor
/// func `the scenarios pass`() async {
///   var registry = ApplicationRegistry()
///   registry.register("browser", viewports: [.desktop]) { Browser() }
///   let reports = await ScenarioRunner(registry: registry).run("Scenarios")
///   #expect(reports.filter { !$0.passed }.isEmpty, "\(reports)")
/// }
/// ```
///
/// Each scenario starts a fresh application and a fresh virtual terminal. State an
/// application keeps outside them, such as a static property, outlives its scenario and
/// reaches the scenarios after it; `tessera run --repeat 2` catches a scenario that such
/// state changes, because its second run comes after every other scenario's first.
/// A `shot` statement is checked against its golden file, which lives in a
/// directory named like the scenario file, and a golden that differs or is missing fails the
/// statement unless the runner records.
public struct ScenarioRunner {
  /// The pictures a run hands over, in order.
  @MainActor
  private final class PictureBox {
    private(set) var all: [ShotPicture] = []

    func add(_ picture: ShotPicture) {
      all.append(picture)
    }
  }

  /// A scenario's place in a run: its report already, or the runs it has played so far.
  private enum Slot {
    case done(ScenarioReport)
    case playing(Plays)
  }

  /// A parsed scenario and what its runs produced.
  @MainActor
  private final class Plays {
    let path: String
    let scenario: Scenario
    var reports: [ScenarioReport] = []
    var seconds: [Double] = []
    let pictures = PictureBox()

    init(path: String, scenario: Scenario) {
      self.path = path
      self.scenario = scenario
    }
  }

  private let registry: ApplicationRegistry
  private let record: Bool

  /// How many passes a run makes over its scenarios; a scenario whose run in a later pass
  /// differs from its first fails.
  package var repetitions = 1

  /// Whether each report carries the wall-clock time of its runs.
  package var measuresTime = false

  /// The directory `run --trace` writes each scenario's trace into, or `nil` to write none.
  package var traceDirectory: String?

  /// The directory `run --svg` writes each `shot`'s picture into, or `nil` to write none.
  package var svgDirectory: String?

  /// Creates a runner over `registry`.
  ///
  /// - Parameters:
  ///   - registry: The applications scenarios select with their `app` header.
  ///   - record: Whether to write the goldens that `shot` statements compare against, instead
  ///     of failing when one differs or is missing. Recording accepts whatever the run
  ///     produced, so review the files it writes; never record to make a failing run pass.
  public init(registry: ApplicationRegistry, record: Bool = false) {
    self.registry = registry
    self.record = record
  }

  /// What changed between two runs of one scenario, for the `repeat` failure.
  private static func divergence(of run: ScenarioReport, from first: ScenarioReport)
    -> String
  {
    if run.failures.count != first.failures.count {
      return
        "it has \(run.failures.count) failures where run 1 has \(first.failures.count)"
    }
    if let index = first.failures.firstDifference(from: run.failures) {
      return "failure \(index + 1), at line \(run.failures[index].line), differs"
    }
    if run.observations.count != first.observations.count {
      return
        "it saw \(run.observations.count) observations where run 1 saw "
        + "\(first.observations.count)"
    }
    if let index = first.observations.firstDifference(from: run.observations) {
      return "observation \(index + 1), at line \(run.observations[index].line), differs"
    }
    if run.trace.count != first.trace.count {
      return "it took \(run.trace.count) steps where run 1 took \(first.trace.count)"
    }
    if let index = first.trace.firstDifference(from: run.trace) {
      return "step \(index) of the trace differs"
    }
    return "the reports differ"
  }

  /// A duration in seconds, to the millisecond.
  private static func seconds(_ duration: Duration) -> Double {
    let components = duration.components
    let seconds = Double(components.seconds) + Double(components.attoseconds) / 1e18
    return (seconds * 1_000).rounded() / 1_000
  }

  /// Runs the scenario files at `paths` and returns one report per scenario.
  ///
  /// A path is a `.scn` file, or a directory whose `.scn` files, at any depth, run in sorted
  /// order. A scenario that cannot be parsed reports a `parse` failure instead of running, and
  /// a path that is not a scenario or does not exist reports a `usage` failure, so the result
  /// holds exactly one report for each scenario and each bad path, in order.
  ///
  /// - Parameter paths: Scenario files and directories of them.
  /// - Returns: One report per scenario, in the order the scenarios ran.
  @MainActor
  public func run(_ paths: String...) async -> [ScenarioReport] {
    await run(paths: paths)
  }

  /// The same as ``run(_:)``, for a path list built at run time.
  @MainActor
  package func run(paths: [String]) async -> [ScenarioReport] {
    let known: [String]
    let registryFailure: String?
    do {
      known = try registry.names()
      registryFailure = nil
    } catch {
      known = []
      registryFailure = error.description
    }

    var slots: [Slot] = []
    for item in ScenarioFiles.discover(paths) {
      switch item {
      case .report(let report):
        slots.append(.done(report))
      case .scenario(let path):
        if let registryFailure {
          slots.append(
            .done(.failure(scenario: path, verb: "harness", message: registryFailure)))
        } else {
          slots.append(slot(forScenarioAt: path, knownApps: known))
        }
      }
    }
    // Each repetition is a pass over every scenario, so state one scenario leaves behind
    // changes a later pass of an earlier scenario, and the comparison with its first run
    // fails.
    for run in 0..<max(1, repetitions) {
      for case .playing(let plays) in slots {
        await play(plays, run: run)
      }
    }
    return slots.map { slot in
      switch slot {
      case .done(let report): report
      case .playing(let plays): finish(plays)
      }
    }
  }

  /// Reads and parses the scenario at `path`, or reports why it cannot run.
  @MainActor
  private func slot(forScenarioAt path: String, knownApps: [String]) -> Slot {
    guard let data = FileManager.default.contents(atPath: path) else {
      return .done(
        .failure(scenario: path, verb: "harness", message: "cannot read the file"))
    }
    guard var source = String(validating: data, as: UTF8.self) else {
      return .done(
        .failure(scenario: path, verb: "usage", message: "the file is not UTF-8 text"))
    }
    if source.unicodeScalars.first == "\u{FEFF}" {
      source.unicodeScalars.removeFirst()
    }
    do {
      let scenario = try ScenarioParser.parse(source, file: path, knownApps: knownApps)
      return .playing(Plays(path: path, scenario: scenario))
    } catch let error as ScenarioParseError {
      return .done(.parseFailure(error))
    } catch {
      return .done(.failure(scenario: path, verb: "harness", message: "\(error)"))
    }
  }

  /// Plays one run of a scenario; `run` counts from 0.
  @MainActor
  private func play(_ plays: Plays, run: Int) async {
    // Only the first run records. Later runs compare against what it wrote, so a scenario
    // whose output varies fails on the run that differs.
    let goldens = GoldenStore(scenarioPath: plays.path, record: record && run == 0)
    let clock = ContinuousClock()
    let started = clock.now
    var sink: (@MainActor (ShotPicture) -> Void)?
    if svgDirectory != nil, run == 0 {
      let pictures = plays.pictures
      sink = { picture in pictures.add(picture) }
    }
    let report = await ScenarioPlayer.run(
      plays.scenario, name: plays.path, registry: registry, goldens: goldens,
      onPicture: sink)
    plays.seconds.append(Self.seconds(started.duration(to: clock.now)))
    plays.reports.append(report)
  }

  /// Writes a scenario's trace and pictures and combines its runs into one report.
  @MainActor
  private func finish(_ plays: Plays) -> ScenarioReport {
    let path = plays.path
    var traceFailure: ScenarioFailure?
    if let traceDirectory {
      do {
        try TraceFile.write(
          plays.reports[0].trace, forScenario: path, into: traceDirectory)
      } catch {
        traceFailure = ScenarioFailure(
          line: 0, statement: "", verb: "harness",
          message:
            "cannot write the trace of `\(path)` into `\(traceDirectory)`: \(error)")
      }
    }
    if let svgDirectory {
      do {
        try SVGFiles.write(plays.pictures.all, forScenario: path, into: svgDirectory)
      } catch {
        traceFailure =
          traceFailure
          ?? ScenarioFailure(
            line: 0, statement: "", verb: "harness",
            message:
              "cannot write the pictures of `\(path)` into `\(svgDirectory)`: \(error)")
      }
    }
    return combined(plays.reports, seconds: plays.seconds, traceFailure: traceFailure)
  }

  /// The first run's report, with a `repeat` failure for each later run that differs.
  private func combined(
    _ reports: [ScenarioReport], seconds: [Double], traceFailure: ScenarioFailure?
  ) -> ScenarioReport {
    let first = reports[0]
    var failures = first.failures
    for (offset, report) in reports.enumerated().dropFirst()
    where report.comparable != first.comparable {
      failures.append(
        ScenarioFailure(
          line: 0, statement: "--repeat \(reports.count)", verb: "repeat",
          message:
            "run \(offset + 1) of \(reports.count) differs from run 1: "
            + Self.divergence(of: report, from: first)))
    }
    if let traceFailure {
      failures.append(traceFailure)
    }
    return ScenarioReport(
      scenario: first.scenario,
      failures: failures,
      observations: first.observations,
      recorded: first.recorded,
      seconds: measuresTime ? seconds : [],
      trace: first.trace
    )
  }
}
