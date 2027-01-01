import Tessera
import TesseraHarness
import Testing

/// The views of the KeyLegend page's Tab sample.
private final class Supper: Application {
  private var isOwlFed = false
  private var food = "Mice"

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Toggle(
        "Owl fed", isOn: Binding(get: { self.isOwlFed }, set: { self.isOwlFed = $0 })
      )
      .tabStopName("owl")
      Picker("Supper", selection: Binding(get: { self.food }, set: { self.food = $0 })) {
        for name in ["Mice", "Plums"] {
          Text(name).tag(name)
        }
      }
      .tabStopName("supper")
      Spacer()
      KeyLegend()
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class Legends {
  var rows: [String] = []
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TabStopNameTests {
  @Test
  func `the legend names the next stop, and none while a picker is open`() async throws {
    var registry = ApplicationRegistry()
    registry.register("supper", viewports: [.desktop]) { Supper() }
    let legends = Legends()

    try await registry.withHeadlessHost(
      "supper", at: .custom(TerminalSize(columns: 40, rows: 8))
    ) { host in
      legends.rows.append(host.screenRows[7])
      // To the picker, which Enter opens and Escape closes, and on to the toggle again.
      for code in [KeyCode.tab, .enter, .escape, .tab] {
        try await host.send(.key(Key(code: code)), queued: [])
        legends.rows.append(host.screenRows[7])
      }
    }

    let rows = legends.rows
    #expect(rows[0].contains("⇥ supper"))
    #expect(rows[1].contains("⇥ owl"))
    #expect(!rows[2].contains("⇥"))
    #expect(rows[3].contains("⇥ owl"))
    #expect(rows[4].contains("⇥ supper"))
  }
}
