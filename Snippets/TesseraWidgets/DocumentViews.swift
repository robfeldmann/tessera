// The views pictured on the MarkdownView and DocumentView pages: the keeper's papers at a
// small menagerie.

import Tessera
import TesseraHarness

let guide = """
  # Feeding the otters

  Twice a day, **before** the gates open and again at dusk.

  > [!WARNING]
  > Count the fish out loud. Pickle counts too.

  | Otter  | Fish |
  | ------ | ---: |
  | Pickle |    6 |
  | Mops   |    4 |

  - [x] Thaw the herring
  - [ ] Hose down the slide
  """

let plan = """
  # Winter plan

  Move the owls indoors at the first frost.

  Feed the foxes at dusk, after the gates close.
  """

// snippet.read
struct FeedingGuide: View {
  var body: some View {
    MarkdownView(guide)
  }
}
// snippet.end

// snippet.width
struct Noticeboard: View {
  var body: some View {
    ScrollView {
      MarkdownView(
        """
        The fox keeper asks everyone to shut the second gate, even for a short visit.

        ```
        inner [x]   outer [x]   padlock [x]
        ```
        """
      )
    }
    .readableWidth(30)
  }
}
// snippet.end

// snippet.marks
struct Rota: View {
  var body: some View {
    MarkdownView("Ask @ada to take the dawn round, and tell Bo about the loose latch.")
      .marks([
        TextSpan("@ada", style: Style(foreground: .ansi(.cyan))),
        TextSpan("loose latch", style: Style(underlineStyle: .single)),
      ])
  }
}
// snippet.end

// snippet.review
final class Review: Application {
  var comments = [
    DocumentComment(
      id: "1", quote: "first frost", note: "The barn owl goes a week early.")
  ]
  var drafts: [DocumentCommentDraft] = []
  private var saved = 1

  var body: some View {
    DocumentView(plan)
      .comments(comments)
      .onComment { target, note in self.save(note, on: target) }
      .onDeleteComment { id in self.comments.removeAll { $0.id == id } }
      .commentDrafts(Binding(get: { self.drafts }, set: { self.drafts = $0 }))
  }

  private func save(_ note: String, on target: DocumentCommentTarget) {
    switch target {
    case .comment(let id):
      guard let index = comments.firstIndex(where: { $0.id == id }) else {
        return
      }
      let old = comments[index]
      comments[index] = DocumentComment(id: id, quote: old.quote, at: old.at, note: note)
    case .quote(let quote, let start):
      saved += 1
      comments.append(
        DocumentComment(id: "\(saved)", quote: quote, at: start, note: note))
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.edit
final class Letter: Application {
  var letter = "Dear Ada,\n\nThe otters have found the hose again."
  var isEditing = false

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      DocumentView(
        text: Binding(get: { self.letter }, set: { self.letter = $0 }),
        format: .plainText
      )
      .startsAtEnd()
      .onEditingChanged { self.isEditing = $0 }
      Text(isEditing ? "Writing. Esc ends it." : "Double-click or press Enter to write.")
        .foreground(.ansi(.brightBlack))
    }
  }

  func apply(_ event: InputEvent) {}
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
  pages.register(name, viewports: [.custom(size)]) { Page(view()) }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card. Only
// a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view()
      .frame(width: columns, height: rows)
      .frame(width: 40, height: 11, alignment: .center)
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

picture("markdown-guide", 44, 19) { FeedingGuide() }
picture("markdown-width", 46, 8) { Noticeboard() }
picture("markdown-marks", 44, 3) { Rota() }
card("markdown-card", 36, 6) {
  MarkdownView(
    "## Otters\n\nFed at **dawn** and *dusk*.\n\n- [x] Thaw the herring\n- [ ] Count it")
}

picture("document-review", 72, 8) { Review().body }
use("document-select", 72, 8, after: ["drag 18,4 to 21,4"]) { Review() }
use(
  "document-note", 72, 10,
  after: ["drag 18,4 to 21,4", "key Enter", "type \"Why then?\""]
) {
  Review()
}
picture("document-letter", 44, 5) { Letter().body }
use("document-editing", 44, 7, after: ["key Enter", "type \" Again.\""]) { Letter() }
card("document-card", 34, 3) {
  DocumentView("Feed the foxes at dusk.").comments([
    DocumentComment(id: "1", quote: "dusk", note: "Five?")
  ])
}

await HarnessCLI.main(registry: pages)
