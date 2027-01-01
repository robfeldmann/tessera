import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private let window = TerminalSize(columns: 16, rows: 4)

/// Renders the graph and answers its rows without their trailing blanks, the empty rows
/// under them left out.
@MainActor
private func rows(_ graph: ViewGraph) -> [String] {
  var buffer = Buffer(size: window)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  var rows = (0..<window.rows).map { row in
    var line = ""
    for column in 0..<window.columns {
      switch buffer[row, column].content {
      case .continuation: break
      case .grapheme(let grapheme): line += grapheme
      default: line += " "
      }
    }
    while line.hasSuffix(" ") {
      line.removeLast()
    }
    return line
  }
  while rows.last?.isEmpty == true {
    rows.removeLast()
  }
  return rows
}

@MainActor
private func graph<Content: View>(
  environment change: (inout EnvironmentValues) -> Void = { _ in },
  @ViewBuilder content: @escaping () -> Content
) -> ViewGraph {
  let graph = ViewGraph(root: content, size: window)
  var environment = EnvironmentValues()
  change(&environment)
  graph.setEnvironment(environment)
  graph.update()
  return graph
}

@MainActor
private func everyStyle() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Spinner("braille").spinnerStyle(.braille)
    Spinner("starburst").spinnerStyle(.starburst)
    Spinner("dots").spinnerStyle(.dots)
    Spinner("orbit").spinnerStyle(.orbit)
  }
}

/// A view that waits: a button whose spinner leads its label, one whose spinner takes its
/// key's cell, and a pagination in each of its looks.
@MainActor
@ViewBuilder
private func waiting(_ part: Int) -> some View {
  switch part {
  case 0: Button("Go").busy()
  case 1: Button("Go").keyboardShortcut("r").busy()
  case 2: PaginationControl(page: 1, pages: 3).loading().paginationStyle(.pages)
  case 3: PaginationControl(page: 2, total: 40, size: 12).loading().frame(width: 16)
  default: PaginationControl(page: 1, total: 40, size: 12).more().loading()
  }
}

/// A button whose program sets and clears its wait.
@MainActor
private final class Wait {
  var isBusy = false
}

@MainActor
@Suite
struct `Spinner kind` {
  @Test
  func `turns every style on the shared clock without evaluating, measuring, or placing`()
  {
    let graph = graph(content: everyStyle)
    var frames = ["0": rows(graph)]
    var work = 0
    for time in [80, 360, 640, 1_280] {
      graph.advance(to: .milliseconds(time))
      frames["\(time)"] = rows(graph)
      let statistics = graph.statistics
      work += statistics.bodyEvaluations + statistics.measurements + statistics.placements
    }

    #expect(work == 0)
    assertInlineSnapshot(of: frames, as: .dump) {
      """
      ▿ 5 key/value pairs
        ▿ (2 elements)
          - key: "0"
          ▿ value: 4 elements
            - "⠋ braille"
            - "· starburst"
            - "•·· dots"
            - "⣾ orbit"
        ▿ (2 elements)
          - key: "1280"
          ▿ value: 4 elements
            - "⠦ braille"
            - "· starburst"
            - "•·· dots"
            - "⣾ orbit"
        ▿ (2 elements)
          - key: "360"
          ▿ value: 4 elements
            - "⠼ braille"
            - "✶ starburst"
            - "·•· dots"
            - "⡿ orbit"
        ▿ (2 elements)
          - key: "640"
          ▿ value: 4 elements
            - "⠇ braille"
            - "✽ starburst"
            - "··• dots"
            - "⣾ orbit"
        ▿ (2 elements)
          - key: "80"
          ▿ value: 4 elements
            - "⠙ braille"
            - "· starburst"
            - "•·· dots"
            - "⣷ orbit"

      """
    }
  }

  @Test
  func `asks at the interval of the set it draws, line frames in ASCII`() {
    var intervals: [String] = []
    for charset in [Charset.unicode, .ascii] {
      for (name, style) in [
        ("braille", SpinnerStyle.braille), ("starburst", .starburst), ("dots", .dots),
        ("orbit", .orbit),
      ] {
        let graph = graph(
          environment: { $0.charset = charset },
          content: { Spinner().spinnerStyle(style) })
        let first = rows(graph)
        guard let tick = graph.nextTick else {
          intervals.append("\(name) \(charset): \(first) no tick")
          continue
        }
        graph.advance(to: tick)
        intervals.append("\(name) \(charset): \(first) \(tick) \(rows(graph))")
      }
    }

    assertInlineSnapshot(of: intervals, as: .dump) {
      #"""
      ▿ 8 elements
        - "braille unicode: [\"⠋\"] 0.08 seconds [\"⠙\"]"
        - "starburst unicode: [\"·\"] 0.12 seconds [\"✢\"]"
        - "dots unicode: [\"•··\"] 0.32 seconds [\"·•·\"]"
        - "orbit unicode: [\"⣾\"] 0.08 seconds [\"⣷\"]"
        - "braille ascii: [\"|\"] 0.12 seconds [\"/\"]"
        - "starburst ascii: [\"|\"] 0.12 seconds [\"/\"]"
        - "dots ascii: [\"o..\"] 0.32 seconds [\".o.\"]"
        - "orbit ascii: [\"|\"] 0.12 seconds [\"/\"]"

      """#
    }
  }

  @Test
  func `turns in a busy button and a loading pagination until motion is reduced`() {
    var frames: [String] = []
    var work = 0
    for reducesMotion in [false, true] {
      for part in 0..<5 {
        let graph = graph(
          environment: { $0.reducesMotion = reducesMotion }, content: { waiting(part) })
        let first = rows(graph)
        let tick = graph.nextTick.map { "\($0)" } ?? "no tick"
        if graph.advance(to: .milliseconds(80)) {
          let statistics = graph.statistics
          work +=
            statistics.bodyEvaluations + statistics.measurements + statistics.placements
        }
        frames.append("\(first) \(tick) \(rows(graph))")
      }
    }
    #expect(work == 0)

    assertInlineSnapshot(of: frames, as: .dump) {
      #"""
      ▿ 10 elements
        - "[\"▐⠋ Go▌\"] 0.08 seconds [\"▐⠙ Go▌\"]"
        - "[\"▐Go  ⠋▌\"] 0.08 seconds [\"▐Go  ⠙▌\"]"
        - "[\"‹ ▐⠋▌ 2  3  ›\"] 0.08 seconds [\"‹ ▐⠙▌ 2  3  ›\"]"
        - "[\"13–24 of 40 ⠋‹ ›\"] 0.08 seconds [\"13–24 of 40 ⠙‹ ›\"]"
        - "[\"────────────────\", \"▐Loading… ⠋▌ · 2\"] 0.08 seconds [\"────────────────\", \"▐Loading… ⠙▌ · 2\"]"
        - "[\"▐⠋ Go▌\"] no tick [\"▐⠋ Go▌\"]"
        - "[\"▐Go  ⠋▌\"] no tick [\"▐Go  ⠋▌\"]"
        - "[\"‹ ▐⠋▌ 2  3  ›\"] no tick [\"‹ ▐⠋▌ 2  3  ›\"]"
        - "[\"13–24 of 40 ⠋‹ ›\"] no tick [\"13–24 of 40 ⠋‹ ›\"]"
        - "[\"────────────────\", \"▐Loading… ⠋▌ · 2\"] no tick [\"────────────────\", \"▐Loading… ⠋▌ · 2\"]"

      """#
    }
  }

  @Test
  func `joins the clock while a button is busy and leaves it after`() {
    let wait = Wait()
    let graph = graph { Button("Go").busy(wait.isBusy) }
    var frames: [String] = []
    for (time, isBusy) in [(0, false), (250, true), (320, true), (400, false)] {
      graph.advance(to: .milliseconds(time))
      wait.isBusy = isBusy
      graph.update()
      let row = rows(graph)
      frames.append("\(time) \(row) \(graph.nextTick.map { "\($0)" } ?? "no tick")")
    }

    assertInlineSnapshot(of: frames, as: .dump) {
      #"""
      ▿ 4 elements
        - "0 [\"▐Go▌\"] no tick"
        - "250 [\"▐⠸ Go▌\"] 0.32 seconds"
        - "320 [\"▐⠼ Go▌\"] 0.4 seconds"
        - "400 [\"▐Go▌\"] no tick"

      """#
    }
  }

  @Test(arguments: 0..<3)
  func `asks for no tick where a loading pagination draws no spinner`(part: Int) {
    let graph = graph {
      switch part {
      case 0: PaginationControl(page: 1, pages: 0).loading().paginationStyle(.pages)
      case 1: PaginationControl(page: 4, total: 40, size: 12).more().loading()
      default: PaginationControl(page: 3, pages: 3).more().loading()
      }
    }
    _ = rows(graph)

    #expect(graph.nextTick == nil)
  }

  @Test
  func `turns on the last page of a strip whose program names a page past it`() {
    let graph = graph {
      PaginationControl(page: 9, pages: 3).loading().paginationStyle(.pages)
    }

    #expect(rows(graph) == ["‹  1  2 ▐⠋▌ ›"])
    #expect(graph.nextTick != nil)
  }

  @Test
  func `asks for no tick where no button is busy and no page loads`() {
    let idle = graph {
      VStack(alignment: .leading, spacing: 0) {
        Button("Save")
        PaginationControl(page: 1, pages: 3).paginationStyle(.pages)
      }
    }

    #expect(idle.nextTick == nil)
  }

  @Test
  func `turns a dots spinner too narrow for its dots at the braille interval`() {
    let graph = graph { Spinner().spinnerStyle(.dots).frame(width: 2) }
    var frames: [String] = []
    for time in [0, 80, 160, 240] {
      graph.advance(to: .milliseconds(time))
      let row = rows(graph)
      frames.append("\(row) \(graph.nextTick.map { "\($0)" } ?? "no tick")")
    }

    assertInlineSnapshot(of: frames, as: .dump) {
      #"""
      ▿ 4 elements
        - "[\"⠋\"] 0.08 seconds"
        - "[\"⠙\"] 0.16 seconds"
        - "[\"⠹\"] 0.24 seconds"
        - "[\"⠸\"] 0.32 seconds"

      """#
    }
  }

  @Test
  func `keeps its first frame and asks for no tick where motion is reduced`() {
    let still = graph(
      environment: { $0.reducesMotion = true }, content: everyStyle)
    let first = rows(still)

    #expect(still.nextTick == nil)
    still.advance(to: .milliseconds(360))
    #expect(rows(still) == first)
    #expect(first == ["⠋ braille", "· starburst", "•·· dots", "⣾ orbit"])
  }

  @Test
  func `asks for no tick on a described surface`() {
    let described = graph(
      environment: { $0.surfaceKind = .described }, content: everyStyle)

    #expect(described.nextTick == nil)
  }

  @Test(arguments: [1, 2, 3, 4, 5])
  func `never gives the glyph's columns to the label`(columns: Int) async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Spinner("g")
        Spinner("g").spinnerStyle(.dots)
      },
      columns: columns, rows: 4, profile: .unicode)
    let expected = [
      1: ["⠋", "⠋"],
      2: ["⠋", "⠋"],
      3: ["⠋ g", "•··"],
      4: ["⠋ g", "•··"],
      5: ["⠋ g", "•·· g"],
    ]

    #expect(Array(picture.rows.prefix(2)) == expected[columns])
  }

  @Test
  func `wraps its label under itself and takes no more than its content`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .top, spacing: 0) {
          Spinner("Fetching the service list from vale-api")
          TextRows("|")
        }
        HStack(alignment: .top, spacing: 0) {
          Spinner("Go")
          TextRows("|")
        }
      },
      columns: 16, rows: 5, profile: .unicode)

    assertInlineSnapshot(of: picture.rows, as: .dump) {
      """
      ▿ 5 elements
        - "⠋ Fetching the |"
        - "  service list"
        - "  from vale-api"
        - "⠋ Go|"
        - ""

      """
    }
  }
}
