import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `doc` that its design page draws: Noor's report on Harbour Lights with her
// teacher's comments, and the two sections of it that are commented on and edited.

extension TextPage {
  /// A report whose edits and comments the program keeps, a field, and under them what the
  /// program heard last and the keys that no view took, in order.
  @MainActor
  package final class DrivenDoc: Application {
    private var comments = [ReportPages.skerry]
    private var heard = ""
    private var leftOver: [String] = []
    private var written = 0
    private var source = ReportPages.sections

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Doc(source)
          .edit()
          .comment()
          .comments(comments)
          .onChange { [self] in
            source = $0
            heard = "change"
          }
          .onComment { [self] in keep($1, at: $0) }
          .onUncomment { [self] id in
            comments.removeAll { $0.id == id }
            heard = "uncomment \(id)"
          }
          .onEditing { [self] in heard = $0 ? "editing" : "edited" }
        Input()
        Text("heard: \(heard)")
        Text("left over: \(leftOver.joined(separator: " "))")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      guard case .key(let key) = event else {
        return
      }
      switch key.code {
      case .character(let character): leftOver.append(String(character))
      case .down: leftOver.append("Down")
      case .escape: leftOver.append("Escape")
      case .up: leftOver.append("Up")
      default: break
      }
    }

    private func keep(_ note: String, at target: DocCommentTarget) {
      heard = "comment"
      switch target {
      case .comment(let id):
        comments = comments.map { comment in
          comment.id == id
            ? DocMarginComment(id: id, quote: comment.quote, at: comment.at, note: note)
            : comment
        }
      case .quote(let quote, let place):
        written += 1
        comments.append(
          DocMarginComment(id: "new\(written)", quote: quote, at: place, note: note))
      }
    }
  }

  /// The states the page of `doc` draws, by name.
  static var docStates: [KindState] {
    [
      KindState("doc", "asked") {
        docSample(ReportPages.does).comment().comments([ReportPages.skerry])
      },
      KindState("doc", "hard") { docSample(ReportPages.hard).edit().comment() },
      KindState("doc", "height") { docSample(ReportPages.report) },
      KindState("doc", "minimum") { docSample("The code is in labs/noor/draw.py.") },
      KindState("doc", "report") {
        docSample(ReportPages.report).comments([ReportPages.skerry, ReportPages.step])
      },
    ]
  }

  private static func docSample(_ source: String) -> Doc {
    Doc(source)
  }
}

/// The Markdown the page of `doc` shows, and the comments on it.
private enum ReportPages {
  static let does = """
    ## What it does

    It reads the list of harbours and paints each one at night: sky, lamp, then water. My \
    program works for every harbour in the file. The tide sets how high the water is.
    """

  static let hard = """
    ## What was hard

    Making the light fade. I draw it in **five steps**, and each step is *a bit darker*. \
    The code is in `draw.py`.
    """

  static let sections = does + "\n\n" + hard

  static let report = """
    # Harbour Lights

    Gull Quay at high tide, drawn by my program.


    """ + sections

  static let skerry = DocMarginComment(
    id: "skerry", quote: "My program works for every harbour in the file.",
    note: "Did you try Skerry Point? It stops there.")

  static let step = DocMarginComment(
    id: "step", quote: "**five steps**", note: "Show me one step on its own.")
}
