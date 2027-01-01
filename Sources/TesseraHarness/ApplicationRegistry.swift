import TesseraRuntime
import TesseraTerminal
import TesseraTerminalCore

/// The one place applications are selected by name.
///
/// A registry maps a name to a factory. The harness opens a factory on the main actor, once
/// per run, so every run starts from a fresh application, and a fixture is one more
/// registration of the same type:
///
/// ```swift
/// var registry = ApplicationRegistry()
/// registry.register("browser", viewports: [.desktop, .mobileScreen]) { Browser() }
/// registry.register("browser-empty", viewports: [.desktop]) { Browser(files: .empty) }
/// ```
///
/// Registering a name twice is not an error at the registration site. It makes every entry
/// point that reads the registry fail instead, so a later registration never silently
/// replaces an earlier one.
public struct ApplicationRegistry {
  /// One registered application, with its factory erased behind the two ways to run it.
  package struct Entry {
    package let name: String
    package let minimum: TerminalSize?
    package let viewports: [Viewport]

    /// The instant on the views' clock at which a headless run reaches its body.
    package var instant: Duration

    /// The scenario statements a headless run plays before it reaches its body.
    package var steps: [String]

    /// Runs the application headless, as it starts.
    let start:
      @MainActor (
        Viewport, TerminalProfile,
        @escaping @MainActor (any ScenarioHost) async throws -> Void
      ) async throws -> Void
    let live:
      @MainActor (TerminalApplicationConfiguration, TraceWriter?) async throws ->
        LiveHost.Ending

    /// Runs `body` against a fresh application, headless at `viewport` on a terminal
    /// described by `profile`, with the views' clock at ``instant`` and ``steps`` taken.
    @MainActor
    func headless(
      _ viewport: Viewport, _ profile: TerminalProfile,
      _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
    ) async throws {
      try await start(viewport, profile) { host in
        if instant > .zero {
          try await ScenarioPlayer.moveClock(instant, on: host)
        }
        try await ScenarioPlayer.take(steps, of: name, on: host)
        try await body(host)
      }
    }
  }

  package private(set) var entries: [Entry] = []

  /// Creates a registry with no applications.
  public init() {}

  /// Registers an application under `name`.
  ///
  /// - Parameters:
  ///   - name: The name scenarios and commands select the application by.
  ///   - minimum: The smallest size the application is designed for, if it declares one.
  ///   - viewports: The viewports the application is checked at. There is no default.
  ///   - make: Builds a fresh application. It runs on the main actor, so an application whose
  ///     model is main-actor isolated can be built here, and a `@Sendable` closure for such
  ///     an application does not compile.
  public mutating func register<App: Application>(
    _ name: String,
    minimum: TerminalSize? = nil,
    viewports: [Viewport],
    make: @escaping @MainActor () -> App
  ) {
    register(name, at: .zero, minimum: minimum, viewports: viewports, make: make)
  }

  /// Registers an application under `name` that is read at `instant` on the views' clock.
  ///
  /// Every headless run, which scenarios, pictures, and snapshots are made of, starts the
  /// application at zero and moves the clock to `instant` as a scenario's `wait` does, one
  /// step to each instant the views in sight ask for, before anything reads it. A live run
  /// moves its own clock and ignores `instant`.
  ///
  /// The other parameters are those of ``register(_:minimum:viewports:make:)``. A viewport
  /// whose height follows the content takes the height the application has at zero.
  @_spi(Kinds)
  public mutating func register<App: Application>(
    _ name: String,
    at instant: Duration,
    minimum: TerminalSize? = nil,
    viewports: [Viewport],
    make: @escaping @MainActor () -> App
  ) {
    append(
      name, at: instant, after: [], minimum: minimum, viewports: viewports, make: make)
  }

  /// Registers an application under `name` that is read after a person has used it, so that
  /// a picture or a check can show it in another state, such as a list that has scrolled.
  ///
  /// Each of `steps` is one statement of a scenario file's body, as `tessera run` reads it:
  /// `key End` presses a key, `type "owl"` types, `click label=Save` presses and releases
  /// the pointer on a view, `focus role=field` gives a view the focus, and `wait 2s` moves
  /// the clock on.
  ///
  /// Every headless run plays the steps in order, on a new application, before anything
  /// reads it. A live run ignores them.
  ///
  /// The run fails, naming the application and the step, at a step that is not such a
  /// statement, that cannot be played, or that leaves the screen as it was, so a statement
  /// that only reads the screen, such as `expect`, is no step. It fails too when the last
  /// step ends on the screen the application starts with.
  ///
  /// The other parameters are those of ``register(_:minimum:viewports:make:)``.
  public mutating func register<App: Application>(
    _ name: String,
    after steps: [String],
    minimum: TerminalSize? = nil,
    viewports: [Viewport],
    make: @escaping @MainActor () -> App
  ) {
    append(
      name, at: .zero, after: steps, minimum: minimum, viewports: viewports, make: make)
  }

  private mutating func append<App: Application>(
    _ name: String, at instant: Duration, after steps: [String], minimum: TerminalSize?,
    viewports: [Viewport], make: @escaping @MainActor () -> App
  ) {
    entries.append(
      Entry(
        name: name,
        minimum: minimum,
        viewports: viewports,
        instant: instant,
        steps: steps,
        start: { viewport, profile, body in
          try await HeadlessHost<App>.run(
            name: name, viewport: viewport, profile: profile, make: make, body: body)
        },
        live: { configuration, trace in
          try await LiveHost.run(make: make, configuration: configuration, trace: trace)
        }
      )
    )
  }
}

/// Why the registry could not answer a question.
package enum RegistryError: CustomStringConvertible, Equatable, Error, Sendable {
  /// Names registered more than once, each listed once, in sorted order.
  case duplicate([String])

  /// A name nothing is registered under, with the names that are.
  case unknown(String, accepted: [String])

  package var description: String {
    switch self {
    case .duplicate(let names):
      let quoted = names.map { "`\($0)`" }.joined(separator: ", ")
      return "applications registered more than once: \(quoted)"
    case .unknown(let name, let accepted):
      let list = accepted.isEmpty ? "none registered" : accepted.joined(separator: ", ")
      return "unknown app `\(name)`; accepted: \(list)"
    }
  }
}

extension ApplicationRegistry {
  /// Every entry, sorted by name.
  ///
  /// Every read of the registry goes through here, so a duplicate name fails all of them,
  /// including a lookup of a name that is itself unique.
  package func checkedEntries() throws(RegistryError) -> [Entry] {
    var seen: Set<String> = []
    var duplicates: Set<String> = []
    for entry in entries where !seen.insert(entry.name).inserted {
      duplicates.insert(entry.name)
    }
    guard duplicates.isEmpty else {
      throw .duplicate(duplicates.sorted())
    }
    return entries.sorted { $0.name < $1.name }
  }

  /// The registered names, sorted.
  package func names() throws(RegistryError) -> [String] {
    try checkedEntries().map(\.name)
  }

  /// The entry registered under `name`.
  package func entry(named name: String) throws(RegistryError) -> Entry {
    let entries = try checkedEntries()
    guard let entry = entries.first(where: { $0.name == name }) else {
      throw .unknown(name, accepted: entries.map(\.name))
    }
    return entry
  }
}

extension ApplicationRegistry {
  /// Runs `body` against the application registered as `name`, headless at `viewport`, on a
  /// terminal described by `terminal`.
  ///
  /// The factory runs once, on the main actor, and the session closes when `body` returns or
  /// throws. A snapshot test is a call to this, a few sends, and an assertion on the screen.
  @MainActor
  package func withHeadlessHost(
    _ name: String,
    at viewport: Viewport,
    terminal: TerminalProfile = TerminalProfile(),
    _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
  ) async throws {
    try await entry(named: name).headless(viewport, terminal, body)
  }
}
