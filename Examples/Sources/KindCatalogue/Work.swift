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
      KindState("checklist", "cancelled") { checklistCancelled().inert() },
      KindState("checklist", "failed") { checklistFailed().inert() },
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
        questionsList().disabled()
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
      StackError(
        type: "TypeError",
        message: "Cannot destructure property 'price' of 'undefined'"
      ),
      frames: longStack
        ? [
          StackFrame(
            function: "resolveCart", file: "src/shop/session.ts", line: 42, column: 13
          )
          .library(false),
          layerFrame(),
          StackFrame(
            function: "dispatch",
            file: "node_modules/brellop/lib/router/route.js",
            line: 137,
            column: 3
          )
          .library(),
          StackFrame(function: "main", file: "src/serve.ts", line: 8, column: 3).library(
            false),
          StackFrame(file: "src/anon.ts", line: 1),
        ]
        : [
          StackFrame(
            function: "resolveCart", file: "src/shop/session.ts", line: 42, column: 13
          )
          .library(false),
          layerFrame(),
          StackFrame(function: "main", file: "src/serve.ts", line: 8, column: 3).library(
            false),
        ],
      selection: .constant(selected)
    )
  }

  private static func layerFrame() -> StackFrame {
    StackFrame(
      function: "Stage.handle",
      file: "node_modules/brellop/lib/router/stage.js",
      line: 95,
      column: 5
    )
    .library()
  }

  /// The section `stacktrace split`: the selected frame's source beside the frames, and a
  /// numbered excerpt of a frame with no line marked.
  @ViewBuilder
  private static func stacktraceSplit() -> some View {
    Stacktrace(
      StackError(type: "TypeError", message: "The session has a null account"),
      frames: [
        StackFrame(
          function: "resolveCart", file: "src/shop/session.ts", line: 42, column: 13
        )
        .source(
          StackSource(
            [
              "  const session = await load(token);",
              "  if (!session) return null;",
              "  return cache.get(session.account.id);",
              "}",
            ], firstLine: 40, failedLine: 42)
        ),
        layerFrame(),
        StackFrame(function: "main", file: "src/serve.ts", line: 8, column: 3).library(
          false),
      ],
      selection: .constant(0)
    )
    .language("typescript")
    .stacktraceStyle(.split)
    Stacktrace(
      StackError(type: "panic", message: "index out of bounds"),
      frames: [
        StackFrame(function: "rollback", file: "src/baking/plan.rs", line: 21, column: 9)
          .source(StackSource(["let x = steps[i];", "x.undo();"], firstLine: 20))
      ]
    )
    .language("rust")
    .stacktraceStyle(.split)
  }

  /// The section `stacktrace mono`: a mono well, and one with no error.
  @ViewBuilder
  private static func stacktraceMono() -> some View {
    Stacktrace(
      StackError(type: "TypeError", message: "The session has a null account"),
      frames: [
        StackFrame(
          function: "resolveCart", file: "src/shop/session.ts", line: 42, column: 13
        )
        .library(false),
        layerFrame(),
      ],
      selection: .constant(0)
    )
    .stacktraceStyle(.mono)
    Stacktrace(frames: [
      StackFrame(function: "", file: "src/serve.ts", line: 3).library(false)
    ])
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
      StackError(
        type: "TypeError",
        message: "Cannot destructure property 'price' of 'undefined'"
      ),
      frames: [
        StackFrame(
          function: "resolveCart", file: "src/shop/session.ts", line: 42, column: 13
        )
        .source(
          StackSource(
            [
              "  const session = await load(token);",
              "  if (!session) return null;",
              "  return cache.get(session.account.id);",
              "}",
            ], firstLine: 40)
        ),
        layerFrame(),
        StackFrame(function: "main", file: "src/serve.ts", line: 8, column: 3),
      ]
    )
    .language("typescript")
    .stacktraceStyle(style)
  }
}

// MARK: - Checklist

extension WorkPage {
  /// The section `checklist`: the full list in two phases, the HUD, and the reminder.
  @ViewBuilder
  private static func checklist() -> some View {
    ChecklistControl(
      mode: .full,
      phases: [
        ChecklistControlPhase(
          "build",
          title: "Build",
          items: [
            ChecklistControlStep("Compile", id: "b1", status: .done),
            ChecklistControlStep("Test", id: "b2", status: .done),
          ]
        )
        .collapsed(),
        ChecklistControlPhase(
          "ship",
          title: "Ship",
          items: [
            ChecklistControlStep("Write the migration notes", id: "s1", status: .done),
            ChecklistControlStep("Tag the build", id: "s2", status: .running),
            ChecklistControlStep(
              "Publish",
              id: "s3",
              status: .ask,
              note: "waiting on review"
            ),
            ChecklistControlStep("Announce", id: "s4", status: .pending),
            ChecklistControlStep("Retire the old guide", id: "s5", status: .cancelled),
          ]
        ),
      ]
    )
    ChecklistControl(
      mode: .hud,
      phases: [
        ChecklistControlPhase(
          "hud",
          items: [
            ChecklistControlStep("Tag the build", id: "h1", status: .running),
            ChecklistControlStep("Announce", id: "h2", status: .pending),
          ]
        )
      ]
    )
    ChecklistControl(
      mode: .reminder,
      phases: [
        ChecklistControlPhase(
          "rem",
          title: "Open",
          items: [
            ChecklistControlStep(
              "Publish", id: "r1", status: .ask, note: "waiting on review"),
            ChecklistControlStep("Announce", id: "r2", status: .pending),
          ]
        )
      ]
    )
    .note("reminder 2/3")
  }

  /// The section `checklist`, after the build is tagged.
  @ViewBuilder
  private static func checklistStep() -> some View {
    ChecklistControl(
      mode: .full,
      phases: [
        ChecklistControlPhase(
          "ship",
          title: "Ship",
          items: [
            ChecklistControlStep("Tag the build", id: "s2", status: .done),
            ChecklistControlStep("Publish", id: "s3", status: .running),
          ]
        )
      ]
    )
  }
}

// MARK: - Checklist, marking

extension WorkPage {
  private static var readTheWork: ChecklistControlPhase {
    ChecklistControlPhase(
      "read",
      title: "Read the work",
      items: [
        ChecklistControlStep("Open the five harbours", id: "r1", status: .done),
        ChecklistControlStep("Read Noor's report", id: "r2", status: .done),
        ChecklistControlStep("Read last term's comment", id: "r3", status: .done),
      ]
    )
  }

  private static var chooseAMark: ChecklistControlStep {
    ChecklistControlStep(
      "Choose a mark",
      id: "m3",
      status: .ask,
      note: "Question 4 has no answer yet"
    )
  }

  /// The marking of Harbour Lights, part of the way through, as the capsule counts it.
  private static var marking: [ChecklistControlPhase] {
    [
      readTheWork,
      ChecklistControlPhase(
        "mark",
        title: "Mark it",
        items: [
          ChecklistControlStep("Run draw.py", id: "m1", status: .done),
          ChecklistControlStep("Comment on the report", id: "m2", status: .running),
          chooseAMark,
          ChecklistControlStep("Write the note to Noor", id: "m4"),
        ]
      ),
      ChecklistControlPhase(
        "send",
        title: "Send it back",
        items: [
          ChecklistControlStep("Attach the marked report", id: "s1"),
          ChecklistControlStep("Print a copy for the folder", id: "s2"),
        ]
      ),
    ]
  }

  /// The marking with its printed copy no longer wanted, and the steps of the first phase
  /// written out.
  private static var markingWithACancelledStep: [ChecklistControlPhase] {
    [
      readTheWork,
      ChecklistControlPhase(
        "mark",
        title: "Mark it",
        items: [
          ChecklistControlStep(
            "Run draw.py on all five harbours", id: "m1", status: .done),
          ChecklistControlStep("Comment on the report", id: "m2", status: .running),
          chooseAMark,
          ChecklistControlStep("Write the note to Noor", id: "m4"),
        ]
      ),
      ChecklistControlPhase(
        "send",
        title: "Send it back",
        items: [
          ChecklistControlStep("Attach the marked report", id: "s1"),
          ChecklistControlStep(
            "Print a copy for the folder", id: "s2", status: .cancelled),
        ]
      ),
    ]
  }

  /// The whole list: a finished phase, a step of each status, and a cancelled step.
  private static func checklistMarking() -> some View {
    ChecklistControl(phases: markingWithACancelledStep)
  }

  /// Steps and a note too long for 40 columns.
  private static func checklistLong() -> some View {
    ChecklistControl(
      phases: [
        ChecklistControlPhase(
          "mark",
          title: "Mark it",
          items: [
            ChecklistControlStep(
              "Run draw.py on all five harbours and once with an empty file",
              id: "m1",
              status: .done
            ),
            ChecklistControlStep(
              "Comment on the report: what a reader would still want to know",
              id: "m2",
              status: .running
            ),
            chooseAMark,
          ]
        ),
        ChecklistControlPhase(
          "send",
          title: "Send it back",
          items: [ChecklistControlStep("Attach the marked report", id: "s1")]
        ),
      ]
    )
  }

  /// Cancelled steps: one whose word moves to the row below, and one with a note.
  private static func checklistCancelled() -> some View {
    ChecklistControl(
      phases: [
        ChecklistControlPhase(
          "send",
          title: "Send it back",
          items: [
            ChecklistControlStep("Attach the marked report", id: "s1"),
            ChecklistControlStep(
              "Print a second copy for the folder", id: "s2", status: .cancelled
            ),
            ChecklistControlStep(
              "Scan the old chart", id: "s3", status: .cancelled,
              note: "Noor has a clean one"
            ),
          ]
        )
      ]
    )
  }

  /// A step that failed, with why, before the steps that wait on it.
  private static func checklistFailed() -> ChecklistControl {
    ChecklistControl(
      phases: [
        ChecklistControlPhase(
          "send",
          title: "Send it back",
          items: [
            ChecklistControlStep(
              "Attach the marked report", id: "s1", status: .failed,
              note: "The file is locked"),
            ChecklistControlStep("Comment on the report", id: "s2"),
          ])
      ])
  }

  /// Two phases, the second of which takes the focus.
  private static func checklistShort() -> some View {
    ChecklistControl(
      phases: [
        readTheWork,
        ChecklistControlPhase(
          "mark",
          title: "Mark it",
          items: [
            ChecklistControlStep("Run draw.py", id: "m1", status: .done),
            ChecklistControlStep("Write the note to Noor", id: "m4"),
          ]
        ),
      ]
    )
  }

  /// One phase without a title.
  private static func checklistPlain() -> some View {
    ChecklistControl(
      phases: [
        ChecklistControlPhase(
          "steps",
          items: [
            ChecklistControlStep("Run draw.py", id: "m1", status: .done),
            ChecklistControlStep("Comment on the report", id: "m2", status: .running),
            ChecklistControlStep("Attach the marked report", id: "s1"),
          ]
        )
      ]
    )
  }

  /// The capsule at the end of its row.
  private static func checklistCapsule() -> some View {
    ChecklistControl(mode: .hud, phases: marking)
  }

  /// The capsule under ten empty rows, without which its popover has no room above it and
  /// opens below.
  @ViewBuilder
  private static func checklistCapsuleAtTheFoot() -> some View {
    ForEach(Array(0..<10), id: \.self) { _ in
      Text(" ")
    }
    ChecklistControl(mode: .hud, phases: marking)
  }

  /// The open steps behind one row, with what happens if they stay open.
  private static func checklistReminder() -> some View {
    ChecklistControl(mode: .reminder, phases: markingWithACancelledStep)
      .note("The work goes back to Noor today")
  }

  /// A list with a cancelled step over a capsule, for the screens without colour and in
  /// ASCII.
  @ViewBuilder
  private static func checklistWithCapsule() -> some View {
    let phases = [
      readTheWork,
      ChecklistControlPhase(
        "mark",
        title: "Mark it",
        items: [
          ChecklistControlStep("Run draw.py", id: "m1", status: .done),
          ChecklistControlStep("Comment on the report", id: "m2", status: .running),
          chooseAMark,
          ChecklistControlStep("Write the note to Noor", id: "m4"),
          ChecklistControlStep(
            "Print a copy for the folder", id: "s2", status: .cancelled),
        ]
      ),
    ]
    ChecklistControl(phases: phases)
    ChecklistControl(mode: .hud, phases: phases)
  }
}

// MARK: - Message

extension WorkPage {
  /// Reactions whose presses the program hears, so they are drawn as chips. The catalogue
  /// keeps them as they are.
  private static func heard(_ reactions: [MessageReaction]) -> Binding<[MessageReaction]>
  {
    Binding(get: { reactions }, set: { _ in })
  }

  /// The section `message auto`: a question, an answer with an avatar, reactions and
  /// actions, a continued message, and one still sending.
  @ViewBuilder
  private static func messageAuto() -> some View {
    VStack(spacing: .none) {
      Message("Ada", time: "14:01", side: .trailing) {
        MarkdownView("Why does the deploy fail on staging?")
      }
      .status("Read 14:02")
      Message("omp", time: "14:02") {
        MarkdownView("The rollout needs the **staging** secret.")
        Code("kubectl get secret -n staging").language("bash")
      } avatar: {
        Avatar("omp").controlSize(.sm).square()
      }
      .reactions(heard([MessageReaction("♥", count: 2, isOn: true)]))
      .actions(visibility: .visible) {
        Button("Regenerate") {}
        Button("Edit", icon: .pen) {}
      }
      .copyable()
      Message("omp", time: "14:03") {
        Text("Then re-run the apply.")
      } avatar: {
        Avatar("omp").controlSize(.sm).square()
      }
      .continued()
      .actions { Button("More", icon: .more) {} }
      Message("Ada", time: "14:04", side: .trailing) {
        Text("Thanks, trying it now.")
      }
      .pending()
      .status("Sending...")
    }
  }

  /// The section `message bubbles`: a messenger thread with continued and pending bubbles.
  @ViewBuilder
  private static func messageBubbles() -> some View {
    VStack(spacing: .none) {
      Message("Omar", time: "14:01") {
        Text("Ship it after the review?")
      } avatar: {
        Avatar("Omar").controlSize(.md).status(.success)
      }
      .reactions(heard([MessageReaction("♥", count: 2)]))
      Message("Omar", time: "14:01") {
        Text("Also add the changelog.")
      }
      .continued()
      .reactions(
        heard([
          MessageReaction("👍", count: 1),
          MessageReaction("🎉", count: 1, isOn: true),
        ]))
      Message("Ada", time: "14:03", side: .trailing) {
        Text("Yes, after the review.")
      }
      .status("Read 14:05")
      Message("Ada", time: "14:04", side: .trailing) {
        Text("Merging now.")
      }
      .continued()
      .pending()
      .actions(visibility: .visible) { Button("Edit", icon: .pen) {} }
    }
    .messageStyle(.bubble)
  }

  /// The section `message flat`: a flat thread with large avatars, reactions, and actions.
  @ViewBuilder
  private static func messageFlat() -> some View {
    VStack(spacing: .none) {
      Message("Lin", time: "09:12") {
        Text("The lockfile is out of date.")
      } avatar: {
        Avatar("Lin").controlSize(.lg)
      }
      .actions { Button("Reply", icon: .cornerDownRight) {} }
      .copyable()
      Message("omp", time: "09:14") {
        MarkdownView("Regenerated `pnpm-lock.yaml`.")
        Code("pnpm install --lockfile-only").language("bash")
      } avatar: {
        Avatar("omp", icon: .app("tern")).square().controlSize(.lg)
      }
      .reactions(
        heard([
          MessageReaction("✅", count: 1, isOn: true), MessageReaction("👀", count: 0),
        ]))
      Message("Ada", time: "09:20", side: .trailing) {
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
    Message("Ada", time: "14:01", side: .trailing) {
      MarkdownView("Why does the deploy fail on staging?")
    }
    .status("Read 14:02")
    Message("omp", time: "14:02") {
      MarkdownView("The rollout needs the **staging** secret.")
      Code("kubectl get secret -n staging").language("bash")
    }
    .reactions(heard([MessageReaction("♥", count: 2, isOn: true)]))
    .actions(visibility: .visible) { Button("Regenerate") {} }
    .copyable()
    Message("Omar") {
      Text("Ship it after the review?")
    }
    .reactions(
      heard([
        MessageReaction("♥", count: 2), MessageReaction("👍", count: 1, isOn: true),
      ])
    )
    .messageStyle(.bubble)
    Message("Ada", time: "14:03", side: .trailing) {
      Text("Yes, after the review.")
    }
    .status("Read 14:05")
    .messageStyle(.bubble)
    Message("Lin", time: "09:12") {
      Text("The lockfile is out of date.")
    }
    .reactions(heard([MessageReaction("✅", count: 1, isOn: true)]))
    .actions { Button("Reply") {} }
    .copyable()
    .messageStyle(.flat)
  }

  /// Noor and her teacher talking over a map that stops drawing: an avatar and name, a
  /// block of the teacher's own, a continued message, and a reaction.
  @ViewBuilder
  private static func messageThread() -> some View {
    VStack(spacing: .none) {
      Message("Noor Lindqvist", time: "15:04") {
        Text("The first four harbours draw. Then it stops, and I can't see why.")
      } avatar: {
        Avatar("NL").controlSize(.sm)
      }
      Message(side: .trailing) {
        Text("Look at Skerry Point in the file. What is its lamp?")
      }
      .status("Read 15:21")
      Message("Noor Lindqvist", time: "15:23") {
        Text("It says null! So there is no colour to ask for.")
      } avatar: {
        Avatar("NL").controlSize(.sm)
      }
      Message("Noor Lindqvist") {
        Text("I'll draw a grey dot there instead.")
      }
      .continued()
      .reactions(heard([MessageReaction("Good idea", count: 1, isOn: true)]))
    }
  }

  /// Messages on their way and not delivered: one still sending, and one that failed,
  /// with its retry in sight.
  @ViewBuilder
  private static func messageSending() -> some View {
    VStack(spacing: .none) {
      Message(side: .trailing) {
        Text("Look at Skerry Point.")
      }
      .pending()
      Message(time: "15:22", side: .trailing) {
        Text("What is its lamp?")
      }
      .status("Not sent")
      .actions(visibility: .visible) { Button("Retry") {} }
    }
  }

  /// Words with no space to break at, in a block on each side and in the plain look.
  @ViewBuilder
  private static func messageLongWords() -> some View {
    VStack(spacing: .none) {
      Message("Noor Lindqvist", time: "15:30") {
        Text("harbour-lights/drafts/second-draft/skerry-point-lamp.py")
      } avatar: {
        Avatar("NL").controlSize(.sm)
      }
      .messageStyle(.bubble)
      Message(side: .trailing) {
        Text("SkerryPointLighthouseKeeperColourTableIsMissingItsLamp")
      }
      Message("Ida Berg", time: "15:31") {
        Text("plot_every_harbour_from_north_to_south_with_labels_rotated()")
      }
      .messageStyle(.flat)
    }
  }
}

// MARK: - Questions

extension QuestionsControl {
  /// Hears both actions, so that a state draws every button a questionnaire has.
  fileprivate func heard() -> Self {
    onSubmit { _ in }.onAction { _, _ in }
  }
}

extension WorkPage {
  /// The direction question every questionnaire of the section `questions steps` opens
  /// with.
  private static func directionQuestion() -> QuestionsControlItem {
    QuestionsControlItem(
      id: "dir",
      prompt: "Direction",
      choices: [
        QuestionsControlChoice(value: "deliveries", label: "Deliveries"),
        QuestionsControlChoice(value: "orders", label: "Phone orders"),
      ]
    )
    .required()
  }

  /// The section `questions steps`: a questionnaire at its second question, a free-text
  /// answer beside the choices.
  @ViewBuilder
  private static func questionsSteps() -> some View {
    QuestionsControl(
      items: [
        directionQuestion(),
        QuestionsControlItem(
          id: "detail",
          prompt: "What should we try first?",
          choices: [
            QuestionsControlChoice(
              value: "deliveries",
              label: "Deliveries",
              detail: "Book a rider to take it"
            ),
            QuestionsControlChoice(
              value: "orders",
              label: "Phone orders",
              detail: "Callers order over the line"
            ),
          ]
        )
        .description("Choose one, or type your own.")
        .other(.placeholder("Something else…")),
        QuestionsControlItem(
          id: "scope",
          prompt: "Scope",
          choices: [
            QuestionsControlChoice(
              value: "recipes", label: "Recipes", detail: "Photos & steps"),
            QuestionsControlChoice(
              value: "shop", label: "Shop page", detail: "Hours and menu"),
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
    }.heard()
  }

  /// The section `questions steps`, at its last question with its answers in.
  @ViewBuilder
  private static func questionsStepsStep() -> some View {
    QuestionsControl(
      items: [
        directionQuestion(),
        QuestionsControlItem(
          id: "detail",
          prompt: "What should we try first?",
          choices: [
            QuestionsControlChoice(value: "deliveries", label: "Deliveries"),
            QuestionsControlChoice(value: "orders", label: "Phone orders"),
          ]
        )
        .other(.placeholder("Something else…")),
        QuestionsControlItem(
          id: "scope",
          prompt: "Scope",
          choices: [
            QuestionsControlChoice(value: "recipes", label: "Recipes"),
            QuestionsControlChoice(value: "shop", label: "Shop page"),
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
      Input(text: "Window display").cursor(14).id("detail.other")
    }.heard()
  }

  /// The section `questions steps`, at a required last question nobody has answered.
  private static func questionsRequired() -> some View {
    QuestionsControl(
      items: [
        directionQuestion(),
        QuestionsControlItem(
          id: "story", prompt: "Which story goes first?", choices: ["Harbour Lights"]),
        QuestionsControlItem(
          id: "length", prompt: "How long should it be?", choices: ["Short"]),
        QuestionsControlItem(
          id: "mark", prompt: "Which mark does it get?",
          choices: ["Pass", "Pass, with a second draft", "Not yet"]
        )
        .required(),
      ],
      step: 3,
      submit: "Send back"
    ).heard()
  }

  private static func environmentQuestion() -> QuestionsControlItem {
    QuestionsControlItem(
      id: "pick",
      prompt: "Which environment?",
      choices: [
        QuestionsControlChoice(value: "dev", label: "Dev"),
        QuestionsControlChoice(value: "prod", label: "Prod"),
      ]
    )
    .other(.placeholder("Other…"))
  }

  /// The section `questions inline`: one quick question with its hint, and a multiple
  /// choice.
  @ViewBuilder
  private static func questionsInline() -> some View {
    QuestionsControl(
      items: [environmentQuestion()],
      answers: ["pick": "dev"],
      hint: "Pick one, or type an answer"
    ) {
      Input().placeholder("Other…").id("pick.other")
    }.heard()
      .questionsStyle(.inline)
    QuestionsControl(
      items: [
        QuestionsControlItem(
          id: "checks", prompt: "Which checks?", choices: ["lint", "test", "build"]
        )
        .multi()
        .required()
      ],
      answers: ["checks": ["lint", "build"]]
    ).heard()
      .questionsStyle(.inline)
  }

  /// The section `questions inline`, after the other answer is picked.
  @ViewBuilder
  private static func questionsInlineStep() -> some View {
    QuestionsControl(
      items: [environmentQuestion()],
      answers: ["pick": "prod"]
    ) {
      Input().placeholder("Other…").id("pick.other")
    }.heard()
      .questionsStyle(.inline)
  }

  /// The section `questions list`: every question at once, with a free-text answer.
  @ViewBuilder
  private static func questionsList() -> some View {
    QuestionsControl(
      items: [
        QuestionsControlItem(
          id: "direction",
          prompt: "Direction",
          choices: [
            QuestionsControlChoice(value: "deliveries", label: "Deliveries"),
            QuestionsControlChoice(value: "orders", label: "Phone orders"),
          ]
        ),
        QuestionsControlItem(
          id: "detail",
          prompt: "How long should it be?",
          choices: [
            QuestionsControlChoice(value: "flow", label: "Full walkthrough"),
            QuestionsControlChoice(value: "sketch", label: "Sketch"),
          ]
        )
        .description("Choose one, or type your own.")
        .other(.placeholder("Describe it…")),
        QuestionsControlItem(
          id: "scope", prompt: "Scope", choices: ["Web", "Shop", "Tests"]
        )
        .multi(),
        QuestionsControlItem(
          id: "deadline",
          prompt: "Deadline",
          choices: [QuestionsControlChoice(value: "week", label: "This week")]
        )
        .required()
        .other(.enabled),
      ],
      step: 1,
      answers: ["direction": "deliveries", "detail": "Full walkthrough"],
      submit: "Submit"
    ) {
      Input().placeholder("Describe it…").id("detail.other")
    }.heard()
      .questionsStyle(.list)
  }

  /// The preview `questions`: a questionnaire as steps, inline, and as a list.
  @ViewBuilder
  private static func questionsPreview() -> some View {
    QuestionsControl(
      items: [
        directionQuestion(),
        QuestionsControlItem(
          id: "scope",
          prompt: "Scope",
          choices: [
            QuestionsControlChoice(
              value: "recipes", label: "Recipes", detail: "Cards with photo steps"),
            QuestionsControlChoice(value: "shop", label: "Shop page"),
            "Party packs",
          ]
        )
        .description("Pick any.")
        .multi(),
      ],
      step: 1,
      answers: ["dir": "deliveries"]
    ).heard()
    QuestionsControl(
      items: [environmentQuestion()],
      answers: ["pick": "prod"]
    ).heard()
      .questionsStyle(.inline)
    QuestionsControl(
      items: [
        QuestionsControlItem(
          id: "direction",
          prompt: "Direction",
          choices: [
            QuestionsControlChoice(value: "deliveries", label: "Deliveries"),
            QuestionsControlChoice(value: "orders", label: "Phone orders"),
          ]
        ),
        QuestionsControlItem(
          id: "detail",
          prompt: "How long should it be?",
          choices: [
            QuestionsControlChoice(value: "flow", label: "Full walkthrough"),
            QuestionsControlChoice(value: "sketch", label: "Sketch"),
          ]
        ),
        QuestionsControlItem(id: "scope", prompt: "Scope", choices: ["Web", "Shop"])
          .multi()
          .required(),
      ],
      step: 1,
      answers: ["direction": "deliveries"]
    ).heard()
      .questionsStyle(.list)
  }
}
