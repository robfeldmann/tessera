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
    ] + stacktraceStates + [
      KindState("checklist", "default") { checklist() },
      KindState("checklist", "default-step-1") { checklistStep() },
      KindState("checklist", "dropped") { checklistDropped().inert() },
      KindState("checklist", "hud") { checklistCapsule().inert() },
      KindState("checklist", "hud-focused") { checklistCapsule() },
      KindState("checklist", "hud-open", rows: 11) { checklistCapsuleAtTheFoot() },
      KindState("checklist", "long") { checklistLong() },
      KindState("checklist", "marking") { checklistMarking().inert() },
      KindState("checklist", "mono") { checklistWithCapsule().inert() },
      KindState("checklist", "plain") { checklistPlain() },
      KindState("checklist", "reminder") { checklistReminder().inert() },
      KindState("checklist", "reminder-focused") { checklistReminder() },
      KindState("checklist", "short") { checklistShort() },

      KindState("message", "auto", contentCharacters: "♥") { messageAuto() },
      KindState("message", "bubbles", contentCharacters: "♥👍🎉") { messageBubbles() },
      KindState("message", "flat", contentCharacters: "✅👀") { messageFlat() },
      KindState("message", "long-words") { messageLongWords() },
      KindState("message", "preview", contentCharacters: "♥👍✅") { messagePreview() },
      KindState("message", "sending") { messageSending() },
      KindState("message", "thread") { messageThread() },

      KindState("questions", "disabled", contentCharacters: "…") {
        questionsList().disabledContent()
      },
      KindState("questions", "required") { questionsRequired() },
      KindState("questions", "steps", contentCharacters: "…") { questionsSteps() },
      KindState("questions", "steps-step-1") { questionsStepsStep() },
      KindState("questions", "inline", contentCharacters: "…") { questionsInline() },
      KindState("questions", "inline-step-1", contentCharacters: "…") {
        questionsInlineStep()
      },
      KindState("questions", "list", contentCharacters: "…") { questionsList() },
      KindState("questions", "preview", contentCharacters: "…") { questionsPreview() },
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
    .stacktraceStyle(.split)
    Stacktrace(
      error: StackError(type: "panic", message: "index out of bounds"),
      frames: [
        StackFrame(fn: "rollback", file: "src/baking/plan.rs", line: 21, col: 9)
          .code(StackCode(start: 20, lines: ["let x = steps[i];", "x.undo();"]))
      ],
      language: "rust"
    )
    .stacktraceStyle(.split)
  }

  /// The section `stacktrace mono`: a mono well, and one with no error.
  @ViewBuilder
  private static func stacktraceMono() -> some View {
    Stacktrace(
      error: StackError(type: "TypeError", message: "The session has a null account"),
      frames: [
        StackFrame(fn: "resolveCart", file: "src/shop/session.ts", line: 42, col: 13)
          .app(true),
        layerFrame(),
      ],
      selected: 0
    )
    .stacktraceStyle(.mono)
    Stacktrace(frames: [StackFrame(fn: "", file: "src/serve.ts", line: 3).app(true)])
      .stacktraceStyle(.mono)
  }

  /// The preview `stacktrace`: the same trace as frames, split with source, and mono.
  @ViewBuilder
  private static func stacktracePreview() -> some View {
    previewStack(.frames)
    previewStack(.split)
    previewStack(.mono)
  }

  private static func previewStack(_ style: StacktraceStyle) -> some View {
    Stacktrace(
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
    .stacktraceStyle(style)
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

// MARK: - Checklist, marking

extension WorkPage {
  private static var readTheWork: ChecklistPhase {
    ChecklistPhase(
      "read",
      title: "Read the work",
      items: [
        ChecklistItem("Open the five harbours", id: "r1", status: .done),
        ChecklistItem("Read Noor's report", id: "r2", status: .done),
        ChecklistItem("Read last term's comment", id: "r3", status: .done),
      ]
    )
  }

  private static var chooseAMark: ChecklistItem {
    ChecklistItem(
      "Choose a mark",
      id: "m3",
      status: .blocked,
      note: "Question 4 has no answer yet"
    )
  }

  /// The marking of Harbour Lights, part of the way through, as the capsule counts it.
  private static var marking: [ChecklistPhase] {
    [
      readTheWork,
      ChecklistPhase(
        "mark",
        title: "Mark it",
        items: [
          ChecklistItem("Run draw.py", id: "m1", status: .done),
          ChecklistItem("Comment on the report", id: "m2", status: .active),
          chooseAMark,
          ChecklistItem("Write the note to Noor", id: "m4"),
        ]
      ),
      ChecklistPhase(
        "send",
        title: "Send it back",
        items: [
          ChecklistItem("Attach the marked report", id: "s1"),
          ChecklistItem("Print a copy for the folder", id: "s2"),
        ]
      ),
    ]
  }

  /// The marking with its printed copy no longer wanted, and the steps of the first phase
  /// written out.
  private static var markingWithADroppedStep: [ChecklistPhase] {
    [
      readTheWork,
      ChecklistPhase(
        "mark",
        title: "Mark it",
        items: [
          ChecklistItem("Run draw.py on all five harbours", id: "m1", status: .done),
          ChecklistItem("Comment on the report", id: "m2", status: .active),
          chooseAMark,
          ChecklistItem("Write the note to Noor", id: "m4"),
        ]
      ),
      ChecklistPhase(
        "send",
        title: "Send it back",
        items: [
          ChecklistItem("Attach the marked report", id: "s1"),
          ChecklistItem("Print a copy for the folder", id: "s2", status: .dropped),
        ]
      ),
    ]
  }

  /// The whole list: a finished phase, a step of each status, and a dropped step.
  private static func checklistMarking() -> some View {
    Checklist(phases: markingWithADroppedStep)
  }

  /// Steps and a note too long for 40 columns.
  private static func checklistLong() -> some View {
    Checklist(
      phases: [
        ChecklistPhase(
          "mark",
          title: "Mark it",
          items: [
            ChecklistItem(
              "Run draw.py on all five harbours and once with an empty file",
              id: "m1",
              status: .done
            ),
            ChecklistItem(
              "Comment on the report: what a reader would still want to know",
              id: "m2",
              status: .active
            ),
            chooseAMark,
          ]
        ),
        ChecklistPhase(
          "send",
          title: "Send it back",
          items: [ChecklistItem("Attach the marked report", id: "s1")]
        ),
      ]
    )
  }

  /// Dropped steps: one whose word moves to the row below, and one with a note.
  private static func checklistDropped() -> some View {
    Checklist(
      phases: [
        ChecklistPhase(
          "send",
          title: "Send it back",
          items: [
            ChecklistItem("Attach the marked report", id: "s1"),
            ChecklistItem(
              "Print a second copy for the folder", id: "s2", status: .dropped
            ),
            ChecklistItem(
              "Scan the old chart", id: "s3", status: .dropped,
              note: "Noor has a clean one"
            ),
          ]
        )
      ]
    )
  }

  /// Two phases, the second of which takes the focus.
  private static func checklistShort() -> some View {
    Checklist(
      phases: [
        readTheWork,
        ChecklistPhase(
          "mark",
          title: "Mark it",
          items: [
            ChecklistItem("Run draw.py", id: "m1", status: .done),
            ChecklistItem("Write the note to Noor", id: "m4"),
          ]
        ),
      ]
    )
  }

  /// One phase without a title.
  private static func checklistPlain() -> some View {
    Checklist(
      phases: [
        ChecklistPhase(
          "steps",
          items: [
            ChecklistItem("Run draw.py", id: "m1", status: .done),
            ChecklistItem("Comment on the report", id: "m2", status: .active),
            ChecklistItem("Attach the marked report", id: "s1"),
          ]
        )
      ]
    )
  }

  /// The capsule at the end of its row.
  private static func checklistCapsule() -> some View {
    Checklist(mode: .hud, phases: marking)
  }

  /// The capsule under ten empty rows, without which its popover has no room above it and
  /// opens below.
  @ViewBuilder
  private static func checklistCapsuleAtTheFoot() -> some View {
    ForEach(Array(0..<10), id: \.self) { _ in
      Text(" ")
    }
    Checklist(mode: .hud, phases: marking)
  }

  /// The open steps behind one row, with what happens if they stay open.
  private static func checklistReminder() -> some View {
    Checklist(mode: .reminder, phases: markingWithADroppedStep)
      .note("The work goes back to Noor today")
  }

  /// A list with a dropped step over a capsule, for the screens without colour and in
  /// ASCII.
  @ViewBuilder
  private static func checklistWithCapsule() -> some View {
    let phases = [
      readTheWork,
      ChecklistPhase(
        "mark",
        title: "Mark it",
        items: [
          ChecklistItem("Run draw.py", id: "m1", status: .done),
          ChecklistItem("Comment on the report", id: "m2", status: .active),
          chooseAMark,
          ChecklistItem("Write the note to Noor", id: "m4"),
          ChecklistItem("Print a copy for the folder", id: "s2", status: .dropped),
        ]
      ),
    ]
    Checklist(phases: phases)
    Checklist(mode: .hud, phases: phases)
  }
}

// MARK: - Checklist, driven

extension WorkPage {
  /// What the capsule has reported, over the marking as a list, as a reminder and as a
  /// capsule.
  @MainActor
  package final class DrivenChecklist: Application {
    private var activated: [String] = []

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Text("activated: \(activated.joined(separator: " "))")
        Checklist(phases: WorkPage.marking)
        Checklist(mode: .reminder, phases: WorkPage.markingWithADroppedStep)
          .note("The work goes back to Noor today")
        Spacer(minLength: 0)
        Checklist(mode: .hud, phases: WorkPage.marking)
          .onActivate { self.activated.append($0) }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - Message

extension WorkPage {
  /// The section `message auto`: a question, an answer with an avatar, reactions and
  /// actions, a continued message, and one still sending.
  @ViewBuilder
  private static func messageAuto() -> some View {
    Col(spacing: .none) {
      Message(side: .end, author: "Ada", time: "14:01") {
        Md("Why does the deploy fail on staging?")
      }
      .status("Read 14:02")
      .actions([], reveal: .hover)
      Message(side: .start, author: "omp", time: "14:02") {
        Md("The rollout needs the **staging** secret.")
        Code("kubectl get secret -n staging").language("bash")
      } avatar: {
        Avatar("omp").size(.sm).square()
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
      Message(side: .start, author: "omp", time: "14:03") {
        Text("Then re-run the apply.")
      } avatar: {
        Avatar("omp").size(.sm).square()
      }
      .continued()
      .actions([IconAct("more", icon: .more, help: "More")])
      Message(side: .end, author: "Ada", time: "14:04") {
        Text("Thanks, trying it now.")
      }
      .pending()
      .status("Sending...")
    }
  }

  /// The section `message bubbles`: a messenger thread with continued and pending bubbles.
  @ViewBuilder
  private static func messageBubbles() -> some View {
    Col(spacing: .none) {
      Message(side: .start, author: "Omar", time: "14:01") {
        Text("Ship it after the review?")
      } avatar: {
        Avatar("Omar").size(.md).status(.success)
      }
      .reactions([MessageReaction("♥", count: 2)])
      Message(side: .start, author: "Omar", time: "14:01") {
        Text("Also add the changelog.")
      }
      .continued()
      .reactions([
        MessageReaction("👍", count: 1),
        MessageReaction("🎉", count: 1).on(),
      ])
      Message(side: .end, author: "Ada", time: "14:03") {
        Text("Yes, after the review.")
      }
      .status("Read 14:05")
      Message(side: .end, author: "Ada", time: "14:04") {
        Text("Merging now.")
      }
      .continued()
      .pending()
      .actions([IconAct("edit", icon: .pen, help: "Edit")], reveal: .always)
    }
    .messageStyle(.bubble)
  }

  /// The section `message flat`: a flat thread with large avatars, reactions, and actions.
  @ViewBuilder
  private static func messageFlat() -> some View {
    Col(spacing: .none) {
      Message(side: .start, author: "Lin", time: "09:12") {
        Text("The lockfile is out of date.")
      } avatar: {
        Avatar("Lin").size(.lg)
      }
      .actions([
        IconAct("reply", icon: .cornerDownRight, help: "Reply"),
        IconAct("copy"),
      ])
      Message(side: .start, author: "omp", time: "09:14") {
        Md("Regenerated `pnpm-lock.yaml`.")
        Code("pnpm install --lockfile-only").language("bash")
      } avatar: {
        Avatar("omp", icon: .tern).square().size(.lg)
      }
      .reactions([MessageReaction("✅", count: 1).on(), MessageReaction("👀", count: 0)])
      .actions([], reveal: .hover)
      Message(side: .end, author: "Ada", time: "09:20") {
        Text("Thanks, merging.")
      }
      .continued()
      .status("Edited")
    }
    .messageStyle(.flat)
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
    Message(side: .start, author: "Omar") {
      Text("Ship it after the review?")
    }
    .reactions([MessageReaction("♥", count: 2), MessageReaction("👍", count: 1).on()])
    .messageStyle(.bubble)
    Message(side: .end, author: "Ada", time: "14:03") {
      Text("Yes, after the review.")
    }
    .status("Read 14:05")
    .messageStyle(.bubble)
    Message(author: "Lin", time: "09:12") {
      Text("The lockfile is out of date.")
    }
    .reactions([MessageReaction("✅", count: 1).on()])
    .actions([IconAct("reply", help: "Reply"), IconAct("copy")])
    .messageStyle(.flat)
  }

  /// Noor and her teacher talking over a map that stops drawing: an avatar and name, a
  /// block of the teacher's own, a continued message, and a reaction.
  @ViewBuilder
  private static func messageThread() -> some View {
    Col(spacing: .none) {
      Message(author: "Noor Lindqvist", time: "15:04") {
        Text("The first four harbours draw. Then it stops, and I can't see why.")
      } avatar: {
        Avatar("NL").size(.sm)
      }
      Message(side: .end) {
        Text("Look at Skerry Point in the file. What is its lamp?")
      }
      .status("Read 15:21")
      Message(author: "Noor Lindqvist", time: "15:23") {
        Text("It says null! So there is no colour to ask for.")
      } avatar: {
        Avatar("NL").size(.sm)
      }
      Message(author: "Noor Lindqvist") {
        Text("I'll draw a grey dot there instead.")
      }
      .continued()
      .reactions([MessageReaction("Good idea", count: 1).on()])
    }
  }

  /// Messages on their way and not delivered: one still sending, and one that failed,
  /// with its retry in sight.
  @ViewBuilder
  private static func messageSending() -> some View {
    Col(spacing: .none) {
      Message(side: .end) {
        Text("Look at Skerry Point.")
      }
      .pending()
      Message(side: .end, time: "15:22") {
        Text("What is its lamp?")
      }
      .status("Not sent")
      .actions([IconAct("retry", help: "Retry")], reveal: .always)
    }
  }

  /// Words with no space to break at, in a block on each side and in the plain look.
  @ViewBuilder
  private static func messageLongWords() -> some View {
    Col(spacing: .none) {
      Message(author: "Noor Lindqvist", time: "15:30") {
        Text("harbour-lights/drafts/second-draft/skerry-point-lamp.py")
      } avatar: {
        Avatar("NL").size(.sm)
      }
      .messageStyle(.bubble)
      Message(side: .end) {
        Text("SkerryPointLighthouseKeeperColourTableIsMissingItsLamp")
      }
      Message(author: "Ida Berg", time: "15:31") {
        Text("plot_every_harbour_from_north_to_south_with_labels_rotated()")
      }
      .messageStyle(.flat)
    }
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

  /// The section `questions steps`, at a required last question nobody has answered.
  private static func questionsRequired() -> some View {
    Questions(
      items: [
        directionQuestion(),
        Question(
          id: "story", prompt: "Which story goes first?", choices: ["Harbour Lights"]),
        Question(id: "length", prompt: "How long should it be?", choices: ["Short"]),
        Question(
          id: "mark", prompt: "Which mark does it get?",
          choices: ["Pass", "Pass, with a second draft", "Not yet"]
        )
        .required(),
      ],
      step: 3,
      submit: "Send back"
    )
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
      items: [environmentQuestion()],
      answers: ["pick": "dev"],
      hint: "Pick one, or type an answer"
    ) {
      Input().placeholder("Other…").id("pick.other")
    }
    .questionsStyle(.inline)
    Questions(
      items: [
        Question(
          id: "checks", prompt: "Which checks?", choices: ["lint", "test", "build"]
        )
        .multi()
        .required()
      ],
      answers: ["checks": ["lint", "build"]]
    )
    .questionsStyle(.inline)
  }

  /// The section `questions inline`, after the other answer is picked.
  @ViewBuilder
  private static func questionsInlineStep() -> some View {
    Questions(
      items: [environmentQuestion()],
      answers: ["pick": "prod"]
    ) {
      Input().placeholder("Other…").id("pick.other")
    }
    .questionsStyle(.inline)
  }

  /// The section `questions list`: every question at once, with a free-text answer.
  @ViewBuilder
  private static func questionsList() -> some View {
    Questions(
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
    .questionsStyle(.list)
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
      items: [environmentQuestion()],
      answers: ["pick": "prod"]
    )
    .questionsStyle(.inline)
    Questions(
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
    .questionsStyle(.list)
  }
}

// MARK: - Questions, driven

extension WorkPage {
  /// A questionnaire whose program keeps the answers and the written text, and under it
  /// the last thing the program was told.
  @MainActor
  package final class DrivenQuestions: Application {
    private var answers: [String: QuestionAnswer] = [:]
    private var heard = ""
    private var written = ""

    private let items = [
      Question(
        id: "reach", prompt: "How far does draw.py get?",
        choices: ["To the end", "Part of the way", "It never starts"]),
      Question(
        id: "next", prompt: "What should Noor work on next?",
        choices: ["Missing values", "Names", "Trying odd data"]
      )
      .multi()
      .other(.placeholder("Something else")),
      Question(
        id: "mark", prompt: "Which mark does it get?", choices: ["Pass", "Not yet"]
      )
      .required(),
    ]

    package var body: some View {
      VStack(alignment: .leading, spacing: 1) {
        Questions(items: items, answers: answers, submit: "Send back") {
          Input(written)
            .placeholder("Something else")
            .onChange { self.written = $0 }
            .id("next.other")
        }
        .onAction { act, item in self.heard = "\(act.name) \(item)" }
        .onChange { item, answer in
          self.answers[item] = answer
          self.heard = "change \(item): \(Self.spelled(answer))"
        }
        .onSubmit { sent in
          let said = self.items.compactMap { question in
            sent[question.id].map { "\(question.id)=\(Self.spelled($0))" }
          }
          self.heard = "submit \(said.joined(separator: " "))"
        }
        Text("heard: \(heard)")
      }
    }

    package init() {}

    private static func spelled(_ answer: QuestionAnswer?) -> String {
      switch answer {
      case .one(let value): value
      case .many(let values): values.joined(separator: ", ")
      case nil: "nothing"
      }
    }

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - Driven messages

extension WorkPage {
  /// A talk a person walks with the arrow keys. The program keeps the actions of the
  /// message under the cursor in sight and binds `r` to reply to it, since a message
  /// takes no focus of its own; the reaction, and every action, also answer the pointer.
  /// The line under the talk tells what the program has heard.
  @MainActor
  package final class DrivenMessages: Application {
    private static let said = [
      "The first four harbours draw. Then it stops, and I can't see why.",
      "Look at Skerry Point in the file. What is its lamp?",
      "It says null! So there is no colour to ask for.",
    ]

    private var cursor = 0
    private var isLiked = false
    private var heard: [String] = []

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Col(spacing: .none) {
          message(0, author: "Noor Lindqvist", time: "15:04")
            .reactions([
              MessageReaction("Good idea", count: isLiked ? 2 : 1).on(isLiked)
            ])
            .onChange { text, isOn in
              self.isLiked = isOn
              self.heard.append("\(text) \(isOn ? "on" : "off")")
            }
          message(1, author: nil, time: "15:21")
          message(2, author: "Noor Lindqvist", time: "15:23")
        }
        Text("heard: \(heard.joined(separator: ", "))")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      guard case .key(let key) = event, key.kind != .release else {
        return
      }
      switch key.code {
      case .up:
        cursor = max(cursor - 1, 0)
      case .down:
        cursor = min(cursor + 1, Self.said.count - 1)
      case .character("r"):
        heard.append("reply to \(cursor + 1)")
      default:
        break
      }
    }

    /// The message at `place`, the program's own where it has no `author`.
    private func message(
      _ place: Int,
      author: String?,
      time: String
    ) -> Message<some View, EmptyView> {
      Message(side: author == nil ? .end : .start, author: author, time: time) {
        Text(Self.said[place])
      }
      .actions(
        [IconAct("copy"), IconAct("reply", icon: .cornerDownRight, help: "Reply")],
        reveal: place == cursor ? .always : nil
      )
      .onAction { act in
        self.heard.append("\(act.name) \(place + 1)")
      }
    }
  }
}
