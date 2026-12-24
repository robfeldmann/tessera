@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

/// A page that watches five services: what each is doing, how much it writes, and the
/// followed log of the one that is chosen.
///
/// The stream takes a while to open, and the page stands as skeletons until it has. When it
/// could not be opened, or closed after lines had come, R tries again.
///
/// Under 69 columns the list and the log are two screens: Enter opens the chosen service's
/// log and Escape goes back. Shift-J and Shift-K move the log by a page from anywhere, F
/// follows its end again once it is let go, and Q quits.
///
/// The model holds what the user chose, where the log stands, and how the attempt at the
/// stream goes. How the stream stands, and the log itself, are functions of the time since
/// the attempt began, which the views read as they are drawn.
@MainActor
public final class LiveLogApp: @MainActor Application {
  /// How the stream stands.
  enum Connection: Equatable {
    case connecting
    /// It could not be opened.
    case failed
    case live
    /// It closed after lines had come.
    case lost

    /// Whether there are lines to show.
    var hasLog: Bool { self == .live || self == .lost }
    var isOffline: Bool { self == .failed || self == .lost }
  }

  /// How an attempt to open the stream goes.
  public enum Opening: Sendable {
    /// It opens after ``connectingTime``.
    case connects
    /// The stream is found closed, ``openBeforeDrop`` after it opened.
    case drops
    /// It cannot be opened.
    case fails
    /// It neither opens nor fails.
    case stalls
  }

  /// The stream as an attempt at it stands: the time each view draws is counted from the
  /// attempt's start.
  struct Session {
    let connection: Connection
    let start: Duration

    /// The beat at which the log changes while the stream is live, and none otherwise.
    func beat(every interval: Duration) -> TickRequirement {
      guard connection == .live else {
        return .none
      }
      // The beats are counted from the program's first frame, and an attempt need not start
      // on a whole interval from it, as one made by a retry does not.
      let (seconds, attoseconds) = start.components
      let isOnTheBeat =
        attoseconds == 0 && seconds.isMultiple(of: interval.components.seconds)
      return .every(isOnTheBeat ? interval : .seconds(1))
    }

    /// The log at `now`, or nil where there is none.
    func stream(at now: Duration) -> LogStream? {
      switch connection {
      case .connecting, .failed: nil
      case .live: LogStream(openedFor: now - start)
      case .lost: LogStream(openedFor: LiveLogApp.openBeforeDrop)
      }
    }
  }

  /// What a layout of the log reports back.
  struct LogGeometry: Equatable {
    var columns = 0
    var maximumOffset = 0
    var offset = 0
    var rows = 0
  }

  /// How long an attempt takes to open the stream.
  nonisolated static let connectingTime = Duration.milliseconds(2_400)
  /// How long a stream that drops was open.
  nonisolated static let openBeforeDrop = Duration.seconds(252)
  /// The narrowest screen whose two panes keep their least widths.
  static let splitColumns = 69

  /// How long before the page appeared the first attempt began.
  private(set) var age = Duration.zero
  /// The number of the attempt at the stream, which gives the views of it their identity.
  private(set) var attempt = 0
  private(set) var columns = 80
  private(set) var opening = Opening.connects
  private(set) var rows = 24
  /// Whether the log follows its end.
  var isFollowing = true
  public private(set) var isFinished = false
  /// Whether the narrow page shows the log in place of the list.
  var isLogOpen = false
  var logGeometry = LogGeometry()
  /// The row asked of the log, which it holds while it does not follow its end.
  var logOffset = Int.max
  /// The parts of the row that the list and the log have, as the divider was left.
  var paneSizes = [35.0, 82.0]
  private(set) var service = LogStream.Service.apiGateway

  public var body: some View {
    TimelineView(.none) { attempt in
      let start = attempt.appeared - self.age
      let opening = self.opening
      TimelineView(
        opening == .connects ? .at(start + Self.connectingTime) : .none
      ) { context in
        self.page(
          Session(
            connection: opening.connection(after: context.now - start), start: start))
      }
    }
    .id(attempt)
  }

  var isCompact: Bool { columns < Self.splitColumns }

  /// Whether the page on screen has the log on it.
  var isLogShown: Bool { !isCompact || isLogOpen }

  public init() {}

  /// A page whose first attempt at the stream goes as `opening` says, and began `age` before
  /// the page appeared, so that it opens on an attempt that has run that long.
  public init(opening: Opening = .connects, openedFor age: Duration = .zero) {
    self.age = age
    self.opening = opening
  }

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
    // A log with no line has no scroll view to report a geometry, and must not keep the
    // last one's.
    logGeometry = LogGeometry()
    follow(true)
  }

  func open(_ service: LogStream.Service) {
    choose(service)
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

  /// Opens the stream again.
  func retry() {
    opening = .connects
    age = .zero
    attempt += 1
    logGeometry = LogGeometry()
    follow(true)
  }
}

extension LiveLogApp.Opening {
  /// How the stream stands `elapsed` into the attempt.
  func connection(after elapsed: Duration) -> LiveLogApp.Connection {
    switch self {
    case .connects: elapsed < LiveLogApp.connectingTime ? .connecting : .live
    case .drops: .lost
    case .fails: .failed
    case .stalls: .connecting
    }
  }
}
