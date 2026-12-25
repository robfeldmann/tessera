import Tessera
@_spi(Kinds) import TesseraWidgets

// The Work page's states, with the sample data of the reference's `work` elements module and
// the Work previews of its preview catalogue.

extension WorkPage {
  /// The states of the Work page's kinds.
  public static var states: [KindState] {
    [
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

      KindState("questions", "steps") { questionsSteps() },
      KindState("questions", "steps-step-1") { questionsStepsStep() },
      KindState("questions", "inline") { questionsInline() },
      KindState("questions", "inline-step-1") { questionsInlineStep() },
      KindState("questions", "list") { questionsList() },
      KindState("questions", "preview") { questionsPreview() },
    ]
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
        message: "Cannot destructure property 'price' of 'undefined'"
      ),
      frames: longStack
        ? [
          StackFrame(fn: "resolveCart", file: "src/shop/session.ts", line: 42, col: 13)
            .app(true),
          layerFrame(),
          StackFrame(
            fn: "dispatch",
            file: "node_modules/brellop/lib/router/route.js",
            line: 137,
            col: 3
          )
          .app(false),
          StackFrame(fn: "main", file: "src/serve.ts", line: 8, col: 3).app(true),
          StackFrame(file: "src/anon.ts", line: 1),
        ]
        : [
          StackFrame(fn: "resolveCart", file: "src/shop/session.ts", line: 42, col: 13)
            .app(true),
          layerFrame(),
          StackFrame(fn: "main", file: "src/serve.ts", line: 8, col: 3).app(true),
        ],
      selected: selected
    )
  }

  private static func layerFrame() -> StackFrame {
    StackFrame(
      fn: "Stage.handle",
      file: "node_modules/brellop/lib/router/stage.js",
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
      error: StackError(type: "TypeError", message: "The session has a null account"),
      frames: [
        StackFrame(fn: "resolveCart", file: "src/shop/session.ts", line: 42, col: 13)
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
        StackFrame(fn: "main", file: "src/serve.ts", line: 8, col: 3).app(true),
      ],
      selected: 0,
      language: "typescript"
    )
    Stacktrace(
      variant: .split,
      error: StackError(type: "panic", message: "index out of bounds"),
      frames: [
        StackFrame(fn: "rollback", file: "src/baking/plan.rs", line: 21, col: 9)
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
      error: StackError(type: "TypeError", message: "The session has a null account"),
      frames: [
        StackFrame(fn: "resolveCart", file: "src/shop/session.ts", line: 42, col: 13)
          .app(true),
        layerFrame(),
      ],
      selected: 0
    )
    Stacktrace(
      variant: .mono,
      frames: [StackFrame(fn: "", file: "src/serve.ts", line: 3).app(true)]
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
        message: "Cannot destructure property 'price' of 'undefined'"
      ),
      frames: [
        StackFrame(fn: "resolveCart", file: "src/shop/session.ts", line: 42, col: 13)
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
        StackFrame(fn: "main", file: "src/serve.ts", line: 8, col: 3),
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

// MARK: - Questions

extension WorkPage {
  /// The direction question every questionnaire of the section `questions steps` opens
  /// with.
  private static func directionQuestion() -> Question {
    Question(
      id: "dir",
      prompt: "Direction",
      choices: [
        QuestionChoice(value: "deliveries", label: "Deliveries"),
        QuestionChoice(value: "orders", label: "Phone orders"),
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
              value: "deliveries",
              label: "Deliveries",
              detail: "Book a rider to take it"
            ),
            QuestionChoice(
              value: "orders",
              label: "Phone orders",
              detail: "Callers order over the line"
            ),
          ]
        )
        .description("Choose one, or type your own.")
        .other(.placeholder("Something else…")),
        Question(
          id: "scope",
          prompt: "Scope",
          choices: [
            QuestionChoice(value: "recipes", label: "Recipes", detail: "Photos & steps"),
            QuestionChoice(value: "shop", label: "Shop page", detail: "Hours and menu"),
            "Party packs",
          ]
        )
        .multi()
        .other(.enabled),
      ],
      step: 1,
      answers: ["dir": "deliveries"],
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
            QuestionChoice(value: "deliveries", label: "Deliveries"),
            QuestionChoice(value: "orders", label: "Phone orders"),
          ]
        )
        .other(.placeholder("Something else…")),
        Question(
          id: "scope",
          prompt: "Scope",
          choices: [
            QuestionChoice(value: "recipes", label: "Recipes"),
            QuestionChoice(value: "shop", label: "Shop page"),
            "Party packs",
          ]
        )
        .multi()
        .required(),
      ],
      step: 2,
      answers: [
        "dir": "deliveries", "detail": "Window display", "scope": ["recipes", "shop"],
      ],
      submit: "Submit"
    ) {
      Input("Window display").cursor(14).id("detail.other")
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
            QuestionChoice(value: "deliveries", label: "Deliveries"),
            QuestionChoice(value: "orders", label: "Phone orders"),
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
        Question(id: "scope", prompt: "Scope", choices: ["Web", "Shop", "Tests"])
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
      answers: ["direction": "deliveries", "detail": "Full walkthrough"],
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
              value: "recipes", label: "Recipes", detail: "Cards with photo steps"),
            QuestionChoice(value: "shop", label: "Shop page"),
            "Party packs",
          ]
        )
        .description("Pick any.")
        .multi(),
      ],
      step: 1,
      answers: ["dir": "deliveries"]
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
            QuestionChoice(value: "deliveries", label: "Deliveries"),
            QuestionChoice(value: "orders", label: "Phone orders"),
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
        Question(id: "scope", prompt: "Scope", choices: ["Web", "Shop"])
          .multi()
          .required(),
      ],
      step: 1,
      answers: ["direction": "deliveries"]
    )
  }
}
