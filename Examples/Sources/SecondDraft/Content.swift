/// One question about a piece of work.
struct MarkQuestion: Equatable, Sendable {
  var prompt: String
  var choices: [String]
  /// Whether more than one choice can be ticked.
  var allowsMany: Bool
}

/// The trace of the run that stopped.
struct Trace: Equatable, Sendable {
  struct Frame: Equatable, Sendable {
    var function: String
    var file: String
    var line: Int
    /// The number of the first line of `source`.
    var firstSourceLine: Int
    /// The lines around the frame's, empty where the trace shows none.
    var source: [String]
  }

  var type: String
  var message: String
  /// The newest first.
  var frames: [Frame]
}

/// The texts and files of the demo, word for word.
enum Content {
  /// The brief's title.
  static let briefTitle = "Harbour Lights"

  /// The brief under its title, in Markdown.
  static let brief = """
    Read the harbours in `harbours.json` and draw each one at night: its sky, its lamp, \
    and its water. The higher the tide, the more rows of water. `picture.py` has the \
    brushes.

    One harbour has no lamp. Your program should still draw it.

    Hand in your program, one picture, and one page that says what the program does and \
    what was hard.
    """

  /// Under the run that stopped, until a second try is asked for.
  static let briefSentence =
    "From the brief: One harbour has no lamp. Your program should still draw it."

  /// Beside the picture of the run that stopped.
  static let whyItEndsThere = "no lamp and no water: it stopped here"

  /// Under a first run that reached its end.
  static let firstRunEnded = "Every harbour is drawn."

  /// Under Noor's second run.
  static let secondRunEnded =
    "Every harbour is drawn, and the lamps fade in eight steps."

  /// Beside the spinner while the request is unanswered.
  static let reading = "Noor is reading it"

  /// The strip of Dev, who was asked before the demo starts.
  static let devWasAsked = "Dev was asked for a second try at 15:16."

  // MARK: - Messages

  /// What Noor wrote before the demo starts, at 15:12.
  static let question = "Is the dark one a trick?"

  /// The drafted request for a second try.
  static let request = """
    Look at Skerry Point in harbours.json. What is its lamp? Have another go, there is \
    time.
    """

  /// Noor's answer to the request.
  static let reply = "It says null! So there is no colour to ask for. One moment."

  // MARK: - Mark and return

  /// The letter's draft once Noor's second run is over.
  static let letter = """
    Dear Noor,

    Your second try draws all five harbours. I like Skerry Point best: dark, with the \
    moon over the water.

    Your report says that the program works for every harbour. In the first try that was \
    not true. Run it on the whole file before you write such a sentence.

    For next time: what should it draw when the tide is missing?

    R. Hale
    """

  // MARK: - Programs

  // swiftlint:disable no_print

  /// Noor's `draw.py` as she handed it in, which Dev's trace leads to too.
  static let firstTry = """
    import json
    from picture import glow, night, save, sea, shore, tell

    def sky(weather):
        night(weather)
        shore()

    def lamp(colour):
        for step in range(5):
            glow(colour, 5 - step)

    def water(tide):
        for row in range(int(tide * 2)):
            sea(row)


    def main():
        with open("harbours.json") as file:
            harbours = json.load(file)["harbours"]
        print("Reading harbours.json:", len(harbours), "harbours")
        for harbour in harbours:
            sky(harbour["weather"])
            lamp(harbour["lamp"]["colour"])
            water(harbour["tide"])
            save(harbour["name"])
            tell(harbour)
        print("Drew", len(harbours), "pictures")


    if __name__ == "__main__":
        main()
    """

  /// The `draw.py` of Noor's second try.
  static let secondTry = """
    import json
    from picture import glow, night, save, sea, shore, tell

    def sky(weather):
        night(weather)
        shore()

    def lamp(colour):
        for step in range(8):
            glow(colour, 8 - step)

    def water(tide):
        for row in range(int(tide * 2)):
            sea(row)


    def main():
        with open("harbours.json") as file:
            harbours = json.load(file)["harbours"]
        print("Reading harbours.json:", len(harbours), "harbours")
        for harbour in harbours:
            sky(harbour["weather"])
            if harbour["lamp"]:
                lamp(harbour["lamp"]["colour"])
            water(harbour["tide"])
            save(harbour["name"])
            tell(harbour)
        print("Drew", len(harbours), "pictures")


    if __name__ == "__main__":
        main()
    """

  // swiftlint:enable no_print

  /// What changed from the first try to the second, as a unified diff with the context the
  /// drawing of Run shows: a hunk each for the steps of the lamp and for the missing lamp.
  static let changes = """
    --- draw.py
    +++ draw.py
    @@ -8,3 +8,3 @@
     def lamp(colour):
    -    for step in range(5):
    -        glow(colour, 5 - step)
    +    for step in range(8):
    +        glow(colour, 8 - step)
    @@ -21,6 +21,7 @@ def main():
         for harbour in harbours:
             sky(harbour["weather"])
    -        lamp(harbour["lamp"]["colour"])
    +        if harbour["lamp"]:
    +            lamp(harbour["lamp"]["colour"])
             water(harbour["tide"])
             save(harbour["name"])
             tell(harbour)
    """

  /// The whole of `harbours.json`.
  static let harbours = """
    {
      "harbours": [
        {
          "name": "Gull Quay",
          "weather": "cloudy",
          "lamp": { "colour": "green" },
          "tide": 3.1,
          "boats": ["Marigold", "Tern", "Old Bess"]
        },
        {
          "name": "Old Mole",
          "weather": "clear",
          "lamp": { "colour": "red" },
          "tide": 2.4,
          "boats": ["Kittiwake"]
        },
        {
          "name": "Fennick",
          "weather": "rain",
          "lamp": { "colour": "white" },
          "tide": 0.9,
          "boats": []
        },
        {
          "name": "Skerry Point",
          "weather": "clear",
          "lamp": null,
          "tide": 1.7,
          "boats": ["Petrel", "Fulmar"]
        },
        {
          "name": "Tarn Landing",
          "weather": "cloudy",
          "lamp": { "colour": "amber" },
          "tide": 2.0,
          "boats": ["Heron"]
        }
      ]
    }
    """

  /// The harbour a run gives to look at, counted from zero: Skerry Point.
  static let givenHarbour = 3

  // MARK: - Runs

  /// What the first try printed, a line each, with the program's own escapes.
  static let stoppedOutput = ansi(
    """
    Reading harbours.json: 5 harbours
    {g}✓{0} Gull Quay      {g}green{0} lamp tide 3.1 m
    {g}✓{0} Old Mole       {r}red{0} lamp   tide 2.4 m
    {g}✓{0} Fennick        white lamp tide 0.9 m
    {r}✗{0} Skerry Point
    {r}TypeError: 'NoneType' object is not subscriptable{0}
    {b}Stopped after 3 of 5 pictures{0}
    """
  )

  /// What the second try printed, and every program that reached its end.
  static let endedOutput = ansi(
    """
    Reading harbours.json: 5 harbours
    {g}✓{0} Gull Quay      {g}green{0} lamp tide 3.1 m
    {g}✓{0} Old Mole       {r}red{0} lamp   tide 2.4 m
    {g}✓{0} Fennick        white lamp tide 0.9 m
    {g}✓{0} Skerry Point   no lamp    tide 1.7 m
    {g}✓{0} Tarn Landing   {y}amber{0} lamp tide 2.0 m
    Drew 5 pictures
    """
  )

  /// Why the run stopped.
  static let trace = Trace(
    type: "TypeError",
    message: "'NoneType' object is not subscriptable",
    frames: [
      Trace.Frame(
        function: "main",
        file: "draw.py",
        line: 23,
        firstSourceLine: 21,
        source: firstTry.split(separator: "\n", omittingEmptySubsequences: false)[20..<25]
          .map(String.init)
      ),
      Trace.Frame(
        function: "<module>",
        file: "draw.py",
        line: 31,
        firstSourceLine: 31,
        source: []
      ),
    ]
  )

  /// The four questions about `student`'s work. All of them are required.
  static func questions(for student: Student) -> [MarkQuestion] {
    [
      MarkQuestion(
        prompt: "How far does draw.py get?",
        choices: ["To the end", "Part of the way", "It never starts"],
        allowsMany: false
      ),
      MarkQuestion(
        prompt: "How well does the report explain the program?",
        choices: ["Clearly", "In part", "Hardly", "There is no report"],
        allowsMany: false
      ),
      MarkQuestion(
        prompt: "What should \(student.firstName) work on next?",
        choices: ["Missing values", "Names", "Trying odd data", "Comments"],
        allowsMany: true
      ),
      MarkQuestion(
        prompt: "Which mark does it get?",
        choices: Grade.allCases.map(\.words),
        allowsMany: false
      ),
    ]
  }

  /// The lines of `text` with `{g}`, `{r}`, `{y}`, `{b}` and `{0}` as their escapes.
  private static func ansi(_ text: String) -> [String] {
    text.split(separator: "\n").map { line in
      var result = ""
      var rest = line[...]
      while let brace = rest.firstIndex(of: "{") {
        result += rest[..<brace]
        let code =
          switch rest[rest.index(after: brace)] {
          case "g": "32"
          case "r": "31"
          case "y": "33"
          case "b": "1"
          default: "0"
          }
        result += "\u{1B}[\(code)m"
        rest = rest[brace...].dropFirst(3)
      }
      return result + rest
    }
  }
}
