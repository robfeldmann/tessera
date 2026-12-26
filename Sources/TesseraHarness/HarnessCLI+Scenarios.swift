import ArgumentParser
import Foundation
import TesseraTerminalCore

extension HarnessCLI {
  /// What a one-off command found: the application's picture, or the output that says why
  /// there is none.
  enum Loaded {
    case picture(ScenarioPlayer.Picture)
    case refused(CommandOutput)
  }

  /// The JSON object of a command that runs scenarios, `run` and `replay`: the command's own
  /// status and one report per scenario.
  struct RunResult: Encodable {
    var command = "run"
    var exitCode: Int32
    var scenarios: [ReportBody]
  }

  /// The exit code for a set of reports, the highest any failure asks for: 3 for a `harness`
  /// failure, 2 for `parse` and `usage`, and 1 for every other failure, which is an
  /// expectation that did not hold.
  static func exitCode(for reports: [ScenarioReport]) -> Int32 {
    reports.flatMap(\.failures).map { failure -> Int32 in
      switch failure.verb {
      case "harness": 3
      case "parse", "usage": 2
      default: 1
      }
    }.max() ?? 0
  }

  /// Shows the application `target` names at its size, for `shot`, `tree`, and `check`.
  @MainActor
  static func loadPicture(
    _ command: String, _ target: PictureArguments, in context: Context
  ) async -> Loaded {
    await loadPicture(
      command, name: target.name, viewport: target.viewport, hitting: nil, in: context)
  }

  /// Shows the application `name` at `viewport`, with the views a press at `position`
  /// reaches read into the picture when `position` is given.
  @MainActor
  static func loadPicture(
    _ command: String, name: String, viewport: Viewport,
    hitting position: TerminalPosition?,
    in context: Context
  ) async -> Loaded {
    do {
      return .picture(
        try await ScenarioPlayer.picture(
          of: name, at: viewport, hitting: position, registry: context.registry))
    } catch {
      return .refused(refusal(for: error, command: command, json: context.asJSON))
    }
  }

  /// The output for an error a one-off command met while it ran an application: an unknown
  /// name and a size the application cannot take are usage errors, anything else a harness
  /// error.
  static func refusal(for error: any Error, command: String, json: Bool) -> CommandOutput
  {
    switch error {
    case let error as RegistryError:
      return registryFailure(error, command: command, json: json)
    case let error as HostError:
      // A size the app cannot take is a mistake in the command, not a failed expectation.
      return failure(
        error.message, exitCode: error.verb == "size" ? 2 : 3, command: command,
        json: json)
    default:
      return failure("\(error)", exitCode: 3, command: command, json: json)
    }
  }
}

/// The message for an argument that is the empty string, which names no path or application.
private let emptyArgumentMessage =
  "an empty argument is not a path or an application name"

/// `NAME [SIZE]`, the arguments `shot`, `tree`, and `check` take.
struct PictureArguments: ParsableArguments {
  @Argument(
    help: "The application to show, as `apps` lists it.",
    completion: HarnessCLI.appNameCompletion)
  var name: String

  @Argument(
    help: ArgumentHelp(
      "The terminal size: desktop, mobile, mobileScreen, or WxH.", valueName: "size"),
    completion: .list(["desktop", "mobile", "mobileScreen"]))
  var size = "desktop"

  /// The size as a viewport. ``validate()`` rejects a size that names none, so the fallback
  /// is never used.
  var viewport: Viewport {
    ScenarioParser.viewport(spelled: size) ?? .desktop
  }

  func validate() throws {
    guard !name.isEmpty else {
      throw ValidationError(emptyArgumentMessage)
    }
    guard ScenarioParser.viewport(spelled: size) != nil else {
      throw ValidationError(
        "bad size `\(size)`; expected WxH, desktop, mobile, or mobileScreen")
    }
  }
}

struct RunCommand: HarnessCommand {
  static let configuration = CommandConfiguration(
    commandName: "run",
    abstract: "Run scenario files, or directories of them.",
    discussion: """
      Runs scenario files. A path is a .scn file, or a directory whose .scn files, at any \
      depth, run in sorted order. A path that is neither, or a directory with no scenarios, \
      is a usage error. Each scenario starts a fresh application.

      A scenario is a text file with one statement per line. The header statements are \
      `app NAME`, `size SIZE`, and `term colors=... theme=... motion=...` (a theme is `light`, `dark`, `probe`, or 18 colours; `motion=off` runs the app with motion turned off). The input statements are \
      `resize WxH`, `key NAME`, `type "text"`, `paste "text"`, `bytes "..."`, and `event SEL NAME [VALUE]`, which hands a described \
      event to the described node SEL selects, and `focus SEL`, which gives focus to the \
      focusable node SEL selects. The pointer statements are `click [MODIFIERS+][BUTTON] \
      TARGET`, `double-click [MODIFIERS+][BUTTON] TARGET`, `wheel [MODIFIERS+]up|down|left|\
      right [N] TARGET`, `drag [MODIFIERS+][BUTTON] TARGET to TARGET`, and \
      `move [MODIFIERS] TARGET`, where TARGET is a \
      cell `X,Y` (column, then row) or a selector, which means a cell of the view where a \
      press hits it, BUTTON is `left`, `middle`, or `right`, and MODIFIERS are `Ctrl`, \
      `Alt`, `Meta`, `Shift`, or `Super` joined with `+`. Each takes a trailing `at TIME` \
      (`250ms`, `2s`), the time its events arrive on the input clock; a `click`, `wheel`, \
      `drag`, or `move` with none passes no time, so every press is a single click. A `double-click` \
      passes its two clicks 100 ms apart, from `TIME` when it has one and from a time of its \
      own when it has none, so its second press is a double click either way. A selector \
      whose view no press reaches fails the step and names what covers it. The time \
      statements are `wait DURATION` (`80ms`, `2s`), which moves the views' clock on, one \
      step to each tick the views ask for, and `settle`, which moves it until no view asks \
      for a tick that comes to an end and fails after 60 s of the clock. Nothing sleeps. \
      `shot NAME` compares the screen with golden files, `tree` adds the node tree to the \
      report, and `dump` adds the projection. The assertions are `expect text [ROW] \
      "text"`, `expect screen <<WORD`, `expect node SEL frame X,Y,WxH`, `expect node SEL \
      visible` (it shows a cell), `expect node SEL clipped` (its clip cuts its frame), \
      `expect focused \
      SEL` (or `none`), `expect ticks none|every DURATION|at DURATION` (what the earliest \
      tick the views ask for is), `expect cost NAME<=N|NAME>=N...`, `expect cell ROW,COL WORD...`, \
      `expect wireframe PATH REF [at SEL]`, \
      `expect hit X,Y SEL` (a press at the cell reaches the innermost described view SEL \
      selects, or the button SEL selects from the blank row beside it), `expect state SEL KEY VALUE` (the node SEL selects holds the state KEY of \
      its view with VALUE, written as `tree` prints it), \
      `expect mouse-tracking none|buttons|motion` (the pointer reporting the \
      views on screen ask the terminal for), `expect clipboard "text"` (the last text the \
      application copied, in the run so far, or `""` for none), and `check [RULE...]`. \
      A statement outside this list is a parse error.

      Exit codes: 0 every scenario passed, 1 an expectation failed, 2 a scenario did not \
      parse or a path is not a scenario, 3 a harness error. When several apply, the \
      highest wins.

      The JSON form is {"command": "run", "exitCode", "scenarios": [REPORT...]} with one \
      REPORT per scenario: {"failures": [FAILURE...], "observations": [{"line", "verb", \
      "lines"} and, for a shot, "name"; for a dump, "projection"], "passed", "recorded" \
      (only when --record wrote goldens: [{"change": "created" or "updated", "path"}]), \
      "scenario", "seconds" (only with --timing)}. A FAILURE is {"line", "statement", \
      "verb", "message"} and, when the statement compares values, "expected", "actual", \
      and "screen"; a failed `check` adds "rule" and "node". A failure that belongs to a \
      file or a command, not a line, has "line" 0 and "statement" "" (a repeat failure's \
      statement is "--repeat N"). A shot whose golden is missing, is not UTF-8, or has \
      CRLF line endings has no "expected", "actual", or "screen": its observation holds \
      the screen. A scenario that does not parse is a failure with verb "parse". Fields \
      are added, never removed or renamed.
      """)

  static let singleValueOptions = ["--repeat", "--svg", "--trace"]

  @OptionGroup var output: OutputOptions

  @Flag(
    help: """
      Write the golden files that `shot` statements compare against, instead of failing \
      when one differs or is missing, and list what changed. Review the files it wrote; \
      never record to make a failing run pass.
      """)
  var record = false

  @Option(
    name: .customLong("repeat"),
    help: ArgumentHelp(
      """
      Run the scenarios N times, each pass over all of them before the next, and fail a \
      scenario whose run differs from its first.
      """,
      valueName: "n"))
  var repetitions = 1

  @Flag(
    help: """
      Add the wall-clock seconds of each run to the report. Times differ from run to run, \
      so they are never golden.
      """)
  var timing = false

  @Option(
    name: .customLong("trace"),
    help: ArgumentHelp(
      """
      Write each scenario's trace under DIR, as DIR/PATH.trace.jsonl, one JSON record per \
      step: the event, why the frame was drawn (`reasons`), the nodes and rows that \
      changed, and what the step cost, with `dispatch` (which view took each key, paste, \
      or pointer event, and at which stage), `focus` (each move of focus and why), and \
      `state` (what a view's own state changed). Read it to learn why a redraw happened, \
      which view took an event, or why focus moved. The trace is not promised to stay as \
      it is.
      """,
      valueName: "dir"))
  var trace: String?

  @Option(
    name: .customLong("svg"),
    help: ArgumentHelp(
      """
      Write the picture of each `shot` under DIR, as DIR/PATH/NAME.svg: the screen drawn \
      as SVG, byte for byte the same for the same screen, in the colours of the terminal \
      the scenario's `term` header names: none without `colors=`, a dark terminal's under \
      `term colors=true theme=dark`, each role apart under `term colors=true theme=probe`.
      """,
      valueName: "dir"))
  var svg: String?

  @Argument(
    help: ArgumentHelp("A .scn file, or a directory of them.", valueName: "path"),
    completion: .file(extensions: ["scn"]))
  var paths: [String]

  func validate() throws {
    guard repetitions >= 1 else {
      throw ValidationError(
        "`--repeat` needs a whole number of at least 1, got `\(repetitions)`")
    }
    // An empty path would join to the filesystem root, and an empty name matches nothing.
    guard trace?.isEmpty != true else {
      throw ValidationError("`--trace` needs a value that is not empty")
    }
    guard svg?.isEmpty != true else {
      throw ValidationError("`--svg` needs a value that is not empty")
    }
    guard !paths.contains(where: \.isEmpty) else {
      throw ValidationError(emptyArgumentMessage)
    }
  }

  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    var runner = ScenarioRunner(registry: context.registry, record: record)
    runner.measuresTime = timing
    runner.repetitions = repetitions
    runner.traceDirectory = trace
    runner.svgDirectory = svg

    let reports = await runner.run(paths: paths)
    let code = HarnessCLI.exitCode(for: reports)
    if context.asJSON {
      return CommandOutput(
        exitCode: code,
        stdout: HarnessCLI.encode(
          HarnessCLI.RunResult(exitCode: code, scenarios: reports.map(ReportBody.init)))
          + "\n")
    }
    let failed = reports.filter { !$0.passed }.count
    var lines = reports.map(\.description)
    lines.append(
      "\(reports.count) \(reports.count == 1 ? "scenario" : "scenarios"), "
        + "\(reports.count - failed) passed, \(failed) failed")
    return CommandOutput(exitCode: code, stdout: lines.joined(separator: "\n") + "\n")
  }
}

struct ShotCommand: HarnessCommand {
  /// `shot`'s JSON object.
  private struct Result: Encodable {
    var app: String
    var command = "shot"
    var exitCode: Int32 = 0
    var rows: [String]
    var size: String
  }

  static let configuration = CommandConfiguration(
    commandName: "shot",
    abstract: "Print one application's screen as text.",
    discussion: """
      Prints the screen of the registered application, as text, the way a golden file \
      holds it. The JSON form is {"app", "command": "shot", "exitCode", "rows", "size"}, \
      where "size" is the terminal size the application was shown at. An unknown name is a \
      usage error that lists the registered names, and so is a size the application \
      cannot take, such as `mobile` for an application whose content fills any height: \
      the error says which size to use. With `--svg FILE` it writes the screen as an SVG \
      picture to FILE, and prints the screen as usual. The text is the screen of a \
      terminal with no colour, as a scenario with no `term` header sees it; the picture is \
      the screen of a dark terminal with true colour (`term colors=true theme=dark`), so it \
      shows the colours the application draws. The application starts a second time for \
      the picture, so where it draws differently with colour, such as the keycaps of a key \
      bar, the picture differs from the text. For a picture in another terminal, write a \
      scenario with that `term` header and a `shot`, and run it with `run --svg`.
      """)

  static let singleValueOptions = ["--svg"]

  @OptionGroup var output: OutputOptions
  @OptionGroup var target: PictureArguments

  @Option(
    name: .customLong("svg"),
    help: ArgumentHelp(
      "Also write the screen as an SVG picture, in a dark terminal's colours, to this file.",
      valueName: "file"))
  var svg: String?

  func validate() throws {
    guard svg?.isEmpty != true else {
      throw ValidationError("`--svg` needs a value that is not empty")
    }
  }

  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    switch await HarnessCLI.loadPicture("shot", target, in: context) {
    case .refused(let refusal):
      return refusal
    case .picture(let picture):
      if let svg {
        let drawing: String
        do {
          drawing = try await ScenarioPlayer.svg(
            of: target.name, at: target.viewport, registry: context.registry)
        } catch {
          return HarnessCLI.refusal(for: error, command: "shot", json: context.asJSON)
        }
        do {
          try SVGFiles.write(drawing, toFile: svg)
        } catch {
          return HarnessCLI.failure(
            "cannot write `\(svg)`: \(error)", exitCode: 3, command: "shot",
            json: context.asJSON)
        }
      }
      let size = "\(picture.size.columns)x\(picture.size.rows)"
      return CommandOutput(
        exitCode: 0,
        stdout: context.asJSON
          ? HarnessCLI.encode(Result(app: target.name, rows: picture.rows, size: size))
            + "\n"
          : GoldenStore.text(of: picture.rows))
    }
  }
}

struct TreeCommand: HarnessCommand {
  /// `tree`'s JSON object.
  private struct Result: Encodable {
    var app: String
    var command = "tree"
    var exitCode: Int32 = 0
    var lines: [String]
    var size: String
  }

  static let configuration = CommandConfiguration(
    commandName: "tree",
    abstract: "Print one application's node tree.",
    discussion: """
      Prints the node tree of the registered application, one line per node with its \
      identity, type, frame, and clip; a container with a layout algorithm shows it in \
      parentheses, as `_LayoutContainer(_FrameLayout)`. A node that asks for focus is marked \
      `focusable`, with `out-of-sight` too when it shows no cell, the one that holds it \
      `focused`, and a last line gives the focus order. \
      The JSON form is {"app", \
      "command": "tree", "exitCode", "lines", "size"}. The tree's text is for reading and \
      is not promised to stay as it is. Errors are those of `shot`.
      """)

  @OptionGroup var output: OutputOptions
  @OptionGroup var target: PictureArguments

  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    switch await HarnessCLI.loadPicture("tree", target, in: context) {
    case .refused(let refusal):
      return refusal
    case .picture(let picture):
      let size = "\(picture.size.columns)x\(picture.size.rows)"
      return CommandOutput(
        exitCode: 0,
        stdout: context.asJSON
          ? HarnessCLI.encode(Result(app: target.name, lines: picture.tree, size: size))
            + "\n"
          : picture.tree.map { $0 + "\n" }.joined())
    }
  }
}

struct HitCommand: HarnessCommand {
  /// `hit`'s JSON object.
  private struct Result: Encodable {
    var app: String
    var command = "hit"
    var exitCode: Int32 = 0
    var size: String
    var position: String
    var layer: Int?
    var reaches: HitReading.Entry?
    var closes: HitReading.Entry?
    var closesBeside: [HitReading.Entry]
    var blockedBy: HitReading.Entry?
    var covers: [HitReading.Entry]
    var chain: [HitReading.Entry]
    var offered: [HitReading.Entry]
  }

  static let configuration = CommandConfiguration(
    commandName: "hit",
    abstract: "Print the view a press at one cell reaches.",
    discussion: """
      Shows the registered application at the size, with no input, and reads what a press \
      at the cell X,Y (column, then row) would reach: the innermost described view under \
      the cell, the chain of views that hold it, innermost first, and the views the press \
      is offered to, in order: first the visible views that ask for presses outside themselves, the last in \
      document order first, then the views on the chain that ask for presses, then, marked \
      `near`, a button that takes the press from the blank row directly above or below it, \
      where the application asks for that. That button is what the press reaches when no \
      other view takes it. Each view \
      shows its identity path, type, role, label, and the pointer input it asks for \
      (presses, motion, wheel, hover, outside-presses, outside-wheel). A cell on no view \
      reaches nothing. While a layer is open, the reading also says which layer the cell \
      is in, numbered from 1 as `tree` lists them. A press outside an exclusive layer that \
      no view takes asks the layer's owner to close it and reaches nothing, and so does \
      one on a passive layer that no view in it takes; the reading then lists the views \
      under the cell, which the layer covers. A press beside a companion layer asks its \
      owner to close it and goes on to what is there. A layer in \
      an inert view takes no press and closes on none: a press on its cells reaches \
      nothing, and one beside it reaches the page. The JSON \
      form is {"app", "command": "hit", "exitCode", "size", "position", "layer", \
      "reaches", "closes", "closesBeside" (the owners of the companion layers beside the \
      cell), "blockedBy" (the owner of the inert layer at the cell), \
      "covers", "chain", "offered"}, where each view is {"path", "type", "role", "label", "asks"}, \
      and a button beside the cell has "near": true. \
      A cell outside the screen is a usage error (exit 2); other errors are those of \
      `shot`. A scenario's `expect hit` statement checks the same reading after its input.
      """)

  @OptionGroup var output: OutputOptions

  @Argument(
    help: "The application to read, as `apps` lists it.",
    completion: HarnessCLI.appNameCompletion)
  var name: String

  @Argument(help: ArgumentHelp("The cell, column then row.", valueName: "X,Y"))
  var cell: String

  @Argument(
    help: ArgumentHelp(
      "The terminal size: desktop, mobile, mobileScreen, or WxH.", valueName: "size"),
    completion: .list(["desktop", "mobile", "mobileScreen"]))
  var size = "desktop"

  func validate() throws {
    guard !name.isEmpty else {
      throw ValidationError(emptyArgumentMessage)
    }
    guard PointerName.cell(cell) != nil else {
      throw ValidationError("bad cell `\(cell)`; expected X,Y (column, then row)")
    }
    guard ScenarioParser.viewport(spelled: size) != nil else {
      throw ValidationError(
        "bad size `\(size)`; expected WxH, desktop, mobile, or mobileScreen")
    }
  }

  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    guard let position = PointerName.cell(cell),
      let viewport = ScenarioParser.viewport(spelled: size)
    else {
      return HarnessCLI.failure(
        "bad cell or size", exitCode: 2, command: "hit", json: context.asJSON)
    }
    let picture: ScenarioPlayer.Picture
    switch await HarnessCLI.loadPicture(
      "hit", name: name, viewport: viewport, hitting: position, in: context)
    {
    case .refused(let refusal):
      return refusal
    case .picture(let loaded):
      picture = loaded
    }
    let extent = "\(picture.size.columns)x\(picture.size.rows)"
    guard position.column < picture.size.columns, position.row < picture.size.rows,
      let reading = picture.hit
    else {
      return HarnessCLI.failure(
        "cell \(cell) is outside the \(extent) screen", exitCode: 2, command: "hit",
        json: context.asJSON)
    }
    if context.asJSON {
      return CommandOutput(
        exitCode: 0,
        stdout: HarnessCLI.encode(
          Result(
            app: name, size: extent, position: cell, layer: reading.layer,
            reaches: reading.reaches, closes: reading.closes,
            closesBeside: reading.closesBeside,
            blockedBy: reading.blockedBy, covers: reading.covers, chain: reading.chain,
            offered: reading.offered)) + "\n")
    }
    var lines = ["hit \(name) at \(cell) on \(extent)"]
    if let layer = reading.layer {
      lines.append("layer: \(layer)")
    }
    if let closes = reading.closes {
      lines.append("closes \(closes.layerName), reaches nothing: \(closes.line)")
    } else if let blocker = reading.blockedBy {
      lines.append(
        "on the inert layer of \(blocker.layerName), reaches nothing: \(blocker.line)")
    } else {
      lines.append("reaches: \(reading.reaches?.line ?? "nothing")")
    }
    lines += reading.closesBeside.map {
      "closes \($0.layerName) beside it: \($0.line)"
    }
    if !reading.covers.isEmpty {
      lines.append("covers:")
      lines += reading.covers.map { "  \($0.line)" }
    }
    if !reading.chain.isEmpty {
      lines.append("chain, innermost first:")
      lines += reading.chain.map { "  \($0.line)" }
    }
    if !reading.offered.isEmpty {
      lines.append("offered a press, in order:")
      lines += reading.offered.map { "  \($0.line)" }
    }
    return CommandOutput(exitCode: 0, stdout: lines.joined(separator: "\n") + "\n")
  }
}

struct CheckCommand: HarnessCommand {
  /// `check`'s JSON object.
  private struct Result: Encodable {
    var app: String
    var command = "check"
    var exitCode: Int32
    var rules: [String]
    var size: String
    var violations: [Violation]
  }

  static let configuration = CommandConfiguration(
    commandName: "check",
    abstract: "Check one application against the invariant rules.",
    discussion: """
      Runs every invariant rule over the registered application at the size, with no \
      input: the layout rules, the focus and key rules, the scroll rules, \
      unique-collection-ids, and presses-have-keys. An error fails the command (exit 1); a warning \
      (frame-inside-clip, focused-visible, presses-have-keys, selection-visible) is listed \
      and does not. \
      The output names the rules that ran. The JSON form is {"app", "command": \
      "check", "exitCode", "rules", "size", "violations": [{"detail", "node", "rule", \
      "severity"}]}. Errors are those of `shot`. A scenario's `check` statement runs the \
      same rules after its input.
      """)

  @OptionGroup var output: OutputOptions
  @OptionGroup var target: PictureArguments

  /// An error fails the command (exit 1); a warning is listed and does not, as in a bare
  /// `check` statement. The output names the rules that ran, so a pass is never an empty line.
  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    let picture: ScenarioPlayer.Picture
    switch await HarnessCLI.loadPicture("check", target, in: context) {
    case .refused(let refusal):
      return refusal
    case .picture(let loaded):
      picture = loaded
    }
    let name = target.name
    let rules = CheckRule.allCases
    let violations = Checker.run(rules, on: picture.projection)
    let errors = violations.filter { $0.severity == CheckRule.Severity.error.rawValue }
    let code: Int32 = errors.isEmpty ? 0 : 1
    let size = "\(picture.size.columns)x\(picture.size.rows)"
    if context.asJSON {
      return CommandOutput(
        exitCode: code,
        stdout: HarnessCLI.encode(
          Result(
            app: name, exitCode: code, rules: rules.map(\.rawValue), size: size,
            violations: violations)) + "\n")
    }
    var lines = [
      "check \(name) at \(size) against \(rules.count) rules: "
        + rules.map(\.rawValue).joined(separator: ", ")
    ]
    lines += violations.map { "  \($0.text)" }
    let warnings = violations.count - errors.count
    let warningText = "\(warnings) \(warnings == 1 ? "warning" : "warnings")"
    if errors.isEmpty {
      lines.append("PASS \(name)" + (warnings > 0 ? ": \(warningText)" : ""))
    } else {
      lines.append(
        "FAIL \(name): \(errors.count) \(errors.count == 1 ? "error" : "errors")"
          + (warnings > 0 ? ", \(warningText)" : ""))
    }
    return CommandOutput(exitCode: code, stdout: lines.joined(separator: "\n") + "\n")
  }
}

struct ReplayCommand: HarnessCommand {
  static let configuration = CommandConfiguration(
    commandName: "replay",
    abstract: "Run a recorded trace again against an application.",
    discussion: """
      Runs the trace FILE, written by `launch` under TESSERA_TRACE or by `run --trace`, \
      again against the registered application: the same events, in order, at the size \
      the recording started at. After every step the replay is compared with the \
      recording on why the frame was drawn, the nodes and rows that changed, and the \
      cost, which are the same on any terminal, and, from the trace version that first \
      recorded each, how the step's events were routed, the focus moves, and the state \
      changes of views that own state; the bytes a frame wrote are not \
      compared. A step that differs is a `replay` failure (exit 1) that shows both. Keys, \
      pastes, resizes, mouse events, the terminal's focus changes, and ticks of the views' \
      clock replay; a trace that \
      holds any other event (a described event, a terminal reply, a mouse event recorded \
      before trace version 4), or that is not a trace, is a usage error (exit 2). The output is a run report, {"command": "replay", "exitCode", \
      "scenarios": [REPORT]}, whose observation holds the final screen.
      """)

  static let singleValueOptions = ["--app"]

  @OptionGroup var output: OutputOptions

  @Argument(help: ArgumentHelp("The trace to run again.", valueName: "file"))
  var file: String

  @Option(
    name: .customLong("app"),
    help: ArgumentHelp(
      "The application to replay it against, as `apps` lists it.", valueName: "name"),
    completion: HarnessCLI.appNameCompletion)
  var app: String

  func validate() throws {
    guard !file.isEmpty else {
      throw ValidationError(emptyArgumentMessage)
    }
    guard !app.isEmpty else {
      throw ValidationError("`--app` needs a value that is not empty")
    }
  }

  /// Reports what differs from the recording, as `run` reports a scenario.
  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    do {
      _ = try context.registry.entry(named: app)
    } catch {
      return HarnessCLI.registryFailure(error, command: "replay", json: context.asJSON)
    }
    guard let data = FileManager.default.contents(atPath: file) else {
      return HarnessCLI.usage(
        "cannot read the trace `\(file)`", command: "replay", json: context.asJSON)
    }
    guard let text = String(validating: data, as: UTF8.self) else {
      return HarnessCLI.usage(
        "the trace `\(file)` is not UTF-8 text", command: "replay", json: context.asJSON)
    }

    let report = await Replayer.replay(
      text: text, file: file, app: app, registry: context.registry)
    let code = HarnessCLI.exitCode(for: [report])
    if context.asJSON {
      return CommandOutput(
        exitCode: code,
        stdout: HarnessCLI.encode(
          HarnessCLI.RunResult(
            command: "replay", exitCode: code, scenarios: [ReportBody(report)])) + "\n")
    }
    return CommandOutput(exitCode: code, stdout: report.description + "\n")
  }
}
