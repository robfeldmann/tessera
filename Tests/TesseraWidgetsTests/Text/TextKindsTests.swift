import InlineSnapshotTesting
import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The Text page's kinds as the reference lists them, in its order, then `doc`, which the
/// reference does not list, each prop under its wire name beside the kind's.
let textTable: [KindTableRow] = [
  KindTableRow(
    "text",
    TesseraWidgets.Text.self,
    props: [
      TableProp(["text", "spans"], "text", .spans),
      TableProp("wrap", "wrap", .name, names: spelled("char", "none", "word")),
      TableProp("truncate", "truncationMode", .name, names: SharedSpellings.truncation),
      TableProp("lines", "lineLimit", .integer),
      TableProp("measure", "measure", .name, names: spelled("prose")),
      TableProp("cite", "cite", .name, names: spelled("chip", "note", "pill")),
      TableProp("sources", "sources", .bool),
    ]
  ),
  KindTableRow(
    "md",
    Md.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("stream", "stream", .bool),
      TableProp("marks", "marks", .spans),
    ]
  ),
  KindTableRow(
    "code",
    Code.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("lang", "language", .string),
      TableProp("path", "path", .string),
      TableProp("numbers", "numbers", .bool),
      TableProp("start", "start", .integer),
      TableProp("nums", "nums", .list),
      TableProp(
        "marks",
        "marks",
        .list,
        fields: spelled("heat", "line", "ranges", "tone", "wash")
      ),
      TableProp("wrap", "wrap", .bool),
      TableProp("preview", "preview", .record, fields: spelled("lines")),
      TableProp(
        "folds",
        "folds",
        .list,
        fields: spelled("from", "label", "note", "open", "to", "tone")
      ),
      TableProp("overview", "overview", .bool),
    ]
  ),
  KindTableRow(
    "diff",
    Diff.self,
    props: [
      TableProp("text", "text", .string),
      TableProp(
        "hunks", "hunks", .list, fields: spelled("lines", "newStart", "oldStart")),
      TableProp("path", "path", .string),
      TableProp("lang", "language", .string),
      TableProp("mode", "mode", .name, names: spelled("auto", "split", "unified")),
    ]
  ),
  KindTableRow(
    "ansi",
    Ansi.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("cols", "cols", .integer),
      TableProp("preview", "preview", .record, fields: spelled("lines")),
      TableProp("follow", "follow", .bool),
    ],
    common: ["max"]
  ),
  KindTableRow(
    "rows",
    Rows.self,
    props: [
      TableProp("lines", "lines", .list),
      TableProp("cols", "cols", .integer),
    ]
  ),
  KindTableRow(
    "math",
    Math.self,
    props: [
      TableProp("text", "tex", .string),
      TableProp("display", "display", .bool),
    ]
  ),
  KindTableRow(
    "doc",
    Doc.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("edit", "edit", .bool),
      TableProp("comment", "comment", .bool),
      TableProp(
        "comments", "comments", .list, fields: spelled("at", "id", "note", "quote")),
      TableProp("jump", "jump", .record, fields: spelled("heading", "n")),
    ]
  ),
]

/// Views that together set every prop of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    TesseraWidgets.Text("Indexing the workspace")
      .wrap(.char)
      .truncationMode(.middle)
      .lineLimit(2)
      .measure(.prose)
      .cite(.pill)
      .sources(),
    TesseraWidgets.Text("a").wrap(.none).cite(.note),
    Md("# Title").stream().marks("@rob"),
    Code("let x = 1")
      .language("swift")
      .path("Sources/App/main.swift")
      .numbers()
      .start(10)
      .nums([10, 11])
      .marks([
        CodeMark(line: 10, tone: .error, heat: 0.5, wash: [0.1, 0.9], ranges: [0..<3])
      ])
      .wrap()
      .preview(lines: 5)
      .folds([
        CodeFold(from: 1, to: 3, label: "imports", note: "3 lines", tone: .muted).open()
      ])
      .overview(),
    Diff("@@ -1 +1 @@\n-a\n+b")
      .path("a.swift")
      .language("swift")
      .mode(.split),
    Diff(hunks: [DiffHunk(oldStart: 1, newStart: 2, lines: ["-a", "+b"])]),
    Ansi("\u{1B}[31mred\u{1B}[0m").cols(40).preview(lines: 3).follow(),
    Rows(["one", "two"]).cols(40),
    Math("x^2").display(),
    Doc("# Plan")
      .edit()
      .comment()
      .comments([
        DocMarginComment(id: "c1", quote: "Plan", at: 2, note: "Rename it."),
        DocMarginComment(id: "c2", quote: "Plan", note: "Cut it."),
      ])
      .jump(DocHeadingJump(heading: 0, n: 1)),
  ]
}

/// Code of a file with a long path.
private var longPath: Code {
  Code("let x = 1").path("Sources/TesseraWidgets/Text/SomeVeryLongFileName.swift")
}

@MainActor
@Suite
struct `Text kinds` {
  @Test
  func `every Text kind states and describes the props its page lists`() throws {
    try checkTable(textTable, page: .text, samples: samples)
  }

  @Test
  func `the Text page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(TextKinds.kinds) == 8)
  }

  @Test
  func `a text's wrap of none describes as the name none`() throws {
    let description = try #require(
      describedRoot(TesseraWidgets.Text("a").wrap(.none)).viewDescription
    )
    #expect(description.props["wrap"] == .name("none"))
  }

  @Test
  func `a text built from spans describes them`() throws {
    let description = try #require(
      describedRoot(TesseraWidgets.Text(TextSpan("a"), TextSpan("b"))).viewDescription
    )
    #expect(description.props["text"] == .spans(["a", "b"]))
  }

  @Test
  func `a code block's path is its description's label and a prop`() throws {
    let description = try #require(describedRoot(longPath).viewDescription)
    #expect(description.label == "Sources/TesseraWidgets/Text/SomeVeryLongFileName.swift")
    #expect(
      description.props["path"]
        == .string("Sources/TesseraWidgets/Text/SomeVeryLongFileName.swift")
    )
  }

  @Test
  func `a code block's fallback box holds its name and its path at 80 columns`() {
    assertInlineSnapshot(of: drawnText(longPath, columns: 80, rows: 3), as: .lines) {
      """
      ┌╌ code · Sources/TesseraWidgets/Text/SomeVeryLongFileName.swift ╌┐
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a code block's fallback box cuts its path at 40 columns`() {
    assertInlineSnapshot(of: drawnText(longPath, columns: 40, rows: 3), as: .lines) {
      """
      ┌╌ code · Sources/TesseraWidgets/Text…╌┐
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }
}
