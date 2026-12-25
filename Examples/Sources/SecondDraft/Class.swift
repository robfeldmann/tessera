// swiftlint:disable sorted_enum_cases

/// A member of the class who has handed in. The order is the pile's: the five to mark,
/// then those returned before the demo starts.
public enum Student: CaseIterable, Hashable, Sendable {
  case noor
  case caleb
  case ilse
  case dev
  case tove
  case amara
  case jonas
  case priya
  case bram

  /// The pupils whose work has not come in.
  public static let notInYet = ["Lucia Fenn", "Marek Dunmore", "Sana Oyelaran"]

  public var name: String {
    switch self {
    case .noor: "Noor Lindqvist"
    case .caleb: "Caleb Osei"
    case .ilse: "Ilse Marchetti"
    case .dev: "Dev Aranda"
    case .tove: "Tove Brandt"
    case .amara: "Amara Whitlock"
    case .jonas: "Jonas Pell"
    case .priya: "Priya Sandoval"
    case .bram: "Bram Kessel"
    }
  }

  public var firstName: String { String(name.prefix { $0 != " " }) }

  /// When the first run was, on the app's time line, where zero is 15:19.
  public var firstRunTime: Duration {
    switch self {
    case .noor: LabClock.time(15, 6)
    case .caleb: LabClock.time(15, 8)
    case .ilse: LabClock.time(15, 9)
    case .dev: LabClock.time(15, 11)
    case .tove: LabClock.time(15, 14)
    case .jonas: LabClock.time(15, 1)
    case .amara: LabClock.time(15, 2)
    case .priya: LabClock.time(15, 3)
    case .bram: LabClock.time(15, 5)
    }
  }

  /// Whether the first run stopped before its end. Those returned before the demo starts
  /// have a report and no run.
  public var firstRunStopped: Bool { self == .noor || self == .dev }

  /// The mark of a student returned before the demo starts, and `nil` for the five.
  public var earlierGrade: Grade? {
    switch self {
    case .noor, .caleb, .ilse, .dev, .tove: nil
    case .amara, .priya: .merit
    case .jonas: .pass
    case .bram: .notYet
    }
  }

  /// The report, in Markdown.
  public var report: String {
    switch self {
    case .noor:
      """
      # Harbour Lights

      ![The lighthouse at Gull Quay, its lamp lit](harbour.png)

      Gull Quay at high tide, drawn by my program.

      ## What it does

      It reads the list of harbours and paints each one at night: sky, lamp, then water. \
      My program works for every harbour in the file. The tide sets how high the water is.

      ## What was hard

      Making the light fade. I draw it in **five steps**, and each step is a bit darker. \
      The code is in `draw.py`.
      """
    default:
      "# Harbour Lights\n\n" + paragraph
    }
  }

  /// The one paragraph of every report but Noor's.
  private var paragraph: String {
    switch self {
    case .noor:
      ""
    case .caleb:
      """
      I began with the water, because it is the same everywhere, and put the lamp on \
      last.
      """
    case .ilse:
      "The rain in Fennick took me longer than the four other harbours together."
    case .dev:
      "It stops at the dark harbour. I know why now and I am fixing it."
    case .tove:
      "When there is no lamp I leave the tower dark, so you see the stars better."
    case .amara:
      """
      My water moves up one row for every half metre of tide. I checked it with a ruler \
      on the screen. The lamp was easy, the clouds were not.
      """
    case .jonas:
      """
      All five are there. My moon is square, because I counted the pixels wrong. Now I \
      like it that way.
      """
    case .priya:
      """
      I made the clouds first and the sky behind them last. That was the wrong way \
      round, so I turned it. Now the clouds stay in front.
      """
    case .bram:
      """
      My program draws three harbours and stops. I ran out of time to find out why. The \
      rain in Fennick is the best of the three.
      """
    }
  }

  /// The notes that are on the report when the demo starts.
  var earlierNotes: [Note] {
    guard self == .ilse else {
      return []
    }
    return [
      Note(id: 1, quote: "The rain", text: "I like how it slants."),
      Note(id: 2, quote: "longer", text: "How long, about?"),
      Note(id: 3, quote: "four other harbours", text: "Which one was quickest?"),
    ]
  }
}

/// The mark a piece of work goes back with.
public enum Grade: CaseIterable, Equatable, Sendable {
  case merit
  case pass
  case notYet

  public var words: String {
    switch self {
    case .merit: "Merit"
    case .pass: "Pass"
    case .notYet: "Not yet"
    }
  }
}

/// A note beside the words of a report.
public struct Note: Equatable, Identifiable, Sendable {
  public let id: Int
  /// The words the note is about.
  public var quote: String
  public var text: String
  /// Where the quote starts in the report, in UTF-16 units. `nil` is the first place with
  /// these words.
  public var offset: Int?

  public init(id: Int, quote: String, text: String, offset: Int? = nil) {
    self.id = id
    self.quote = quote
    self.text = text
    self.offset = offset
  }
}

/// A message between the teacher and a student.
public struct Message: Equatable, Sendable {
  public enum Sender: Equatable, Sendable {
    case student
    case teacher
  }

  public var sender: Sender
  /// On the app's time line, where zero is 15:19.
  public var time: Duration
  public var text: String

  public init(sender: Sender, time: Duration, text: String) {
    self.sender = sender
    self.time = time
    self.text = text
  }
}

/// The times of day. The app's time line starts at 15:19:00, and the lab ends at 16:00.
public enum LabClock {
  private static let start = 15 * 60 + 19
  private static let end = 16 * 60

  /// The time of day on the app's time line. It is negative before the app starts.
  static func time(_ hour: Int, _ minute: Int) -> Duration {
    .seconds((hour * 60 + minute - start) * 60)
  }

  /// The time of day at `time`, such as `15:21`.
  public static func string(_ time: Duration) -> String {
    let minute = start + Int(time.components.seconds) / 60
    let minutes = minute % 60
    return "\(minute / 60):\(minutes < 10 ? "0" : "")\(minutes)"
  }

  /// The minutes until the lab ends, by the minute of the clock, and `nil` once it has.
  public static func minutesLeft(at now: Duration) -> Int? {
    let left = end - start - Int(now.components.seconds) / 60
    return left > 0 ? left : nil
  }
}
// swiftlint:enable sorted_enum_cases
