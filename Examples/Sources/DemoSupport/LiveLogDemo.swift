import LiveLog
import Tessera
import TesseraHarness

/// A page that watches five services, with the followed log of the one that is chosen.
extension LiveLogApp: @MainActor Demo {
  public static let name = "live-log"
  public static let summary = "Five services and one followed log"
  public static let views = ["SplitView", "List", "Chart", "ProgressView"]
  public static let sources = ["DemoSupport/LiveLogDemo.swift", "LiveLog"]
  public static let minimum = TerminalSize(columns: 40, rows: 13)
  public static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 20)),
  ]
  public static let fixtures: [DemoFixture<LiveLogApp>] = [
    DemoFixture("live-log/error") { LiveLogApp(opening: .fails) },
    // As many lines as the log keeps.
    DemoFixture("live-log/full") { LiveLogApp(openedFor: .seconds(1_000)) },
    DemoFixture("live-log/loading") { LiveLogApp(opening: .stalls) },
    DemoFixture("live-log/lost") {
      LiveLogApp(opening: .drops, openedFor: .milliseconds(12_300))
    },
    // A whole ten seconds, so the chart keeps the beat it has on a page that opened its own.
    DemoFixture("live-log/running") { LiveLogApp(openedFor: .seconds(250)) },
  ]
}
