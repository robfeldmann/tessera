import InlineSnapshotTesting
import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The Text page's kinds as the reference lists them, in its order, then `doc`, which the
/// reference does not list, each prop under its wire name beside the kind's.
let textTable: [KindTableRow] = [
  KindTableRow(
    "text",
    Text.self,
    props: [
      TableProp(["text", "spans"], "text", .spans),
      TableProp(
        "wrap", "wrap", .name,
        names: ["char": "character", "none": "none", "word": "word"]),
      TableProp("truncate", "truncationMode", .name, names: SharedSpellings.truncation),
      TableProp("lines", "lineLimit", .integer),
      TableProp("measure", "measure", .name, names: spelled("prose")),
      TableProp("cite", "cite", .name, names: spelled("chip", "note", "pill")),
      TableProp("sources", "sources", .bool),
    ]
  ),
  KindTableRow(
    "md",
    MarkdownView.self,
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
      TableProp("preview", "preview", .record, fields: spelled("lines", "open")),
      TableProp(
        "folds",
        "folds",
        .list,
        fields: spelled("from", "label", "note", "open", "to", "tone")
      ),
      TableProp("overview", "overview", .bool),
      TableProp("scrollsSideways", "scrollsSideways", .bool),
      TableProp("copyable", "copyable", .bool),
      TableProp("top", "top", .integer),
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
      TableProp("wrap", "wrap", .bool),
      TableProp("scrollsSideways", "scrollsSideways", .bool),
      TableProp("copyable", "copyable", .bool),
    ]
  ),
  KindTableRow(
    "ansi",
    ANSIText.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("cols", "cols", .integer),
      TableProp("preview", "preview", .record, fields: spelled("lines", "open")),
      TableProp("follow", "follow", .bool),
    ],
    common: ["max"]
  ),
  KindTableRow(
    "doc",
    DocumentView.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("format", "format", .name, names: spelled("markdown", "plainText")),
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
    Text("Indexing the inventory")
      .wrap(.character)
      .truncationMode(.middle)
      .lineLimit(2)
      .measure(.prose)
      .cite(.pill)
      .sources(),
    Text("a").wrap(.none).cite(.note),
    MarkdownView("# Title").stream().marks("@rob"),
    Code("let x = 1")
      .language("swift")
      .path("Sources/App/main.swift")
      .lineNumbers([10, 11])
      .marks([
        heated
      ])
      .longLines(.wrap)
      .preview(lines: 5)
      .folds([
        CodeFold(1...3, label: "imports", note: "3 lines", tone: .muted).expanded()
      ])
      .overview()
      .copyable()
      .scrollPosition(line: .constant(11)),
    Code("").lineNumbers(from: 10).longLines(.cut),
    Diff("@@ -1 +1 @@\n-a\n+b")
      .path("a.swift")
      .language("swift")
      .sent(mode: .split)
      .longLines(.cut)
      .copyable(),
    Diff(hunks: [DiffHunk(oldStart: 1, newStart: 2, lines: ["-a", "+b"])]),
    ANSIText("\u{1B}[31mred\u{1B}[0m").columns(40).preview(lines: 3).followsEnd(),
    DocumentView("# Plan")
      .editable()
      .commentable()
      .comments([
        DocumentComment(id: "c1", quote: "Plan", at: 2, note: "Rename it."),
        DocumentComment(id: "c2", quote: "Plan", note: "Cut it."),
      ])
      .jump(DocumentHeadingJump(heading: 0, n: 1)),
    DocumentView("# Plan", format: .plainText),
  ]
}

/// A mark tinted as a host tints one.
private var heated: CodeMark {
  var mark = CodeMark(line: 10, tone: .error, ranges: [0..<3])
  mark.heat = [0.1, 0.9]
  return mark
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
    #expect(fallbackCount(TextKinds.kinds) == 0)
  }

  @Test
  func `a text's wrap of none describes as the name none`() throws {
    let description = try #require(
      describedRoot(Text("a").wrap(.none)).viewDescription
    )
    #expect(description.props["wrap"] == .name("none"))
  }

  @Test
  func `a text built from spans describes them`() throws {
    let description = try #require(
      describedRoot(Text(TextSpan("a"), TextSpan("b"))).viewDescription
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
}
