// The views pictured on the Code and highlighting pages: the program that feeds the
// menagerie, as its keeper reads it.
import Tessera
import TesseraHarness

let round = """
  // Everyone eats before the gates open.
  func morningRound(_ keeper: Keeper) {
    for animal in menagerie {
      let food = pantry[animal.diet] ?? .hay
      keeper.serve(food, to: animal)
    }
    keeper.log("Round done")
  }
  """

// snippet.highlighter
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
// snippet.end

// snippet.install
struct Workshop: View {
  var body: some View {
    Code(round)
      .language("swift")
      .syntaxHighlighter(MenagerieHighlighter())
  }
}
// snippet.end

// snippet.file
struct MorningFile: View {
  var body: some View {
    Code(round)
      .path("Rounds/Morning.swift")
      .lineNumbers()
  }
}
// snippet.end

// snippet.excerpt
struct Excerpt: View {
  var body: some View {
    Code("func morningRound(_ keeper: Keeper) {\n  keeper.log(\"Round done\")\n}")
      .language("swift")
      .lineNumbers([12, 18, 19])
  }
}
// snippet.end

// snippet.marks
struct Review: View {
  var body: some View {
    Code(round)
      .language("swift")
      .lineNumbers()
      .marks([
        CodeMark(line: 4, tone: .warning, ranges: [22..<33]),
        CodeMark(line: 7, tone: .success),
      ])
  }
}
// snippet.end

// snippet.folds
struct Folded: View {
  var body: some View {
    Code(round)
      .language("swift")
      .lineNumbers()
      .folds([CodeFold(3...6, label: "feed each animal", note: "4 lines", tone: .info)])
  }
}
// snippet.end

// snippet.preview
final class Peek: Application {
  var isExpanded = false

  var body: some View {
    Code(round)
      .language("swift")
      .preview(
        lines: 3,
        isExpanded: Binding(get: { self.isExpanded }, set: { self.isExpanded = $0 })
      )
      .syntaxHighlighter(MenagerieHighlighter())
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.long
struct LongNote: View {
  let note = "keeper.log(\"The owl is asleep again, so its mice wait on the top shelf\")"

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Code(note).language("swift")
      Code(note).language("swift").longLines(.wrap)
      Code(note).language("swift").longLines(.cut)
    }
  }
}
// snippet.end

// snippet.copy
struct Recipe: View {
  var body: some View {
    Code(round)
      .path("Rounds/Morning.swift")
      .copyable()
  }
}
// snippet.end

// snippet.overview
struct WholeFile: View {
  var body: some View {
    Code(Array(repeating: round, count: 4).joined(separator: "\n\n"))
      .language("swift")
      .lineNumbers()
      .marks([CodeMark(line: 13, tone: .error), CodeMark(line: 31, tone: .warning)])
      .overview()
      .frame(height: 8)
  }
}
// snippet.end

// snippet.position
struct Lesson: View {
  let line: Binding<Int>

  var body: some View {
    Code(Array(repeating: round, count: 4).joined(separator: "\n\n"))
      .language("swift")
      .lineNumbers()
      .scrollPosition(line: line)
      .frame(height: 8)
  }
}
// snippet.end

// snippet.tabs
struct Tabbed: View {
  var body: some View {
    Code("func roar() {\n\tprint(\"Roar\")\n}")
      .language("swift")
      .codeTabWidth(4)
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

picture("codeblock-install", 46, 8) { Workshop() }
picture("codeblock-file", 46, 9) { MorningFile() }
picture("codeblock-excerpt", 46, 4) { Excerpt() }
picture("codeblock-marks", 48, 8) { Review() }
picture("codeblock-folds", 48, 5) { Folded() }
use("codeblock-folds-open", 48, 9, after: ["key Enter"]) {
  Page(Folded().syntaxHighlighter(MenagerieHighlighter()))
}
picture("codeblock-preview", 46, 4) {
  Code(round).language("swift").preview(lines: 3)
}
use("codeblock-preview-open", 46, 9, after: ["key Enter"]) { Peek() }
picture("codeblock-long", 40, 9) { LongNote() }
picture("codeblock-copy", 46, 10) { Recipe() }
picture("codeblock-overview", 52, 8) { WholeFile() }
picture("codeblock-tabs", 30, 3) { Tabbed() }
picture("codeblock-position", 46, 8) { Lesson(line: .constant(13)) }
card("codeblock-card", 36, 7) {
  Code("let owl = pantry[.mice]\nkeeper.serve(owl, to: hoot)\nkeeper.log(\"Fed\")")
    .path("Night.swift")
    .lineNumbers()
    .marks([CodeMark(line: 2, tone: .info)])
}

await HarnessCLI.main(registry: pages)
