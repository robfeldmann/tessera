import Tessera

/// What a person wants of the treehouse: the answers to the questions of ``TreehouseDemo``.
struct TreehousePlan {
  enum Way: String, CaseIterable {
    case ladder = "Rope ladder"
    case stairs = "Spiral stairs"
    case lift = "Basket lift"

    var hint: String {
      switch self {
      case .ladder: "Pull it up after you"
      case .stairs: "Kind to old knees"
      case .lift: "Needs a strong owl"
      }
    }

    var step: String {
      switch self {
      case .ladder: "Hang the rope ladder"
      case .stairs: "Wind the spiral stairs"
      case .lift: "Rig the basket lift"
      }
    }
  }

  enum Thing: String, CaseIterable {
    case hammock = "Hammock"
    case telescope = "Telescope"
    case tin = "Biscuit tin"
    case slide = "Slide"
  }

  enum Landing: String, CaseIterable {
    case leaves = "Leaf pile"
    case pond = "Pond"
    case trampoline = "Trampoline"

    var words: String {
      switch self {
      case .leaves: "in the leaf pile"
      case .pond: "in the pond"
      case .trampoline: "on the trampoline"
      }
    }
  }

  var way: Way?
  var things: Set<Thing> = []
  /// Where the slide ends, asked only of those who want one.
  var landing: Landing?
  var ownLanding = ""
  var name = ""

  /// What the treehouse is called, whatever was typed.
  var title: String {
    let typed = name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return typed.isEmpty ? "The treehouse" : typed
  }

  /// The things in the order they are offered.
  private var chosen: [Thing] { Thing.allCases.filter(things.contains) }

  /// The answers as the person would say them.
  var words: String {
    var words = "\((way ?? .ladder).rawValue), please."
    if !chosen.isEmpty {
      let names = chosen.map { $0.rawValue.lowercased() }
      words += " And a \(names.formatted(last: " and a "))."
    }
    if things.contains(.slide) {
      if let landing {
        words += " It ends \(landing.words)."
      } else if ownLanding.contains(where: { !$0.isWhitespace }) {
        words += " It ends here: \(ownLanding)."
      }
    }
    if title != "The treehouse" { words += " Call it \(title)." }
    return words
  }

  var furnishing: String {
    switch chosen.count {
    case 0: "Carry in a chair"
    case 1: "Carry in the \(chosen[0].rawValue.lowercased())"
    default: "Carry in \(chosen.count) things"
    }
  }
}

extension [String] {
  /// The words with commas between them and `last` before the last one.
  fileprivate func formatted(last: String) -> String {
    guard count > 1 else {
      return first ?? ""
    }
    return dropLast().joined(separator: ", a ") + last + self[count - 1]
  }
}

/// The job: what Twig, the robot, has done, what went wrong, and what was said about it. It is
/// a script, so the same answers build the same treehouse at the same pace.
struct TreehouseJob {
  /// The steps in the order they are done.
  enum Step: Int, CaseIterable, Comparable {
    case ask, way, floor, walls, roof, furnish, name, owl

    var phase: Phase {
      switch self {
      case .ask, .way: .ground
      case .floor, .walls, .roof: .house
      case .furnish, .name, .owl: .home
      }
    }

    static func < (one: Self, other: Self) -> Bool { one.rawValue < other.rawValue }
  }

  enum Phase: String, CaseIterable {
    case ground = "On the ground"
    case house = "Up the tree"
    case home = "Moving in"

    var steps: [Step] { Step.allCases.filter { $0.phase == self } }
  }

  enum Speaker: String {
    case twig = "Twig"
    case owl = "Mrs Hoot"
    case you = "You"
  }

  /// One thing that was said.
  struct Line: Identifiable {
    /// The buttons that stand under a line for as long as there is something to decide.
    enum Offer { case again, another }

    let id: Int
    let speaker: Speaker
    let text: String
    let time: String
    var reactions: [MessageReaction] = []
    var offer: Offer?
  }

  /// How many beats a step takes, and the beat at which the roof slips the first time.
  private static let (beats, slip) = (2, 1)

  var plan = TreehousePlan()

  /// The question shown.
  var question = 0

  private(set) var step = Step.ask
  private(set) var skipped: Set<Step> = []
  private(set) var mishap: TreehouseMishap?
  private(set) var lines: [Line] = []

  /// The phases that show their steps. The one being worked on opens as the job gets there, a
  /// person opens and closes any, and one that opens folds the others: the steps never take
  /// more rows than the longest phase needs.
  var open: Set<Phase> = [.ground] {
    didSet {
      let opened = open.subtracting(oldValue)
      if open.count > 1, !opened.isEmpty { open = opened }
    }
  }

  /// The beats spent on the step so far.
  private(set) var beat = 0

  private var hasSlipped = false

  /// The minutes since nine o'clock on the clock of the story.
  private var minutes = 0

  /// The time up to which the script has been played; `nil` while Twig is not working.
  private var played: Duration?

  var isDone: Bool { step == .owl }
  var isWorking: Bool { mishap == nil && step != .ask && !isDone }

  /// How long it goes on by itself: to the slip of the roof, or to the end.
  var remaining: Duration {
    let (last, over) =
      hasSlipped || step > .roof ? (Step.owl, 0) : (Step.roof, Self.slip)
    return .seconds((last.rawValue - step.rawValue) * Self.beats + over - beat)
  }

  /// The picture in words, for a terminal without color.
  var scene: String {
    if mishap != nil {
      return "Twig flat on his back under the tree"
    }
    return switch step {
    case .ask: "An empty tree at dusk, an owl and a robot"
    case .way, .floor: "Twig hammering under the tree"
    case .walls, .roof: "Twig hammering up in the tree"
    case .furnish, .name: "A house in the tree, nearly ready"
    case .owl: "A treehouse with the light on"
    }
  }

  private var next: Step { Step(rawValue: step.rawValue + 1) ?? .owl }

  init() {
    say(
      .twig, "I have a tree, two hundred nails and a free afternoon. What shall I build?",
      reactions: [MessageReaction("Yes!", count: 1)])
    say(
      .owl, "Not in my tree, I hope.",
      reactions: [MessageReaction("Sorry!", count: 1), MessageReaction("Hoo", count: 2)])
  }

  func title(of step: Step) -> String {
    switch step {
    case .ask: "Ask what you would like"
    case .way: plan.way?.step ?? "Make a way up"
    case .floor: "Lay the floor"
    case .walls: "Raise the walls"
    case .roof: "Nail down the roof"
    case .furnish: plan.furnishing
    case .name: "Paint the name"
    case .owl: "Move the owl out"
    }
  }

  func note(of step: Step) -> String? {
    switch step {
    case .ask where self.step == .ask && mishap == nil: "Twig is all ears"
    case .owl where isDone: "She was here first"
    default: nil
    }
  }

  func status(of step: Step) -> WorkStatus {
    if skipped.contains(step) || (isDone && step == .owl) {
      return .cancelled
    }
    if step != self.step {
      return step < self.step ? .done : .pending
    }
    return mishap != nil ? .failed : step == .ask ? .ask : .running
  }

  /// Whether `line` is what the person just said, and Twig has not read it yet.
  func isUnread(_ line: Line) -> Bool {
    line.speaker == .you && step == .way && beat == 0 && mishap == nil
  }

  /// Plays the script up to the last whole second before `now`.
  mutating func play(to now: Duration) {
    let now = Duration.seconds(now.components.seconds)
    guard isWorking, var time = played else {
      played = isWorking ? now : nil
      return
    }
    while time < now, isWorking {
      time += .seconds(1)
      beat += 1
      minutes += 7
      if step == .roof, !hasSlipped, beat == Self.slip {
        hasSlipped = true
        fail()
      } else if beat == Self.beats {
        finish()
      }
    }
    played = isWorking ? time : nil
  }

  /// Takes the answers, and Twig starts.
  mutating func start() {
    minutes += 5
    say(.you, plan.words)
    go(to: .way)
  }

  /// Stops the step being worked on with what goes wrong in it.
  mutating func fail() {
    let mishap = TreehouseMishap.of(step)
    self.mishap = mishap
    played = nil
    say(.twig, mishap.excuse, offer: .again)
  }

  mutating func tryAgain() {
    guard let mishap else {
      return
    }
    settle()
    say(.you, mishap.advice)
    beat = 0
  }

  mutating func skip() {
    settle()
    say(.you, step == .roof ? "Leave it. Stars are a fine roof." : "Leave it, Twig.")
    skipped.insert(step)
    go(to: next)
  }

  /// Says that a person thinks `reactions` of `line`.
  mutating func react(to line: Int, _ reactions: [MessageReaction]) {
    lines[line].reactions = reactions
  }

  private mutating func settle() {
    mishap = nil
    lines[lines.count - 1].offer = nil
  }

  private mutating func finish() {
    switch step {
    case .way: say(.twig, "That holds. I tested it with me.")
    case .floor:
      say(
        .owl, "Will the hammering go on for long?",
        reactions: [
          MessageReaction("Sorry!", count: 1), MessageReaction("Nearly done"),
        ])
    case .walls:
      say(
        .twig, "Walls are up. Now the roof. Watch this!",
        reactions: [MessageReaction("Careful", count: 1)])
    case .furnish:
      say(
        .owl,
        plan.things.contains(.tin)
          ? "I shall look after the biscuits." : "It is rather cosy, I admit.",
        reactions: [MessageReaction("Welcome", count: 1)])
    default: break
    }
    go(to: next)
    if isDone {
      say(
        .twig, "\(plan.title) is ready. Come on up!",
        reactions: [MessageReaction("Hooray", count: 2)], offer: .another)
    }
  }

  private mutating func go(to next: Step) {
    if next.phase != step.phase { open = [next.phase] }
    (step, beat) = (next, 0)
  }

  private mutating func say(
    _ speaker: Speaker, _ text: String, reactions: [MessageReaction] = [],
    offer: Line.Offer? = nil
  ) {
    let (hour, minute) = (9 + minutes / 60, minutes % 60)
    lines.append(
      Line(
        id: lines.count, speaker: speaker, text: text,
        time: "\(hour):\(minute < 10 ? "0" : "")\(minute)", reactions: reactions,
        offer: offer))
  }
}

/// Something that goes wrong: the error, the calls that led there, and what is said about it.
struct TreehouseMishap {
  private static let slip = Self(
    error: StackError(type: "HandsError", message: "Both hands are already busy"),
    frames: [
      call(
        "Roof.nailDown()", "Roof.swift", 12,
        [
          "roof.hold(with: bothHands)",
          "owl.wave(with: bothHands)",
          "hammer.hit(nail)",
        ])
    ] + calls("House.build()", "try roof.nailDown()"),
    excuse: "I let go of the roof to wave at the owl. It is in the next garden now.",
    advice: "Fetch it back. Wave later.")

  private static let thumb = Self(
    error: StackError(type: "ThumbError", message: "That was not a nail"),
    frames: [
      call(
        "Hammer.hit(_:)", "Hammer.swift", 32,
        [
          "guard let nail = eyes.find(.nail)",
          "else { return hit(thumb) }",
          "swing(at: nail)",
        ])
    ] + calls("House.build()", "try hammer.hit(nail)"),
    excuse: "Ow. I hit the one nail that was my thumb.",
    advice: "Shake it off, Twig.")

  private static let nap = Self(
    error: StackError(type: "BatteryError", message: "Fell asleep on the job"),
    frames: [
      call(
        "Twig.listen()", "Twig.swift", 41,
        [
          "while answers.isEmpty {",
          "  eyelids.close()",
          "}",
        ])
    ] + calls("House.plan()", "answers = try twig.listen()"),
    excuse: "Sorry, I nodded off. What was the question?",
    advice: "Wake up, Twig!")

  let error: StackError
  let frames: [StackFrame]

  /// What Twig says.
  let excuse: String

  /// What the person answers when it is to be tried again.
  let advice: String

  static func of(_ step: TreehouseJob.Step) -> Self {
    switch step {
    case .ask: nap
    case .roof: slip
    default: thumb
    }
  }

  /// The calls every mishap has under it, with `line` in the function `name`.
  private static func calls(_ name: String, _ line: String) -> [StackFrame] {
    [
      call(
        name, "House.swift", 27, ["toolbox.open()", line, "toolbox.close()"]),
      StackFrame(function: "Shift.run()", file: "robotkit/Shift.swift", line: 88)
        .library(),
      StackFrame(function: "Battery.drain()", file: "robotkit/Battery.swift", line: 9)
        .library(),
      call(
        "Twig.main()", "Twig.swift", 7,
        ["while let job = jobs.next() {", "  try shift.run(job)", "}"]),
    ]
  }

  /// A call of Twig's own program at `line`, the middle one of `source`.
  private static func call(
    _ name: String, _ file: String, _ line: Int, _ source: [String]
  ) -> StackFrame {
    StackFrame(function: name, file: file, line: line)
      .source(StackSource(source, firstLine: line - 1, failedLine: line))
  }
}

/// Colors the few lines of Swift that Twig runs on.
struct TwigHighlighter: SyntaxHighlighter {
  private static let keywords: Set<String> = [
    "else", "guard", "let", "return", "try", "while",
  ]

  func tokens(for source: String, language: String) -> [SyntaxToken] {
    var tokens: [SyntaxToken] = []
    func offset(_ index: String.Index) -> Int {
      source.utf8.distance(from: source.startIndex, to: index)
    }
    var index = source.startIndex
    while index < source.endIndex {
      let start = index
      let isWord = source[start].isLetter
      index =
        isWord
        ? source[start...].firstIndex { !$0.isLetter } ?? source.endIndex
        : source.index(after: start)
      guard !source[start].isWhitespace else { continue }
      let isCall = index < source.endIndex && source[index] == "("
      let role: SyntaxRole =
        !isWord
        ? .punctuation
        : Self.keywords.contains(String(source[start..<index]))
          ? .keyword : isCall ? .function : .plain
      tokens.append(
        SyntaxToken(
          range: offset(start)..<offset(index), role: role))
    }
    return tokens
  }
}
