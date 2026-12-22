import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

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
  /// Whether the program answers a change by holding the value asked for.
  let takes: Bool

  var body: some View {
    switch value {
    case .single(let number):
      wired(Slider("Level", value: number, in: 0...16, step: 1))
    case .range(let range):
      wired(Slider("Level", values: range, in: 0...16, step: 1))
    }
  }

  init(_ value: SliderValue = .single(4), takes: Bool = true) {
    self.value = value
    self.takes = takes
  }

  private func wired(_ slider: Slider) -> Slider {
    slider.onChange { value in
      self.asked.append(value)
      if self.takes {
        self.value = value
      }
    }
  }

  /// An x, which no slider takes, sets the value from the program's side.
  func apply(_ event: InputEvent) {
    guard case .key(let key) = event else {
      return
    }
    applied.append(key)
    if key.code == .character("x") {
      value = .single(9)
    }
  }
}

/// Two sliders, the first disabled where asked, each telling what it asks for.
@MainActor
private final class Pair: @MainActor Application {
  private(set) var asked: [String] = []
  let isFirstDisabled: Bool

  var body: some View {
    Col {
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
  _ app: App, columns: Int = 40, rows: Int = 2,
  _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("slider", viewports: [.desktop]) { app }
  try await registry.withHeadlessHost(
    "slider", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: probe,
    body)
}

private func key(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

private func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int = 0) -> InputEvent {
  .mouse(
    MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// The one row of the program's slider, with `thumbs` on their cells of a 17-cell track.
private func row(_ thumbs: [Int], _ value: String, glyph: String = "●") -> String {
  var track = ""
  for cell in 0..<17 {
    let isFill =
      thumbs.count == 1 ? cell < thumbs[0] : cell > thumbs[0] && cell < thumbs[1]
    track += thumbs.contains(cell) ? glyph : isFill ? "━" : "─"
  }
  return "Level         \(track)  " + String(repeating: " ", count: 7 - value.count)
    + value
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
  func `Up and Down and Space on one value reach the program`() async throws {
    let program = Program()
    try await run(program) { host in
      for code in [KeyCode.up, .down, .character(" ")] {
        try await host.send(key(code), queued: [])
      }

      #expect(program.applied.map(\.code) == [.up, .down, .character(" ")])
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
      #expect(host.screenRows[0].hasSuffix("  " + String(repeating: " ", count: 6) + "6"))
      try await host.send(mouse(.drag(.left), 14 + 20), queued: [])
      #expect(
        host.screenRows[0].hasSuffix("  " + String(repeating: " ", count: 5) + "10"))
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
          == row([4], "4").replacingOccurrences(of: "Level", with: "First"))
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
  private var temperature: Slider {
    Slider("Temperature", value: 0.6, in: 0...1, step: 0.1).variant(.accent)
  }
  private var volume: Slider {
    Slider("Volume", value: 40).disabled(reason: "Muted by your admin")
  }

  var body: some View {
    Col(spacing: .sm) {
      switch id {
      case "focused-80", "focused-40":
        opacity.body.environment(\.isFocused, true)
        latency
        temperature.body.environment(\.isFocused, true)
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
