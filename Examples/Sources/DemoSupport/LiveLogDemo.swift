import LiveLog
import Tessera
import TesseraHarness

/// A page that watches five services, with the followed log of the one that is chosen.
extension LiveLogApp: @MainActor Demo {
  public static let name = "live-log"
  public static let minimum = TerminalSize(columns: 40, rows: 12)
  public static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 20)),
  ]
  public static let fixtures: [DemoFixture<LiveLogApp>] = [
    DemoFixture("live-log/error") { LiveLogApp(opening: .fails) },
    DemoFixture("live-log/loading") { LiveLogApp(opening: .stalls) },
    DemoFixture("live-log/lost") { LiveLogApp(opening: .drops) },
  ]
}
