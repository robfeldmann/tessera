@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

/// A page that watches five services: what each is doing, how much it writes, and the
/// followed log of the one that is chosen.
///
/// Under 69 columns the list and the log are two screens: Enter opens the chosen service's
/// log and Escape goes back. Shift-J and Shift-K move the log by a page from anywhere, F
/// follows its end again once it is let go, and Q quits.
///
/// The model holds what the user chose and where the log stands. The log itself is a
/// function of the time the stream has been open, which the views read as they are drawn.
@MainActor
public final class LiveLogApp: @MainActor Application {
  /// How the stream stands.
  enum Connection {
    case live
  }

  /// What a layout of the log reports back.
  struct LogGeometry: Equatable {
    var columns = 0
    var maximumOffset = 0
    var offset = 0
    var rows = 0
  }

  /// The narrowest screen whose two panes keep their least widths.
  static let splitColumns = 69

  private(set) var columns = 80
  private(set) var rows = 24
  let connection = Connection.live
  /// Whether the log follows its end.
  var isFollowing = true
  public private(set) var isFinished = false
  /// Whether the narrow page shows the log in place of the list.
  var isLogOpen = false
  var logGeometry = LogGeometry()
  /// The row asked of the log, which it holds while it does not follow its end.
  var logOffset = Int.max
  var panes = [
    SplitViewPane(
      id: "services", sizing: SplitViewPaneSizing(minimum: 26, ideal: 35)),
    SplitViewPane(id: "log", sizing: SplitViewPaneSizing(minimum: 40, ideal: 82)),
  ]
  private(set) var service = LogStream.Service.apiGateway

  public var body: some View {
    page
  }

  var isCompact: Bool { columns < Self.splitColumns }

  /// Whether the page on screen has the log on it.
  var isLogShown: Bool { !isCompact || isLogOpen }

  public init() {}

  public func apply(_ event: InputEvent) {
    guard case .resize(let size) = event else {
      return
    }
    columns = size.columns
    rows = size.rows
  }

  /// Follows the end of the log, or lets go of it.
  func follow(_ follows: Bool) {
    isFollowing = follows
    // A log that follows never writes its offset back, and one written the offset it holds
    // does not move, so following leaves a row no page will ask for.
    if follows {
      logOffset = .max
    }
  }

  /// Shows `service`'s log from its end.
  func choose(_ service: LogStream.Service) {
    guard service != self.service else {
      return
    }
    self.service = service
    follow(true)
  }

  func open(_ service: LogStream.Service) {
    choose(service)
    follow(true)
    isLogOpen = true
  }

  /// Moves the log `pages` pages of its height less one row, down when positive.
  func page(_ pages: Int) {
    let step = max(logGeometry.rows - 1, 1)
    logOffset = min(max(logGeometry.offset + pages * step, 0), logGeometry.maximumOffset)
  }

  func quit() {
    isFinished = true
  }
}
