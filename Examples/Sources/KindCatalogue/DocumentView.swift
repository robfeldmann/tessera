import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `doc` that its design page draws: Noor's report on Harbour Lights with her
// teacher's comments, and the two sections of it that are commented on and edited.

extension TextPage {
  /// Noor's report with her teacher's comments on it, to correct and to comment on. The corrections
  /// and comments stay while the program runs.
  @MainActor
  package final class DrivenDocument: Application {
    private var source = ReportPages.review
    private var comments = [ReportPages.skerry, ReportPages.step]
    /// The comments written so far, which numbers their ids.
    private var written = 0
    package private(set) var isFinished = false

    package var body: some View {
      DemoFrame("Report", goal: "Noor's report, to correct and comment on", quit: finish)
      {
        FillingCard("Harbour Lights") {
          DocumentView(
            text: Binding(get: { [self] in source }, set: { [self] in source = $0 })
          )
          .comments(comments)
          .onComment { [self] in keep($1, at: $0) }
          .onDeleteComment { [self] id in comments.removeAll { $0.id == id } }
        }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func finish() {
      isFinished = true
    }

    private func keep(_ note: String, at target: DocumentCommentTarget) {
      switch target {
      case .comment(let id):
        comments = comments.map { comment in
          comment.id == id
            ? DocumentComment(
              id: id, quote: comment.quote, at: comment.at, note: note)
            : comment
        }
      case .quote(let quote, let place):
        written += 1
        comments.append(
          DocumentComment(id: "new\(written)", quote: quote, at: place, note: note))
      }
    }
  }

  /// The states the page of `doc` draws, by name.
  static var documentStates: [KindState] {
    [
      KindState("doc", "asked") {
        documentSample(ReportPages.does).takingComments().comments([ReportPages.skerry])
      },
      KindState("doc", "gone") {
        documentSample(ReportPages.corrected)
          .comments([ReportPages.unfound, ReportPages.high])
      },
      KindState("doc", "hard") {
        documentSample(ReportPages.hard, isEditable: true).takingComments()
      },
      KindState("doc", "height") { documentSample(ReportPages.report) },
      KindState("doc", "minimum") { documentSample("The code is in labs/noor/draw.py.") },
      KindState("doc", "plain") {
        DocumentView(ReportPages.typed, format: .plainText).comments([ReportPages.marks])
      },
      KindState("doc", "report") {
        documentSample(ReportPages.report).comments([
          ReportPages.skerry, ReportPages.step,
        ])
      },
    ]
  }

  private static func documentSample(
    _ source: String, isEditable: Bool = false
  ) -> DocumentView {
    // The binding keeps what the page shows, so the still picture stays as drawn.
    isEditable
      ? DocumentView(text: Binding(get: { source }, set: { _ in })) : DocumentView(source)
  }
}

extension DocumentView {
  /// This document with comments to write and delete, on a page that keeps none of them.
  func takingComments() -> Self {
    onComment { _, _ in }.onDeleteComment { _ in }
  }
}

/// The Markdown the page of `doc` shows, and the comments on it.
private enum ReportPages {
  static let does = """
    ## What it does

    It reads the list of harbours and paints each one at night: sky, lamp, then water. My \
    program works for every harbour in the file. The tide sets how high the water is.
    """

  /// `does` with its commented sentence corrected, up to that sentence and from it on.
  private static let paints = """
    ## What it does

    It reads the list of harbours and paints each one at night: sky, lamp, then water. \

    """
  static let corrected =
    paints + """
      My program works for most harbours. The tide sets how high the water is.
      """

  static let hard = """
    ## What was hard

    Making the light fade. I draw it in **five steps**, and each step is *a bit darker*. \
    The code is in `draw.py`.
    """

  static let report = """
    # Harbour Lights

    Gull Quay at high tide, drawn by my program.


    """ + does + "\n\n" + hard

  /// The whole report, as the demo shows it.
  static let review = """
    ## What it does

    It reads the list of harbours and paints each one at night. My program works for every \
    harbour in the file.

    ## How it draws a harbour

    It draws from the back to the front:

    - the **sky**, darkest at the top
    - the lamp on the quay, in `yellow` or `green`
    - the water, as high as `tide` says

    ## What was hard

    Making the light fade. I draw it in **five steps**, and each step is *a bit darker*. My \
    first try had one step, and the lamp looked like a hole in the sky.

    ## What is next

    Boats. Gull Quay has two, and they should ride the tide.
    """

  /// Noor's notes as she typed them: what Markdown would read as marks stands as written.
  static let typed = """
    # not a title, but the number of my room: 4

    * the tide table is in ink
    * the lamp is **not** bold

        four spaces stand before this line, and they stay

    Two boats ride the tide at Gull Quay, and each of them needs a rope long enough for \
    the highest water of the year.
    """

  static let marks = DocumentComment(
    id: "marks", quote: "**not** bold", note: "Stars stay stars here.")

  static let skerry = DocumentComment(
    id: "skerry", quote: "My program works for every harbour in the file.",
    note: "Did you try Skerry Point? It stops there.")

  /// The comment on the sentence that is no longer in `corrected`, where it was.
  static let unfound = DocumentComment(
    id: skerry.id, quote: skerry.quote, at: paints.utf16.count, note: skerry.note)

  static let high = DocumentComment(
    id: "high", quote: "how high the water is", note: "In metres?")

  static let step = DocumentComment(
    id: "step", quote: "**five steps**", note: "Show me one step on its own.")
}
