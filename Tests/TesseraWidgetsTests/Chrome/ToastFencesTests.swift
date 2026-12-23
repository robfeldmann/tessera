@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// Whether the sync has failed, which `f` says it has.
private final class Sync {
  var failed = false
}

/// `Saved`, and the failure of a sync as soon as there is one.
private struct SavedThenFailed: View {
  let sync: Sync

  var body: some View {
    Toast("Saved")
    if sync.failed {
      syncStalled("disk full")
    }
  }
}

private func syncStalled(_ detail: String) -> some View {
  Toast("Sync stalled", sub: detail).tone(.error)
}

private func fullDisk() -> some View {
  syncStalled("disk full: /Users/dev/acme")
}

private func regionChanged(_ label: String = "Undo") -> some View {
  Toast("Region changed").onAction("undo", label: label) {}.shortcutHint(
    "ctrl", "shift", "z")
}

/// ``pinWireframe(_:profile:keys:_:)`` of `toast` in the settings form, whose buttons are
/// in the dock unless `docksButtons` is false.
@MainActor
private func showing<Shown: View>(
  _ fence: Wireframe, rows: Int = 15, docksButtons: Bool = true, focused: String? = nil,
  profile: TerminalProfile = probeTerminal, _ toast: Shown
) async throws {
  try await pinWireframe(
    fence, profile: profile,
    SettingsForm(
      rows: rows, isDocked: false, docksButtons: docksButtons, focused: focused,
      saveKeys: ["ctrl", "s"], layer: toast))
}

/// The wireframes of the page of `Toast`: each state is its notice over the settings form
/// the page draws.
@MainActor
@Suite
struct `Toast in the wireframes of its page` {
  @Test
  func `a success`() async throws {
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "default-80"), Toast("Saved"))
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "default-40"), Toast("Saved"))
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "default-34"), Toast("Saved"))
  }

  @Test
  func `an error with a detail`() async throws {
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "error-80"), fullDisk())
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "error-40"), fullDisk())
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "error-34"),
      syncStalled("disk full: /Users/dev/acme/builds"))
  }

  @Test
  func `the other tones`() async throws {
    let info = Toast("Build passed").tone(.info)
    try await showing(Wireframe.fence("docs/design/kinds/toast.md", "info-80"), info)
    try await showing(Wireframe.fence("docs/design/kinds/toast.md", "info-40"), info)
    let accent = Toast("Link copied").tone(.accent)
    try await showing(Wireframe.fence("docs/design/kinds/toast.md", "accent-80"), accent)
    try await showing(Wireframe.fence("docs/design/kinds/toast.md", "accent-40"), accent)
    let warning = Toast("Sync queued", sub: "acme-api").tone(.warning)
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "warning-80"), warning)
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "warning-40"), warning)
  }

  @Test
  func `an action`() async throws {
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "action-80"), regionChanged())
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "action-40"), regionChanged())
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "action-long-40"),
      regionChanged("Restore previous region"))
  }

  @Test
  func `a newer toast in the place of the one that showed`() async throws {
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "several-first-80"),
      SavedThenFailed(sync: Sync()))
    for fence in [
      try Wireframe.fence("docs/design/kinds/toast.md", "several-second-80"),
      try Wireframe.fence("docs/design/kinds/toast.md", "several-second-40"),
    ] {
      let sync = Sync()
      try await pinWireframe(
        fence, keys: [Key(code: .character("f"))],
        SettingsForm(
          rows: 15, isDocked: false, docksButtons: true, saveKeys: ["ctrl", "s"],
          layer: SavedThenFailed(sync: sync)
        )
        .keyBinding("f", label: "fail") { sync.failed = true })
    }
  }

  @Test
  func `over buttons that are in the page`() async throws {
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "over-80"),
      rows: 11, docksButtons: false, Toast("Settings saved"))
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "over-40"),
      rows: 11, docksButtons: false, Toast("Settings saved"))
  }

  @Test
  func `at the top, away from the field with focus`() async throws {
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "top-80"),
      rows: 11, focused: "Timeout", Toast("Saved"))
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "top-40"),
      rows: 11, focused: "Timeout", Toast("Saved"))
  }

  @Test
  func `in ASCII and without colour`() async throws {
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "ascii-80"),
      profile: asciiTerminal, fullDisk())
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "ascii-40"),
      profile: asciiTerminal, fullDisk())
    try await showing(
      Wireframe.fence("docs/design/kinds/toast.md", "mono-80"),
      profile: noColourTerminal, fullDisk())
  }
}
