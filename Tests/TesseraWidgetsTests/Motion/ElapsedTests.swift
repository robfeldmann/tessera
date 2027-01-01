import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The age the program gives its timer.
private final class Model {
  var age: Int

  init(age: Int) {
    self.age = age
  }
}

private let columns = 16

/// A timer between two bars, in a row of `columns` cells.
private func timerGraph<Timer: View>(
  _ timer: @escaping () -> Timer, columns: Int = columns
) -> ViewGraph {
  ViewGraph(
    root: {
      HStack(spacing: 0) {
        TextRows("|")
        timer()
        TextRows("|")
      }
    },
    size: TerminalSize(columns: columns, rows: 1))
}

@MainActor
private func line(_ graph: ViewGraph, columns: Int = columns) -> String {
  drawnText(of: graph, columns: columns, rows: 1).trimmingCharacters(in: .whitespaces)
}

/// What `graph` shows when the clock reads each of `instants`, in milliseconds.
@MainActor
private func readings(_ graph: ViewGraph, at instants: [Int]) -> [String] {
  instants.map { instant in
    graph.advance(to: .milliseconds(instant))
    return line(graph)
  }
}

@Suite
@MainActor
struct ElapsedTests {
  @Test(arguments: [(Duration.zero, "0.0s", "2.0s"), (.seconds(3), "3.0s", "5.0s")])
  func `a timer that stood and runs again counts from the age it is given`(
    age: Duration, first: String, later: String
  ) {
    final class Switch { var isDone = false }
    let state = Switch()
    let graph = timerGraph {
      state.isDone ? Elapsed(stopped: .seconds(5)) : Elapsed(age)
    }
    _ = readings(graph, at: [0, 5_000])
    state.isDone = true
    graph.update()
    _ = readings(graph, at: [65_000])
    state.isDone = false
    graph.update()

    #expect(readings(graph, at: [65_000, 67_000]) == ["|   \(first)|", "|   \(later)|"])
  }

  @Test
  func `a time over the minute reads in tenths and then in seconds`() {
    let short = timerGraph { Elapsed(age: 58_750, stopped: nil) }
    #expect(
      readings(short, at: [0, 100, 1_200, 1_300, 2_000, 3_000]) == [
        "|  58.7s|", "|  58.8s|", "|  59.9s|", "| 1m 00s|", "| 1m 00s|", "| 1m 01s|",
      ])
    let clock = timerGraph { Elapsed(age: 58_750, stopped: nil).format(.clock) }
    #expect(
      readings(clock, at: [0, 1_200, 1_300, 2_000]) == [
        "|   0:58|", "|   0:59|", "|   0:59|", "|   1:00|",
      ])
  }

  @Test
  func `an hour and a day past it are counted in hours`() {
    let short = timerGraph { Elapsed(age: 3_597_500, stopped: nil) }
    #expect(
      readings(short, at: [0, 2_000, 3_000]) == ["|59m 57s|", "|59m 59s|", "| 1h 00m|"])
    let clock = timerGraph { Elapsed(age: 3_597_500, stopped: nil).format(.clock) }
    #expect(
      readings(clock, at: [0, 3_000, 4_000]) == ["|  59:57|", "|1:00:00|", "|1:00:01|"])
    #expect(line(timerGraph { Elapsed(age: 93_600_000, stopped: nil) }) == "|26h 00m|")
  }

  @Test
  func `a countdown runs down to zero, rounded down, and stays there`() {
    let short = timerGraph { Elapsed(age: -3_250, stopped: nil) }
    #expect(
      readings(short, at: [0, 100, 1_000, 3_100, 3_200, 4_000]) == [
        "|   3.2s|", "|   3.1s|", "|   2.2s|", "|   0.1s|", "|   0.0s|", "|   0.0s|",
      ])
    #expect(short.nextTick == nil)
    let clock = timerGraph { Elapsed(age: -3_250, stopped: nil).format(.clock) }
    #expect(
      readings(clock, at: [0, 300, 1_000, 3_000]) == [
        "|   0:03|", "|   0:03|", "|   0:02|", "|   0:00|",
      ])
    #expect(clock.nextTick == nil)
  }

  @Test
  func `a countdown passes the minute on time`() {
    let graph = timerGraph { Elapsed(age: -61_450, stopped: nil) }
    #expect(
      readings(graph, at: [0, 400, 500, 1_400, 1_500, 1_600]) == [
        "| 1m 01s|", "| 1m 01s|", "| 1m 01s|", "| 1m 00s|", "|  59.9s|", "|  59.8s|",
      ])
  }

  @Test
  func `the same age leaves the count running and another starts it again on a beat`() {
    let model = Model(age: 12_300)
    let graph = timerGraph { Elapsed(age: model.age, stopped: nil) }
    #expect(readings(graph, at: [0, 500]) == ["|  12.3s|", "|  12.8s|"])
    graph.update()
    #expect(line(graph) == "|  12.8s|")

    graph.advance(to: .milliseconds(550))
    model.age = 4_000
    graph.update()
    #expect(line(graph) == "|   4.0s|")
    #expect(
      readings(graph, at: [599, 600, 700]) == ["|   4.0s|", "|   4.0s|", "|   4.1s|"])

    model.age = 12_300
    graph.update()
    #expect(line(graph) == "|  12.3s|")
  }

  @Test
  func `another identity starts the count again from the same age`() {
    let model = Model(age: 0)
    var run = 1
    let graph = timerGraph { Elapsed(.milliseconds(model.age)).id(run) }
    #expect(readings(graph, at: [0, 2_000]) == ["|   0.0s|", "|   2.0s|"])
    graph.update()
    #expect(line(graph) == "|   2.0s|")

    run = 2
    graph.update()

    #expect(line(graph) == "|   0.0s|")
    #expect(readings(graph, at: [2_500]) == ["|   0.5s|"])
  }

  @Test
  func `a duration below zero is zero and the longest one does not trap`() {
    #expect(line(timerGraph { Elapsed(.seconds(90)) }) == "| 1m 30s|")
    let running = timerGraph { Elapsed(.seconds(-5)) }
    #expect(readings(running, at: [0, 1_000]) == ["|   0.0s|", "|   1.0s|"])
    #expect(line(timerGraph { Elapsed(stopped: .seconds(-5)) }) == "|   0.0s|")
    let longest = Duration.seconds(Int64.max)
    #expect(line(timerGraph { Elapsed(longest) }) == "|2501999792h|")
    #expect(line(timerGraph { Elapsed(stopped: longest) }) == "|2501999792h|")
  }

  @Test
  func `timers that arrive apart change on the same beat`() {
    let model = Model(age: 4_300)
    let graph = ViewGraph(
      root: {
        HStack(spacing: 1) {
          Elapsed(age: 12_300, stopped: nil)
          if model.age > 0 {
            Elapsed(age: model.age, stopped: nil)
          }
        }
      },
      size: TerminalSize(columns: columns, rows: 1))
    model.age = 0
    graph.update()
    graph.advance(to: .milliseconds(250))
    model.age = 4_300
    graph.update()
    #expect(
      readings(graph, at: [299, 300, 400, 1_000]) == [
        "12.5s    4.3s", "12.6s    4.3s", "12.7s    4.4s", "13.3s    5.0s",
      ])
  }

  @Test
  func `a timer asks for tenths only while it shows them`() {
    let graph = timerGraph { Elapsed(age: 59_850, stopped: nil) }
    _ = line(graph)
    #expect(graph.tickRequirements.contains(.every(.milliseconds(100))))
    graph.advance(to: .milliseconds(200))
    _ = line(graph)
    #expect(graph.nextTick == .milliseconds(1_000))
    #expect(!graph.tickRequirements.contains(.every(.milliseconds(100))))
    #expect(graph.tickRequirements.allSatisfy { !$0.isBounded })
  }

  @Test
  func `a beat that keeps the text's length evaluates no body`() {
    let graph = timerGraph { Elapsed(age: 12_300, stopped: nil) }
    _ = line(graph)
    #expect(graph.advance(to: .milliseconds(100)))
    #expect(line(graph) == "|  12.4s|")
    #expect(graph.statistics.bodyEvaluations == 0)
  }

  @Test
  func `a stopped timer and a described surface ask for no tick`() {
    let stopped = timerGraph { Elapsed(age: 1_000, stopped: 90_000) }
    #expect(line(stopped) == "| 1m 30s|")
    #expect(stopped.nextTick == nil)
    #expect(line(timerGraph { Elapsed(age: 1_000, stopped: -5) }) == "|   0.0s|")

    let described = timerGraph { Elapsed(age: -30_000, stopped: nil) }
    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    described.setEnvironment(environment)
    described.update()
    _ = line(described)
    #expect(described.nextTick == nil)
  }

  @Test
  func `a time longer than seven cells takes the cells it needs`() {
    let graph = timerGraph { Elapsed(age: 359_999_000, stopped: nil) }
    #expect(readings(graph, at: [0, 1_000]) == ["|99h 59m|", "|100h 00m|"])
    let countdown = timerGraph { Elapsed(age: -36_000_500, stopped: nil).format(.clock) }
    #expect(readings(countdown, at: [0, 1_000]) == ["|10:00:00|", "|9:59:59|"])
  }

  @Test
  func `a narrow timer drops its smaller unit and never cuts a time`() {
    let narrow = [6, 5, 3, 2].map { room in
      drawnText(Elapsed(age: nil, stopped: 245_000), columns: room, rows: 1)
    }
    #expect(narrow == ["4m 05s", "4m", "4m", "4m"])
    #expect(drawnText(Elapsed(age: nil, stopped: 12_300), columns: 3, rows: 1) == "12s")
    #expect(drawnText(Elapsed(age: nil, stopped: 245_000), columns: 1, rows: 1) == "…")
    #expect(
      drawnText(
        Elapsed(age: nil, stopped: 245_000).format(.clock).environment(\.charset, .ascii),
        columns: 3, rows: 1) == "~")
  }

  @Test
  func `a narrow timer is laid out again when its text gets longer`() {
    let graph = timerGraph({ Elapsed(age: 9_900, stopped: nil) }, columns: 8)
    #expect(line(graph, columns: 8) == "|9.9s|")
    graph.advance(to: .milliseconds(100))
    #expect(line(graph, columns: 8) == "|10.0s|")
  }

  @Test
  func `an age at the end of the integers does not overflow`() {
    #expect(line(timerGraph { Elapsed(age: .max, stopped: nil) }) == "|2501999792h|")
    #expect(line(timerGraph { Elapsed(age: .min, stopped: nil) }) == "|2501999792h|")
  }

  @Test
  func `units stand under each other in a column`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/elapsed.md", "column-40")
    let screen = try await screen(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          job("build", ran: 9_900)
          TextRows("")
          job("build", ran: 10_000)
          job("tests", ran: 18_500)
          job("deploy", ran: 245_000)
          job("image", ran: 3_720_000)
        }
      },
      columns: 40, rows: wireframe.rowCount,
      profile: TerminalProfile(colors: .truecolor, theme: .probe))
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "column-40: \(difference.map { "\($0)" } ?? "")")
  }
}

/// A job's row: its name, how long it ran and its project.
@MainActor
private func job(_ name: String, ran milliseconds: Int) -> some View {
  HStack(spacing: 2) {
    Text(name).frame(width: 6, alignment: .leading)
    Elapsed(age: nil, stopped: milliseconds)
    Text("vale-api")
  }
}
