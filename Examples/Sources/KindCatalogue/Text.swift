import Tessera
@_spi(Kinds) import TesseraWidgets

// The Text page's states, with the sample data of the reference's `text` elements module and
// the previews of its kinds: `text`, `md`, `code`, `diff`, `ansi`, and `doc`,
// whose states come from the kind's page and the recording of omp's plan review.

extension TextPage {
  /// The states of the Text page's kinds.
  public static var states: [KindState] {
    [
      KindState("text", "default") { text() },
      KindState("text", "fit") { textFit() },
      KindState("text", "tokens") { textTokens() },
      KindState("text", "streamed") { textStreamed("Scanning the project") },
      KindState("text", "streamed-step-1") {
        textStreamed("Scanning the project for symbols")
      },
      KindState("text", "streamed-step-2") {
        textStreamed("Scanning the project for symbols and imports: done.")
      },
      KindState("text", "preview") { textPreview() },

      KindState("md", "default", contentCharacters: "\u{f07b}") { markdownView() },
      KindState("md", "streamed") {
        markdownStreamed(streamedAnswer[0], streaming: true)
      },
      KindState("md", "streamed-step-1") {
        markdownStreamed(streamedAnswer[1], streaming: true)
      },
      KindState("md", "streamed-step-2") {
        markdownStreamed(streamedAnswer[2], streaming: true)
      },
      KindState("md", "streamed-step-3") {
        markdownStreamed(streamedAnswer[3], streaming: false)
      },
      KindState("md", "marks") { markdownMarks() },
      KindState("md", "preview") { markdownPreview() },
    ] + markdownStates + [
      KindState("code", "default") { code() },
      KindState("code", "preview-section") { codePreviewSection() },
      KindState("code", "preview") { codePreview() },
    ] + codeStates + [
      KindState("diff", "default") { diff() }
    ] + diffStates + [
      KindState("ansi", "default") { ansi() },
      KindState("ansi", "preview-colored") { ansiPreview() },
      KindState("ansi", "run", contentCharacters: "✓✗") { ANSIText(run) },
      KindState("ansi", "run-preview", contentCharacters: "✓✗") {
        ANSIText(run).preview(lines: 4).inert()
      },
      KindState("ansi", "run-preview-follow", contentCharacters: "✓✗") {
        ANSIText(run).preview(lines: 4).followsEnd().inert()
      },

      KindState("doc", "default") { documentView() },
      KindState("doc", "read-only") { documentReadOnly() },
      KindState("doc", "comments") { documentComments() },
      KindState("doc", "jump") { documentJump() },
    ] + documentStates
  }

  /// The Text states the kinds cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap(
        "text", "linked",
        lacks: "the span prop `href`: a text span carries a style and no link"),
      KindGap(
        "text", "citations",
        lacks: "the span prop `cite`: a text span carries no source to number"),
      KindGap(
        "text", "effects",
        lacks: "the span prop `fx`: a text span carries a style and no effect"),
      KindGap("text", "preview-cost", lacks: "the prop `spend`"),
      KindGap(
        "ansi", "preview-plain",
        lacks: "a way to show the escape codes undecoded: `ANSIText` always decodes them"),
      KindGap(
        "md", "preview-fleet-marks",
        lacks: "the span props `href` and `status`: a mark carries a style and no link"),
      KindGap("code", "scored", lacks: "the field `hovercard` of a fold (`CodeFold`)"),
      KindGap(
        "doc", "selection",
        lacks:
          "a way to set the selection and its Comment button: the document keeps them "
          + "as its own state, set by the pointer and the keys"),
      KindGap(
        "doc", "editing",
        lacks: "a way to enter editing in place: the document keeps it as its own state, "
          + "entered by a double click or by Enter"),
    ]
  }
}

// MARK: - Text

extension TextPage {
  /// A text of `spans` as the words of a kind, which show no private-use character outside
  /// a Nerd Font.
  private static func spans(_ spans: [TextSpan]) -> Text {
    Text(words: Spans(spans))
  }

  /// The section `text`: plain text, each wrap, the prose measure, styled spans, and an
  /// action's text.
  @ViewBuilder
  private static func text() -> some View {
    Text("Plain text: one unstyled span, used when spans is absent.")
    spans([
      "Soft wrap splits at spaces first, but a name bigger than one row is split ",
      "cell-wise: abcdefghijklmnopqrstuvwxyz0123456789.",
    ])
    .wrap(.word)
    spans([
      "Cell-wise wrap splits anywhere, also inside abcdefghijklmnopqrstuvwxyz0123456789 ",
      "and paths like src/routes/seeds.ts.",
    ])
    .wrap(.character)
    Text("First line, kept on one line.\nSecond line, also kept whole.")
      .wrap(.none)
    spans([
      "A paragraph of prose is easier to read when its lines stop at a comfortable length, ",
      "so this one is set with the prose measure and wraps well before the edge of a wide pane.",
    ])
    .measure(.prose)
    .wrap(.word)
    .help("A paragraph capped at the prose measure")
    spans([
      "Edited ",
      span("app/src/routes/seeds.ts", .path),
      " ",
      span("+12", .inserted, .number),
      " ",
      span("-3", .deleted, .number),
      " in ",
      span("two files", .strong),
      ".",
    ])
    spans([span("Double-click to open", .accent)])
  }

  /// The section `text fit`: each truncation, a path, and the line limits.
  @ViewBuilder
  private static func textFit() -> some View {
    let sentence = "Scanning the project for symbols and imports"
    spans([span("end    ", .dim), TextSpan(sentence)])
      .wrap(.none).truncationMode(.tail)
    spans([span("start  ", .dim), TextSpan(sentence)])
      .wrap(.none).truncationMode(.head)
    spans([span("middle ", .dim), TextSpan(sentence)])
      .wrap(.none).truncationMode(.middle)
    spans([
      span("path   ", .dim),
      span("Edited ", .muted),
      span("app/server/src/routes/seeds.ts", .path),
      span(" +12", .inserted, .number),
    ])
    .wrap(.none).truncationMode(.middle)
    spans([
      span("lines=2 ", .dim),
      TextSpan(
        "Scanning the project for symbols and imports, "
          + "then rebuilding the type cache for each open file."),
    ])
    .lineLimit(2)
    spans([
      TextSpan(
        "lines=0 is no clamp: this sentence keeps every word it has, "
          + "however far it wraps across the line.")
    ])
    .lineLimit(0)
    spans(["wrap none, cut at the end: Scanning the project for symbols and imports"])
      .wrap(.none)
      .truncationMode(.tail)
    spans([
      "lines=1 keeps one line, cut at the start: Scanning the project for symbols and imports"
    ])
    .lineLimit(1)
    .truncationMode(.head)
  }

  /// The section `text tokens`: the tones, the states, the code tokens, key caps, icons,
  /// and the program's own tokens.
  @ViewBuilder
  private static func textTokens() -> some View {
    spans([
      span("muted", .muted), " ", span("dim", .dim), " ", span("strong", .strong), " ",
      span("em", .emphasis), " ", span("accent", .accent), " ", span("link", .link), " ",
      span("mark", .mark), " ", span("typo", .typo),
    ])
    spans([
      span("success", .success), " ", span("warning", .warning), " ",
      span("error", .error), " ", span("info", .info), " ", span("pending", .pending),
      " ", span("bold alert", .strong, .error), " ", span("faint trail", .muted, .path),
    ])
    spans([
      span("title", .title), " ", span("code", .code), " ",
      span("mono 1,024", .monospaced),
      " ", span("num 42", .number), " ", span("path", .path), " ",
      span("+added", .inserted), " ",
      span("-removed", .deleted), " ", span("hidden", .hide), "visible",
    ])
    spans([
      span("ctrl+r", .key), " ", span("shift+enter", .key), " ", span("f5", .key), " ",
      span("Tab to accept", .key),
    ])
    spans([
      span("\u{f07b}", .icon), "folder", " ", "\u{f121} build", " ",
      span("\u{f00c}", .icon, .success), " done",
    ])
    spans([
      span("syntaxKeyword", .host("syntaxKeyword")), " ", span("mdLink", .host("mdLink")),
      " ",
      span("toolDiffAdded", .host("toolDiffAdded")), " ",
      span("thinkingXhigh", .host("thinkingXhigh")),
      " ", span("statusLinePath", .host("statusLinePath")), " ",
      span("mdCodeBlock", .host("mdCodeBlock")), " ", span("bashMode", .host("bashMode")),
      " ",
      span("myTone", "myTone"),
    ])
  }

  /// One frame of the section `text streamed`: the progress text as it has grown.
  @ViewBuilder
  private static func textStreamed(_ progress: String) -> some View {
    Text(progress)
  }

  /// The preview `text`: the span style tokens, a line cut at its middle, and text clamped
  /// to two lines.
  @ViewBuilder
  private static func textPreview() -> some View {
    spans([
      span("strong ", .strong), span("em ", .emphasis), span("muted ", .muted),
      span("dim ", .dim), span("accent ", .accent), span("success ", .success),
      span("warning ", .warning), span("error ", .error), span("code", .code),
      span(" del", .deleted), span(" mark", .mark), span(" src/views/", .path),
      span("Text.swift", .path), span(" toolTitle", .host("toolTitle")),
    ])
    Text("A line of text that is far too long to fit, cut at its middle")
      .wrap(.none)
      .truncationMode(.middle)
    Text(
      "Text clamped to two lines. " + String(repeating: "More words follow. ", count: 12)
    )
    .lineLimit(2)
  }
}

// MARK: - MarkdownView

extension TextPage {
  /// The frames of the section `md streamed`: the answer as it arrives.
  private static let streamedAnswer: [String] = {
    let head = "Checking the build.\n\n- [x] lint\n- [ ] test\n\n"
    let fence = "```mermaid\ngraph LR\n  A --> B\n"
    let next = "All checks run in `ci.yml`. Next: "
    let tag = "cut `v1.4.0` after $E = mc^2$.\n\n> [!TIP]\n> Re-run with `--retry`."
    return [
      head + fence,
      head + fence + "```\n\n" + next,
      head + fence + "```\n\n" + next + tag,
      head + fence + "```\n\n" + next + tag,
    ]
  }()

  /// The section `md`: every block kind of omp's dialect.
  @ViewBuilder
  private static func markdownView() -> some View {
    let source = [
      "## Release",
      "",
      "# Overview",
      "",
      "### Details",
      "",
      "##### Small heading",
      "",
      "###### Smallest heading",
      "",
      "> [!WARNING]",
      "> Cut only from `main`.",
      "",
      "> [!NOTE]",
      "> Read the **notes** first.",
      "",
      "> [!TIP]",
      "> Use `--dry-run` to preview.",
      "",
      "> [!IMPORTANT]",
      "> Keep the lock file.",
      "",
      "> [!CAUTION]",
      "> This drops the cache.",
      "",
      "- [x] inventory, see [notes](https://example.com)",
      "- [ ] cut `v1.4.0`",
      "",
      "| Check | Risk |",
      "| --- | :---: |",
      "| Deliveries | high |",
      "| Docs | medium |",
      "| Badge | Low |",
      "",
      "Some *emphasis*, **strong**, ~~old~~ text, and https://example.com/docs. "
        + "Mail ada@example.com.",
      "A second line of the same paragraph, with a hard break  ",
      "and a backslash break\\",
      "third line.",
      "",
      "Energy: $E = mc^2$, or \\(a^2 + b^2 = c^2\\) inline.",
      "",
      "$$\\int_0^1 x^2\\,dx = \\frac{1}{3}$$",
      "",
      "\\[ \\sum_{k=1}^{n} k \\]",
      "",
      "\\begin{aligned} a &= b \\\\ c &= d \\end{aligned}",
      "",
      "Accent `#7c5cff`, the file `src/routes/seeds.ts:42` and `crates/x/y.rs:10-20`.",
      "",
      "Nerd icon \u{f07b} folder, and raw <kbd>html</kbd> stays literal.",
      "",
      "![Build graph](graph.png)",
      "",
      "1. first",
      "2. second",
      "   - nested",
      "",
      "> A quoted line.",
      "",
      "---",
      "",
      "```rust",
      "fn main() { println!(\"sail\"); }",
      "```",
      "",
      "```sh",
      "make test",
      "```",
      "",
      "```mermaid",
      "graph LR",
      "  A[Build] --> B[Test]",
      "```",
      "",
    ]
    MarkdownView(source.joined(separator: "\n"))
  }

  /// One frame of the section `md streamed`: the answer so far, still arriving until the
  /// last frame.
  private static func markdownStreamed(_ answer: String, streaming: Bool) -> some View {
    var view = MarkdownView(answer)
    view.isStreaming = streaming
    return view
  }

  /// The section `md marks`: a prompt with a mention, a command, and a skill marked.
  @ViewBuilder
  private static func markdownMarks() -> some View {
    let marks: [TextSpan] = [span("@ada", .accent), span("ship-it", .code), "review"]
    MarkdownView(
      "Ask @ada to run ship-it on main, then review the notes. See the review skill."
    )
    .marks(marks)
  }

  /// The preview `md`: an answer with each block kind.
  @ViewBuilder
  private static func markdownPreview() -> some View {
    let answer = [
      "# The Change",
      "",
      "## Summary",
      "",
      "| Step | Action | Result |",
      "|---|---|---|",
      "| 1 | Read greet.py | Found `greet`, which returned \"hello \" + name |",
      "| 2 | Edit greet.py | Changed it to return \"hi \" + name |",
      "",
      "The change is **one line**;",
      "see [the docs](https://example.com) and:",
      "",
      "- one of them",
      "- another, with a nested list",
      "  1. first",
      "  2. second",
      "",
      "#### A note",
      "",
      "> A quote.",
      "",
      "```python",
      "def greet(name):",
      "    return \"hi \" + name",
      "```",
    ]
    MarkdownView(answer.joined(separator: "\n"))
  }
}

// MARK: - Code

extension TextPage {
  /// The section `code`: marked lines with a byte range, a path with wrapped lines, no
  /// grammar, and one mark of each tone.
  @ViewBuilder
  private static func code() -> some View {
    Code(
      "local M = {}\n\n"
        + "function M.begin(cfg)\n"
        + "  local lisnr = server.open(cfg.host, cfg.port)\n"
        + "  log(\"ready \" .. cfg.port)\n"
        + "  return lisnr\n"
        + "end\n\n"
        + "return M\n"
    )
    .language("lua")
    .lineNumbers(from: 40)
    .marks([
      CodeMark(line: 43, tone: .error, ranges: [8..<13]),
      CodeMark(line: 45, tone: .warning),
    ])
    Code(
      "local server = require(\"server\")\n"
        + "server.begin({ host = \"127.0.0.1\", port = 8080, tls = false, retries = 3, "
        + "timeout = 30 })\n"
    )
    .path("src/server.lua")
    .lineNumbers()
    .longLines(.wrap)
    Code("no grammar here\n")
    Code("const a = 1\nconst b = 2\nconst c = 3\nconst d = 4\nconst e = 5\nconst f = 6\n")
      .language("ts")
      .lineNumbers(from: 1)
      .marks([
        CodeMark(line: 1, tone: .success),
        CodeMark(line: 2, tone: .info),
        CodeMark(line: 3, tone: .pending),
        CodeMark(line: 4, tone: .muted),
        CodeMark(line: 5, tone: .user),
        CodeMark(line: 6, tone: .neutral),
      ])
  }

  /// The section `code preview`: a block clamped to three lines, and one that shows chosen
  /// lines of a bigger file.
  @ViewBuilder
  private static func codePreviewSection() -> some View {
    Code(
      "fn serve() {\n"
        + "    let cfg = Config::load();\n"
        + "    let server = Server::new(cfg);\n"
        + "    server.run();\n"
        + "    println!(\"done\");\n"
        + "}\n"
    )
    .language("rust")
    .lineNumbers()
    .preview(lines: 3)
    Code("let a = 1;\nlet b = 2;\nlet c = 3;\nlet d = 4;\nlet e = 5;\n")
      .language("rust")
      .lineNumbers([3, 4, 5, 20, 21])
      .lineNumbers(false)
      .marks([CodeMark(line: 20, tone: .accent, ranges: [4..<9])])
  }

  /// The preview `code`: numbered from 10 under its path, a numbered long line that
  /// wraps, and numbers that jump.
  @ViewBuilder
  private static func codePreview() -> some View {
    Code("def greet(name):\n    return \"hi \" + name\n")
      .language("python")
      .path("src/greet.py")
      .lineNumbers(from: 10)
    Code(String(repeating: "a folding line ", count: 12) + "\nthe next line")
      .longLines(.wrap)
      .lineNumbers()
    Code("import os\nimport sys\nprint(sys.argv)")
      .lineNumbers([1, 2, 40])
      .lineNumbers(false)
  }
}

// MARK: - Diff

extension TextPage {
  /// The section `diff`: a unified diff, a split one, hunks given directly, and an empty
  /// one.
  @ViewBuilder
  private static func diff() -> some View {
    Diff(
      "@@ -3,4 +3,4 @@ function begin(cfg)\n"
        + " local port = cfg.port\n"
        + "-local host = cfg.host\n"
        + "+local host = cfg.host or \"127.0.0.1\"\n"
        + " log(\"on \" .. port)\n"
        + " return serve(host, port)\n"
        + "@@ -20,2 +20,3 @@ return {\n"
        + " begin = begin,\n"
        + "+stop = stop,\n"
        + " }\n"
    )
    .path("src/app.lua")
    .diffStyle(.unified)
    Diff(
      "@@ -3,4 +3,4 @@ function begin(cfg)\n"
        + " local port = cfg.port\n"
        + "-local host = cfg.host\n"
        + "+local host = cfg.host or \"127.0.0.1\"\n"
        + " log(\"on \" .. port)\n"
        + " return serve(host, port)\n"
    )
    .path("src/app.lua")
    .diffStyle(.split)
    Diff(
      hunks: [
        DiffHunk(
          oldStart: 1, newStart: 1,
          lines: [
            "-local retries = 1",
            "+local retries = 3",
            " local timeout = 30",
            "\\ No newline at end of file",
          ]),
        DiffHunk(oldStart: 40, newStart: 42, lines: [" end", "+return M"]),
      ]
    )
    .language("lua")
    .diffStyle(.automatic)
    Diff("")
  }
}

// MARK: - ANSIText

extension TextPage {
  /// What a run that draws each harbour's picture prints: green ticks, a red cross and
  /// error, and a bold last line.
  private static let run = [
    "Reading harbours.json: 5 harbours",
    "\u{1B}[32m✓\u{1B}[0m Gull Quay    \u{1B}[32mgreen\u{1B}[0m lamp  tide 3.1 m",
    "\u{1B}[32m✓\u{1B}[0m Old Mole     \u{1B}[31mred\u{1B}[0m lamp    tide 2.4 m",
    "\u{1B}[32m✓\u{1B}[0m Fennick      white lamp  tide 0.9 m",
    "\u{1B}[31m✗\u{1B}[0m Skerry Point",
    "\u{1B}[31mTypeError: 'NoneType' object is not subscriptable\u{1B}[0m",
    "\u{1B}[1mStopped after 3 of 5 pictures\u{1B}[0m",
  ].map { $0 + "\n" }.joined()

  /// The section `ansi`: a build's output clamped to seven lines, every style the terminal
  /// takes at 48 columns, and a log that follows its tail.
  @ViewBuilder
  private static func ansi() -> some View {
    ANSIText(
      "\u{1B}[1;32m   Compiling\u{1B}[0m vale-core v0.9.2\n"
        + "\u{1B}[1;32m   Compiling\u{1B}[0m vale-ui v0.9.2\n"
        + "\u{1B}[1;33mwarning\u{1B}[0m\u{1B}[1m: unused variable: `rate`\u{1B}[0m\n"
        + "  \u{1B}[34m-->\u{1B}[0m src/server.rs:42:9\n"
        + "\u{1B}[1;31merror[E0308]\u{1B}[0m\u{1B}[1m: mismatched types\u{1B}[0m\n"
        + "  \u{1B}[34m-->\u{1B}[0m src/app.rs:17:5\n"
        + "\u{1B}[2mFor more information, see\u{1B}[0m "
        + "\u{1B}]8;;https://doc.rust-lang.org/error_codes/E0308.html\u{1B}\\E0308"
        + "\u{1B}]8;;\u{1B}\\\n"
        + "\u{1B}[1;31merror\u{1B}[0m: could not compile `vale-ui`"
    )
    .preview(lines: 7)
    ANSIText(
      "\u{1B}[1mbold\u{1B}[0m \u{1B}[2mdim\u{1B}[0m \u{1B}[3mitalic\u{1B}[0m "
        + "\u{1B}[4munderline\u{1B}[0m \u{1B}[7mreverse\u{1B}[0m "
        + "\u{1B}[9mstrike\u{1B}[0m\n"
        + "\u{1B}[31mred\u{1B}[0m \u{1B}[32mgreen\u{1B}[0m \u{1B}[33myellow\u{1B}[0m "
        + "\u{1B}[34mblue\u{1B}[0m \u{1B}[35mmagenta\u{1B}[0m \u{1B}[36mcyan\u{1B}[0m\n"
        + "\u{1B}[90mbright black\u{1B}[0m \u{1B}[92mbright green\u{1B}[0m "
        + "\u{1B}[43m\u{1B}[30m on yellow \u{1B}[0m\n"
        + "\u{1B}[38;5;208m256-color orange\u{1B}[0m "
        + "\u{1B}[38;2;255;128;0mtruecolor\u{1B}[0m\n"
        + "carriage\rover\n"
        + "abc\u{08}\u{08}XY\n"
    )
    .columns(48)
    ANSIText(
      "Building vale-ui\n"
        + "compile 10%\rcompile 60%\rcompile 100%\n"
        + "linking\n"
        + "see \u{1B}]8;;https://example.com/build\u{1B}\\the build log"
        + "\u{1B}]8;;\u{1B}\\ for details\n"
        + "step 1 done\n"
        + "step 2 done\n"
        + "step 3 done\n"
        + "step 4 done\n"
        + "step 5 done\n"
        + "step 6 done\n"
        + "step 7 done\n"
        + "finished in 4.2s\n"
    )
    .followsEnd()
    .frame(maxHeight: .lines(6))
  }

  /// The preview `ansi`: a failed build's output with its colors.
  @ViewBuilder
  private static func ansiPreview() -> some View {
    ANSIText(
      "\u{1B}[1;32m   Compiling\u{1B}[0m vale-ui v0.9.2\n"
        + "\u{1B}[1;33mwarning\u{1B}[0m: unused variable: `rate`\n"
        + "\u{1B}[1;31merror[E0308]\u{1B}[0m: mismatched types"
    )
  }
}

// MARK: - DocumentView

extension TextPage {
  /// A plan under review: the Markdown a `doc` takes as its `text`.
  private static let plan =
    "\n## Add greet\n\nWrite `greet(name)` in greet.py.\n\n## Test it\n\nAdd test_greet.py.\n"

  private static func editablePlan() -> DocumentView {
    DocumentView(text: Binding(get: { plan }, set: { _ in })).takingComments()
  }

  private static func jumped(_ document: DocumentView, to heading: Int) -> DocumentView {
    var document = document
    document.jump = DocumentHeadingJump(heading: heading, n: 1)
    return document
  }

  /// The section `doc`: a plan, editable and open to comments.
  @ViewBuilder
  private static func documentView() -> some View {
    editablePlan()
  }

  /// The section `doc read-only`: the plan without `edit` or `comment`, which only reads and
  /// scrolls.
  @ViewBuilder
  private static func documentReadOnly() -> some View {
    DocumentView(plan)
  }

  /// The section `doc comments`: the plan with a comment on each of two quotes, one placed
  /// by its offset and one left to its first occurrence.
  @ViewBuilder
  private static func documentComments() -> some View {
    editablePlan()
      .comments([
        DocumentComment(
          id: "c1", quote: "greet(name)", at: 22,
          note: "Rename it hello(name); the spec says hello."),
        DocumentComment(
          id: "c2", quote: "test_greet.py", note: "Cover an empty name."),
      ])
  }

  /// The section `doc jump`: the plan scrolled so its second heading sits at the top.
  @ViewBuilder
  private static func documentJump() -> some View {
    jumped(editablePlan(), to: 1)
  }
}

// MARK: - Token names of the reference's programs

extension SpanToken {
  private static let hostTokens: [String: Self] = [
    "bashMode": .warning,
    "mdCodeBlock": .monospaced,
    "mdLink": .link,
    "statusLinePath": .path,
    "syntaxKeyword": .info,
    "thinkingXhigh": .error,
    "toolDiffAdded": .inserted,
    "toolTitle": .strong,
  ]

  /// The token `name` that the reference's programs write in their text, drawn as the
  /// reference draws it: a theme name of omp, such as `toolDiffAdded`, as the library's
  /// token it maps to, and any other name as itself.
  public static func host(_ name: String) -> Self {
    hostTokens[name].map { Self(name, drawnAs: $0) } ?? Self(name)
  }
}
