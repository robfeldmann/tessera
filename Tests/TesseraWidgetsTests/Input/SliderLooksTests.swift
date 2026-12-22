import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// Draws `make` with `looks` at `columns`, after `inputs`, as the rows of the screen.
@MainActor
private func screen<Content: View>(
  _ looks: KindLooks, columns: Int = 40, inputs: [InputEvent] = [],
  @ViewBuilder _ make: @escaping @MainActor () -> Content
) async throws -> String {
  let program = Program {
    VStack(alignment: .leading, spacing: 0) { make() }.environment(\.kindLooks, looks)
  }
  var registry = ApplicationRegistry()
  registry.register("looks", viewports: [.desktop]) { program }
  var text = ""
  try await registry.withHeadlessHost(
    "looks", at: .custom(TerminalSize(columns: columns, rows: 6))
  ) { host in
    for input in inputs {
      try await host.send(input, queued: [])
    }
    text = host.screen.textRows.joined(separator: "\n")
  }
  while text.hasSuffix("\n") {
    text.removeLast()
  }
  return text
}

@MainActor
private final class Program<Content: View>: @MainActor Application {
  let content: @MainActor () -> Content

  var body: some View {
    content()
  }

  init(content: @escaping @MainActor () -> Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

private func changed(_ set: (inout KindLooks) -> Void) -> KindLooks {
  var looks = KindLooks()
  set(&looks)
  return looks
}

private func click(_ column: Int, _ row: Int) -> [InputEvent] {
  [.press(.left), .release(.left)].map {
    .mouse(MouseEvent(kind: $0, position: TerminalPosition(column: column, row: row)))
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SliderLooksTests {
  private let bar = changed { $0.sliderTrack = .bar }
  private let arrows = changed { $0.sliderArrows = .shown }
  private let under = changed { $0.sliderTicks = .under }

  @Test
  func `a bar of blocks shows its thumb only with focus`() async throws {
    let drawn = try await screen(bar) {
      Slider("Opacity", value: 72).unit("%")
      Slider("Volume", value: 40)
    }

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      Opacity       ████████████●░░░░      72%
      Volume        ██████░░░░░░░░░░░       40
      """
    }
  }

  @Test
  func `arrows stand at both ends of the track`() async throws {
    let drawn = try await screen(arrows) {
      Slider("Opacity", value: 72).unit("%")
    }

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      Opacity                              72%
       ◂  ━━━━━━━━━━━━━━━━━━━━━━●─────────  ▸
      """
    }
  }

  @Test
  func `ticks under the track leave it clean`() async throws {
    let drawn = try await screen(under) {
      Slider("Row spacing", value: 1.45, in: 1...2, step: 0.05).ticks(.divisions(4))
    }

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      Row spacing   ━━━━━━━●─────────     1.45
                    ╵   ╵   ╵   ╵   ╵
      """
    }
  }

  @Test
  func `an arrow button steps the value by one`() async throws {
    var asked: [SliderValue] = []
    let drawn = try await screen(arrows, inputs: click(1, 1) + click(38, 1)) {
      Slider("Opacity", value: 72).onChange { asked.append($0) }
    }

    #expect(drawn.contains("◂"))
    #expect(asked == [.single(71), .single(73)])
  }

  @Test
  func `the rows of an accent slider other than its track take no value`() async throws {
    var asked: [SliderValue] = []
    // At 40 columns the accent look is the label's row, the track, the ticks, and the ends.
    let clicks = click(20, 0) + click(20, 2) + click(20, 3)
    _ = try await screen(under, inputs: clicks) {
      Slider("Temperature", value: 0.6, in: 0...1, step: 0.1)
        .variant(.accent)
        .onChange { asked.append($0) }
    }

    #expect(asked.isEmpty)
  }

  @Test
  func `the looks draw alike where there is no track to draw on`() async throws {
    var drawings: Set<String> = []
    for looks in [KindLooks(), bar, arrows, under] {
      drawings.insert(
        try await screen(looks, columns: 9) {
          Slider("Level", value: 4, in: 0...16, step: 1).ticks(.everyStep)
        })
    }

    #expect(drawings.count == 1)
  }

  @Test
  func `ticks under the track change nothing on a slider without ticks`() async throws {
    let drawn = try await screen(under) { Slider("Volume", value: 40) }
    let asDrawn = try await screen(KindLooks()) { Slider("Volume", value: 40) }

    #expect(drawn == asDrawn)
  }
}
