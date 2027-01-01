// The views pictured on the Diff page: changes to the program that feeds the menagerie,
// read before they are kept.
import Tessera
import TesseraHarness

let patch = """
  --- a/Rounds/Morning.swift
  +++ b/Rounds/Morning.swift
  @@ -1,6 +1,6 @@
   // Everyone eats before the gates open.
   func morningRound(_ keeper: Keeper) {
  -  for animal in menagerie {
  +  for animal in menagerie where animal.isAwake {
       let food = pantry[animal.diet] ?? .hay
       keeper.serve(food, to: animal)
     }
  @@ -18,3 +18,4 @@ func eveningRound(_ keeper: Keeper)
     keeper.lock(.gates)
  +  keeper.dim(lamps, to: 2)
     keeper.log("Good night")
   }
  """

/// Enough of a highlighter for the program at hand: comments, strings, a few words of
/// Swift, type names and calls.
struct MenagerieHighlighter: SyntaxHighlighter {
  private static let keywords: Set = ["for", "func", "in", "let", "return", "var"]

  func tokens(for source: String, language: String) -> [SyntaxToken] {
    guard language == "swift" else {
      return []
    }
    let pattern = /(\/\/[^\n]*)|("[^"\n]*")|([0-9]+)|([A-Za-z_]+)(\()?/
    return source.matches(of: pattern).compactMap { match in
      let (whole, comment, string, number, word, call) = match.output
      let role: SyntaxRole
      if comment != nil {
        role = .comment
      } else if string != nil {
        role = .string
      } else if number != nil {
        role = .constant
      } else if let word, Self.keywords.contains(String(word)) {
        role = .keyword
      } else if call != nil {
        role = .function
      } else if word?.first?.isUppercase == true {
        role = .type
      } else {
        return nil
      }
      // A token counts in UTF-8 offsets, and leaves the bracket of a call plain.
      let lower = source.utf8.distance(from: source.startIndex, to: whole.startIndex)
      let length = call == nil ? whole.utf8.count : whole.utf8.count - 1
      return SyntaxToken(range: lower..<lower + length, role: role)
    }
  }
}

// snippet.patch
struct Proposal: View {
  var body: some View {
    Diff(patch)
      .path("Rounds/Morning.swift")
  }
}
// snippet.end

// snippet.split
struct SideBySide: View {
  var body: some View {
    Diff(patch)
      .path("Rounds/Morning.swift")
      .diffStyle(.split)
  }
}
// snippet.end

// snippet.hunks
struct NewRation: View {
  var body: some View {
    Diff(hunks: [
      DiffHunk(
        oldStart: 4, newStart: 4,
        lines: [" let owl = pantry[.mice]", "-owl.serve(3)", "+owl.serve(5)"])
    ])
    .language("swift")
  }
}
// snippet.end

// snippet.long
struct LongLine: View {
  let note = """
    @@ -7 +7 @@
    -keeper.log("Round done")
    +keeper.log("Round done: every animal that was awake has had its breakfast")
    """

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Diff(note).language("swift")
      Diff(note).language("swift").longLines(.scroll)
      Diff(note).language("swift").longLines(.cut)
    }
  }
}
// snippet.end

// snippet.card
struct Change: View {
  var body: some View {
    Card("Rounds/Morning.swift") {
      Diff(patch)
        .path("Rounds/Morning.swift")
        .copyable()
    }
  }
}
// snippet.end

// snippet.scroll
struct ShortPanel: View {
  var body: some View {
    ScrollView {
      Diff(patch)
        .path("Rounds/Morning.swift")
    }
    .frame(height: 7)
  }
}
// snippet.end

final class Page<Content: View>: Application {
  let body: Content

  init(_ body: Content) {
    self.body = body
  }

  func apply(_ event: InputEvent) {}
}

var pages = ApplicationRegistry()

@MainActor
func picture<Content: View>(
  _ name: String, _ columns: Int, _ rows: Int, _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, viewports: [.custom(size)]) {
    Page(view().syntaxHighlighter(MenagerieHighlighter()))
  }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card.
// Only a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view().frame(width: columns, height: rows).frame(
      width: 40, height: 11, alignment: .center)
  }
}

@MainActor
func use<App: Application>(
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String],
  _ app: @escaping @MainActor () -> App
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)], make: app)
}

picture("diff-unified", 60, 12) { Proposal() }
picture("diff-split", 100, 8) { SideBySide() }
picture("diff-hunks", 40, 3) { NewRation() }
picture("diff-long", 44, 11) { LongLine() }
picture("diff-titled", 60, 15) { Change() }
picture("diff-scroll", 56, 7) { ShortPanel() }
card("diff-card", 36, 4) {
  Diff(hunks: [
    DiffHunk(
      oldStart: 4, newStart: 4,
      lines: [" let owl = pantry[.mice]", "-owl.serve(3)", "+owl.serve(5)"])
  ])
  .language("swift")
}

await HarnessCLI.main(registry: pages)
