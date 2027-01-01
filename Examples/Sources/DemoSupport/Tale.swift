import Tessera

/// Little Red Riding Hood in the forms the `tale` demo shows her in.
///
/// Charles Perrault printed the tale in 1697 and the brothers Grimm theirs in 1812. What the
/// pages say of the two books is so; the program, its run and the letter are made up.
enum Tale {
  static let page = """
    # Little Red Riding Hood
    A girl walks through the wood to her **grandmother**. The wolf is *very* polite, and asks where she is going.

    > "What big ears you have!"
    > "All the better to hear you with."

    ## Two books, two endings
    | | Perrault 1697 | Grimm 1812 |
    | --- | --- | --- |
    | Gift | cake, butter | cake, wine |
    | Help | none | a huntsman |

    Perrault stops when the wolf has eaten. The Grimms send a huntsman, who hears the snoring.

    > [!WARNING]
    > Do not stop to talk to wolves.

    ## What to take along
    - [x] A cake
    - [x] Something to drink
    - [ ] Flowers
      - Those by the path will do.

    ## How it goes on
    1. The wolf takes the short way.
    2. He puts on `grandmother.nightcap`.
    3. The girl asks about his ears, his eyes, his hands and his mouth.

    ```swift
    if wolf.ears == "big" {
      red.run(to: huntsman)
    }
    ```

    ---

    Read on in [Perrault](https://www.gutenberg.org/ebooks/29021) or in [Grimm](https://www.gutenberg.org/ebooks/52521).
    """

  /// Who is who, for the setting that colors their names.
  static let names = Spans([
    TextSpan("Little Red Riding Hood", tokens: [.error, .strong]),
    TextSpan("girl", tokens: [.error, .strong]),
    TextSpan("grandmother", tokens: [.success, .strong]),
    TextSpan("huntsman", tokens: [.info, .strong]),
    TextSpan("wolf", tokens: [.warning, .strong]),
    TextSpan("wolves", tokens: [.warning, .strong]),
  ])

  /// The tale as a program, in the edition of the Grimms.
  static let program = """
    // Little Red Riding Hood, as the brothers Grimm tell it.
    import Forest

    struct Wolf {
      let ears = "big", eyes = "big", mouth = "terribly big"
      var belly: [Guest] = []

      mutating func swallow(_ guest: Guest) {
        belly.append(guest)
      }
    }

    func visit(_ grandmother: Guest, by red: Guest) throws {
      let basket = ["cake", "wine"]
      var wolf = Wolf()

      // She does not know yet that it is dangerous to stop and talk to a wolf.
      wolf.ask(red, "Where does your grandmother live?")
      red.walk(.throughTheWood, with: basket, gathering: .flowers)
      try grandmother.door.lift(.latch)
      wolf.swallow(grandmother)

      red.say("What big ears you have!")
      wolf.say("All the better to hear you with.")
      red.say("What big eyes you have!")
      wolf.say("All the better to see you with.")
      red.say("What a terribly big mouth you have!")
      wolf.swallow(red)

      // A huntsman goes by, and hears the snoring.
      let huntsman = Huntsman(near: grandmother.house)
      let saved = huntsman.open(wolf.belly, with: .scissors)
      wolf.belly = Array(repeating: .stone, count: 6)
      assert(saved == [red, grandmother])
    }
    """

  /// The lines of ``program`` to mind: what is big about the wolf, the questions, both
  /// meals and the rescue.
  static let markedLines = [5, 18, 21, 23, 25, 27, 28, 32]

  /// What the Grimms changed in the program that would tell the tale of Perrault.
  static let changes = """
    --- a/RidingHood.swift
    +++ b/RidingHood.swift
    @@ -1,7 +1,7 @@
    -// Little Red Riding Hood, as Charles Perrault tells it.
    +// Little Red Riding Hood, as the brothers Grimm tell it.
     import Forest

     struct Wolf {
    -  let ears = "big", eyes = "big", teeth = "very big"
    +  let ears = "big", eyes = "big", mouth = "terribly big"
       var belly: [Guest] = []

    @@ -12,11 +12,11 @@ struct Wolf

     func visit(_ grandmother: Guest, by red: Guest) throws {
    -  let basket = ["cake", "butter"]
    +  let basket = ["cake", "wine"]
       var wolf = Wolf()

       // She does not know yet that it is dangerous to stop and talk to a wolf.
       wolf.ask(red, "Where does your grandmother live?")
    -  red.walk(.throughTheWood, with: basket, gathering: .nuts)
    -  try grandmother.door.pull(.bobbin)
    +  red.walk(.throughTheWood, with: basket, gathering: .flowers)
    +  try grandmother.door.lift(.latch)
       wolf.swallow(grandmother)

    @@ -25,6 +25,11 @@ func visit
       red.say("What big eyes you have!")
       wolf.say("All the better to see you with.")
    -  red.say("What big teeth you have!")
    +  red.say("What a terribly big mouth you have!")
       wolf.swallow(red)
    -  tell("Moral: never talk to strangers.")
    +
    +  // A huntsman goes by, and hears the snoring.
    +  let huntsman = Huntsman(near: grandmother.house)
    +  let saved = huntsman.open(wolf.belly, with: .scissors)
    +  wolf.belly = Array(repeating: .stone, count: 6)
    +  assert(saved == [red, grandmother])
     }
    """

  static let letter = """
    # Dear neighbors
    You have read the tale on page 1. Now read **my** side.

    I was in the wood, as I am every day, when a girl with a cake came by. I was polite. We each went our way, and mine is shorter.

    The cottage was open and nobody was in. I was *tired*, so I lay down. It was cold, so I put on a cap.

    ## What I had that day
    1. No cake
    2. Nobody you can prove

    The stones were not my idea.

    *The wolf*
    """

  static let comments = [
    DocumentComment(
      id: "1", quote: "I was polite", note: "Red: You asked for her address."),
    DocumentComment(
      id: "2", quote: "nobody was in", note: "Grandmother: I was in. Then I was in you."),
    DocumentComment(
      id: "3", quote: "tired", note: "Huntsman: I heard you from the path."),
  ]

  /// The marks of the program, with the whole of the line `current` picked out.
  static func marks(current: Int?) -> [CodeMark] {
    let lines = program.split(separator: "\n", omittingEmptySubsequences: false)
    return markedLines.map { line in
      let tone: Tone =
        [21, 28].contains(line) ? .error : line == 32 ? .success : .warning
      let words = line == current ? [2..<lines[line - 1].utf8.count] : []
      return CodeMark(line: line, tone: tone, ranges: words)
    }
  }
}

/// Colors the little Swift of ``Tale``.
struct TaleHighlighter: SyntaxHighlighter {
  private static let keywords: Set<Substring> = [
    "as", "func", "import", "let", "mutating", "struct", "throws", "try", "var",
  ]

  func tokens(for source: String, language: String) -> [SyntaxToken] {
    let parts = #/(//.*)|("[^"]*")|([0-9]+)|([A-Za-z_]+)(\(?)|([^\sA-Za-z0-9_])/#
    // Matches come in order, so each place is counted from the one before it.
    var (index, offset) = (source.startIndex, 0)
    return source.matches(of: parts).map { match in
      let (_, comment, string, number, word, call, _) = match.output
      let role: SyntaxRole
      if comment != nil {
        role = .comment
      } else if string != nil {
        role = .string
      } else if number != nil {
        role = .constant
      } else if let word {
        role =
          Self.keywords.contains(word)
          ? .keyword
          : word.first?.isUppercase == true ? .type : call == "(" ? .function : .plain
      } else {
        role = .punctuation
      }
      let text = word ?? match.output.0
      let start = offset + source.utf8.distance(from: index, to: text.startIndex)
      let end = start + text.utf8.count
      (index, offset) = (text.endIndex, end)
      return SyntaxToken(range: start..<end, role: role)
    }
  }
}
