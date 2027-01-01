import Observation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// What the program says of its spinner, and the value of its rate.
@Observable
private final class Settings {
  var reducesMotion = false
  var rate = 10.0
}

private let size = TerminalSize(columns: 40, rows: 12)

/// What a program says of motion on its spinner.
private enum ProgramSetting {
  case moving
  case still
  case unsaid
}

@MainActor
@Suite
struct `Motion turned off for a view` {
  @Test
  func `stops every kind that moves for looks alone`() {
    let settings = Settings()
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          Spinner("Syncing")
          Shimmer("Thinking...")
          Skeleton()
          Rate(settings.rate)
        }
        .reducesMotion()
      }, size: size)
    graph.layoutIfNeeded()
    settings.rate = 40
    graph.update()

    #expect(graph.nextTick == nil)
    #expect(drawnText(of: graph, columns: 40, rows: 12).contains("40"))
  }

  @Test
  func `leaves a running timer and a toast the instants they ask for`() {
    let timer = ViewGraph(
      root: { Elapsed(age: 0, stopped: nil).reducesMotion() }, size: size)
    timer.layoutIfNeeded()
    let time = ToastTime()
    let toast = ViewGraph(
      root: { Toast("Saved", time: time).reducesMotion() }, size: size)
    toast.layoutIfNeeded()
    toast.update()

    #expect(timer.nextTick == .milliseconds(100))
    #expect(toast.nextTick != nil)
  }

  @Test
  func `stops a spinner in mid turn, which goes on in step when motion returns`() {
    let settings = Settings()
    let graph = ViewGraph(
      root: { Spinner().reducesMotion(settings.reducesMotion) }, size: size)
    func frame(at instant: Int) -> String {
      graph.advance(to: .milliseconds(instant))
      return drawnText(of: graph, columns: 1, rows: 1)
    }
    let first = frame(at: 0)

    #expect(frame(at: 240) != first)

    settings.reducesMotion = true
    graph.update()

    #expect(frame(at: 240) == first)
    #expect(graph.nextTick == nil)

    _ = graph.advance(to: .milliseconds(400))
    settings.reducesMotion = false
    graph.update()

    let unbroken = ViewGraph(root: { Spinner() }, size: size)
    unbroken.layoutIfNeeded()
    _ = unbroken.advance(to: .milliseconds(400))
    #expect(frame(at: 400) == drawnText(of: unbroken, columns: 1, rows: 1))
    #expect(graph.nextTick == .milliseconds(480))
  }

  /// A variable that is not empty turns motion off, and the program's own setting wins over
  /// it both ways.
  @Test(
    arguments: [
      (nil, .unsaid, false),
      ("", .unsaid, false),
      ("1", .unsaid, true),
      ("0", .unsaid, true),
      ("1", .moving, false),
      (nil, .still, true),
    ] as [(String?, ProgramSetting, Bool)])
  private func `follows the person's variable unless the program says otherwise`(
    variable: String?, setting: ProgramSetting, isStill: Bool
  ) async throws {
    let terminal = TerminalProfile(
      environment: variable.map { ["TESSERA_REDUCE_MOTION": $0] } ?? [:])
    var registry = ApplicationRegistry()
    registry.register("spinner", viewports: [.desktop]) { SpinnerApp(setting: setting) }
    let asked = Asked()
    let read: @MainActor (any ScenarioHost) async throws -> Void = { host in
      asked.instant = host.nextTick
    }
    try await registry.withHeadlessHost("spinner", at: .desktop, terminal: terminal, read)

    #expect(asked.instant == (isStill ? nil : .milliseconds(80)))
  }
}

@MainActor
private final class SpinnerApp: @MainActor Application {
  private let setting: ProgramSetting

  var body: some View {
    switch setting {
    case .still:
      Spinner().reducesMotion()
    case .moving:
      Spinner().reducesMotion(false)
    case .unsaid:
      Spinner()
    }
  }

  init(setting: ProgramSetting) {
    self.setting = setting
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class Asked {
  var instant: Duration?
}
