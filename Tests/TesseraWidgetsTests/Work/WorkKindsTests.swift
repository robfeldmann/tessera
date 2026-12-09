import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// The Work page's kinds as the reference lists them, in its order, then `shell`, which the
/// reference does not list, each prop under its wire name beside the kind's.
let workTable: [KindTableRow] = [
  KindTableRow(
    "tool",
    Tool<EmptyView>.self,
    props: [
      TableProp("name", "name", .string),
      TableProp("title", "title", .spans),
      TableProp("target", "target", .spans),
      TableProp(
        "targetKind",
        "targetKind",
        .name,
        names: spelled("command", "path", "pattern", "query", "text")
      ),
      TableProp("href", "href", .string),
      TableProp("meta", "meta", .list),
      TableProp("badges", "badges", .list, fields: SharedSpellings.chipFields),
      TableProp("note", "note", .spans),
      TableProp("exit", "exit", .integer),
      TableProp("status", "status", .name, names: SharedSpellings.workStatus),
      TableProp("age", "age", .integer),
      TableProp("took", "took", .integer),
      TableProp("intent", "intent", .string),
      TableProp("frame", "framed", .name, names: spelled("card", "inline")),
      TableProp("collapsible", "collapsible", .bool),
      TableProp("collapsed", "collapsed", .bool),
      TableProp(
        "preview",
        "preview",
        [.name, .record],
        names: spelled("children"),
        fields: ["{ lines = N }": "lines", "{ tail = N }": "tail"]
      ),
      TableProp("command", "command", .string),
      TableProp("tools", "tools", .list, fields: spelled("id", "keys", "label")),
      TableProp("confirm", "confirm", .name, names: spelled("card", "scopes", "strip")),
      TableProp(
        "ask",
        "ask",
        .record,
        fields: [
          "ask.text": "text", "ask.allow": "allow", "ask.deny": "deny",
          "ask.always": "always", "ask.always: false": "hidesAlways",
          "ask.scopes": "scopes", "ask.scope": "scope",
        ]
      ),
      TableProp(
        "approved",
        "approved",
        .name,
        names: spelled("always", "denied", "once", "session")
      ),
    ],
    common: ["key"]
  ),
  KindTableRow(
    "agent",
    Agent<EmptyView>.self,
    props: [
      TableProp("name", "name", .string),
      TableProp("agent", "agent", .string),
      TableProp("badges", "badges", .list, fields: SharedSpellings.chipFields),
      TableProp("task", "task", .spans),
      TableProp(
        "status",
        "status",
        .name,
        names: spelled(
          "aborted", "done", "failed", "idle", "parked", "pending", "running")
      ),
      TableProp("model", "model", .string),
      TableProp("thinking", "thinking", .name, names: SharedSpellings.spanToken),
      TableProp(
        "stats",
        "stats",
        .record,
        fields: spelled(
          "age", "context", "contextLabel", "cost", "done", "requests", "took", "tokens",
          "tools"
        )
      ),
      TableProp("tool", "tool", .record, fields: spelled("age", "intent", "name")),
      TableProp(
        "retry",
        "retry",
        .record,
        fields: spelled("age", "attempt", "delay", "error", "max")
      ),
      TableProp("depth", "depth", .integer),
      TableProp("collapsible", "collapsible", .bool),
      TableProp("collapsed", "collapsed", .bool),
    ]
  ),
  KindTableRow(
    "trace",
    Trace<EmptyView>.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("card", "rail", "summary")),
      TableProp(
        "lines",
        "lines",
        .list,
        fields: spelled(
          "age", "detail", "icon", "id", "open", "sources", "status", "target", "title",
          "took"
        )
      ),
      TableProp("status", "status", .name, names: SharedSpellings.workStatus),
      TableProp("title", "title", .spans),
      TableProp("summary", "summary", .spans),
      icon,
      TableProp("age", "age", .integer),
      TableProp("took", "took", .integer),
      TableProp("open", "open", .bool),
      TableProp("sources", "sources", .list, fields: spelled("href", "site", "title")),
    ],
    common: ["key"]
  ),
  KindTableRow(
    "stacktrace",
    Stacktrace.self,
    props: [
      TableProp("error", "error", .record, fields: spelled("message", "type")),
      TableProp(
        "frames",
        "frames",
        .list,
        fields: spelled("app", "code", "col", "file", "fn", "line")
      ),
      TableProp("selected", "selected", .integer),
      TableProp("lang", "language", .string),
      TableProp("variant", "variant", .name, names: spelled("frames", "mono", "split")),
    ]
  ),
  KindTableRow(
    "checklist",
    Checklist.self,
    props: [
      TableProp(
        "phases", "phases", .list, fields: spelled("collapsed", "id", "items", "title")),
      TableProp("mode", "mode", .name, names: spelled("full", "hud", "reminder")),
      TableProp("note", "note", .spans),
    ]
  ),
  KindTableRow(
    "message",
    Message<EmptyView, EmptyView>.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("auto", "bubble", "flat")),
      TableProp("side", "side", .name, names: spelled("end", "start")),
      TableProp("author", "author", .string),
      TableProp("time", "time", .string),
      TableProp("continued", "continued", .bool),
      TableProp("reactions", "reactions", .list, fields: spelled("count", "on", "text")),
      TableProp("actions", "actions", .list, fields: SharedSpellings.iconActFields),
      TableProp("reveal", "reveal", .name, names: spelled("always", "hover")),
      TableProp("status", "status", .string),
      TableProp("pending", "pending", .bool),
    ],
    slots: ["avatar": "avatar"],
    common: ["key"]
  ),
  KindTableRow(
    "suggestions",
    Suggestions.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("cards", "chips", "rows")),
      TableProp(
        "items",
        "items",
        .list,
        fields: spelled("detail", "icon", "id", "keys", "text")
      ),
    ]
  ),
  KindTableRow(
    "questions",
    Questions<EmptyView>.self,
    props: [
      TableProp(
        "items",
        "items",
        .list,
        fields: spelled(
          "choices", "description", "id", "multi", "other", "prompt", "required"
        )
      ),
      TableProp("step", "step", .integer),
      TableProp(
        "answers",
        "answers",
        .list,
        fields: ["<question id>": "question", "<answer>": "answer"]
      ),
      TableProp("variant", "variant", .name, names: spelled("inline", "list", "steps")),
      TableProp("hint", "hint", .string),
      TableProp("submit", "submit", .string),
    ]
  ),
  KindTableRow(
    "block",
    Block<EmptyView>.self,
    props: [
      TableProp("cmd", "cmd", .string),
      TableProp("line", "line", .string),
      TableProp("cwd", "cwd", .string),
      TableProp("lens", "lens", .string),
      TableProp("state", "state", .name, names: spelled("done", "running")),
      TableProp("exit", "exit", .integer),
      TableProp("took", "took", .integer),
      TableProp("age", "age", .integer),
    ],
    common: ["key", "role"]
  ),
  KindTableRow(
    "prefs",
    Prefs<EmptyView>.self,
    props: [
      TableProp("title", "title", .string),
      TableProp(
        "pages",
        "pages",
        .list,
        fields: spelled("changed", "disabled", "group", "icon", "id", "label")
      ),
      TableProp("page", "page", .string),
      TableProp("lead", "lead", .string),
      TableProp(
        "sections", "sections", .list, fields: spelled("id", "page", "rows", "title")),
      TableProp("query", "query", .string),
      TableProp("cursor", "cursor", .integer),
      TableProp("focus", "focus", .string),
      TableProp(
        "editing", "editing", .record, fields: spelled("cursor", "draft", "option", "row")
      ),
    ]
  ),
  KindTableRow(
    "shell",
    Shell.self,
    props: [
      TableProp(
        "presentation",
        "presentation",
        [.bool, .integer, .list, .name, .number, .record, .string],
        names: spelled("null"),
        keyed: true
      ),
      TableProp("inspector", "inspector", .bool),
      TableProp("replayEpoch", "replayEpoch", .integer),
      TableProp("liveOrigin", "liveOrigin", .bool),
      TableProp("stream", "stream", .bool),
      TableProp("cwd", "cwd", .string),
      TableProp("lang", "lang", .string),
      TableProp("preview", "preview", .record, fields: spelled("lines")),
      TableProp("steps", "steps", .bool),
      TableProp("focus", "focus", .list),
    ]
  ),
]

/// An icon prop, as every kind that takes one lists it.
private let icon = TableProp(
  "icon",
  "icon",
  [.name, .record],
  names: SharedSpellings.icon,
  fields: SharedSpellings.iconFields
)

/// A tool, as a transcript shows one.
@MainActor
private var tests: some View {
  Tool(
    "bash", title: "Run the tests", status: .running, target: "swift test",
    targetKind: .command
  ) {
    Text("12 passed")
  }
}

/// Views that together set every prop and fill every slot of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    Tool(
      "bash",
      title: "Run the tests",
      status: .ask,
      target: "swift test",
      targetKind: .command
    ) {
      Text("12 passed")
    }
    .href("https://example.com")
    .meta(["3 files", "2s"])
    .badges([Chip("beta", tone: .info, help: "Preview")])
    .note("timed out")
    .exit(1)
    .age(1_200)
    .took(3_400)
    .intent("Run the suite")
    .framed(.card)
    .collapsible()
    .collapsed()
    .preview(.tail(5))
    .command("swift test")
    .tools([ToolButton("rerun", label: "Rerun").keyboardShortcut("r")])
    .confirm(.scopes)
    .ask(
      ToolAsk(
        "Allow this command?",
        allow: "Yes",
        deny: "No",
        always: "Always",
        scopes: [ToolScope("once", label: "Once")],
        scope: "once"
      )
    )
    .approved(.session),
    Tool("read").preview(.children).ask(ToolAsk("Open it?").withoutAlways()),
    Tool("grep").preview(.lines(3)),
    Agent("runner-3", agent: "linux", task: "Build and test main", status: .running) {
      Text("log")
    }
    .badges([Chip("flaky", tone: .warning)])
    .model("anthropic/opus", thinking: .accent)
    .stats(
      AgentStats(
        tools: 14,
        requests: 2,
        done: 0.4,
        context: 0.78,
        contextLabel: "78% of context",
        tokens: 19_400,
        cost: 0.42,
        age: 72_000,
        took: 41_000
      )
    )
    .tool(AgentTool("bash", intent: "Running the test suite", age: 8_000))
    .retry(AgentRetry(attempt: 2, max: 5, delay: 30_000, age: 12_000, error: "429"))
    .depth(1)
    .collapsible()
    .collapsed(),
    Trace(variant: .rail, title: "Reasoning", status: .running, lines: traceLines) {
      Text("the plan")
    }
    .summary("Worked for 12s")
    .icon(.folder)
    .age(500)
    .took(1_200)
    .open()
    .sources([TraceSource(title: "Docs", href: "https://example.com", site: "example")]),
    Stacktrace(
      variant: .split,
      error: StackError(type: "TypeError", message: "x is not a function"),
      frames: [
        StackFrame(fn: "main", file: "app.swift", line: 3, col: 1)
          .app(true)
          .code(StackCode(start: 1, lines: ["let x = 1", "x()"], line: 2))
      ],
      selected: 0,
      language: "swift"
    ),
    Checklist(
      mode: .reminder,
      phases: [
        ChecklistPhase(
          "build",
          title: "Build",
          items: [ChecklistItem("Compile", id: "compile", status: .active, note: "slow")]
        )
        .collapsed()
      ]
    )
    .note("1/3"),
    Message(variant: .bubble, side: .end, author: "Ana", time: "14:02") {
      Text("hi")
    } avatar: {
      Text("A")
    }
    .continued()
    .reactions([MessageReaction("👍", count: 2).on()])
    .actions([IconAct("copy", icon: .folder, help: "Copy")], reveal: .hover)
    .status("Read 14:03")
    .pending(),
    Suggestions(
      [
        SuggestionsItem("Explain it", id: "explain", detail: "why", icon: .folder)
          .keyboardShortcut("1")
      ],
      variant: .rows
    ),
    Questions(
      variant: .steps,
      items: [
        Question(
          id: "color",
          prompt: "Which color?",
          choices: ["red", QuestionChoice(value: "blue", label: "Blue", detail: "Cool")]
        )
        .description("Pick one")
        .multi()
        .other(.placeholder("Another"))
        .required()
      ],
      step: 0,
      answers: ["color": ["red"]],
      hint: "Press a key",
      submit: "Send"
    ),
    Block(
      "git log",
      line: "git log",
      cwd: "~/src",
      lens: "git.log",
      state: .done,
      exit: 0,
      took: 1_500,
      age: 10
    ) {
      Text("a1b2c3 first")
    },
    Prefs(
      title: "Settings",
      pages: [
        PrefsPage("general", label: "General", group: "App", icon: .folder)
          .disabled("Locked")
          .changed(2)
      ],
      page: "general",
      lead: "Tune it",
      sections: [
        PrefsSection(
          id: "editor",
          title: "Editor",
          page: "general",
          rows: [
            PrefsRow("theme", label: "Theme", control: .switch(on: true))
              .hint("Dark or light")
              .warning("Restarts")
              .disabled("Managed")
              .changed()
              .defaultLabel("Dark")
          ]
        )
      ],
      query: "the",
      cursor: 3,
      focus: "theme",
      editing: PrefsEditing(row: "theme", option: "dark", draft: "d", cursor: 1)
    ),
    Shell(["rows": [["detail": "bun run dev", "depth": 0]], "executing": true])
      .inspector()
      .replayEpoch(2)
      .liveOrigin()
      .stream()
      .cwd("~/src")
      .language("zsh")
      .preview(lines: 6)
      .steps()
      .focus(["4294967295:1:2"]),
  ]
}

/// The steps of a trace.
private let traceLines = [
  TraceLine(id: "read", title: "Read", target: "Package.swift")
    .icon(.folder)
    .detail("2 files")
    .status(.done)
    .age(900)
    .took(1_200)
    .open()
    .sources([TraceSource(title: "Docs", href: "https://example.com", site: "example")])
]

@MainActor
@Suite
struct `Work kinds` {
  @Test
  func `every Work kind states and describes the props and slots its page lists`()
    throws
  {
    try checkTable(workTable, page: .work, samples: samples)
  }

  @Test
  func `the Work page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(WorkKinds.kinds) == 11)
  }

  @Test
  func `a tool's title is its description's label and a prop`() throws {
    let description = try #require(describedRoot(tests).viewDescription)
    #expect(description.label == "Run the tests")
    #expect(description.props["title"] == .spans(["Run the tests"]))
  }

  @Test
  func `a tool ask without Always describes it as a flag, never as a false label`() {
    let hidden = ToolAsk("Open it?").withoutAlways().descriptionValue
    #expect(hidden == .record(["text": .string("Open it?"), "hidesAlways": .bool(true)]))
    let labeled = ToolAsk(always: "Forever").descriptionValue
    #expect(labeled == .record(["always": .string("Forever")]))
  }

  @Test
  func `a questionnaire's answers describe in the order of the question ids`() throws {
    let questions = Questions(answers: ["b": "x", "a": ["y", "z"]])
    let description = try #require(describedRoot(questions).viewDescription)
    #expect(
      description.props["answers"]
        == .list([
          .record([
            "question": .string("a"),
            "answer": .record(["many": .list([.string("y"), .string("z")])]),
          ]),
          .record(["question": .string("b"), "answer": .record(["one": .string("x")])]),
        ])
    )
  }

  @Test
  func `a prefs control describes under its factory's name with its flags`() {
    let control = PrefsControl.text(value: "key", placeholder: "Not set").secret()
    #expect(
      control.descriptionValue
        == .record([
          "text": .record(["value": .string("key"), "placeholder": .string("Not set")]),
          "secret": .bool(true),
        ])
    )
  }

  @Test
  func `a tool's fallback box holds its name, its title, and its output at 80 columns`() {
    assertInlineSnapshot(of: drawnText(tests, columns: 80, rows: 4), as: .lines) {
      """
      ┌╌ tool · Run the tests ╌┐
      ╎12 passed               ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a tool's fallback box cuts a long heading to 40 columns`() {
    let long = Tool(
      "bash", title: "Run the whole test suite of every package in the repository"
    ) {
      Text("12 passed")
    }
    assertInlineSnapshot(of: drawnText(long, columns: 40, rows: 4), as: .lines) {
      """
      ┌╌ tool · Run the whole test suite of…╌┐
      ╎12 passed                             ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }
}
