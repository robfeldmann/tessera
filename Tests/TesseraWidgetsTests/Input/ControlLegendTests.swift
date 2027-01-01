import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraWidgets
import Testing

/// One control over a legend, in a program with keys of its own.
@MainActor
private final class ControlApp<Control: View>: @MainActor Application {
  private let control: Control

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      control
      KeyLegend()
    }
    .keyBinding("x", label: "export", priority: 520) {}
    .keyBinding("q", label: "quit", priority: 560) {}
  }

  init(_ control: Control) {
    self.control = control
  }

  func apply(_ event: InputEvent) {}
}

/// The legend while `control` has the focus, on a screen of `columns`.
@MainActor
private func legend(of control: some View, columns: Int) async throws -> String {
  var registry = ApplicationRegistry()
  registry.register("control", viewports: [.desktop]) { ControlApp(control) }
  var row = ""
  try await registry.withHeadlessHost(
    "control", at: .custom(TerminalSize(columns: columns, rows: 2))
  ) { host in
    try await host.send(listKey(.tab), queued: [])
    row = host.screen.textRows.last ?? ""
  }
  return row
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `The legend of a focused control` {
  @Test
  func `a toggle's key outlasts the program's in a narrow row`() async throws {
    let toggle = Toggle("Wrap", isOn: false).onChange { _ in }

    let wide = try await legend(of: toggle, columns: 60)
    #expect(wide.contains("space toggle") && wide.contains("x export"), "\(wide)")
    let narrow = try await legend(of: toggle, columns: 26)
    #expect(narrow.contains("space toggle") && !narrow.contains("export"), "\(narrow)")
  }

  @Test
  func `a closed picker with a search says that a letter opens it`() async throws {
    let picker = Picker("Supper", selection: "Mice") {
      for name in ["Mice", "Plums"] {
        Text(name).tag(name)
      }
    }
    .onChange { _ in }

    let plain = try await legend(of: picker, columns: 60)
    #expect(plain.contains("⏎ open ·"), "\(plain)")
    let searchable = try await legend(of: picker.searchable(), columns: 60)
    #expect(searchable.hasPrefix("⏎ open, or type to search"), "\(searchable)")
    // The search takes the letters, so none of the program's is listed.
    #expect(!searchable.contains("quit"), "\(searchable)")
    var wording = Wording()
    wording.legend.openOrSearch = "find"
    let renamed = try await legend(of: picker.searchable().wording(wording), columns: 60)
    #expect(renamed.contains("⏎ find"), "\(renamed)")
  }
}
