// swiftlint:disable sorted_enum_cases

/// The mark of a person in the pile and in the header.
enum Status: Equatable, Sendable {
  case stopped
  case ran
  case askedAgain
  case secondTryToCome
  case toRun
  case notAllSent
  case returned(Grade)

  /// `nil` for a person returned, who has a grade in its place.
  var symbol: String? {
    switch self {
    case .stopped: "✘"
    case .ran: "✔"
    case .askedAgain, .secondTryToCome, .toRun: "◷"
    case .notAllSent: "⚠"
    case .returned: nil
    }
  }

  var words: String {
    switch self {
    case .stopped: "stopped"
    case .ran: "ran"
    case .askedAgain: "asked again"
    case .secondTryToCome: "second try to come"
    case .toRun: "to run"
    case .notAllSent: "not all sent"
    case .returned(let grade): "returned · \(grade.words)"
    }
  }
}

/// What Run has under its parts.
enum Strip: Equatable, Sendable {
  /// The sentence from the brief and the button that asks for a second try.
  case brief
  /// The teacher's message, and ``Content/reading``.
  case reading
  /// The answer; no file yet.
  case answered
  /// The answer and the file, with `step` of its bar's 20 steps.
  case uploading(step: Int)
  /// The file is here, with the button that runs it.
  case here
  /// The second run is printing: the answer and the file, without the button.
  case running
  /// A line about a run that reached its end, and the button Mark and return.
  case ended(String)
  /// Dev, who was asked before the demo starts, and the button Mark and return.
  case asked(String)
}

/// How far a file has got.
enum FileState: Equatable, Sendable {
  case waiting
  /// `step` of the bar's 20 steps.
  case uploading(step: Int)
  /// The connection was lost, at `step` of 20.
  case failed(step: Int)
  case sent
  /// Left out with `×`.
  case removed
}

/// A file on its way.
struct Outgoing: Equatable, Sendable {
  var file: SentFile
  var name: String
  var state: FileState
}

/// The newest run that has lines to show.
struct Printed: Equatable, Sendable {
  var run: Int
  var time: Duration
  var lines: ArraySlice<String>
  /// Whether more lines are to come.
  var isRunning: Bool
}

/// A toast.
struct Notice: Equatable, Sendable {
  enum Event: Equatable, Sendable {
    case secondTryIsHere
    case sent(without: String?)
    case notAllSent
  }

  var event: Event
  var student: Student
  var since: Duration

  var text: String {
    switch event {
    case .secondTryIsHere: "\(student.firstName)'s second try is here"
    case .sent(nil): "Sent to \(student.firstName)"
    case .sent(let name?): "Sent to \(student.firstName), without \(name)"
    case .notAllSent: "Not everything reached \(student.firstName)"
    }
  }

  var isFailure: Bool { event == .notAllSent }

  /// How long a toast of this tone stays.
  var duration: Duration { .milliseconds(isFailure ? 5_200 : 2_200) }
}

struct ChecklistStep: Equatable, Sendable {
  enum State: Equatable, Sendable {
    case todo
    case active
    case done
    case blocked
  }

  var title: String
  var state: State
  var detail: String?

  init(_ title: String, _ state: State, detail: String? = nil) {
    self.title = title
    self.state = state
    self.detail = detail
  }
}

struct DeskPhase: Equatable, Sendable {
  var title: String
  var steps: [ChecklistStep]

  var done: Int { steps.count { $0.state == .done } }
}
// swiftlint:enable sorted_enum_cases
