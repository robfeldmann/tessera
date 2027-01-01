import SecondDraft
import Tessera
import TesseraHarness

/// The desk of a teacher who marks a class's programs while the lab is still running.
extension SecondDraftApp: @MainActor Demo {
  public static let name = "second-draft"
  public static let summary = "Mark programs while the lab runs"
  public static let views = ["Editor", "Checklist", "MenuBar", "Toasts"]
  public static let sources = ["DemoSupport/SecondDraftDemo.swift", "SecondDraft"]
  public static let minimum = TerminalSize(columns: 40, rows: 20)
  public static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 100, rows: 30)), .custom(minimum),
  ]
  public static let fixtures: [DemoFixture<SecondDraftApp>] = []
}
