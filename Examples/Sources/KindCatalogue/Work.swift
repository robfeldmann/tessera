import Tessera
@_spi(Kinds) import TesseraWidgets

// The Work page's states, with the sample data of the reference's `work` elements module and
// the Work previews of its preview catalogue, and for `shell`, which the reference does not
// list, the states of omp's recordings of a bash tool.

extension WorkPage {
  /// The states of the Work page's kinds.
  public static var states: [KindState] {
    [
      KindState("tool", "statuses") { toolStatuses() },
      KindState("tool", "targets") { toolTargets() },
      KindState("tool", "approval") { toolApproval() },
      KindState("tool", "answers") { toolAnswers(settled: false) },
      KindState("tool", "answers-step-1") { toolAnswers(settled: true) },
      KindState("tool", "collapse") { toolCollapse() },
      KindState("tool", "preview") { toolPreview() },

      KindState("agent", "statuses") { agentStatuses() },
      KindState("agent", "preview") { agentPreview() },

      KindState("trace", "timeline") { traceTimeline() },
      KindState("trace", "summary") { traceSummary(foldOpen: false) },
      KindState("trace", "summary-step-1") { traceSummaryStep() },
      KindState("trace", "card") { traceCard() },
      KindState("trace", "preview") { tracePreview() },

      KindState("stacktrace", "frames") {
        stacktraceFrames(selected: 0, longStack: true)
      },
      KindState("stacktrace", "frames-step-1") {
        stacktraceFrames(selected: 3, longStack: false)
      },
      KindState("stacktrace", "split") { stacktraceSplit() },
      KindState("stacktrace", "mono") { stacktraceMono() },
      KindState("stacktrace", "preview") { stacktracePreview() },

      KindState("checklist", "default") { checklist() },
      KindState("checklist", "default-step-1") { checklistStep() },

      KindState("message", "auto") { messageAuto() },
      KindState("message", "bubbles") { messageBubbles() },
      KindState("message", "flat") { messageFlat() },
      KindState("message", "preview") { messagePreview() },

      KindState("suggestions", "default") { suggestions() },
      KindState("suggestions", "preview") { suggestionsPreview() },

      KindState("questions", "steps") { questionsSteps() },
      KindState("questions", "steps-step-1") { questionsStepsStep() },
      KindState("questions", "inline") { questionsInline() },
      KindState("questions", "inline-step-1") { questionsInlineStep() },
      KindState("questions", "list") { questionsList() },
      KindState("questions", "preview") { questionsPreview() },

      KindState("block", "default") { block() },
      KindState("block", "default-step-1") { blockStep() },
      KindState("block", "preview") { blockPreview() },

      KindState("prefs", "default") { prefs() },
      KindState("prefs", "default-step-1") { prefsStep() },
      KindState("prefs", "search") { prefsSearch() },
      KindState("prefs", "editing") { prefsEditing() },
      KindState("prefs", "editing-step-1") { prefsEditingStep() },
      KindState("prefs", "preview") { prefsPreview() },

      KindState("shell", "default") { shell() },
      KindState("shell", "running") { shellRunning() },
      KindState("shell", "inspector") { shellInspector() },
      KindState("shell", "zsh-in-folder") { shellZsh() },
    ]
  }

  /// The Work states the kinds cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap("agent", "stats", lacks: "the prop `hovercard`"),
      KindGap("tool", "preview-access", lacks: "the prop `access`"),
      KindGap(
        "tool",
        "preview-shell-running",
        lacks: "a `shell` kind for the run's command child"
      ),
    ]
  }
}

// MARK: - Tool

extension WorkPage {
  /// The section `tool statuses`: one tool per status, and an inline one.
  @ViewBuilder
  private static func toolStatuses() -> some View {
    Col(spacing: .sm) {
      Tool(
        "bash",
        title: "Deploy",
        status: .pending,
        target: "kubectl apply -f k8s/acme-api.yaml",
        targetKind: .command
      )
      .badges([Chip("prod", tone: .info, help: "Production cluster")])
      .age(0)
      Tool(
        "bash",
        title: "Build",
        status: .running,
        target: "cargo build --release 2>&1 | tee acme-build.log",
        targetKind: .command
      ) {
        Ansi("Compiling acme-api v0.4.2\n…")
      }
      .age(4_200)
      Tool(
        "edit",
        title: "Edit",
        status: .done,
        target: "src/deploy/plan.rs:13-36",
        targetKind: .path
      )
      .took(640)
      .meta(["+8 −1"])
      Tool(
        "bash",
        title: "Test",
        status: .error,
        target: "cargo test -p acme-api",
        targetKind: .command
      ) {
        Ansi("test plan::rollback ... \u{1B}[31mFAILED\u{1B}[0m\n…")
      }
      .took(3_100)
      .exit(101)
      .note("2 failed")
      Tool(
        "web",
        title: "Fetch",
        status: .cancelled,
        target: "https://example.com/changelog",
        targetKind: .text
      )
      .href("https://example.com/changelog")
      .note("stopped")
      Tool(
        "ls",
        title: "List",
        status: .done,
        target: "src/deploy",
        targetKind: .path
      ) {
        Text("plan.rs  rollback.rs  mod.rs")
      }
      .framed(.inline)
      .took(120)
    }
  }

  /// The section `tool targets`: one tool per way of drawing a target.
  @ViewBuilder
  private static func toolTargets() -> some View {
    Col(spacing: .sm) {
      Tool(
        "bash",
        title: "Run",
        status: .done,
        target: "git log --oneline -n 5 | grep \"fix\"",
        targetKind: .command
      )
      .took(900)
      .command("git log --oneline -n 5")
      .intent("Show the last five commits")
      .tools([ToolButton("copy", label: "Copy").keyboardShortcut("cmd", "c")])
      Tool(
        "read",
        title: "Read",
        status: .done,
        target: "src/deploy/plan.rs:12",
        targetKind: .path
      )
      .took(40)
      .href("file:///home/dev/acme/src/deploy/plan.rs")
      Tool(
        "grep",
        title: "Search",
        status: .done,
        target: "rollback",
        targetKind: .pattern
      )
      .took(75)
      .meta(["12 matches", "3 files"])
      Tool(
        "web",
        title: "Query",
        status: .running,
        target: "release notes",
        targetKind: .query
      )
      .age(1_500)
      Tool(
        "task",
        title: "Task",
        status: .pending,
        target: [span("Fix ", .strong), span("the build file", .accent)],
        targetKind: .text
      )
      .note("queued")
      Tool(
        "edit",
        title: "Edit",
        status: .done,
        target: "package.json",
        targetKind: .path
      )
      .took(300)
      .meta(["+1 −1", "json"])
      .framed(.inline)
    }
  }

  /// The section `tool approval`: the card with and without Always, the strip, and the
  /// scopes.
  @ViewBuilder
  private static func toolApproval() -> some View {
    Col(spacing: .sm) {
      Tool(
        "bash",
        title: "Deploy",
        status: .ask,
        target: "kubectl delete ns staging",
        targetKind: .command
      )
      .confirm(.card)
      .ask(
        ToolAsk(
          "Delete the staging namespace?",
          allow: "Allow",
          deny: "Deny",
          always: "Always"
        )
      )
      Tool(
        "bash",
        title: "Push",
        status: .ask,
        target: "git push --force origin main",
        targetKind: .command
      )
      .confirm(.card)
      .ask(ToolAsk("Force push to main?", deny: "Deny").withoutAlways())
      Tool(
        "bash",
        title: "Run",
        status: .ask,
        target: "npm publish",
        targetKind: .command
      )
      .confirm(.strip)
      .ask(ToolAsk("Run this command?", allow: "Allow", deny: "Deny"))
      Tool(
        "bash",
        title: "Run",
        status: .ask,
        target: "rm -rf dist coverage",
        targetKind: .command
      )
      .confirm(.scopes)
      .ask(
        ToolAsk(
          "Let bash clear build output?",
          scopes: [
            ToolScope("once", label: "Just this once"),
            ToolScope("session", label: "Until the session ends"),
            ToolScope("repo", label: "Every time, in this repo"),
          ],
          scope: "session"
        )
      )
    }
  }

  /// The section `tool answers`: how a person answered each approval, then the first card
  /// once its approval is answered.
  @ViewBuilder
  private static func toolAnswers(settled: Bool) -> some View {
    if settled {
      Tool(
        "bash",
        title: "Deploy",
        status: .done,
        target: "kubectl delete ns staging",
        targetKind: .command
      )
      .took(5_400)
      .approved(.once)
    } else {
      Col(spacing: .sm) {
        Tool(
          "bash",
          title: "Run",
          status: .done,
          target: "rm -rf dist coverage",
          targetKind: .command
        )
        .took(840)
        .approved(.once)
        Tool(
          "bash",
          title: "Run",
          status: .running,
          target: "npm test",
          targetKind: .command
        )
        .age(900)
        .approved(.session)
        Tool(
          "bash",
          title: "Run",
          status: .done,
          target: "pnpm lint",
          targetKind: .command
        )
        .took(2_100)
        .approved(.always)
        Tool(
          "bash",
          title: "Run",
          status: .cancelled,
          target: "rm -rf /",
          targetKind: .command
        )
        .approved(.denied)
      }
    }
  }

  /// The section `tool collapse`: a folded body clamped to its first lines, to its last
  /// lines, left to its children, and a folded body with no preview.
  @ViewBuilder
  private static func toolCollapse() -> some View {
    Col(spacing: .sm) {
      Tool(
        "bash",
        title: "Logs",
        status: .done,
        target: "kubectl logs deploy/web",
        targetKind: .command
      ) {
        Ansi("line 1\nline 2\nline 3\nline 4\nline 5")
      }
      .took(12_400)
      .collapsible()
      .collapsed()
      .preview(.lines(2))
      .tools([ToolButton("rerun", label: "Rerun")])
      Tool(
        "bash",
        title: "Rollout",
        status: .done,
        target: "kubectl rollout status deploy/api",
        targetKind: .command
      ) {
        Ansi("waiting 1\nwaiting 2\nwaiting 3\nwaiting 4\nready")
      }
      .took(12_400)
      .collapsible()
      .collapsed()
      .preview(.tail(3))
      .tools([ToolButton("copy", label: "Copy"), ToolButton("rerun", label: "Rerun")])
      Tool(
        "read",
        title: "Read",
        status: .done,
        target: "src/deploy/plan.rs",
        targetKind: .path
      ) {
        Code("fn plan() {}\nfn run() {}").language("rust").numbers()
      }
      .took(300)
      .collapsible()
      .preview(.children)
      Tool(
        "bash",
        title: "Check",
        status: .done,
        target: "true",
        targetKind: .command
      ) {
        Text("no output")
      }
      .took(200)
      .collapsible()
      .collapsed()
    }
  }

  /// The preview `tool`: the four states of a tool step, with a folded one that previews
  /// its last lines.
  @ViewBuilder
  private static func toolPreview() -> some View {
    Tool(
      "bash",
      title: "Deploy",
      status: .pending,
      target: "kubectl apply -f k8s/web.yaml",
      targetKind: .command
    )
    .badges([Chip("prod", tone: .info)])
    Tool(
      "bash",
      title: "Build",
      status: .running,
      target: "cargo build --release 2>&1 | tee build.log",
      targetKind: .command
    ) {
      Ansi("\u{1B}[1;32mCompiling\u{1B}[0m stencil")
    }
    .age(4_200)
    Tool(
      "edit",
      title: "Edit",
      status: .done,
      target: "src/deploy/plan.rs:13-36",
      targetKind: .path
    ) {
      Diff(hunks: [
        DiffHunk(
          oldStart: 13,
          newStart: 13,
          lines: [" let plan = load()?;", "-plan.apply()", "+plan.apply(dry)?"]
        )
      ])
      .path("src/deploy/plan.rs")
    }
    .took(640)
    .meta(["+8 −1"])
    Tool(
      "bash",
      title: "Test",
      status: .error,
      target: "cargo test -p deploy",
      targetKind: .command
    ) {
      Ansi("test plan::rollback ... \u{1B}[31mFAILED\u{1B}[0m")
    }
    .took(3_100)
    .exit(101)
    .note("2 failed")
    Tool(
      "grep",
      title: "Grep",
      status: .done,
      target: "TODO",
      targetKind: .pattern
    ) {
      Ansi("a.swift:1: TODO one\nb.swift:2: TODO two\nc.swift:3: TODO three\n")
    }
    .took(12_400)
    .collapsible()
    .collapsed()
    .preview(.tail(2))
  }
}

// MARK: - Agent

extension WorkPage {
  /// The section `agent statuses`: one worker per status, the running one with its model,
  /// stats, and tool.
  @ViewBuilder
  private static func agentStatuses() -> some View {
    Col(spacing: .xs) {
      Agent("runner-1", task: "Wait for a slot", status: .pending)
      Agent(
        "runner-2",
        agent: "linux",
        task: "Build and test the api",
        status: .running
      ) {
        Md("Runs the unit tests first.")
      }
      .model("anthropic/opus", thinking: "thinkingHigh")
      .stats(AgentStats(tools: 14, done: 0.4, context: 0.78, cost: 0.42, age: 72_000))
      .tool(AgentTool("bash", intent: "Running the integration suite", age: 8_000))
      Agent("runner-3", task: "Lint the api package", status: .done)
        .stats(AgentStats(tools: 6, tokens: 19_400, cost: 0.08, took: 41_000))
      Agent("runner-4", agent: "macos", task: "Sign the release binary", status: .failed)
        .badges([Chip("flaky", tone: .warning)])
        .stats(AgentStats(tools: 3, took: 12_000))
      Agent("runner-5", task: "Sync the mirror", status: .aborted)
        .stats(AgentStats(took: 3_000))
      Agent("runner-6", task: "Standing by", status: .idle)
      Agent("runner-7", task: "Paused by the user", status: .parked)
    }
  }

  /// The preview `agent`: a worker holding code and text, which the reference draws as a
  /// kind with no view yet.
  @ViewBuilder
  private static func agentPreview() -> some View {
    Agent("scout") {
      Code("ls -la")
      Text("total 12")
    }
  }
}

// MARK: - Trace

extension WorkPage {
  /// The section `trace timeline`: a rail with a line per kind of step, two opening over
  /// their own content.
  @ViewBuilder
  private static func traceTimeline() -> some View {
    Trace(
      variant: .rail,
      title: "Fixing the manifest",
      status: .running,
      lines: [
        TraceLine(id: "think", title: "Weighed the options")
          .icon(.clock).status(.done).took(5_000),
        TraceLine(id: "v", title: "Ran", target: "node --version")
          .icon(.terminal).status(.done).took(420),
        TraceLine(id: "diff", title: "Ran", target: "git show --stat HEAD")
          .icon(.terminal).status(.done).took(180).open(),
        TraceLine(id: "inst", title: "Failed", target: "pnpm install --filter acme-api")
          .icon(.terminal).status(.error).took(3_100).detail("ERR_PNPM_STALE_LOCKFILE"),
        TraceLine(id: "search", title: "Searching")
          .icon(.search).status(.running).age(1_200),
        TraceLine(id: "src", title: "Checked 2 pages")
          .icon(.globe).status(.done)
          .sources([
            TraceSource(
              title: "pnpm CLI reference",
              href: "https://pnpm.io/cli/install",
              site: "pnpm.io"
            ),
            TraceSource(
              title: "Pinning dependencies in CI",
              href: "https://github.com/pnpm/pnpm/issues/1890",
              site: "github.com"
            ),
          ]),
        TraceLine(id: "queued", title: "Queued step").status(.pending),
      ]
    ) {
      Code("docs/setup.md | 3 ++-\n1 file changed").language("text").id("diff")
      Text("Opening the diff in place.")
    }
    .age(4_000)
  }

  /// The section `trace summary`: a folded summary, a failed one with its step open, and a
  /// live one; `foldOpen` opens the first.
  @ViewBuilder
  private static func traceSummary(foldOpen: Bool) -> some View {
    Trace(variant: .summary, status: .done, lines: summaryLines())
      .took(12_000)
      .open(foldOpen)
    Trace(
      variant: .summary,
      status: .error,
      lines: [
        TraceLine(id: "cmd", title: "Failed", target: "cargo nextest run")
          .icon(.terminal).status(.error).took(1_200).detail("exit 101")
          .sources([
            TraceSource(
              title: "Cargo test",
              href: "https://doc.rust-lang.org/cargo/",
              site: "doc.rust-lang.org"
            )
          ])
      ]
    )
    .summary("Stopped after 12s · 5 steps")
    .took(12_000)
    .open()
    Trace(
      variant: .summary,
      status: .running,
      lines: [TraceLine(id: "live-step", title: "Planning").status(.pending)]
    )
    .summary("Working")
    .age(2_000)
    .open()
  }

  /// The section `trace summary`, after its folded trace opens.
  @ViewBuilder
  private static func traceSummaryStep() -> some View {
    Trace(variant: .summary, status: .done, lines: summaryLines())
      .took(12_000)
      .open()
  }

  private static func summaryLines() -> [TraceLine] {
    [
      TraceLine(id: "a", title: "Searched").icon(.search).status(.done).took(300),
      TraceLine(id: "b", title: "Read", target: "docs/rollback.md")
        .icon(.globe).status(.done),
    ]
  }

  /// The section `trace card`: a running reasoning block with a source, a settled one, a
  /// failed one that is closed, and a queued one.
  @ViewBuilder
  private static func traceCard() -> some View {
    Trace(variant: .card, status: .running) {
      Text("The frozen install fails because the lockfile was not updated.")
    }
    .age(4_000)
    .icon(.lightbulb)
    .open()
    .sources([
      TraceSource(
        title: "pnpm CLI reference",
        href: "https://pnpm.io/cli/install",
        site: "pnpm.io"
      )
    ])
    Trace(variant: .card, title: "Compared two fixes", status: .done) {
      Text("Pinned the version.")
    }
    .took(4_000)
    .open()
    Trace(variant: .card, title: "Reasoning", status: .error) {
      Text("Stopped early.")
    }
    .open(false)
    .sources([])
    Trace(variant: .card, status: .pending)
      .summary("Queued")
      .open(false)
  }

  /// The preview `trace`: a rail mid-run with one line open over its content, a summary,
  /// and a reasoning card.
  @ViewBuilder
  private static func tracePreview() -> some View {
    Trace(
      variant: .rail,
      title: "Fixing the manifest",
      status: .running,
      lines: [
        TraceLine(id: "think", title: "Weighed the options")
          .icon(.clock).status(.done).took(5_000),
        TraceLine(id: "diff", title: "Ran", target: "git show --stat HEAD")
          .icon(.terminal).status(.done).took(180).open(),
        TraceLine(id: "inst", title: "Failed", target: "pnpm install --filter acme-api")
          .icon(.terminal).status(.error).took(3_100).detail("ERR_PNPM_STALE_LOCKFILE"),
        TraceLine(id: "search", title: "Searching")
          .icon(.search).status(.running).age(1_200),
        TraceLine(id: "src", title: "Checked 2 pages")
          .icon(.globe).status(.done)
          .sources([
            TraceSource(
              title: "pnpm CLI reference",
              href: "https://pnpm.io/cli/install",
              site: "pnpm.io"
            ),
            TraceSource(
              title: "Pinning dependencies",
              href: "https://github.com/pnpm/pnpm",
              site: "github.com"
            ),
          ]),
        TraceLine(id: "queued", title: "Queued step").status(.pending),
      ]
    ) {
      Code("docs/setup.md | 3 ++-\n1 file changed").id("diff")
    }
    .age(4_000)
    Trace(variant: .summary, status: .done, lines: summaryLines())
      .took(12_000)
      .open()
    Trace(variant: .card, title: "Compared two fixes", status: .done) {
      Text("The frozen install fails because the lockfile was not updated.")
    }
    .took(4_000)
    .sources([
      TraceSource(title: "pnpm CLI reference", href: "https://pnpm.io/cli/install")
    ])
  }
}

// MARK: - Stacktrace

extension WorkPage {
  /// The section `stacktrace frames`: a card of frames with the application's frames apart
  /// from the library's, and a frame with no function; `longStack: true` draws the
  /// section's five frames, and `false` the step's three frames.
  @ViewBuilder
  private static func stacktraceFrames(selected: Int, longStack: Bool) -> some View {
    Stacktrace(
      variant: .frames,
      error: StackError(
        type: "TypeError",
        message: "Cannot read properties of undefined (reading 'id')"
      ),
      frames: longStack
        ? [
          StackFrame(fn: "resolveUser", file: "src/auth/session.ts", line: 42, col: 13)
            .app(true),
          layerFrame(),
          StackFrame(
            fn: "dispatch",
            file: "node_modules/express/lib/router/route.js",
            line: 137,
            col: 3
          )
          .app(false),
          StackFrame(fn: "main", file: "src/index.ts", line: 8, col: 3).app(true),
          StackFrame(file: "src/anon.ts", line: 1),
        ]
        : [
          StackFrame(fn: "resolveUser", file: "src/auth/session.ts", line: 42, col: 13)
            .app(true),
          layerFrame(),
          StackFrame(fn: "main", file: "src/index.ts", line: 8, col: 3).app(true),
        ],
      selected: selected
    )
  }

  private static func layerFrame() -> StackFrame {
    StackFrame(
      fn: "Layer.handle",
      file: "node_modules/express/lib/router/layer.js",
      line: 95,
      col: 5
    )
    .app(false)
  }

  /// The section `stacktrace split`: the selected frame's source beside the frames, and a
  /// numbered excerpt of a frame with no line marked.
  @ViewBuilder
  private static func stacktraceSplit() -> some View {
    Stacktrace(
      variant: .split,
      error: StackError(type: "TypeError", message: "Cannot read properties of null"),
      frames: [
        StackFrame(fn: "resolveUser", file: "src/auth/session.ts", line: 42, col: 13)
          .code(
            StackCode(
              start: 40,
              lines: [
                "  const session = await load(token);",
                "  if (!session) return null;",
                "  return cache.get(session.account.id);",
                "}",
              ],
              line: 42
            )
          ),
        layerFrame(),
        StackFrame(fn: "main", file: "src/index.ts", line: 8, col: 3).app(true),
      ],
      selected: 0,
      language: "typescript"
    )
    Stacktrace(
      variant: .split,
      error: StackError(type: "panic", message: "index out of bounds"),
      frames: [
        StackFrame(fn: "rollback", file: "src/deploy/plan.rs", line: 21, col: 9)
          .code(StackCode(start: 20, lines: ["let x = steps[i];", "x.undo();"]))
      ],
      language: "rust"
    )
  }

  /// The section `stacktrace mono`: a mono well, and one with no error.
  @ViewBuilder
  private static func stacktraceMono() -> some View {
    Stacktrace(
      variant: .mono,
      error: StackError(type: "TypeError", message: "Cannot read properties of null"),
      frames: [
        StackFrame(fn: "resolveUser", file: "src/auth/session.ts", line: 42, col: 13)
          .app(true),
        layerFrame(),
      ],
      selected: 0
    )
    Stacktrace(
      variant: .mono,
      frames: [StackFrame(fn: "", file: "src/index.ts", line: 3).app(true)]
    )
  }

  /// The preview `stacktrace`: the same trace as frames, split with source, and mono.
  @ViewBuilder
  private static func stacktracePreview() -> some View {
    previewStack(.frames)
    previewStack(.split)
    previewStack(.mono)
  }

  private static func previewStack(_ variant: StacktraceVariant) -> some View {
    Stacktrace(
      variant: variant,
      error: StackError(
        type: "TypeError",
        message: "Cannot read properties of undefined (reading 'id')"
      ),
      frames: [
        StackFrame(fn: "resolveUser", file: "src/auth/session.ts", line: 42, col: 13)
          .code(
            StackCode(
              start: 40,
              lines: [
                "  const session = await load(token);",
                "  if (!session) return null;",
                "  return cache.get(session.account.id);",
                "}",
              ]
            )
          ),
        layerFrame(),
        StackFrame(fn: "main", file: "src/index.ts", line: 8, col: 3),
      ],
      language: "typescript"
    )
  }
}

// MARK: - Checklist

extension WorkPage {
  /// The section `checklist`: the full list in two phases, the HUD, and the reminder.
  @ViewBuilder
  private static func checklist() -> some View {
    Checklist(
      mode: .full,
      phases: [
        ChecklistPhase(
          "build",
          title: "Build",
          items: [
            ChecklistItem("Compile", id: "b1", status: .done),
            ChecklistItem("Test", id: "b2", status: .done),
          ]
        )
        .collapsed(),
        ChecklistPhase(
          "ship",
          title: "Ship",
          items: [
            ChecklistItem("Write the migration notes", id: "s1", status: .done),
            ChecklistItem("Tag the build", id: "s2", status: .active),
            ChecklistItem(
              "Publish",
              id: "s3",
              status: .blocked,
              note: "waiting on review"
            ),
            ChecklistItem("Announce", id: "s4", status: .pending),
            ChecklistItem("Retire the old guide", id: "s5", status: .dropped),
          ]
        ),
      ]
    )
    Checklist(
      mode: .hud,
      phases: [
        ChecklistPhase(
          "hud",
          items: [
            ChecklistItem("Tag the build", id: "h1", status: .active),
            ChecklistItem("Announce", id: "h2", status: .pending),
          ]
        )
      ]
    )
    Checklist(
      mode: .reminder,
      phases: [
        ChecklistPhase(
          "rem",
          title: "Open",
          items: [
            ChecklistItem(
              "Publish", id: "r1", status: .blocked, note: "waiting on review"),
            ChecklistItem("Announce", id: "r2", status: .pending),
          ]
        )
      ]
    )
    .note("reminder 2/3")
  }

  /// The section `checklist`, after the build is tagged.
  @ViewBuilder
  private static func checklistStep() -> some View {
    Checklist(
      mode: .full,
      phases: [
        ChecklistPhase(
          "ship",
          title: "Ship",
          items: [
            ChecklistItem("Tag the build", id: "s2", status: .done),
            ChecklistItem("Publish", id: "s3", status: .active),
          ]
        )
      ]
    )
  }
}

// MARK: - Message

extension WorkPage {
  /// The section `message auto`: a question, an answer with an avatar, reactions and
  /// actions, a continued message, and one still sending.
  @ViewBuilder
  private static func messageAuto() -> some View {
    Col(spacing: .none) {
      Message(variant: .auto, side: .end, author: "Ada", time: "14:01") {
        Md("Why does the deploy fail on staging?")
      }
      .status("Read 14:02")
      .actions([], reveal: .hover)
      Message(variant: .auto, side: .start, author: "omp", time: "14:02") {
        Md("The rollout needs the **staging** secret.")
        Code("kubectl get secret -n staging").language("bash")
      } avatar: {
        Avatar("omp").size(.sm).variant(.square)
      }
      .reactions([MessageReaction("♥", count: 2).on()])
      .actions(
        [
          IconAct("copy"),
          IconAct("retry", help: "Regenerate"),
          IconAct("edit", icon: .pen),
        ],
        reveal: .always
      )
      Message(variant: .auto, side: .start, author: "omp", time: "14:03") {
        Text("Then re-run the apply.")
      } avatar: {
        Avatar("omp").size(.sm).variant(.square)
      }
      .continued()
      .actions([IconAct("more", icon: .more, help: "More")])
      Message(variant: .auto, side: .end, author: "Ada", time: "14:04") {
        Text("Thanks, trying it now.")
      }
      .pending()
      .status("Sending…")
    }
  }

  /// The section `message bubbles`: a messenger thread with continued and pending bubbles.
  @ViewBuilder
  private static func messageBubbles() -> some View {
    Col(spacing: .none) {
      Message(variant: .bubble, side: .start, author: "Omar", time: "14:01") {
        Text("Ship it after the review?")
      } avatar: {
        Avatar("Omar").size(.md).status(.success)
      }
      .reactions([MessageReaction("♥", count: 2)])
      Message(variant: .bubble, side: .start, author: "Omar", time: "14:01") {
        Text("Also add the changelog.")
      }
      .continued()
      .reactions([
        MessageReaction("👍", count: 1),
        MessageReaction("🎉", count: 1).on(),
      ])
      Message(variant: .bubble, side: .end, author: "Ada", time: "14:03") {
        Text("Yes, after the review.")
      }
      .status("Read 14:05")
      Message(variant: .bubble, side: .end, author: "Ada", time: "14:04") {
        Text("Merging now.")
      }
      .continued()
      .pending()
      .actions([IconAct("edit", icon: .pen, help: "Edit")], reveal: .always)
    }
  }

  /// The section `message flat`: a flat thread with large avatars, reactions, and actions.
  @ViewBuilder
  private static func messageFlat() -> some View {
    Col(spacing: .none) {
      Message(variant: .flat, side: .start, author: "Lin", time: "09:12") {
        Text("The lockfile is out of date.")
      } avatar: {
        Avatar("Lin").size(.lg)
      }
      .actions([
        IconAct("reply", icon: .cornerDownRight, help: "Reply"),
        IconAct("copy"),
      ])
      Message(variant: .flat, side: .start, author: "omp", time: "09:14") {
        Md("Regenerated `pnpm-lock.yaml`.")
        Code("pnpm install --lockfile-only").language("bash")
      } avatar: {
        Avatar("omp", icon: .tern).variant(.square).size(.lg)
      }
      .reactions([MessageReaction("✅", count: 1).on(), MessageReaction("👀", count: 0)])
      .actions([], reveal: .hover)
      Message(variant: .flat, side: .end, author: "Ada", time: "09:20") {
        Text("Thanks, merging.")
      }
      .continued()
      .status("Edited")
    }
  }

  /// The preview `message`: a conversation in each of the three looks.
  @ViewBuilder
  private static func messagePreview() -> some View {
    Message(side: .end, author: "Ada", time: "14:01") {
      Md("Why does the deploy fail on staging?")
    }
    .status("Read 14:02")
    Message(author: "omp", time: "14:02") {
      Md("The rollout needs the **staging** secret.")
      Code("kubectl get secret -n staging").language("bash")
    }
    .reactions([MessageReaction("♥", count: 2).on()])
    .actions(
      [IconAct("copy"), IconAct("retry", help: "Regenerate")],
      reveal: .always
    )
    Message(variant: .bubble, side: .start, author: "Omar") {
      Text("Ship it after the review?")
    }
    .reactions([MessageReaction("♥", count: 2), MessageReaction("👍", count: 1).on()])
    Message(variant: .bubble, side: .end, author: "Ada", time: "14:03") {
      Text("Yes, after the review.")
    }
    .status("Read 14:05")
    Message(variant: .flat, author: "Lin", time: "09:12") {
      Text("The lockfile is out of date.")
    }
    .reactions([MessageReaction("✅", count: 1).on()])
    .actions([IconAct("reply", help: "Reply"), IconAct("copy")])
  }
}

// MARK: - Suggestions

extension WorkPage {
  /// The section `suggestions`: chips, rows with their keys, and cards.
  @ViewBuilder
  private static func suggestions() -> some View {
    Col(spacing: .md) {
      Suggestions(
        [
          SuggestionsItem(
            "Explain this failure",
            id: "explain",
            detail: "Reads the stack trace"
          ),
          SuggestionsItem("Add a unit test", id: "test", icon: .check),
          SuggestionsItem("Fix lint", id: "lint"),
        ],
        variant: .chips
      )
      Suggestions(
        [
          SuggestionsItem("Explain this failure", id: "explain-r"),
          SuggestionsItem("Add a test for resolveUser", id: "test-r")
            .keyboardShortcut("cmd", "t"),
          SuggestionsItem("Fix the 2 lint errors", id: "lint-r", detail: "src/user.ts")
            .keyboardShortcut([]),
          SuggestionsItem("Run the suite", id: "run-r", detail: "pnpm test", icon: .run),
        ],
        variant: .rows
      )
      Suggestions(
        [
          SuggestionsItem(
            "Explain the crash",
            id: "explain-c",
            detail: "The lookup returned nothing"
          ),
          SuggestionsItem(
            "Open a PR",
            id: "branch-c",
            detail: "The branch is ahead by 2",
            icon: .branch
          ),
          SuggestionsItem(
            "Summarize",
            id: "plain-c",
            detail: "Short recap of the change"
          ),
        ],
        variant: .cards
      )
    }
  }

  /// The preview `suggestions`: chips, rows, and cards.
  @ViewBuilder
  private static func suggestionsPreview() -> some View {
    Suggestions([
      SuggestionsItem(
        "Explain this failure", id: "explain", detail: "Reads the stack trace"),
      SuggestionsItem("Add a unit test", id: "test"),
      SuggestionsItem("Fix lint", id: "lint"),
    ])
    Suggestions(
      [
        SuggestionsItem("Explain this failure", id: "explain"),
        SuggestionsItem("Add a test for resolveUser", id: "test")
          .keyboardShortcut("cmd", "t"),
        SuggestionsItem("Fix the 2 lint errors", id: "lint", detail: "src/user.ts"),
      ],
      variant: .rows
    )
    Suggestions(
      [
        SuggestionsItem(
          "Explain the crash",
          id: "crash",
          detail: "The lookup returned nothing"
        ),
        SuggestionsItem(
          "Open a PR",
          id: "pr",
          detail: "The branch is ahead by 2",
          icon: .branch
        ),
      ],
      variant: .cards
    )
  }
}

// MARK: - Questions

extension WorkPage {
  /// The direction question every questionnaire of the section `questions steps` opens
  /// with.
  private static func directionQuestion() -> Question {
    Question(
      id: "dir",
      prompt: "Direction",
      choices: [
        QuestionChoice(value: "deleg", label: "Delegation"),
        QuestionChoice(value: "ask", label: "Typed answer"),
      ]
    )
    .required()
  }

  /// The section `questions steps`: a questionnaire at its second question, a free-text
  /// answer beside the choices.
  @ViewBuilder
  private static func questionsSteps() -> some View {
    Questions(
      variant: .steps,
      items: [
        directionQuestion(),
        Question(
          id: "detail",
          prompt: "What should we try first?",
          choices: [
            QuestionChoice(
              value: "deleg",
              label: "Delegation",
              detail: "Hand it to a specialist"
            ),
            QuestionChoice(
              value: "ask",
              label: "Typed answer",
              detail: "Shown while the agent waits"
            ),
          ]
        )
        .description("Choose one, or type your own.")
        .other(.placeholder("Something else…")),
        Question(
          id: "scope",
          prompt: "Scope",
          choices: [
            QuestionChoice(value: "sdk", label: "SDK API", detail: "Typed builders"),
            QuestionChoice(value: "book", label: "Book page", detail: "Reference docs"),
            "Lua helpers",
          ]
        )
        .multi()
        .other(.enabled),
      ],
      step: 1,
      answers: ["dir": "deleg"],
      submit: "Submit"
    ) {
      Input().placeholder("Something else…").id("detail.other")
    }
  }

  /// The section `questions steps`, at its last question with its answers in.
  @ViewBuilder
  private static func questionsStepsStep() -> some View {
    Questions(
      variant: .steps,
      items: [
        directionQuestion(),
        Question(
          id: "detail",
          prompt: "What should we try first?",
          choices: [
            QuestionChoice(value: "deleg", label: "Delegation"),
            QuestionChoice(value: "ask", label: "Typed answer"),
          ]
        )
        .other(.placeholder("Something else…")),
        Question(
          id: "scope",
          prompt: "Scope",
          choices: [
            QuestionChoice(value: "sdk", label: "SDK API"),
            QuestionChoice(value: "book", label: "Book page"),
            "Lua helpers",
          ]
        )
        .multi()
        .required(),
      ],
      step: 2,
      answers: ["dir": "deleg", "detail": "Sidebar mockup", "scope": ["sdk", "book"]],
      submit: "Submit"
    ) {
      Input("Sidebar mockup").cursor(14).id("detail.other")
    }
  }

  private static func environmentQuestion() -> Question {
    Question(
      id: "pick",
      prompt: "Which environment?",
      choices: [
        QuestionChoice(value: "dev", label: "Dev"),
        QuestionChoice(value: "prod", label: "Prod"),
      ]
    )
    .other(.placeholder("Other…"))
  }

  /// The section `questions inline`: one quick question with its hint, and a multiple
  /// choice.
  @ViewBuilder
  private static func questionsInline() -> some View {
    Questions(
      variant: .inline,
      items: [environmentQuestion()],
      answers: ["pick": "dev"],
      hint: "Pick one, or type an answer"
    ) {
      Input().placeholder("Other…").id("pick.other")
    }
    Questions(
      variant: .inline,
      items: [
        Question(
          id: "checks", prompt: "Which checks?", choices: ["lint", "test", "build"]
        )
        .multi()
        .required()
      ],
      answers: ["checks": ["lint", "build"]]
    )
  }

  /// The section `questions inline`, after the other answer is picked.
  @ViewBuilder
  private static func questionsInlineStep() -> some View {
    Questions(
      variant: .inline,
      items: [environmentQuestion()],
      answers: ["pick": "prod"]
    ) {
      Input().placeholder("Other…").id("pick.other")
    }
  }

  /// The section `questions list`: every question at once, with a free-text answer.
  @ViewBuilder
  private static func questionsList() -> some View {
    Questions(
      variant: .list,
      items: [
        Question(
          id: "direction",
          prompt: "Direction",
          choices: [
            QuestionChoice(value: "deleg", label: "Delegation"),
            QuestionChoice(value: "ask", label: "Typed answer"),
          ]
        ),
        Question(
          id: "detail",
          prompt: "How long should it be?",
          choices: [
            QuestionChoice(value: "flow", label: "Full walkthrough"),
            QuestionChoice(value: "sketch", label: "Sketch"),
          ]
        )
        .description("Choose one, or type your own.")
        .other(.placeholder("Describe it…")),
        Question(id: "scope", prompt: "Scope", choices: ["SDK", "Book", "Tests"])
          .multi(),
        Question(
          id: "deadline",
          prompt: "Deadline",
          choices: [QuestionChoice(value: "week", label: "This week")]
        )
        .required()
        .other(.enabled),
      ],
      step: 1,
      answers: ["direction": "deleg", "detail": "Full walkthrough"],
      submit: "Submit"
    ) {
      Input().placeholder("Describe it…").id("detail.other")
    }
  }

  /// The preview `questions`: a questionnaire as steps, inline, and as a list.
  @ViewBuilder
  private static func questionsPreview() -> some View {
    Questions(
      items: [
        directionQuestion(),
        Question(
          id: "scope",
          prompt: "Scope",
          choices: [
            QuestionChoice(
              value: "sdk", label: "SDK API", detail: "The TypeScript package"),
            QuestionChoice(value: "book", label: "Book page"),
            "Lua helpers",
          ]
        )
        .description("Pick any.")
        .multi(),
      ],
      step: 1,
      answers: ["dir": "deleg"]
    )
    Questions(
      variant: .inline,
      items: [environmentQuestion()],
      answers: ["pick": "prod"]
    )
    Questions(
      variant: .list,
      items: [
        Question(
          id: "direction",
          prompt: "Direction",
          choices: [
            QuestionChoice(value: "deleg", label: "Delegation"),
            QuestionChoice(value: "ask", label: "Typed answer"),
          ]
        ),
        Question(
          id: "detail",
          prompt: "How long should it be?",
          choices: [
            QuestionChoice(value: "flow", label: "Full walkthrough"),
            QuestionChoice(value: "sketch", label: "Sketch"),
          ]
        ),
        Question(id: "scope", prompt: "Scope", choices: ["SDK", "Book"])
          .multi()
          .required(),
      ],
      step: 1,
      answers: ["direction": "deleg"]
    )
  }
}

// MARK: - Block

extension WorkPage {
  /// The section `block`: a finished command with its lens view and raw output, and a
  /// running one that follows its output.
  @ViewBuilder
  private static func block() -> some View {
    Block(
      "kubectl get pods --all-namespaces",
      line: "kubectl get pods --all-namespaces",
      cwd: "/home/dev/acme",
      lens: "plugin.k8s.get",
      state: .done,
      exit: 1,
      took: 2_400,
      age: 2_400
    ) {
      Col(spacing: .sm) {
        Text("api-gateway: 2 of 3 ready").tone(.warning)
      }
      Ansi(
        "NAMESPACE  NAME       READY\nacme       api-1      1/1\nacme       api-2      0/1"
      )
      .cols(80)
    }
    .role("lens.plugin.k8s.get")
    Block(
      "git log --oneline", line: "git log --oneline", lens: "git.log", state: .running
    ) {
      Ansi("a1b2c3 Fix rollback").follow()
    }
  }

  /// The section `block`, once the command has finished.
  @ViewBuilder
  private static func blockStep() -> some View {
    Block(
      "kubectl get pods --all-namespaces",
      line: "kubectl get pods --all-namespaces",
      lens: "plugin.k8s.get",
      state: .done,
      exit: 0,
      took: 2_400
    ) {
      Ansi("acme  api-1  1/1")
    }
  }

  /// The preview `block`: a finished command with its lens view, one that failed, and a
  /// running one.
  @ViewBuilder
  private static func blockPreview() -> some View {
    Block(
      "kubectl get pods --all-namespaces",
      lens: "plugin.k8s.get",
      state: .done,
      exit: 1,
      took: 2_400
    ) {
      Col {
        Text("api-gateway: 2 of 3 ready").tone(.warning)
      }
      .id("native")
      Ansi("NAMESPACE  NAME   READY\nacme       api-1  1/1").id("raw")
    }
    Block("git log --oneline", lens: "git.log", state: .running) {
      Ansi("a1b2c3 Fix rollback").id("raw")
    }
  }
}

// MARK: - Prefs

extension WorkPage {
  private static func generalPages() -> [PrefsPage] {
    [
      PrefsPage("general", label: "General", group: "Deploy", icon: .sliders),
      PrefsPage("targets", label: "Targets", group: "Deploy", icon: .server).changed(2),
    ]
  }

  /// The section `prefs`: a settings page with a row for every kind of control, with the
  /// preview and editor children placed by role.
  @ViewBuilder
  private static func prefs() -> some View {
    Prefs(
      title: "Release settings",
      pages: generalPages()
        + [
          PrefsPage("keys", label: "Shortcuts", group: "Help", icon: .keyboard)
            .disabled("Needs a plan")
        ],
      page: "general",
      lead: "Pick the target for each push.",
      sections: [
        PrefsSection(
          id: "run",
          title: "Runs",
          page: "general",
          rows: [
            PrefsRow(
              "auto",
              label: "Release on merge",
              control: .switch(on: true)
            )
            .hint("Each merge to main starts a release."),
            PrefsRow(
              "env",
              label: "Environment",
              control: .choice(
                value: "prod",
                options: [
                  PrefsOption("dev", label: "Dev", detail: "Local targets"),
                  PrefsOption("staging", label: "Staging"),
                  PrefsOption("prod", label: "Prod"),
                ],
                style: .segmented
              )
            )
            .changed()
            .defaultLabel("Dev"),
            PrefsRow(
              "region",
              label: "Region",
              control: .choice(
                value: "eu-west-1",
                options: [
                  PrefsOption("eu-west-1", label: "eu-west-1", detail: "Ireland"),
                  PrefsOption("us-east-1", label: "us-east-1", detail: "Virginia"),
                ],
                style: .menu
              )
              .mono()
            )
            .warning("eu-west-1 is nearly at capacity"),
            PrefsRow(
              "theme",
              label: "Theme",
              control: .choice(
                value: "dark",
                options: [
                  PrefsOption("dark", label: "Dark"),
                  PrefsOption("light", label: "Light"),
                ],
                style: .auto
              )
            ),
            PrefsRow(
              "jobs",
              label: "Concurrent jobs",
              control: .number(value: 4, min: 1, max: 8, step: 1)
            ),
            PrefsRow(
              "retention",
              label: "Keep logs",
              control: .number(
                value: 2,
                min: 0,
                max: 3,
                step: 1,
                labels: [0: "Never", 1: "One week", 2: "One month", 3: "Forever"]
              )
            ),
            PrefsRow(
              "bytes",
              label: "Cache size",
              control: .number(value: 512, min: 0, max: 4_096, step: 128, unit: "MB")
            )
            .disabled("Managed by your admin"),
            PrefsRow(
              "token",
              label: "API token",
              control: .text(value: "sk-live-4f9a2c", placeholder: "Not set").secret()
            ),
            PrefsRow(
              "host",
              label: "Host",
              control: .text(value: "deploy.example.com").mono()
            ),
            PrefsRow(
              "notify",
              label: "Notify",
              control: .multi(
                values: ["slack", "email"],
                options: [
                  PrefsOption("slack", label: "Slack"),
                  PrefsOption("email", label: "Email"),
                  PrefsOption("pager", label: "Pager"),
                ]
              )
            ),
            PrefsRow(
              "order",
              label: "Check order",
              control: .multi(
                values: ["lint", "test"],
                options: [
                  PrefsOption("lint", label: "Lint"),
                  PrefsOption("test", label: "Test"),
                  PrefsOption("build", label: "Build"),
                ]
              )
              .ordered()
            )
            .hint("Drag to reorder."),
            PrefsRow(
              "shortcut",
              label: "Open settings",
              control: .keys([["cmd", ","], ["shift", "p"]])
            ),
            PrefsRow(
              "logs",
              label: "Purge logs",
              control: .action(act: "clear-logs", label: "Clear")
            )
            .hint("Removes the logs of completed runs."),
          ]
        )
      ],
      focus: "env"
    ) {
      Text("Saved 14:02").role("omp.prefs.preview.status")
      Text("Editor placeholder").role("omp.prefs.editor")
    }
  }

  /// The section `prefs`, on its second page.
  @ViewBuilder
  private static func prefsStep() -> some View {
    Prefs(
      title: "Release settings",
      pages: generalPages(),
      page: "targets",
      sections: [
        PrefsSection(
          id: "targets",
          title: "Targets",
          rows: [
            PrefsRow(
              "env",
              label: "Environment",
              control: .choice(
                value: "prod",
                options: [
                  PrefsOption("dev", label: "Dev"),
                  PrefsOption("prod", label: "Prod"),
                ],
                style: .menu
              )
            )
            .changed()
            .defaultLabel("Dev")
          ]
        )
      ]
    )
  }

  /// The section `prefs search`: a query over the settings, with the caret in the field.
  @ViewBuilder
  private static func prefsSearch() -> some View {
    Prefs(
      title: "Settings",
      pages: [PrefsPage("general", label: "General", group: "Deploy", icon: .sliders)],
      sections: [
        PrefsSection(
          id: "auth",
          title: "Credentials",
          page: "general",
          rows: [
            PrefsRow(
              "token",
              label: "API token",
              control: .text(value: "", placeholder: "Not set").secret()
            )
            .hint("Stored in the keychain.")
          ]
        )
      ],
      query: "token",
      cursor: 5
    )
  }

  private static func networkSection() -> PrefsSection {
    PrefsSection(
      id: "net",
      title: "Network",
      rows: [
        PrefsRow(
          "host",
          label: "Host",
          control: .text(value: "deploy.example.com").mono()
        ),
        regionRow(),
      ]
    )
  }

  private static func regionRow() -> PrefsRow {
    PrefsRow(
      "region",
      label: "Region",
      control: .choice(
        value: "us-east-1",
        options: [
          PrefsOption("eu-west-1", label: "eu-west-1"),
          PrefsOption("us-east-1", label: "us-east-1"),
        ],
        style: .menu
      )
    )
  }

  /// The section `prefs editing`: a text row being edited with the keyboard.
  @ViewBuilder
  private static func prefsEditing() -> some View {
    Prefs(
      title: "Settings",
      pages: [PrefsPage("general", label: "General", icon: .sliders)],
      page: "general",
      sections: [networkSection()],
      editing: PrefsEditing(row: "host", draft: "deploy.acme.io", cursor: 4)
    )
  }

  /// The section `prefs editing`, with a menu row open on its option.
  @ViewBuilder
  private static func prefsEditingStep() -> some View {
    Prefs(
      title: "Settings",
      pages: [PrefsPage("general", label: "General", icon: .sliders)],
      page: "general",
      sections: [PrefsSection(id: "net", title: "Network", rows: [regionRow()])],
      editing: PrefsEditing(row: "region", option: "eu-west-1")
    )
  }

  /// The preview `prefs`: a settings page with a control of each kind.
  @ViewBuilder
  private static func prefsPreview() -> some View {
    Prefs(
      title: "Deploy settings",
      pages: [
        PrefsPage("general", label: "General", group: "Deploy", icon: .sliders),
        PrefsPage("targets", label: "Targets", group: "Deploy", icon: .server).changed(2),
        PrefsPage("keys", label: "Shortcuts", icon: .keyboard),
      ],
      page: "general",
      lead: "How and where your pushes deploy.",
      sections: [
        PrefsSection(
          id: "run",
          title: "Runs",
          rows: [
            PrefsRow("auto", label: "Deploy on push", control: .switch(on: true))
              .hint("Every push to main starts a deploy."),
            PrefsRow(
              "env",
              label: "Environment",
              control: .choice(
                value: "prod",
                options: [
                  PrefsOption("dev", label: "Dev"),
                  PrefsOption("staging", label: "Staging"),
                  PrefsOption("prod", label: "Prod"),
                ]
              )
            )
            .changed()
            .defaultLabel("Dev"),
            PrefsRow(
              "jobs",
              label: "Parallel jobs",
              control: .number(value: 4, min: 1, max: 8)
            ),
            PrefsRow(
              "token",
              label: "API token",
              control: .text(value: "secret").secret()
            ),
            PrefsRow(
              "notify",
              label: "Notify",
              control: .multi(
                values: ["slack", "email"],
                options: [
                  PrefsOption("slack", label: "Slack"),
                  PrefsOption("email", label: "Email"),
                  PrefsOption("pager", label: "Pager"),
                ]
              )
            ),
            PrefsRow(
              "clear",
              label: "Clear logs",
              control: .action(act: "clear-logs", label: "Clear")
            )
            .hint("Deletes the logs of finished runs."),
            PrefsRow("open", label: "Open settings", control: .keys([["cmd", ","]])),
          ]
        )
      ],
      focus: "env"
    )
  }
}

// MARK: - Shell

extension WorkPage {
  /// The segments of one statement of a command: a command word and its arguments, each in
  /// the style the producer's analysis gives it, over the statement's source range.
  private static func shellSegments(_ command: String, node: String) -> JSONValue {
    let words = command.split(separator: " ").map(String.init)
    var segments: [JSONValue] = []
    var offset = 0
    for (index, word) in words.enumerated() {
      if index > 0 {
        segments.append(
          [
            "text": " ", "node": .string(node),
            "range": [0, .integer(command.utf16.count)],
          ])
        offset += 1
      }
      segments.append([
        "text": .string(word),
        "style": index == 0 ? "cmd" : "arg",
        "node": .string(node),
        "range": [.integer(offset), .integer(offset + word.utf16.count)],
      ])
      offset += word.utf16.count
    }
    return .array(segments)
  }

  /// The presentation omp sends for `command`: one row for each of `statements`, the
  /// first of them running when `active` names it, and the replay `timeline`.
  private static func shellPresentation(
    statements: [String],
    active: Int? = nil,
    executing: Bool = true,
    split: Bool = false,
    timeline: JSONValue = ["length": 0, "cursor": 0, "elapsedNs": 0, "durationNs": 0]
  ) -> JSONValue {
    let rows: [JSONValue] = statements.enumerated().map { index, statement in
      [
        "id": .string("row-4294967295:1:\(index + 2)-\(index)"),
        "depth": 0,
        "node": .string("4294967295:1:\(index + 2)"),
        "range": [0, .integer(statement.utf16.count)],
        "active": .bool(index == active),
        "role": "stmt",
        "segments": shellSegments(statement, node: "4294967295:1:\(index + 2)"),
        "effects": [],
        "detail": .string(statement),
      ]
    }
    return [
      "preferences": [
        "view": "pseudo",
        "layers": [
          "color": true, "inline": true, "idioms": true, "effects": true, "unwrap": true,
        ],
        "split": .bool(split),
        "playing": false,
        "speed": 1,
        "expandedNodes": [],
      ],
      "rows": .array(rows),
      "original": split ? .array(rows) : [],
      "output": "",
      "running": .bool(active != nil),
      "executing": .bool(executing),
      "watches": [],
      "timeline": timeline,
    ]
  }

  /// The section `shell default`: the command `bun run dev` of omp's service recording, as
  /// it is sent while its text streams in, clamped to six lines.
  @ViewBuilder
  private static func shell() -> some View {
    Shell(shellPresentation(statements: ["bun run dev"]))
      .language("bash")
      .replayEpoch(0)
      .stream()
      .preview(lines: 6)
      .steps()
  }

  /// The section `shell running`: a command of two statements once it executes, the first
  /// of them running, which the producer marks as seen live and no longer streaming.
  @ViewBuilder
  private static func shellRunning() -> some View {
    Shell(
      shellPresentation(
        statements: ["sleep 0.3", "echo ok"],
        active: 0,
        timeline: ["length": 4, "cursor": 1, "elapsedNs": 300_000_000, "durationNs": 0]
      )
    )
    .language("bash")
    .replayEpoch(0)
    .liveOrigin()
    .preview(lines: 6)
    .steps()
  }

  /// The section `shell inspector`: the same command in the focused inspector, split into
  /// its original and its pseudo rows, with the first step named as the one whose output
  /// shows.
  @ViewBuilder
  private static func shellInspector() -> some View {
    Shell(
      shellPresentation(
        statements: ["sleep 0.3", "echo ok"],
        split: true,
        timeline: ["length": 4, "cursor": 2, "elapsedNs": 600_000_000, "durationNs": 0]
      )
    )
    .inspector()
    .replayEpoch(1)
    .liveOrigin()
    .steps()
    .focus(["4294967295:1:2"])
  }

  /// The section `shell zsh-in-folder`: a command of the zsh language that ran in another
  /// folder than the project's.
  @ViewBuilder
  private static func shellZsh() -> some View {
    Shell(shellPresentation(statements: ["print $PWD"], executing: false))
      .language("zsh")
      .cwd("~/src/app")
  }
}
