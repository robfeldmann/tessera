import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
@_spi(Kinds) import TesseraWidgets

// The program the pause tests run under a shell, since a test's own process cannot be a
// shell's job. `launch keys` is what they play.

/// A field that holds `abc`, which Ctrl-Shift-Z puts back, with the size and the keys that
/// reached the program above it.
@MainActor
private final class KeysApp: @MainActor Application {
  private var enters = 0
  private var size = TerminalSize(columns: 0, rows: 0)
  private var text = "abc"

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      TesseraCore.Text("size: \(size.columns)x\(size.rows)")
      TesseraCore.Text("enters: \(enters)")
      TesseraCore.Text("text: \(text)")
      Input(Binding(get: { self.text }, set: { self.text = $0 }))
    }
    .keyBinding("ctrl", "shift", "z", label: "undo") { self.text = "abc" }
  }

  func apply(_ event: InputEvent) {
    switch event {
    case .key(let key) where key.code == .enter && key.kind != .release:
      enters += 1
    case .resize(let size):
      self.size = size
    default:
      break
    }
  }
}

var registry = ApplicationRegistry()
registry.register("keys", viewports: [.desktop]) { KeysApp() }
await HarnessCLI.main(registry: registry)
