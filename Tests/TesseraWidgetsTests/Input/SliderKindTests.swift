@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A program holding one slider's value, from 0 to 16, on a track that 40 columns give 17
/// cells: cell n of the track, at column 14 + n, stands for n.
@MainActor
private final class Program: @MainActor Application {
  private(set) var asked: [SliderValue] = []
  /// The keys no view took.
  private(set) var applied: [Key] = []
  var value: SliderValue
  /// Whether the program answers a change at once, by holding the value asked for. One
  /// that does not answers the oldest unanswered change at each y.
  let takes: Bool
  private var answered = 0
  private var upperBound = 16.0
  private var isDisabled = false

  var body: some View {
    switch value {
    case .single(let number):
      wired(Slider("Level", value: number, in: 0...upperBound, step: 1))
    case .range(let range):
      wired(Slider("Level", values: range, in: 0...upperBound, step: 1))
    }
  }

  init(_ value: SliderValue = .single(4), takes: Bool = true) {
    self.value = value
    self.takes = takes
  }

  private func wired(_ slider: Slider) -> Slider {
    slider.disabled(isDisabled).onChange { value in
      self.asked.append(value)
      if self.takes {
        self.value = value
      }
    }
  }

  /// Letters, which no slider takes, act from the program's side: x sets the value, y
  /// answers, l lowers the limit to 8 and d disables or enables the slider.
  func apply(_ event: InputEvent) {
    guard case .key(let key) = event else {
      return
    }
    applied.append(key)
    switch key.code {
    case .character("d"):
      isDisabled.toggle()
    case .character("m"):
      upperBound = 8
    case .character("x"):
      value = .single(9)
    case .character("y"):
      value = asked[answered]
      answered += 1
    default:
      break
    }
  }
}

/// Two sliders, the first disabled where asked, each telling what it asks for.
@MainActor
private final class Pair: @MainActor Application {
  private(set) var asked: [String] = []
  let isFirstDisabled: Bool

  var body: some View {
    VStack {
      Slider("First", value: 4, in: 0...16, step: 1)
        .disabled(isFirstDisabled)
        .onChange { _ in self.asked.append("first") }
      Slider("Second", value: 4, in: 0...16, step: 1)
        .onChange { _ in self.asked.append("second") }
    }
  }

  init(isFirstDisabled: Bool = false) {
    self.isFirstDisabled = isFirstDisabled
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func run<App: Application>(
  _ app: App, columns: Int = 40, rows: Int = 2, terminal: TerminalProfile = probe,
  _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("slider", viewports: [.desktop]) { app }
  try await registry.withHeadlessHost(
    "slider", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: terminal,
    body)
}

private func key(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

private func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int = 0) -> InputEvent {
  .mouse(
    MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// One view that stays as the program first drew it.
@MainActor
private final class Still<Content: View>: @MainActor Application {
  let body: Content

  init(_ body: Content) {
    self.body = body
  }

  func apply(_ event: InputEvent) {}
}

/// The columns of `row` drawn in the accent colour.
@MainActor
private func accented(_ host: any ScenarioHost, row: Int = 0) -> [Int] {
  host.screen.styleRuns
    .filter { $0.row == row && $0.style.split(separator: " ").contains("fg=accent") }
    .flatMap { $0.column..<($0.column + $0.columns) }
}

/// The one row of the program's slider, with `thumbs` on their cells of a 17-cell track,
/// between the bars it has with focus.
private func row(
  _ thumbs: [Int], _ value: String, glyph: String = "●", isFocused: Bool = true
) -> String {
  var track = ""
  for cell in 0..<17 {
    let isFill =
      thumbs.count == 1 ? cell < thumbs[0] : cell > thumbs[0] && cell < thumbs[1]
    track += thumbs.contains(cell) ? glyph : isFill ? "━" : "─"
  }
  let bars = isFocused ? ("▌", "▐") : (" ", " ")
  return "Level        \(bars.0)\(track)\(bars.1) "
    + String(repeating: " ", count: 7 - value.count) + value
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SliderKindTests {
  @Test
  func `arrows move the value one step, Home and End to the ends, and no further`()
    async throws
  {
    let program = Program()
    try await run(program) { host in
      try await host.send(key(.right), queued: [])
      try await host.send(key(.left), queued: [])
      try await host.send(key(.left), queued: [])
      try await host.send(key(.end), queued: [])
      try await host.send(key(.right), queued: [])
      try await host.send(key(.home), queued: [])
      try await host.send(key(.left), queued: [])

      #expect(host.screenRows[0] == row([0], "0"))
      #expect(
        program.asked == [.single(5), .single(4), .single(3), .single(16), .single(0)])
      #expect(program.applied.isEmpty)
    }
  }

  @Test
  func `Up, Down, Space on one value and Esc without a drag reach the program`()
    async throws
  {
    let program = Program()
    try await run(program) { host in
      let codes = [KeyCode.up, .down, .character(" "), .escape]
      for code in codes {
        try await host.send(key(code), queued: [])
      }

      #expect(program.applied.map(\.code) == codes)
      #expect(program.asked.isEmpty)
    }
  }

  @Test
  func `Space takes the other thumb of a range, and a thumb stops at the other`()
    async throws
  {
    let program = Program(.range(4...6))
    try await run(program) { host in
      for _ in 0..<4 {
        try await host.send(key(.right), queued: [])
      }
      try await host.send(key(.character(" ")), queued: [])
      try await host.send(key(.right), queued: [])
      try await host.send(key(.end), queued: [])

      #expect(
        program.asked
          == [.range(5...6), .range(6...6), .range(6...7), .range(6...16)])
    }
  }

  @Test
  func `a press holds the thumb, a drag on any row moves it, and the release asks`()
    async throws
  {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 7), queued: [])
      #expect(host.screenRows[0] == row([7], "7", glyph: "◉"))
      try await host.send(mouse(.drag(.left), 14 + 10, 1), queued: [])
      #expect(host.screenRows[0] == row([10], "10", glyph: "◉"))
      #expect(program.asked.isEmpty)
      try await host.send(mouse(.release(.left), 14 + 12, 1), queued: [])

      #expect(host.screenRows[0] == row([12], "12"))
      #expect(program.asked == [.single(12)])
    }
  }

  @Test
  func `a drag past an end of the track stops at that end`() async throws {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 4), queued: [])
      try await host.send(mouse(.drag(.left), 39), queued: [])
      try await host.send(mouse(.release(.left), 39), queued: [])
      try await host.send(mouse(.press(.left), 14 + 16), queued: [])
      try await host.send(mouse(.drag(.left), 0), queued: [])
      try await host.send(mouse(.release(.left), 0), queued: [])

      #expect(program.asked == [.single(16), .single(0)])
    }
  }

  @Test
  func `a program that keeps its value gets the thumb back`() async throws {
    let program = Program(takes: false)
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(mouse(.release(.left), 14 + 9), queued: [])

      #expect(host.screenRows[0] == row([4], "4"))
      #expect(program.asked == [.single(9)])
    }
  }

  @Test
  func `a release where the value already stands asks nothing`() async throws {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(mouse(.drag(.left), 14 + 4), queued: [])
      try await host.send(mouse(.release(.left), 14 + 4), queued: [])

      #expect(program.asked.isEmpty)
    }
  }

  @Test
  func `Esc puts a held thumb back, and its release asks nothing`() async throws {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(key(.escape), queued: [])
      #expect(host.screenRows[0] == row([4], "4"))
      try await host.send(mouse(.drag(.left), 14 + 12), queued: [])
      try await host.send(mouse(.release(.left), 14 + 12), queued: [])

      #expect(host.screenRows[0] == row([4], "4"))
      #expect(program.asked.isEmpty)
      #expect(program.applied.isEmpty)
    }
  }

  @Test
  func `a value the program sets during a drag lets the thumb go`() async throws {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 12), queued: [])
      try await host.send(key(.character("x")), queued: [])
      #expect(host.screenRows[0] == row([9], "9"))
      try await host.send(mouse(.drag(.left), 14 + 2), queued: [])
      try await host.send(mouse(.release(.left), 14 + 2), queued: [])

      #expect(host.screenRows[0] == row([9], "9"))
      #expect(program.asked.isEmpty)
    }
  }

  @Test
  func `a drag after a resize reads the pointer against the new track`() async throws {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 6), queued: [])
      // 56 columns give a track of 33 cells, two to a step.
      try await host.send(.resize(TerminalSize(columns: 56, rows: 2)), queued: [])
      #expect(host.screenRows[0].hasSuffix("▐ " + String(repeating: " ", count: 6) + "6"))
      try await host.send(mouse(.drag(.left), 14 + 20), queued: [])
      #expect(
        host.screenRows[0].hasSuffix("▐ " + String(repeating: " ", count: 5) + "10"))
      try await host.send(mouse(.release(.left), 14 + 20), queued: [])

      #expect(program.asked == [.single(10)])
    }
  }

  @Test
  func `a press on the label moves focus and no value`() async throws {
    let program = Pair()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 0, 1), queued: [])
      try await host.send(mouse(.release(.left), 0, 1), queued: [])
      #expect(program.asked.isEmpty)
      try await host.send(key(.right), queued: [])

      #expect(program.asked == ["second"])
    }
  }

  @Test
  func `a disabled slider takes no focus, key or press`() async throws {
    let program = Pair(isFirstDisabled: true)
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(mouse(.release(.left), 14 + 9), queued: [])
      try await host.send(key(.right), queued: [])

      #expect(program.asked == ["second"])
      #expect(
        host.screenRows[0]
          == row([4], "4", isFocused: false)
          .replacingOccurrences(of: "Level", with: "First"))
    }
  }

  @Test
  func `a value between two steps draws and counts as the nearest one`() async throws {
    let program = Program(.single(4.4))
    try await run(program) { host in
      #expect(host.screenRows[0] == row([4], "4"))
      try await host.send(key(.right), queued: [])

      #expect(program.asked == [.single(5)])
    }
    try await run(Composite("thirds")) { host in
      #expect(host.screenRows[0].hasSuffix(" 3"))
    }
  }

  @Test
  func `arrows count from the program's value until it answers`() async throws {
    let program = Program(takes: false)
    try await run(program) { host in
      try await host.send(key(.right), queued: [])
      try await host.send(key(.right), queued: [])

      #expect(program.asked == [.single(5), .single(5)])
    }
  }

  @Test
  func `an answer that comes during the next drag leaves the thumb held`() async throws {
    let program = Program(takes: false)
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(mouse(.release(.left), 14 + 9), queued: [])
      try await host.send(mouse(.press(.left), 14 + 12), queued: [])
      try await host.send(key(.character("y")), queued: [])
      #expect(host.screenRows[0] == row([12], "12", glyph: "◉"))
      try await host.send(mouse(.release(.left), 14 + 12), queued: [])

      #expect(program.asked == [.single(9), .single(12)])
    }
  }

  @Test
  func `repeats of one change keep the older answers expected`() async throws {
    let program = Program(takes: false)
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(mouse(.release(.left), 14 + 9), queued: [])
      for _ in 0..<8 {
        try await host.send(key(.right), queued: [])
      }
      try await host.send(mouse(.press(.left), 14 + 12), queued: [])
      try await host.send(key(.character("y")), queued: [])

      #expect(host.screenRows[0] == row([12], "12", glyph: "◉"))
    }
  }

  @Test
  func `a drag back to the program's value asks for it while another answer is due`()
    async throws
  {
    let program = Program(takes: false)
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(mouse(.release(.left), 14 + 9), queued: [])
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(mouse(.drag(.left), 14 + 4), queued: [])
      try await host.send(mouse(.release(.left), 14 + 4), queued: [])

      #expect(program.asked == [.single(9), .single(4)])
    }
  }

  @Test
  func `keys that move the value do nothing while a thumb is held`() async throws {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      for code in [KeyCode.right, .left, .home, .end] {
        try await host.send(key(code), queued: [])
      }

      #expect(host.screenRows[0] == row([9], "9", glyph: "◉"))
      #expect(program.asked.isEmpty)
      #expect(program.applied.isEmpty)
    }
  }

  @Test
  func `a right press holds nothing, and a release naming no button ends a drag`()
    async throws
  {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.right), 14 + 9), queued: [])
      #expect(host.screenRows[0] == row([4], "4"))
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(mouse(.release(nil), 14 + 9), queued: [])

      #expect(host.screenRows[0] == row([9], "9"))
      #expect(program.asked == [.single(9)])
    }
  }

  @Test
  func `a release with no track left to land on takes the drag back`() async throws {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(.resize(TerminalSize(columns: 9, rows: 2)), queued: [])
      try await host.send(mouse(.release(.left), 0), queued: [])
      try await host.send(.resize(TerminalSize(columns: 40, rows: 2)), queued: [])

      #expect(host.screenRows[0] == row([4], "4"))
      #expect(program.asked.isEmpty)
    }
  }

  @Test
  func `limits the program lowers during a drag bring the held value within them`()
    async throws
  {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 13), queued: [])
      try await host.send(key(.character("m")), queued: [])

      #expect(host.screenRows[0] == row([16], "8", glyph: "◉"))
    }
  }

  @Test
  func `a slider disabled during a drag lets the thumb go`() async throws {
    let program = Program()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])
      try await host.send(key(.character("d")), queued: [])
      try await host.send(mouse(.release(.left), 14 + 9), queued: [])
      try await host.send(key(.character("d")), queued: [])

      #expect(host.screenRows[0] == row([4], "4"))
      #expect(program.asked.isEmpty)
    }
  }

  @Test
  func `the keys move the thumb of a range that was pressed last`() async throws {
    let program = Program(.range(4...12))
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 12), queued: [])
      try await host.send(mouse(.release(.left), 14 + 12), queued: [])
      try await host.send(key(.right), queued: [])

      #expect(program.asked == [.range(4...13)])
    }
  }

  @Test
  func `two thumbs on one cell draw as the active one, and as held under a press`()
    async throws
  {
    try await run(Program(.range(5...5))) { host in
      try await host.send(key(.character(" ")), queued: [])
      #expect(host.screenRows[0].contains("●"))
      try await host.send(mouse(.press(.left), 14 + 5), queued: [])
      #expect(host.screenRows[0].contains("◉"))
    }
  }

  @Test
  func `a held thumb is an at sign in ASCII`() async throws {
    let ascii = TerminalProfile(colors: .truecolor, glyphs: .ascii)
    try await run(Program(), terminal: ascii) { host in
      try await host.send(mouse(.press(.left), 14 + 9), queued: [])

      #expect(host.screenRows[0].contains("@"))
    }
  }

  @Test
  func `keeps a blank between the label and the value`() async throws {
    let slider = Composite("opacity")
    try await run(slider, columns: 10, rows: 4) { host in
      #expect(Array(host.screenRows.prefix(2)) == ["Opacity", "       72%"])
      try await host.send(.resize(TerminalSize(columns: 11, rows: 4)), queued: [])
      #expect(host.screenRows[0] == "Opacity 72%")
    }
  }

  @Test
  func `the ends of an accent track keep the bounds' own decimals`() async throws {
    try await run(Composite("half"), rows: 3) { host in
      #expect(host.screenRows[2].hasSuffix(" 2.5"))
    }
  }

  @Test
  func `a focused slider draws its track brighter than one at rest`() async throws {
    try await run(Pair()) { host in
      // Column 14 is filled, the thumb of 4 stands on column 18, and 30 is past it.
      @MainActor func track(row: Int) -> [String] {
        [14, 30].map { column in
          host.screen.styleRuns.first {
            $0.row == row && ($0.column..<($0.column + $0.columns)).contains(column)
          }?.style ?? ""
        }
      }

      #expect(track(row: 0) == ["fg=focus bold", "fg=secondary"])
      #expect(track(row: 1) == ["fg=secondary", "fg=border"])
    }
  }

  @Test
  func `where border and secondary look alike, a focused track's rest is plain`() {
    let roles = StyleRoles(TerminalColorInputs(depth: .ansi16))
    let styles = SliderStyles(level(isFocused: true), roles: roles)

    #expect(styles.rest == Style())
    #expect(styles.fill == roles[.focus])
  }

  @Test(arguments: [false, true])
  func `without colour the empty track is dim and the fill over it is not`(
    isFocused: Bool
  ) {
    let roles = StyleRoles(TerminalColorInputs(depth: .noColor))
    let styles = SliderStyles(level(isFocused: isFocused), roles: roles)

    #expect(styles.rest.attributes.contains(.dim))
    #expect(!styles.fill.attributes.contains(.dim))
    #expect(styles.fill.attributes.contains(.bold) == isFocused)
  }

  private func level(isFocused: Bool) -> SliderDrawing {
    SliderDrawing(
      label: "Level", value: .single(4),
      scale: SliderScale(bounds: SliderBounds(0...16), step: 1),
      text: SliderText(
        format: nil, unit: nil, decimals: 0, units: Wording().units, point: "."),
      ticks: nil,
      isAccent: false, isDisabled: false, isFocused: isFocused, active: .low,
      heldThumb: nil, isHeld: false)
  }

  @Test(
    arguments: [
      (TerminalColors.truecolor, TerminalGlyphs.unicode, "▌", "▐", "fg=focus bold"),
      (.truecolor, .ascii, ">", "<", "fg=focus bold"),
      (.none, .unicode, "▌", "▐", "bold"),
      (.none, .ascii, ">", "<", "bold"),
    ])
  func `the bars of a focused field move with focus, and the track stays where it was`(
    colors: TerminalColors, glyphs: TerminalGlyphs, leading: String, trailing: String,
    style: String
  ) async throws {
    let terminal = TerminalProfile(colors: colors, glyphs: glyphs, theme: .probe)
    try await run(Pair(), terminal: terminal) { host in
      // The track of 17 cells starts on column 14.
      @MainActor func ends(row: Int) -> [String] {
        let cells = Array(host.screenRows[row])
        return [String(cells[13]), String(cells[31])]
      }
      let first = host.screenRows.map { Array($0)[14..<31] }
      #expect(ends(row: 0) == [leading, trailing])
      #expect(ends(row: 1) == [" ", " "])
      let barred = host.screen.styleRuns.filter {
        $0.row == 0 && [13, 31].contains($0.column)
      }
      #expect(barred.map(\.style) == [style, style])
      #expect(!host.screen.styleRuns.contains { $0.style.contains("reverse") })

      try await host.send(key(.tab), queued: [])

      #expect(ends(row: 0) == [" ", " "])
      #expect(ends(row: 1) == [leading, trailing])
      #expect(host.screenRows.map { Array($0)[14..<31] } == first)
    }
  }

  @Test(
    arguments: [
      // Without a label, the one row gives up its first cell to the leading bar.
      (nil, 40, ["▌━━━━━━━●──────────────────────▐       4"]),
      // A track on its own row stands a cell in from each edge, down to 10 columns.
      ("Level", 10, ["Level    4", "▌━━●─────▐"]),
      ("Level", 9, ["Level   4"]),
      (nil, 10, ["         4", "▌━━●─────▐"]),
    ] as [(String?, Int, [String])])
  func `a focused track keeps a cell for each bar at every width that draws it`(
    label: String?, columns: Int, rows: [String]
  ) async throws {
    let slider = Slider(label, value: 4, in: 0...16, step: 1).onChange { _ in }
    try await run(Still(slider), columns: columns, rows: 3) { host in
      #expect(host.screenRows.filter { !$0.isEmpty } == rows)
    }
  }

  @Test(
    arguments: [
      // The ends stand under the track's ends where the two bars' cells leave room.
      (0.0, 1.0, 20, " 0" + String(repeating: " ", count: 16) + "1"),
      (0.0, 100_000.0, 10, " 0 100000"),
      (-1_000.0, 1_000.0, 12, " -1000 1000"),
      // Where they would touch, they take the outer columns.
      (-1_000.0, 1_000.0, 11, "-1000  1000"),
    ])
  func `an accent slider's ends stand under the ends of its track where a cell allows`(
    low: Double, high: Double, columns: Int, ends: String
  ) async throws {
    let slider = Slider(value: low, in: low...high, step: 1).sliderStyle(.accent)
    try await run(Still(slider), columns: columns, rows: 3) { host in
      #expect(host.screenRows[2] == ends)
    }
  }

  @Test(arguments: [
    // Each value rounds to the cell of its end on a track of 17 cells.
    (1.0, 13, 0.0), (99.0, 31, 100.0),
  ])
  func `a press on a bar shows the end's value while held`(
    value: Double, column: Int, end: Double
  ) async throws {
    var asked: [SliderValue] = []
    let slider = Slider("Level", value: value, in: 0...100, step: 1)
      .onChange { asked.append($0) }
    try await run(Still(slider)) { host in
      try await host.send(mouse(.press(.left), column), queued: [])
      #expect(host.screenRows[0].hasSuffix(" \(Int(end))"))
      try await host.send(mouse(.release(.left), column), queued: [])
      #expect(asked == [.single(end)])
    }
  }

  @Test(arguments: [
    // Pressed on the thumbs, the first cell the pointer moves to picks the side.
    (1.0, 14, 22, [SliderValue.range(1...50)]),
    (1.0, 14, 13, [.range(0...1)]),
    (99.0, 30, 22, [.range(50...99)]),
    (99.0, 30, 31, [.range(99...100)]),
    (1.0, 14, 14, []),
    // Pressed on the bar beside thumbs at the end, which has no value beyond it.
    (0.0, 13, 22, [.range(0...50)]),
  ])
  func `where two thumbs coincide, the direction of the drag picks which one moves`(
    both: Double, press: Int, drag: Int, expected: [SliderValue]
  ) async throws {
    var asked: [SliderValue] = []
    let slider = Slider("Level", values: both...both, in: 0...100, step: 1)
      .onChange { asked.append($0) }
    // A range's value is wider, so 42 columns give the same track of 17 cells.
    try await run(Still(slider), columns: 42) { host in
      try await host.send(mouse(.press(.left), press), queued: [])
      try await host.send(mouse(.drag(.left), drag), queued: [])
      try await host.send(mouse(.release(.left), drag), queued: [])
      #expect(asked == expected)
    }
  }

  @Test(arguments: [
    // Too narrow for a track, and the narrowest width that has one.
    (9, true), (10, false),
  ])
  func `a focused slider without a label and without a track marks its value`(
    columns: Int, isMarked: Bool
  ) async throws {
    let slider = Slider(value: 4, in: 0...16, step: 1).onChange { _ in }
    try await run(Still(slider), columns: columns, rows: 2) { host in
      let marked = host.screen.styleRuns.filter {
        $0.row == 0 && $0.style.contains("underline") && $0.style.contains("bold")
      }
      #expect(marked.isEmpty != isMarked)
    }
  }

  @Test
  func `a press on the cell beside the track goes to that end`() async throws {
    let program = Program()
    try await run(program) { host in
      for column in [13, 31] {
        try await host.send(mouse(.press(.left), column), queued: [])
        try await host.send(mouse(.release(.left), column), queued: [])
      }
      #expect(program.asked == [.single(0), .single(16)])
      for column in [12, 32] {
        try await host.send(mouse(.press(.left), column), queued: [])
        try await host.send(mouse(.release(.left), column), queued: [])
      }
      #expect(program.asked == [.single(0), .single(16)])
    }
  }

  @Test
  func `without colour the accent look draws in the default look's styles`() {
    let roles = StyleRoles(TerminalColorInputs(depth: .noColor))
    let styles = [false, true].map { isAccent in
      let drawing = SliderDrawing(
        label: "Level", value: .single(4),
        scale: SliderScale(bounds: SliderBounds(0...16), step: 1),
        text: SliderText(
          format: nil, unit: nil, decimals: 0, units: Wording().units, point: "."),
        ticks: nil,
        isAccent: isAccent, isDisabled: false, isFocused: false, active: .low,
        heldThumb: nil, isHeld: false)
      let styles = SliderStyles(drawing, roles: roles)
      return [styles.label, styles.value, styles.fill, styles.rest, styles.thumb]
    }

    #expect(styles[0] == styles[1])
  }

  @Test
  func `the thumb is in the accent colour while the pointer is over the track`()
    async throws
  {
    try await run(Program()) { host in
      // The cells of the bars light as the ends of the track do.
      for column in [13, 14, 14 + 9, 14 + 16, 31] {
        try await host.send(mouse(.move, column), queued: [])
        #expect(accented(host) == [18])
      }
      for (column, row) in [(2, 0), (12, 0), (32, 0), (38, 0), (23, 1)] {
        try await host.send(mouse(.move, 23), queued: [])
        try await host.send(mouse(.move, column, row), queued: [])
        #expect(accented(host).isEmpty, "the pointer at \(column), \(row)")
      }
    }
  }

  @Test
  func `of a range, the thumb a press there would move lights`() async throws {
    try await run(Program(.range(4...12))) { host in
      try await host.send(mouse(.move, 14 + 2), queued: [])
      #expect(accented(host) == [18])
      try await host.send(mouse(.move, 14 + 14), queued: [])
      #expect(accented(host) == [26])
      // As near one as the other, it is the one the keys move.
      try await host.send(mouse(.move, 14 + 8), queued: [])
      #expect(accented(host) == [18])
      try await host.send(key(.character(" ")), queued: [])
      #expect(accented(host).isEmpty)
      try await host.send(mouse(.move, 14 + 8), queued: [])
      #expect(accented(host) == [26])
    }
    try await run(Program(.range(5...5))) { host in
      try await host.send(mouse(.move, 14 + 9), queued: [])
      #expect(accented(host) == [19])
      // On the cell the two thumbs share.
      try await host.send(mouse(.move, 2), queued: [])
      try await host.send(mouse(.move, 14 + 5), queued: [])
      #expect(accented(host) == [19])
    }
  }

  @Test
  func `a held thumb keeps its held look, and lights again once let go`() async throws {
    try await run(Program(.range(4...12))) { host in
      try await host.send(mouse(.move, 14 + 4), queued: [])
      try await host.send(mouse(.press(.left), 14 + 4), queued: [])
      #expect(accented(host).isEmpty)
      // Over the cells where a press would take the other thumb.
      try await host.send(mouse(.drag(.left), 14 + 11), queued: [])
      #expect(accented(host).isEmpty)
      try await host.send(mouse(.release(.left), 14 + 11), queued: [])
      #expect(accented(host) == [25])
    }
  }

  @Test
  func `a disabled slider and one that asks for nothing do not light`() async throws {
    try await run(Pair(isFirstDisabled: true)) { host in
      try await host.send(mouse(.move, 23), queued: [])
      #expect(accented(host).isEmpty)
      try await host.send(mouse(.move, 23, 1), queued: [])
      #expect(accented(host, row: 1) == [18])
    }
    try await run(Composite("opacity")) { host in
      try await host.send(mouse(.move, 23), queued: [])
      #expect(accented(host).isEmpty)
    }
  }

  @Test
  func `asks for the pointer's moves only where it draws the pointer`() async throws {
    let plain = TerminalProfile(colors: .none, theme: .probe)
    try await run(Program()) { host in
      #expect(host.pointerTracking == .motion)
    }
    try await run(Program(), terminal: plain) { host in
      #expect(host.pointerTracking == .buttons)
    }
    // With no onChange it is read-only.
    try await run(Still(Slider("Level", value: 4, in: 0...16, step: 1))) { host in
      #expect(host.pointerTracking == .buttons)
    }
  }

  @Test
  func `a press on an accent slider off its track's row asks for nothing`() async throws {
    var asked: [SliderValue] = []
    let slider = Slider("Temperature", value: 0.6, in: 0...1, step: 0.1)
      .onChange { asked.append($0) }
      .sliderStyle(.accent)
    try await run(Still(slider), rows: 3) { host in
      for row in [0, 2] {
        try await host.send(mouse(.press(.left), 20, row), queued: [])
        try await host.send(mouse(.release(.left), 20, row), queued: [])
      }
      #expect(asked.isEmpty)
      // The same column of the track's row does ask.
      try await host.send(mouse(.press(.left), 20, 1), queued: [])
      try await host.send(mouse(.release(.left), 20, 1), queued: [])
      #expect(asked == [.single(0.5)])
    }
  }

  @Test
  func `at its own width, widens to hold its reason on one row`() async throws {
    let reason = "Managed by your team at work, ask them for access"
    let row = HStack {
      Slider("Vol", value: 40).disabled(reason: reason).shrink(0)
      Text("|")
    }
    try await run(Still(row), columns: 60, rows: 3) { host in
      // The mark beside the slider stands past the reason's last column.
      #expect(
        host.screenRows.filter { !$0.isEmpty }
          == ["Vol           ━━━━━━━━━━●───────────────       40|", reason])
    }
  }

  @Test
  func `without colour the pointer changes nothing`() async throws {
    let plain = TerminalProfile(colors: .none, theme: .probe)
    try await run(Program(), terminal: plain) { host in
      let resting = host.screen.rows
      try await host.send(mouse(.move, 23), queued: [])
      #expect(host.screen.rows == resting)
    }
  }

  @Test(
    arguments: [
      (
        "Volume", .automatic, 40,
        ["Volume        ━━━━━━●──────────       40", "Muted by your admin"], [1]
      ),
      (
        "Volume", .automatic, 20,
        ["Volume            40", "Muted by your admin", " ━━━━━━━●──────────"], [1]
      ),
      (
        "Volume", .automatic, 12,
        ["Volume    40", "Muted by", "your admin", " ━━━━●─────"], [1, 2]
      ),
      (
        nil, .automatic, 40,
        [" ━━━━━━━━━━━━●─────────────────       40", "Muted by your admin"], [1]
      ),
      (
        nil, .automatic, 20,
        ["                  40", " ━━━━━━━●──────────", "Muted by your admin"], [2]
      ),
      (
        nil, .accent, 20,
        [
          "                  40", " ━━━━━━━●──────────", " 0              100",
          "Muted by your admin",
        ],
        [3]
      ),
    ] as [(String?, SliderStyle, Int, [String], [Int])])
  func `a reason stands in italic under the label, or under the track without one`(
    label: String?, style: SliderStyle, columns: Int, rows: [String], reason: [Int]
  ) async throws {
    let slider = Slider(label, value: 40).disabled(reason: "Muted by your admin")
      .sliderStyle(style)
    try await run(Still(slider), columns: columns, rows: 5) { host in
      #expect(host.screenRows.filter { !$0.isEmpty } == rows)
      let italic = host.screen.styleRuns.filter { $0.style.contains("italic") }
      #expect(Set(italic.map(\.row)) == Set(reason))
    }
  }

  @Test(arguments: [(80, 1), (40, 1), (39, 1), (38, 2), (10, 2), (9, 1)])
  func `gives the track its own row where one row leaves it under 16 cells`(
    columns: Int, rows: Int
  ) async throws {
    try await run(Program(), columns: columns, rows: 4) { host in
      #expect(host.screenRows.filter { !$0.isEmpty }.count == rows)
    }
  }

  @Test(arguments: [
    ("focused-80", 80, 7), ("focused-40", 40, 8), ("narrow-34", 34, 8),
    ("narrow-20", 20, 6),
    ("ascii-40", 40, 8), ("no-colour-40", 40, 5),
  ])
  func `draws the page's composite wireframes`(
    id: String, columns: Int, rows: Int
  ) async throws {
    let wireframe = try compositeFence(id)
    var registry = ApplicationRegistry()
    registry.register("slider", viewports: [.desktop]) { Composite(id) }
    let profile =
      id == "ascii-40"
      ? TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)
      : id == "no-colour-40" ? TerminalProfile(colors: .none, theme: .probe) : probe

    try await registry.withHeadlessHost(
      "slider", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: profile
    ) { host in
      // The one focusable range of a composite has its high thumb active.
      if id.hasPrefix("focused") || id == "ascii-40" {
        try await host.send(key(.character(" ")), queued: [])
      }

      #expect(
        wireframe.difference(from: host.screen, column: 0, row: 0, isWholeScreen: true)
          == nil)
    }
  }
}

/// Each fence is named where it is read, which is how `tessera conform` finds it pinned.
private func compositeFence(_ id: String) throws -> Wireframe {
  switch id {
  case "ascii-40": try Wireframe.fence("docs/design/kinds/slider.md", "ascii-40")
  case "focused-40": try Wireframe.fence("docs/design/kinds/slider.md", "focused-40")
  case "focused-80": try Wireframe.fence("docs/design/kinds/slider.md", "focused-80")
  case "narrow-20": try Wireframe.fence("docs/design/kinds/slider.md", "narrow-20")
  case "narrow-34": try Wireframe.fence("docs/design/kinds/slider.md", "narrow-34")
  default: try Wireframe.fence("docs/design/kinds/slider.md", "no-colour-40")
  }
}

/// Sliders drawn together as the page's composite wireframes show them. Only one of them
/// can have focus, so another that draws focused is its body alone, which takes the focus
/// its environment names.
@MainActor
private final class Composite: @MainActor Application {
  let id: String

  private var opacity: Slider {
    Slider("Opacity", value: 72, in: 0...100, step: 1).unit("%").ticks(.hidden)
  }
  private var spacing: Slider {
    Slider("Row spacing", value: 1.45, in: 1...2, step: 0.05).ticks(.divisions(4))
  }
  private var latency: Slider {
    Slider("Latency", values: 200...1_200, in: 0...2_000, step: 50).format(.duration)
  }
  private var temperature: some View {
    Slider("Temperature", value: 0.6, in: 0...1, step: 0.1).sliderStyle(.accent)
  }
  /// The accent temperature drawn as focused: a body drawn outside the graph has to be given
  /// its style.
  private var focusedTemperature: some View {
    var environment = EnvironmentValues()
    environment.sliderStyle = .accent
    var slider = Slider("Temperature", value: 0.6, in: 0...1, step: 0.1)
    slider.takeStyle(from: environment)
    return slider.body.environment(\.isFocused, true)
  }
  private var volume: Slider {
    Slider("Volume", value: 40).disabled(reason: "Muted by your admin")
  }

  var body: some View {
    VStack(spacing: .sm) {
      switch id {
      case "half":
        Slider("Level", value: 1, in: 0...2.5, step: 1).sliderStyle(.accent)
      case "opacity":
        opacity
      case "thirds":
        Slider("Level", value: 4, in: 0...9, step: 3)
      case "focused-80", "focused-40":
        opacity.body.environment(\.isFocused, true)
        latency
        focusedTemperature
      case "narrow-34":
        opacity.inert()
        spacing.inert()
        latency.inert()
      case "narrow-20":
        opacity.inert()
        temperature.inert()
      case "ascii-40":
        opacity.inert()
        spacing.inert()
        latency
        volume
      default:
        opacity
        spacing.inert()
        volume
      }
    }
  }

  init(_ id: String) {
    self.id = id
  }

  func apply(_ event: InputEvent) {}
}

/// Which of ``Bound``'s sliders is drawn.
private enum Source {
  case constantNumber
  case constantRange
  case number
  case range
}

/// A program whose one slider is bound to a number or a range of its own, with a track as
/// ``Program``'s, keeping what `keeps` says of each value written.
@MainActor
private final class Bound: @MainActor Application {
  private(set) var asked: [SliderValue] = []
  /// The keys no view took.
  private(set) var applied: [Key] = []
  private(set) var number = 4.0
  private(set) var range: ClosedRange<Double> = 4...6
  private let source: Source
  private let step: Double
  private let keeps: (Double) -> Double?

  var body: some View {
    wired(slider)
  }

  private var slider: Slider {
    switch source {
    case .constantNumber:
      Slider("Level", value: .constant(4), in: 0...16, step: step)
    case .constantRange:
      Slider("Level", values: .constant(4...6), in: 0...16, step: step)
    case .number:
      Slider(
        "Level",
        value: Binding(
          get: { self.number },
          set: { self.number = self.keeps($0) ?? self.number }),
        in: 0...16, step: step)
    case .range:
      Slider(
        "Level", values: Binding(get: { self.range }, set: { self.range = $0 }),
        in: 0...16, step: step)
    }
  }

  init(
    _ source: Source = .number, step: Double = 1,
    keeps: @escaping (Double) -> Double? = \.self
  ) {
    self.source = source
    self.step = step
    self.keeps = keeps
  }

  private func wired(_ slider: Slider) -> Slider {
    slider.onChange { value in
      self.asked.append(value)
    }
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event {
      applied.append(key)
    }
  }
}

@MainActor
struct SliderBindingTests {
  @Test
  func `the keys write the binding by steps, and onChange follows the write`()
    async throws
  {
    let program = Bound(step: 2)
    try await run(program) { host in
      try await host.send(key(.right), queued: [])
      #expect(program.number == 6)
      #expect(host.screenRows[0] == row([6], "6"))
      try await host.send(key(.end), queued: [])
      try await host.send(key(.left), queued: [])

      #expect(program.number == 14)
      #expect(program.asked == [.single(6), .single(16), .single(14)])
    }
  }

  @Test
  func `a drag writes the binding once, on the release`() async throws {
    let program = Bound()
    try await run(program) { host in
      try await host.send(mouse(.press(.left), 14 + 7), queued: [])
      try await host.send(mouse(.drag(.left), 14 + 10), queued: [])
      #expect(program.number == 4)
      #expect(host.screenRows[0] == row([10], "10", glyph: "◉"))
      try await host.send(mouse(.release(.left), 14 + 12), queued: [])

      #expect(program.number == 12)
      #expect(program.asked == [.single(12)])
      #expect(host.screenRows[0] == row([12], "12"))
    }
  }

  @Test
  func `a range slider writes both ends to its binding`() async throws {
    let program = Bound(.range)
    try await run(program) { host in
      try await host.send(key(.right), queued: [])
      try await host.send(key(.character(" ")), queued: [])
      try await host.send(key(.right), queued: [])

      #expect(program.range == 5...7)
      #expect(program.asked == [.range(5...6), .range(5...7)])
    }
  }

  @Test
  func `the slider draws what a binding that clamps keeps`() async throws {
    let program = Bound { min($0, 8) }
    try await run(program) { host in
      try await host.send(key(.end), queued: [])
      #expect(program.number == 8)
      #expect(host.screenRows[0] == row([8], "8"))
      try await host.send(mouse(.press(.left), 14 + 12), queued: [])
      try await host.send(mouse(.release(.left), 14 + 12), queued: [])

      #expect(program.number == 8)
      #expect(host.screenRows[0] == row([8], "8"))
    }
  }

  @Test
  func `a binding that refuses leaves the value, and is asked again`() async throws {
    let program = Bound { _ in nil }
    try await run(program) { host in
      try await host.send(key(.right), queued: [])
      try await host.send(key(.right), queued: [])

      #expect(host.screenRows[0] == row([4], "4"))
      #expect(program.asked == [.single(5), .single(5)])
    }
  }

  @Test(arguments: [Source.constantNumber, .constantRange])
  fileprivate func `a slider over a constant takes no focus, key or press`(
    _ source: Source
  ) async throws {
    let program = Bound(source)
    try await run(program) { host in
      let drawn = host.screenRows[0]
      let codes = [KeyCode.right, .end, .character(" ")]
      for code in codes {
        try await host.send(key(code), queued: [])
      }
      try await host.send(mouse(.press(.left), 14 + 12), queued: [])
      try await host.send(mouse(.release(.left), 14 + 12), queued: [])

      #expect(program.applied.map(\.code) == codes)
      #expect(program.asked.isEmpty)
      #expect(host.screenRows[0] == drawn)
    }
  }
}
