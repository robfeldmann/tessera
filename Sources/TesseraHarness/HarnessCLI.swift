import ArgumentParser
import Foundation
import TesseraTerminal

/// The command line over an ``ApplicationRegistry``.
///
/// A development executable registers its applications and calls ``main(registry:)``:
///
/// ```swift
/// var registry = ApplicationRegistry()
/// registry.register("browser", viewports: [.desktop]) { Browser() }
/// await HarnessCLI.main(registry: registry)
/// ```
///
/// The commands are `apps` (list the registry), `launch NAME` (run one application in this
/// terminal), `run PATH...` (run scenario files, with `--record`, `--repeat N`, `--timing`,
/// and `--trace DIR`), `shot NAME [SIZE]`, `tree NAME [SIZE]`, `hit NAME X,Y [SIZE]`, and
/// `check NAME [SIZE]` (print one application's screen or node tree, the view a press at one
/// cell reaches, or check it against the invariant rules), `coverage NAME [SIZE]` (find the
/// key route to each focusable view), `replay FILE --app NAME` (run a recorded trace again),
/// `conform PATH...` (list which wireframe fences of design pages a scenario or test pins),
/// and `help [COMMAND]`.
///
/// Exit codes are 0 for success, 1 when an expectation failed, 2 for a usage or parse error,
/// and 3 for a harness error. A `launch` the user ends with Ctrl-C ends as an interrupt, which
/// a shell reports as 130. When standard output is not a terminal, each command writes one
/// JSON object to it; `--json` forces that form and `--pretty` forces the text form.
///
/// The executable also prints a completion script for fish, zsh, and bash, which completes
/// the registered application names: `--generate-completion-script SHELL`.
public enum HarnessCLI {
  /// Runs the command in the process's arguments and exits with its status.
  ///
  /// `launch` lets the application write the terminal's clipboard, where a session is
  /// otherwise configured to write none: a view copies only when the user presses a key or
  /// the mouse to do it. It writes in a nested terminal too, which
  /// `ClipboardWritePolicy.default` denies, and its help names what the
  /// user sets in tmux. A terminal may ignore the write, and nothing tells the application.
  ///
  /// - Parameter registry: The applications the commands can list, launch, and run
  ///   scenarios against.
  @MainActor
  public static func main(registry: ApplicationRegistry) async -> Never {
    let output = await run(
      arguments: Array(CommandLine.arguments.dropFirst()),
      registry: registry,
      inputIsTerminal: StandardStreams.inputIsTerminal,
      outputIsTerminal: StandardStreams.outputIsTerminal,
      configuration: launchConfiguration,
      environment: ProcessInfo.processInfo.environment,
      executableName: ProcessInfo.processInfo.processName,
      columns: nil
    )
    finish(output)
  }

  /// Writes what a command printed and ends the process with its exit code, or, when the
  /// user ended the command with Ctrl-C, as that key ends any program.
  static func finish(_ output: CommandOutput) -> Never {
    if !output.stdout.isEmpty {
      FileHandle.standardOutput.write(Data(output.stdout.utf8))
    }
    if !output.stderr.isEmpty {
      FileHandle.standardError.write(Data(output.stderr.utf8))
    }
    if output.exitCode == CommandOutput.interruptedExitCode {
      ProcessInterrupt.end()
    }
    exit(output.exitCode)
  }
}

/// What a command printed and how it ended.
struct CommandOutput: Equatable {
  /// The exit code of a command the user ended with Ctrl-C: what a shell reports for a
  /// command SIGINT ended.
  static let interruptedExitCode: Int32 = 130

  var exitCode: Int32
  var stdout = ""
  var stderr = ""
}

extension HarnessCLI {
  /// What the commands read while ArgumentParser builds them and writes their help.
  ///
  /// ArgumentParser creates a command by calling its initializer, and reads its configuration
  /// and completion closures with no argument of ours, so the executable's name and the
  /// registered names reach them through a task-local value instead.
  struct Invocation: Sendable {
    @TaskLocal static var current = Self()

    var appNames: [String] = []
    var executableName = "tessera"
  }

  /// A failed command. `command` is written as `null` when the failure precedes naming one.
  private struct Failure: Encodable {
    enum CodingKeys: String, CodingKey {
      case command, exitCode, message
    }

    var command: String?
    var exitCode: Int32
    var message: String

    func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: CodingKeys.self)
      try container.encode(command, forKey: .command)
      try container.encode(exitCode, forKey: .exitCode)
      try container.encode(message, forKey: .message)
    }
  }

  /// The configuration `launch` opens its terminal session with.
  ///
  /// Capability detection is active: the session asks the terminal what it supports and for
  /// its colors before the first frame, so style roles draw in shades of the terminal's own
  /// palette. A terminal that answers nothing delays the first frame by one
  /// `activeProbeTimeout` for the mode round and one for the color round.
  ///
  /// The keyboard uses the Kitty protocol where the terminal reports it, which tells apart
  /// keys that the legacy encoding sends as one, such as Ctrl-Z and Ctrl-Shift-Z. Ctrl-`\`
  /// still ends an application that has stopped reading its input: the protocol sends it as
  /// a key, which the session's input reader turns into `SIGQUIT`.
  static var launchConfiguration: TerminalApplicationConfiguration {
    var policy = ClipboardWritePolicy.default
    policy.allowsNestedTerminalPassthrough = true
    var configuration = TerminalApplicationConfiguration.default
    configuration.capabilityDetection = .active
    configuration.clipboardWriting = .enabled(policy)
    configuration.keyboardProtocol = .kittyIfAvailable
    return configuration
  }

  static let commands: [any HarnessCommand.Type] = [
    AppsCommand.self, LaunchCommand.self, RunCommand.self, ShotCommand.self,
    TreeCommand.self, HitCommand.self, CheckCommand.self, CoverageCommand.self,
    ReplayCommand.self,
    ConformCommand.self,
  ]

  /// The words that name a command: the commands, then ArgumentParser's `help`.
  static var commandNames: [String] {
    // A key path through an existential metatype crashes the Swift 6.3 compiler in SILGen.
    // swiftlint:disable:next prefer_key_path
    commands.map { $0._commandName } + ["help"]
  }

  /// Runs one command and returns what it printed, without touching the process.
  ///
  /// `launch` needs a terminal on both ends, so it refuses to start unless `inputIsTerminal`
  /// and `outputIsTerminal` are both `true`; this keeps a test or a pipe from ever opening a
  /// live session, and fails before the terminal changes mode rather than after.
  ///
  /// - Parameters:
  ///   - environment: The process's environment, which `launch` reads `TESSERA_TRACE` from.
  ///   - executableName: What usage and completion scripts call the executable.
  ///   - columns: The width help text wraps at, or `nil` for the terminal's width.
  @MainActor
  static func run(
    arguments: [String],
    registry: ApplicationRegistry,
    inputIsTerminal: Bool,
    outputIsTerminal: Bool,
    configuration: TerminalApplicationConfiguration,
    environment: [String: String] = [:],
    executableName: String = "tessera",
    columns: Int? = 80
  ) async -> CommandOutput {
    let invocation = Invocation(
      appNames: (try? registry.names()) ?? [], executableName: executableName)
    return await Invocation.$current.withValue(invocation) {
      // The form comes from the raw arguments, not the parsed command: a parse that fails
      // must still be reported in the form the caller asked for.
      let asJSON = OutputForm.prefersJSON(arguments, outputIsTerminal: outputIsTerminal)

      // ArgumentParser reports an unknown command word as an unexpected argument, and
      // `help ghost` as the overview. Both are usage errors that list the commands here.
      if let unknown = unknownCommand(in: arguments, json: asJSON) {
        return unknown
      }

      // ArgumentParser keeps the last of a repeated option, so a single-value option given
      // twice is a usage error found here, before it parses.
      if let repeated = repeatedOption(in: arguments, json: asJSON) {
        return repeated
      }

      let parsed: any ParsableCommand
      do {
        parsed = try Root.parseAsRoot(arguments)
      } catch {
        return parseFailure(error, arguments: arguments, columns: columns, json: asJSON)
      }
      switch parsed {
      case let command as any HarnessCommand:
        return await command.execute(
          in: Context(
            asJSON: asJSON,
            configuration: configuration,
            environment: environment,
            registry: registry,
            terminals: (input: inputIsTerminal, output: outputIsTerminal)))
      case is Root:
        return usage(
          "a command is required; accepted: \(commandNames.joined(separator: ", "))",
          command: nil, json: asJSON)
      default:
        // ArgumentParser's own `help`, which throws the help request it was given.
        var help = parsed
        do {
          try help.run()
        } catch {
          return parseFailure(error, arguments: arguments, columns: columns, json: asJSON)
        }
        return CommandOutput(exitCode: 0)
      }
    }
  }

  // MARK: Output

  static func encode(_ value: some Encodable) -> String {
    JSONText.string(for: value)
  }

  static func usage(_ message: String, command: String?, json: Bool) -> CommandOutput {
    failure(message, exitCode: 2, command: command, json: json)
  }

  /// The failure for a name the registry cannot answer: an unknown name is a usage error and
  /// a duplicate registration a harness error.
  static func registryFailure(_ error: RegistryError, command: String, json: Bool)
    -> CommandOutput
  {
    let exitCode: Int32 =
      switch error {
      case .duplicate: 3
      case .unknown: 2
      }
    return failure(error.description, exitCode: exitCode, command: command, json: json)
  }

  static func failure(
    _ message: String, exitCode: Int32, command: String?, json: Bool
  ) -> CommandOutput {
    if json {
      let body = Failure(command: command, exitCode: exitCode, message: message)
      return CommandOutput(exitCode: exitCode, stdout: encode(body) + "\n")
    }
    return CommandOutput(exitCode: exitCode, stderr: "error: \(message)\n")
  }

  // MARK: Parsing

  /// The arguments that are not output flags, which may stand anywhere.
  private static func withoutOutputFlags(_ arguments: [String]) -> [String] {
    arguments.filter { !OutputForm.spellings.contains($0) }
  }

  /// The usage error for words that name no command, when the arguments hold some: the first
  /// word, or the words after `help`, which takes one. Arguments that start with an option
  /// hold none.
  private static func unknownCommand(in arguments: [String], json: Bool) -> CommandOutput?
  {
    let words = withoutOutputFlags(arguments)
    let accepted = commandNames.joined(separator: ", ")
    guard words.first == "help" else {
      guard let word = words.first, !word.hasPrefix("-"), !commandNames.contains(word)
      else {
        return nil
      }
      return usage(
        "unknown command `\(word)`; accepted: \(accepted)", command: nil, json: json)
    }
    // ArgumentParser's `help` takes any number of words and describes the first it knows.
    let topics = words.dropFirst().filter { !$0.hasPrefix("-") }
    if topics.count > 1 {
      return usage(
        "`help` takes one command, got `\(topics.joined(separator: " "))`; accepted: \(accepted)",
        command: "help", json: json)
    }
    guard let topic = topics.first, !commandNames.contains(topic) else {
      return nil
    }
    return usage(
      "unknown command `\(topic)`; accepted: \(accepted)", command: "help", json: json)
  }

  /// What ArgumentParser's error means here.
  ///
  /// A help request, a completion script, and the candidates of a custom completion are
  /// errors to ArgumentParser and exit 0 with their text. Every other one is a usage error,
  /// which ArgumentParser would exit 64 for, and exits 2 here.
  private static func parseFailure(
    _ error: any Error, arguments: [String], columns: Int?, json: Bool
  ) -> CommandOutput {
    guard Root.exitCode(for: error) != .success else {
      let text = Root.fullMessage(for: error, columns: columns)
      return CommandOutput(exitCode: 0, stdout: text.isEmpty ? "" : text + "\n")
    }
    // The message says what was wrong, on one line so the JSON form reads; the usage says
    // what is accepted where it was.
    let message = Root.message(for: error)
      .split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .joined(separator: " ")
    return usageFailure(
      message, command: commandBeingRun(in: arguments)?.type, json: json)
  }

  /// The usage error for `message`, ending with the usage of `command`, or of the whole
  /// command line when it names none.
  private static func usageFailure(
    _ message: String, command: (any HarnessCommand.Type)?, json: Bool
  ) -> CommandOutput {
    let synopsis = command.map { Root.usageString(for: $0) } ?? Root.usageString()
    return usage(
      "\(message); usage: \(synopsis)", command: command?._commandName, json: json)
  }

  /// The command the arguments run and where its name stands: the first word that is not an
  /// output flag, when it names a command.
  private static func commandBeingRun(in arguments: [String])
    -> (index: Int, type: any HarnessCommand.Type)?
  {
    guard let index = arguments.firstIndex(where: { !OutputForm.spellings.contains($0) }),
      let type = commands.first(where: { $0._commandName == arguments[index] })
    else {
      return nil
    }
    return (index, type)
  }

  /// The usage error for a single-value option given more than once, when the arguments hold
  /// one.
  ///
  /// ArgumentParser keeps the last value of a repeated option. Declaring the option as an
  /// array would make it reject a second one, but its usage would then read `--repeat <n>
  /// ...`, which tells a reader the option may repeat. So each command lists its
  /// single-value options, and the raw arguments are checked before parsing: `--option value`
  /// and `--option=value`, up to a `--`.
  private static func repeatedOption(in arguments: [String], json: Bool) -> CommandOutput?
  {
    guard let (index, command) = commandBeingRun(in: arguments),
      !command.singleValueOptions.isEmpty
    else {
      return nil
    }
    let options = command.singleValueOptions
    var seen: Set<String> = []
    var position = index + 1
    while position < arguments.count, arguments[position] != "--" {
      let argument = arguments[position]
      guard
        let option = options.first(where: {
          argument == $0 || argument.hasPrefix("\($0)=")
        })
      else {
        position += 1
        continue
      }
      guard seen.insert(option).inserted else {
        return usageFailure("`\(option)` is given twice", command: command, json: json)
      }
      // `--option value` also consumes its value.
      position += argument == option ? 2 : 1
    }
    return nil
  }
}
