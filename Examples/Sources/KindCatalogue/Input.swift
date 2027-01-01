import Tessera
import TesseraWidgets

// The Input page's states, with the sample data of the reference's `input` elements
// module and the Input previews of its preview catalogue.

extension InputPage {
  /// The states of the Input page's kinds.
  public static var states: [KindState] {
    [
      KindState("editor", "default", rows: 27) { editorDefault() },
      KindState("editor", "typing") { editorTyping(step: 0) },
      KindState("editor", "typing-step-1") { editorTyping(step: 1) },
      KindState("editor", "typing-step-2") { editorTyping(step: 2) },
      KindState("editor", "preview-empty") {
        composer(draft("").placeholder("What are we cooking?"))
      },
      KindState("editor", "preview-ghost") {
        composer(draft("/git-sync ").suggestedText("[base branch]"))
      },
      KindState("editor", "preview-one-line") {
        composer(draft("Rename greet to welcome in src/greet.py"))
      },
      KindState("editor", "preview-few-lines") {
        composer(
          draft(
            "Rename greet to welcome.\nKeep the old name as an alias.\nUpdate the tests."
          )
        )
      },
      KindState("editor", "preview-beyond-max-lines") {
        composer(draft(longDraft).lineLimit(5))
      },
      KindState("editor", "preview-long-unbroken-path") {
        composer(draft(longPath))
      },
      KindState("editor", "preview-disabled") {
        composer(draft("Rename greet to welcome").disabled())
      },
      KindState("editor", "preview-readonly") {
        composer(draft("Rename greet to welcome").readOnly())
      },
      KindState("editor", "preview-not-sendable") {
        composer(draft("Rename greet to welcome").sendable(false))
      },
      KindState("editor", "preview-sendable") {
        composer(draft("Rename greet to welcome"))
      },
      KindState("editor", "preview-typeahead") {
        composer(draft("git sta").sendable(false).typeahead())
      },
      KindState("editor", "preview-mention-decor") {
        composer(
          draft("Explain @src/greet.py to me")
            .decor([EditorDecor(from: 8, to: 21, .accent, .strong)])
        )
      },
      KindState(
        "editor", "preview-non-latin", contentCharacters: "日本語で挨拶する関数を追加して🚀é"
      ) {
        composer(draft("日本語で挨拶する関数を追加して 🚀 cafe\u{301}"))
      },
      KindState("editor", "preview-shell-draft") {
        composer(
          draft("!git status --short")
            .language("bash")
            .decor([EditorDecor(from: 0, to: 1, .hide)]),
          role: "omp.editor.bash"
        )
      },

      KindState("input", "addons") { inputAddons() },
      KindState("input", "typing") { inputTyping(step: 0) },
      KindState("input", "typing-step-1") { inputTyping(step: 1) },
      KindState("input", "typing-step-2") { inputTyping(step: 2) },
      KindState("input", "preview") { inputPreview() },

      KindState("otp", "default", contentCharacters: "•") { oneTimeCodeField() },
      KindState("otp", "entry") { oneTimeCodeFieldEntry(step: 0) },
      KindState("otp", "entry-step-1") { oneTimeCodeFieldEntry(step: 1) },
      KindState("otp", "entry-step-2") { oneTimeCodeFieldEntry(step: 2) },
      KindState("otp", "preview", contentCharacters: "•") { oneTimeCodeFieldPreview() },

      KindState("select", "default", contentCharacters: "…") { select() },
      KindState("select", "menu", rows: 12) { selectMenu(step: 0) },
      KindState("select", "menu-step-1") { selectMenu(step: 1) },
      KindState("select", "search", rows: 12, contentCharacters: "…") { selectSearch() },
      KindState("select", "states") { selectStates() },
      KindState("select", "preview", rows: 10) { selectPreview() },
      KindState("select", "radio") { selectRadio() },
      KindState("select", "segments") { selectSegments() },

      KindState("calendar", "default", contentCharacters: "–·") { calendar(step: 0) },
      KindState("calendar", "default-step-1", contentCharacters: "–·") {
        calendar(step: 1)
      },
      KindState("calendar", "week", contentCharacters: "·…") { calendarWeek() },
      KindState("calendar", "preview", contentCharacters: "–·") { calendarPreview() },

      KindState("date", "default") { date().inert() },
      KindState("date", "open", rows: 12) { dateOpen(step: 0).inert() },
      KindState("date", "open-step-1") { dateOpen(step: 1).inert() },
      KindState("date", "preview", rows: 17) { datePreview().inert() },

      KindState("slider", "default") { slider().inert() },
      KindState("slider", "accent") { sliderAccent().inert() },
      KindState("slider", "drag") { sliderDrag(0.6).inert() },
      KindState("slider", "drag-step-1") { sliderDrag(0.7) },
      KindState("slider", "drag-step-2") { sliderDrag(0.8) },
      KindState("slider", "preview") { sliderPreview().inert() },

      KindState("switch", "default") { switches() },
      KindState("switch", "checkbox") { checkboxes() },
      KindState("switch", "checkbox-group") { checkboxGroup() },
      KindState("switch", "mixed") { mixedToggles() },
      KindState("switch", "own-style", contentCharacters: "●○") { lampToggles() },
      KindState("switch", "flip") { switchFlip(isOn: false) },
      KindState("switch", "flip-step-1") { switchFlip(isOn: true) },
      KindState("switch", "preview") { switchPreview() },

      KindState("button", "default") { button() },
      KindState("button", "busy") { buttonBusy(step: 0) },
      KindState("button", "busy-step-1") { buttonBusy(step: 1) },
      KindState("button", "busy-step-2") { buttonBusy(step: 2) },

      KindState("buttons", "default") { buttons() },
      KindState("buttons", "preview") { buttonsPreview() },

      KindState("field", "default") { field() },
      KindState("field", "row") { fieldRow() },
      KindState("field", "grid") { fieldGrid() },
      KindState("field", "validate") { fieldValidate(step: 0) },
      KindState("field", "validate-step-1") { fieldValidate(step: 1) },
      KindState("field", "validate-step-2") { fieldValidate(step: 2) },
      KindState("field", "preview", contentCharacters: "–") { fieldPreview() },
    ]
  }

  /// The Input states the kinds cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap(
        "editor", "preview-vim-normal",
        lacks: "the document's focus on the editor: the reference draws the program's "
          + "caret only while the focus names the field"),
      KindGap(
        "editor", "preview-vim-visual",
        lacks: "the document's focus on the editor: the reference draws the program's "
          + "selection only while the focus names the field"),
      KindGap(
        "editor", "preview-attachment-chip",
        lacks: "the props `kind` and `expansion` of the card in its chips row"),
      KindGap("input", "default", lacks: "the prop `typeahead`"),
    ]
  }
}

// MARK: - Editor

extension InputPage {
  /// Nine lines of a plan, which a field capped at five lines shows part of.
  private static let longDraft = [
    "Plan for the greeting:", "1. Add a welcome function to src/greet.py",
    "2. Keep greet as an alias for one release", "3. Rename the tests to match",
    "4. Update the README example", "5. Run the suite with coverage",
    "6. Check the docs build", "7. Bump the version", "8. Write the changelog entry",
  ].joined(separator: "\n")

  /// A path with no break in it.
  private static let longPath =
    "Open /Users/example/projects/greeting-service/packages/core/src/templates/"
    + "localized/ja/welcome-message-template-with-a-very-long-name.json"

  /// The section `editor`: every look of the editor in one column, a hidden draft among
  /// them, and the composer the reference docks below. The state draws the dock as main
  /// content, after the column.
  @ViewBuilder
  private static func editorDefault() -> some View {
    VStack(spacing: .md) {
      Editor(text: "Post the changelog after @review")
        .cursor(32)
        .anchor(25)
        .suggestedText(" and tag it")
        .decor([EditorDecor(from: 25, to: 32, .accent)])
        .prompt([span("> ", .muted)])
        .lineLimit(6)
        .sendable()
        .role("demo.draft")
        .help("Draft note")
        .tone(.accent)
        .grow(1)
      Editor()
        .placeholder("Write a reply, Enter to send")
        .buttons([
          EditorButton("attach", icon: .plus).help("Attach file"),
          EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter")
            .help("Send"),
        ])
        .onSubmit {}
        .accessibilityLabel("Reply")
        .editorStyle(.field)
      Editor(text: "local total = 42\nprint(total)\n")
        .language("lua")
        .highlight(false)
        .cursor(6)
        .decor([EditorDecor(from: 6, to: 11, .accent, effect: .pulse)])
        .gutter(["1 | ", "2 | ", "3 | "])
        .virtualText(["  : integer", "", ""])
        .wrap(false)
        .lineLimit(2)
        .topline(1)
        .followCursor(false)
      Editor(text: "Ship the notes to the teamm.")
        .language("markdown")
        .highlight(true)
        .decor([EditorDecor(from: 22, to: 27, .typo)])
      Editor(text: "pnpm test")
        .prompt([span("$ ", .muted)])
        .cursor(9)
        .typeahead()
        .accessibilityLabel("Shell input")
      Editor(text: "git status").mode("INSERT").cursor(3).editorStyle(.well)
      Editor(text: "git status").mode("NORMAL").cursor(0)
      Editor(text: "Two files changed, one test added.")
        .readOnly()
        .accessibilityLabel("Generated summary")
        .frame(minWidth: .characters(30), maxHeight: .lines(6))
      Editor(text: "Old draft").tone(.warning).hidden()
      composerDock()
    }
  }

  /// The dock of the section `editor`: a composer with a prompt, a copy button, a stop
  /// button that cannot run, and a busy one.
  private static func composerDock() -> some View {
    Editor(text: "Summarize the failing test")
      .cursor(26)
      .prompt([span("> ", .muted)])
      .buttons([
        EditorButton("attach", icon: .plus).help("Attach file"),
        EditorButton("copy", icon: .copy, style: .plain).help("Copy draft"),
        EditorButton("stop", icon: .xmark, role: .destructive).help("Stop")
          .disabled(reason: "Nothing running"),
        EditorButton("run", text: "Run", role: .primary).busy(),
        EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter")
          .help("Send"),
      ])
      .onSubmit {}
      .accessibilityLabel("Message")
      .editorStyle(.field)
  }

  /// The section `editor typing`: a draft, a suggestion after the caret, and the draft
  /// with the suggestion taken.
  @ViewBuilder
  private static func editorTyping(step: Int) -> some View {
    switch step {
    case 0:
      Editor(text: "Post the changelog").cursor(18).accessibilityLabel("Draft")
    case 1:
      Editor(text: "Post the changelog after @review")
        .cursor(32)
        .suggestedText(" and tag it")
        .accessibilityLabel("Draft")
    default:
      Editor(text: "Post the changelog after @review.").cursor(33).accessibilityLabel(
        "Draft")
    }
  }

  /// A draft of the preview composer holding `text`, with the caret at its end, as omp
  /// sends one: sendable.
  private static func draft(_ text: String) -> Editor {
    Editor(text: text).cursor(text.utf16.count).sendable()
  }

  /// The previews' composer as omp sends it: a column holding the line with the editor,
  /// and the bar with its spacer and the Send keycap. The state draws it as main content,
  /// where the reference sits it in the dock.
  @ViewBuilder
  private static func composer(_ editor: Editor, role: String = "omp.editor")
    -> some View
  {
    VStack {
      HStack(alignment: .top, spacing: .sm) {
        editor.grow(1)
      }
      .role("omp.composer.line")
      HStack(alignment: .center, spacing: .sm) {
        HStack {}.grow(1)
        KeyCaps("enter").role("omp.composer.send").help("Send \u{23CE}")
      }
      .role("omp.composer.bar")
    }
    .role(role)
  }
}

// MARK: - Input

extension InputPage {
  /// The section `input addons`: icons, keycaps, clear buttons, steppers, units, wells
  /// around a value, secrets, and buttons in every look.
  @ViewBuilder
  private static func inputAddons() -> some View {
    VStack(spacing: .md) {
      Input(text: "alice")
        .placeholder("Search rows")
        .icon(.search)
        .keyCaps("cmd", "f")
        .clearable()
        .cursor(5)
        .accessibilityLabel("Search rows")
        .inputStyle(.field)
      Input(text: "4096").stepper().unit("bytes")
      Input(text: "api.example")
        .mono()
        .icon(.link)
        .prefix("https://")
        .suffix(".com")
        .buttons([EditorButton("open", text: "Open", icon: .open)])
      Input(text: "vk-test-7b3d5e")
        .secret()
        .revealed(false)
        .buttons([EditorButton("copy", icon: .copy).help("Copy key")])
        .accessibilityLabel("API key")
      Input(text: "vk-test-7b3d5e").secret().revealed().mono()
      Input(text: "Summarize the logs")
        .placeholder("Ask a question…")
        .cursor(18)
        .buttons([
          EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter")
            .help("Send"),
          EditorButton("clear", icon: .xmark, style: .plain).help("Clear"),
          EditorButton("stop", text: "Stop", role: .destructive).keyboardShortcut("esc")
            .help("Stop run"),
          EditorButton("save", text: "Save").disabled(reason: "Nothing to save"),
          EditorButton("mode=fast", text: "Fast"),
          EditorButton("run", text: "Run", role: .primary).busy(),
          EditorButton("delete", icon: .trash).disabled().help("Delete"),
        ])
      Input().icon(.search).placeholder("Search").keyCaps("esc")
    }
  }

  /// The section `input typing`: two letters of a search, the word, and the field
  /// cleared.
  @ViewBuilder
  private static func inputTyping(step: Int) -> some View {
    switch step {
    case 0: findInput("al").cursor(2)
    case 1: findInput("alice").cursor(5)
    default: findInput("").cursor(0)
    }
  }

  private static func findInput(_ text: String) -> Input {
    Input(text: text).icon(.search).clearable().placeholder("Search rows")
  }

  /// The preview `input`: one line in each look.
  @ViewBuilder
  private static func inputPreview() -> some View {
    Input(text: "worker logs")
      .cursor(6)
      .anchor(0)
      .placeholder("Filter")
      .prompt([span("/", .muted)])
    Input(text: "alice").icon(.search).clearable().placeholder("Search rows")
    Input().icon(.search).keyCaps("cmd", "f").placeholder("Search rows")
    Input(text: "4096").stepper().unit("bytes")
    Input(text: "vk-test-7b3d5e").secret()
    Input(text: "api.example")
      .mono()
      .prefix("https://")
      .suffix(".com")
      .buttons([EditorButton("open", text: "Open", icon: .open)])
    Input(text: "Summarize the logs")
      .buttons([
        EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter"),
        EditorButton("stop", text: "Stop", role: .destructive),
      ])
  }
}

// MARK: - A driven input

extension InputPage {
  /// A search field whose text the program owns, over the text it holds and the last one it
  /// was sent: Enter and the button at the field's end send it, and the mark in the field
  /// clears it. The button under them is on the letter `q`, which a person typing does not
  /// press.
  @MainActor
  package final class DrivenInput: Application {
    private var text = ""
    private var sent = ""
    private var quits = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Input(text: Binding(get: { self.text }, set: { self.text = $0 }))
          .icon(.search).clearable().placeholder("Search rows")
          .buttons([EditorButton("send", text: "Send", role: .primary)])
          .onSubmit { self.sent = self.text }
          .onAction { action in
            switch action.name {
            case "clear": self.text = ""
            case "send": self.sent = self.text
            default: break
            }
          }
        Text("text: \(text)")
        Text("sent: \(sent)")
        Button("Quit \(quits)") { self.quits += 1 }.keyboardShortcut("q")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - A driven editor

extension InputPage {
  /// A draft the program owns, over the text it holds and the last one it was sent, a row
  /// of each written with `|` between its lines. Enter and the button under the editor send
  /// it, and Ctrl-J breaks the line. The well grows to three rows and then scrolls. The
  /// button at the end is on the letter `q`, which a person typing does not press.
  @MainActor
  package final class DrivenEditor: Application {
    private var text = ""
    private var sent = ""
    private var quits = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Editor(text: Binding(get: { self.text }, set: { self.text = $0 }))
          .placeholder("Write a reply")
          .lineLimit(3)
          .buttons([EditorButton("send", text: "Send", role: .primary)])
          .onSubmit { self.sent = self.text }
          .onAction { _ in self.sent = self.text }
        Text("text: \(Self.line(text))")
        Text("sent: \(Self.line(sent))")
        Button("Quit \(quits)") { self.quits += 1 }.keyboardShortcut("q")
      }
    }

    package init() {}

    private static func line(_ text: String) -> String {
      text.split(separator: "\n", omittingEmptySubsequences: false).joined(separator: "|")
    }

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - OneTimeCodeField

extension InputPage {
  /// The section `otp`: every look, grouping, masks, and states.
  @ViewBuilder
  private static func oneTimeCodeField() -> some View {
    VStack(spacing: .md) {
      Text("Type the digits texted to •••• 17")
      OneTimeCodeField(text: "481", length: 6)
        .group(3)
        .cursor(3)
        .hint("Code sent to •••• 17")
        .tone(.accent)
        .help("One-off code")
        .accessibilityLabel("Verification code")
      OneTimeCodeField(text: "48", length: 6).group(3).cursor(2).hint("Lapses in 0:24")
        .oneTimeCodeFieldStyle(.joined)
      OneTimeCodeField(text: "4819", length: 4).group(0).withoutCursor()
        .oneTimeCodeFieldStyle(
          .underline)
      OneTimeCodeField(text: "", length: 8).group(4).cursor(0)
      OneTimeCodeField(text: "48").mask(.dot)
      OneTimeCodeField(text: "48").mask(.character("*"))
      OneTimeCodeField(text: "481927").state(.error).hint(
        "Incorrect code. Request a new one.")
      OneTimeCodeField(text: "4819", length: 4)
        .group(0)
        .state(.success)
        .hint("Verified")
        .oneTimeCodeFieldStyle(.underline)
      OneTimeCodeField(text: "").disabled()
      OneTimeCodeField(text: "").disabled(reason: "Sign in first")
    }
  }

  /// The section `otp entry`: four digits typed, a wrong code, and a right one.
  @ViewBuilder
  private static func oneTimeCodeFieldEntry(step: Int) -> some View {
    switch step {
    case 0:
      OneTimeCodeField(text: "4819", length: 6).group(3).cursor(4).hint("Lapses in 0:24")
    case 1:
      OneTimeCodeField(text: "481927", length: 6)
        .group(3)
        .state(.error)
        .hint("Incorrect code. Request a new one.")
    default:
      OneTimeCodeField(text: "481927", length: 6).group(3).state(.success).hint(
        "Verified")
    }
  }

  /// The preview `otp`: the three looks and a few states.
  @ViewBuilder
  private static func oneTimeCodeFieldPreview() -> some View {
    OneTimeCodeField(text: "481", length: 6).hint("Code sent to •••• 17")
    OneTimeCodeField(text: "48").oneTimeCodeFieldStyle(.joined)
    OneTimeCodeField(text: "4819", length: 4).group(0).withoutCursor()
      .oneTimeCodeFieldStyle(
        .underline)
    OneTimeCodeField(text: "481927").state(.error).hint(
      "Incorrect code. Request a new one.")
    OneTimeCodeField(text: "48").mask(.dot)
    OneTimeCodeField(text: "").disabled(reason: "Sign in first")
  }
}

// MARK: - A driven code

extension InputPage {
  /// A sign-in code the program checks as soon as it is whole. It verifies `481927` and
  /// refuses any other, and clears the code on Escape, which the code leaves to it. The
  /// button under it is on the letter `q`, which a person typing does not press.
  @MainActor
  package final class DrivenOneTimeCodeField: Application {
    private var code = ""
    private var checks = 0
    private var quits = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        OneTimeCodeField(
          text: Binding(
            get: { self.code },
            set: {
              self.code = $0
              self.checks += $0.count == 6 ? 1 : 0
            })
        )
        .state(verdict)
        .hint(hint)
        Text("code: \(code)")
        Text("checks: \(checks)")
        Button("Quit \(quits)") { self.quits += 1 }.keyboardShortcut("q")
      }
    }

    private var verdict: OneTimeCodeFieldState? {
      guard code.count == 6 else {
        return nil
      }
      return code == "481927" ? .success : .error
    }

    private var hint: String {
      switch verdict {
      case .error: "Incorrect code"
      case .success: "Verified"
      case nil: "Code sent to •••• 17"
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      if case .key(let key) = event, key.kind != .release, key.code == .escape {
        code = ""
      }
    }
  }
}

// MARK: - Picker's menu

extension InputPage {
  /// The models of the sections `select` and `select menu`.
  @ChoiceBuilder<String>
  private static var models: ChoiceGroup<String> {
    Section("Anthropic") {
      Text("Heron 4.5").tag("sonnet").hint("$3 / $15").icon(.provider("anthropic"))
      Text("Opus 4.1").tag("opus").hint("$15 / $75").icon(.provider("anthropic"))
      Text("Haiku 4.5").tag("haiku").hint("$1 / $5")
      Text("Sonnet 3").tag("legacy").hint("retired").disabled()
    }
    Text("auto").tag("auto")
  }

  /// The matches of the section `select search`.
  @ChoiceBuilder<String>
  private static var matches: ChoiceGroup<String> {
    Section("Anthropic") {
      Text("Heron 4.5").tag("sonnet").hint("200k").icon(.provider("anthropic"))
      Text("Sonnet 4").tag("sonnet4").hint("200k").icon(.provider("anthropic"))
    }
    Section("Perplexity") {
      Text("Sonar Pro").tag("sonar").hint("200k").icon(.provider("perplexity"))
    }
  }

  /// How long logs are kept.
  @ChoiceBuilder<String>
  private static var terms: ChoiceGroup<String> {
    Text("For a week").tag("week").hint("Enough to look into a failure")
    Text("For a month").tag("month")
    Text("For ever").tag("ever").disabled(reason: "Your plan keeps 30 days")
    Text("For a day").tag("day")
  }

  /// The section `select`: the menu's field with a current model, a placeholder, and a
  /// disabled picker.
  @ViewBuilder
  private static func select() -> some View {
    VStack(spacing: .md) {
      Picker("Model", selection: "sonnet") {
        models
      }
      .controlSize(.md)
      .open(false)
      .active("sonnet")
      .pickerStyle(.menu)
      .tone(.accent)
      .help("Model")
      Picker(selection: nil) {
        for name in ["us-east-1", "eu-west-1", "ap-south-1"] {
          Text(name).tag(name)
        }
      }
      .controlSize(.sm)
      .placeholder("Select a zone…")
      Picker(selection: "haiku") {
        for name in ["haiku", "sonnet"] {
          Text(name).tag(name)
        }
      }
      .disabled(reason: "Set by your plan")
    }
  }

  /// The section `select menu`: both looks open, then closed on the chosen model.
  @ViewBuilder
  private static func selectMenu(step: Int) -> some View {
    VStack(spacing: .md) {
      if step == 0 {
        Picker("Model", selection: "sonnet") {
          models
        }.open().active("opus")
        Picker("Model", selection: "sonnet") {
          models
        }
        .open()
        .active("haiku")
        .pickerStyle(.quietMenu)
      } else {
        Picker("Model", selection: "opus") {
          models
        }.open(false).active("opus")
        Picker("Model", selection: "opus") {
          models
        }
        .open(false)
        .pickerStyle(.quietMenu)
      }
    }
  }

  /// The section `select search`: a filter with matches, an empty one, and none found.
  @ViewBuilder
  private static func selectSearch() -> some View {
    VStack(spacing: .md) {
      Picker(selection: "sonnet") {
        matches
      }
      .searchable()
      .query("son")
      .cursor(3)
      .total(24)
      .open()
      .active("sonnet")
      .placeholder("Filter models…")
      .accessibilityLabel("Model search")
      Picker("Repo", selection: nil) {
        for name in ["acme-api", "acme-web", "acme-docs"] {
          Text(name).tag(name)
        }
      }
      .searchable()
      .query("")
      .cursor(0)
      .placeholder("Find a project…")
      .open()
      .pickerStyle(.quietMenu)
      Picker(selection: String?.none) {

      }
      .searchable().query("gpt-9").total(24).open().emptyText("Nothing found")
    }
  }

  /// The section `select states`: a long value, a disabled quiet picker, icons on
  /// options, and no options.
  @ViewBuilder
  private static func selectStates() -> some View {
    VStack(spacing: .md) {
      Picker("Branch", selection: "feature/very-long-branch-name-for-the-release-train") {
        for name in ["feature/very-long-branch-name-for-the-release-train", "main"] {
          Text(name).tag(name)
        }
      }
      .controlSize(.sm)
      VStack(spacing: .md) {
        Picker("Effort", selection: "high") {
          for name in ["low", "high"] {
            Text(name).tag(name)
          }
        }
        .controlSize(.sm)
        .disabled(reason: "Locked by the plan")
        Picker(selection: "main") {
          for name in ["main", "dev"] {
            Text(name).tag(name).icon(.branch)
          }
        }
        .controlSize(.sm)
        Picker(selection: String?.none) {

        }.placeholder("Pick a host")
      }
      .pickerStyle(.quietMenu)
    }
  }

  /// Radio buttons: a column with hints and an option ruled out, a row, one in a field with
  /// an error, and a disabled group.
  @ViewBuilder
  private static func selectRadio() -> some View {
    VStack(spacing: .md) {
      Picker("Keep logs", selection: "week") {
        terms
      }
      Picker("Theme", selection: "Dark") {
        for name in ["Light", "Dark", "System"] {
          Text(name).tag(name)
        }
      }
      .axis(.horizontal)
      Field("Channel") {
        Picker(selection: String?.none) {
          for name in ["Stable", "Preview"] {
            Text(name).tag(name)
          }
        }
      }
      .required().error("Choose a channel")
      Picker("Region", selection: "Europe") {
        for name in ["Europe", "Asia"] {
          Text(name).tag(name)
        }
      }
      .disabled(reason: "Set by your team")
    }
    .pickerStyle(.radioGroup)
  }

  /// Segments: with a label, with nothing chosen and one ruled out, alone in a field,
  /// disabled, and four names that a narrow row draws as the menu.
  @ViewBuilder
  private static func selectSegments() -> some View {
    VStack(spacing: .md) {
      Picker("Theme", selection: "Dark") {
        for name in ["Light", "Dark", "System"] {
          Text(name).tag(name)
        }
      }
      Picker("Channel", selection: String?.none) {
        Text("Stable").tag("Stable")
        Text("Preview").tag("Preview")
        Text("Nightly").tag("Nightly").disabled()
      }
      Field("Density") {
        Picker(selection: "Cosy") {
          for name in ["Cosy", "Compact"] {
            Text(name).tag(name)
          }
        }
      }
      Picker("Region", selection: "Europe") {
        for name in ["Europe", "Asia"] {
          Text(name).tag(name)
        }
      }
      .disabled(reason: "Set by your team")
      Picker("Zone", selection: "Frankfurt") {
        for name in ["Frankfurt", "Stockholm", "Singapore", "Sydney"] {
          Text(name).tag(name)
        }
      }
    }
    .pickerStyle(.segmented)
  }

  /// The preview `select`: closed in both looks, then open with the current option
  /// checked.
  @ViewBuilder
  private static func selectPreview() -> some View {
    Picker(selection: "eu-west-1") {
      for name in ["eu-west-1", "us-east-1"] {
        Text(name).tag(name)
      }
    }
    Picker("Model", selection: "sonnet") {
      Text("Sonnet 4.5").tag("sonnet").hint("$3 / $15")
      Text("Opus 4.1").tag("opus").hint("$15 / $75")
    }
    .pickerStyle(.quietMenu)
    Picker(selection: "sonnet") {
      Text("Sonnet 4.5").tag("sonnet").hint("default")
      Text("Opus 4.1").tag("opus").hint("deep")
      Text("Haiku 4.5").tag("haiku").hint("fast")
    }
    .open()
    .active("opus")
  }
}

// MARK: - Calendar

extension InputPage {
  /// The marks of the deploy calendar.
  private static let deployMarks = [
    CalendarMark("2026-10-08"), CalendarMark("2026-10-14", tone: .warning),
  ]

  /// The section `calendar`: a range of days beside a calendar with limits, marks, and a
  /// note, then both moved on.
  @ViewBuilder
  private static func calendar(step: Int) -> some View {
    HStack(spacing: .lg) {
      if step == 0 {
        CalendarControl(.range("2026-10-12", "2026-10-16"))
          .range()
          .month("2026-10")
          .today("2026-10-30")
        CalendarControl(.day("2026-10-21"))
          .earliest("2026-10-06")
          .latest("2026-10-27")
          .weekStart(.sunday)
          .marks(deployMarks)
          .note("Builds run Mon–Wed · 3 queued")
          .cursor("2026-10-21")
      } else {
        CalendarControl(.range("2026-11-02", "2026-11-06"))
          .range()
          .month("2026-11")
          .today("2026-10-30")
        CalendarControl(.day("2026-10-22"))
          .earliest("2026-10-06")
          .latest("2026-10-27")
          .weekStart(.sunday)
          .marks(deployMarks)
          .note("Builds run Mon–Wed · 3 queued")
      }
    }
  }

  /// The section `calendar week`: a range with its start picked and no end yet, a week
  /// with presets, and a day strip.
  @ViewBuilder
  private static func calendarWeek() -> some View {
    VStack(spacing: .md) {
      CalendarControl(.range("2026-10-12", nil))
        .range()
        .month("2026-10")
        .today("2026-10-12")
        .marks([CalendarMark("2026-10-19", tone: .success)])
      CalendarControl(.range("2026-10-24", "2026-10-30"))
        .week()
        .range()
        .preset("7d")
        .presets([
          CalendarPreset("today", label: "Today"),
          CalendarPreset("yesterday", label: "Yesterday"),
          CalendarPreset("7d", label: "Past week"),
          CalendarPreset("30d", label: "Past month"),
          CalendarPreset("custom", label: "Custom…"),
        ])
        .note("7 days · 1,052 jobs")
      CalendarControl(.day("2026-10-27")).week().today("2026-10-30").presets([])
    }
  }

  /// The preview `calendar`: a month with a range, one with marks, and a week with
  /// presets.
  @ViewBuilder
  private static func calendarPreview() -> some View {
    VStack(spacing: .md) {
      CalendarControl(.range("2026-10-12", "2026-10-16"))
        .range()
        .today("2026-10-30")
        .month("2026-10")
      CalendarControl(.day("2026-10-21"))
        .earliest("2026-10-06")
        .latest("2026-10-27")
        .weekStart(.sunday)
        .today("2026-10-30")
        .marks(deployMarks)
        .note("3 pickups booked, Tue to Thursday")
      CalendarControl(.range("2026-10-24", "2026-10-30"))
        .week()
        .range()
        .today("2026-10-30")
        .preset("7d")
        .presets([
          CalendarPreset("today", label: "Today"),
          CalendarPreset("7d", label: "Last 7 days"),
          CalendarPreset("30d", label: "Last 30 days"),
        ])
        .note("7 days · 1,284 jobs")
    }
  }
}

// MARK: - Driven by a program

extension InputPage {
  /// The `calendar` default state's range with the program owning the value and the month,
  /// and two rows under the calendar that tell what the program holds.
  @MainActor
  package final class DrivenCalendar: Application {
    private var value = CalendarValue.range("2026-10-12", "2026-10-16")
    private var month = "2026-10"

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        CalendarControl(value)
          .range()
          .month(month)
          .today("2026-10-30")
          .onChange { self.value = $0 }
          .onMonth { self.month = $0 }
        Text(held)
        Text("month: \(month)")
      }
    }

    private var held: String {
      switch value {
      case .day(let day): day
      case .range(let first, let last): "\(first) to \(last ?? "none")"
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// A month with limits above a week with presets, with the program owning what each
  /// holds.
  @MainActor
  package final class DrivenCalendars: Application {
    private var day = CalendarValue.day("2026-10-21")
    private var week = CalendarValue.range("2026-10-24", "2026-10-30")
    private var preset = "7d"

    package var body: some View {
      VStack(spacing: .md) {
        CalendarControl(day)
          .earliest("2026-09-07")
          .latest("2026-10-27")
          .month("2026-10")
          .onChange { self.day = $0 }
        CalendarControl(week)
          .week()
          .range()
          .today("2026-10-30")
          .preset(preset)
          .presets([
            CalendarPreset("today", label: "Today"),
            CalendarPreset("7d", label: "Last 7 days"),
            CalendarPreset("30d", label: "Last 30 days"),
          ])
          .onChange { self.week = $0 }
          .onSelect { self.preset = $0 }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - Date

extension InputPage {
  /// `view` with a handler that keeps nothing: a field with none is read-only, and shows
  /// its value alone.
  private static func changeable(_ view: DateControl) -> DateControl {
    view.onChange { _ in }
  }

  /// The section `date`: a day, a placeholder with limits, a range, and an empty range.
  @ViewBuilder
  private static func date() -> some View {
    VStack(spacing: .md) {
      changeable(DateControl(.day("2026-10-30")).today("2026-10-12"))
      changeable(
        DateControl()
          .placeholder("Start day")
          .earliest("2026-10-06")
          .weekStart(.sunday)
          .cursor("2026-10-07"))
      changeable(DateControl(.range("2026-10-19", "2026-10-30")).range())
      changeable(DateControl().range().placeholder("Choose days").today("2026-10-12"))
    }
  }

  /// The section `date open`: a day's field under its calendar, which covers the field of
  /// a range waiting for its end, then both closed on the chosen days.
  @ViewBuilder
  private static func dateOpen(step: Int) -> some View {
    VStack(spacing: .md) {
      changeable(
        DateControl(.day("2026-10-30"))
          .open(step == 0)
          .month("2026-10")
          .latest("2026-10-31")
          .marks([CalendarMark("2026-10-08"), CalendarMark("2026-10-14", tone: .info)])
          .note("Due on Friday"))
      changeable(
        DateControl(.range("2026-10-19", step == 0 ? nil : "2026-10-27"))
          .range()
          .open(false)
          .month("2026-10")
          .earliest("2026-10-06")
          .latest("2026-10-27")
          .weekStart(.monday))
    }
  }

  /// The preview `date`: closed with a day, with a range, with a placeholder, and open.
  @ViewBuilder
  private static func datePreview() -> some View {
    VStack(spacing: .md) {
      changeable(DateControl(.day("2026-10-30")))
      changeable(DateControl(.range("2026-10-19", "2026-10-30")).range())
      changeable(DateControl().placeholder("Start date").today("2026-10-12"))
      changeable(
        DateControl(.day("2026-10-30")).open().today("2026-10-12").month("2026-10"))
    }
  }
}

// MARK: - Picker's menu, driven

extension InputPage {
  /// A small form of pickers whose values the program holds: a model out of more than the
  /// menu shows, a searched region with wide names and a theme.
  ///
  /// Two rows say what the program holds, how often a picker told it of an opening or a
  /// close, and the last query. A query holding `!` disables the region while its menu is
  /// open.
  @MainActor
  package final class DrivenPickerMenu: Application {
    private var model = "m2"
    private var region: String?
    private var theme = "dark"
    private var query = ""
    private var toggles = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 1) {
        VStack(alignment: .leading, spacing: 0) {
          Text("model \(model), region \(region ?? "-"), theme \(theme)")
          Text("toggles: \(toggles) query: \(query)")
        }
        Picker("Model", selection: model) {
          for number in 1...14 {
            Text("Model \(number)").tag("m\(number)")
          }
        }
        .onToggle { _ in self.toggles += 1 }
        .onChange { self.model = $0 }
        Picker("Region", selection: region) {
          Text("東京 Tokyo").tag("tokyo")
          Text("大阪 Osaka").tag("osaka")
          Text("Zürich").tag("zurich")
        }
        .searchable()
        .disabled(query.contains("!"))
        .onToggle { _ in self.toggles += 1 }
        .onEdit { text, _ in self.query = text }
        .onChange { self.region = $0 }
        Picker("Theme", selection: theme) {
          for name in ["light", "dark", "system"] {
            Text(name).tag(name)
          }
        }
        .onToggle { _ in self.toggles += 1 }
        .onChange { self.theme = $0 }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// Two radio groups whose values the program holds: how long to keep logs, in a field and
  /// not chosen yet, and a theme in a row. The first row says what the program holds, the
  /// second how often it was asked to change that.
  @MainActor
  package final class DrivenRadioGroup: Application {
    private var term: String?
    private var theme = "Dark"
    private var changes = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 1) {
        VStack(alignment: .leading, spacing: 0) {
          Text("keep \(term ?? "-"), theme \(theme)")
          Text("changes: \(changes)")
        }
        Field("Keep logs") {
          Picker(selection: term) {
            terms
          }
          .onChange {
            self.term = $0
            self.changes += 1
          }
        }
        Picker("Theme", selection: theme) {
          for name in ["Light", "Dark", "System"] {
            Text(name).tag(name)
          }
        }
        .axis(.horizontal)
        .onChange {
          self.theme = $0
          self.changes += 1
        }
      }
      .pickerStyle(.radioGroup)
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// Two pickers as segments whose values the program holds: a channel, in a field and not
  /// chosen yet, and a theme with its label. The first row says what the program holds, the
  /// second how often it was asked to change that.
  @MainActor
  package final class DrivenSegments: Application {
    private var channel: String?
    private var theme = "Dark"
    private var changes = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 1) {
        VStack(alignment: .leading, spacing: 0) {
          Text("\(channel ?? "-"), \(theme)")
          Text("changes: \(changes)")
        }
        Field("Channel") {
          Picker(selection: channel) {
            Text("Stable").tag("Stable")
            Text("Preview").tag("Preview").disabled()
            Text("Nightly").tag("Nightly")
          }
          .onChange {
            self.channel = $0
            self.changes += 1
          }
        }
        Picker("Theme", selection: theme) {
          for name in ["Light", "Dark", "System"] {
            Text(name).tag(name)
          }
        }
        .onChange {
          self.theme = $0
          self.changes += 1
        }
      }
      .pickerStyle(.segmented)
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }

  /// A release checklist that scrolls, with the branch to release from chosen between two
  /// of its steps.
  @MainActor
  package final class DrivenScrollingPickerMenu: Application {
    private var branch = "main"
    private var toggles = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 1) {
        VStack(alignment: .leading, spacing: 0) {
          Text("releasing from \(branch)")
          Text("toggles: \(toggles)")
        }
        Text("Release checklist")
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            Text("1. Merge the open pull requests")
            Text("2. Update the changelog")
            Picker("Branch", selection: branch) {
              for name in ["main", "release/2.0"] {
                Text(name).tag(name)
              }
            }
            .onToggle { _ in self.toggles += 1 }
            .onChange { self.branch = $0 }
            Text("3. Tag the new version")
            Text("4. Build the archives")
            Text("5. Publish the release notes")
            Text("6. Announce the release")
          }
        }
        .frame(maxHeight: .lines(5))
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - Date, driven

extension InputPage {
  /// A day's field above a range's, with the program owning each value and keeping neither
  /// calendar's `open`. It refuses a day before today and says why under that field until
  /// the next pick it takes, and rows tell what it holds and what the fields told it.
  @MainActor
  package final class DrivenDates: Application {
    private static let today = "2026-10-12"

    private var day = CalendarValue.day("2026-10-30")
    private var days = CalendarValue.range("2026-10-19", "2026-10-30")
    private var shown = false
    private var refused: String?

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        dayField
        Field("Days") {
          DateControl(days)
            .range()
            .today(Self.today)
            .onToggle { self.shown = !$0 }
            .onChange {
              self.days = $0
              self.refused = nil
            }
        }
        Text(held(day))
        Text(held(days))
        Text("calendar: \(shown ? "shown" : "closed")")
        Text("refused: \(refused ?? "none")")
      }
    }

    private var dayField: some View {
      let field = Field("Day") {
        DateControl(day)
          .today(Self.today)
          .latest("2026-10-31")
          .onToggle { self.shown = !$0 }
          .onChange {
            guard case .day(let picked) = $0 else {
              return
            }
            guard picked >= Self.today else {
              self.refused = picked
              return
            }
            self.day = $0
            self.refused = nil
          }
      }
      return refused == nil ? field : field.error("Pick October 12 or later")
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func held(_ value: CalendarValue) -> String {
      switch value {
      case .day(let day): day
      case .range(let first, let last): "\(first) to \(last ?? "none")"
      }
    }
  }
}

// MARK: - Slider

extension InputPage {
  // The samples of `slider`, `slider accent`, and the preview are inert, so they draw
  // unfocused and no key reaches them.

  /// The section `slider`: units, formats, every tick setting, disabled sliders, and a
  /// range.
  @ViewBuilder
  private static func slider() -> some View {
    VStack(spacing: .sm) {
      Slider("Opacity", value: 72, in: 0...100, step: 1)
        .unit("%")
        .ticks(.hidden)
        .accessibilityLabel("Opacity")
      Slider("Font size", value: 13, in: 9...24, step: 1).unit("px").format(.number)
      Slider("Row spacing", value: 1.45, in: 1...2, step: 0.05).ticks(.divisions(4))
      Slider("Steps", value: 0.5, in: 0...1, step: 0.25)
        .ticks(.at([0, 0.25, 0.5, 0.75, 1]))
      Slider("Ticks", value: 3, in: 0...10, step: 1).ticks(.everyStep)
      Slider("Volume", value: 40).disabled(reason: "Muted by your admin")
      Slider("Locked", value: 20).disabled()
      Slider("Sepia", value: 0.9, in: 0...1, step: 0.01).format(.percent)
      Slider("Latency", values: 200...1_200, in: 0...2_000, step: 50).format(.duration)
    }
  }

  /// The section `slider accent`: the accent look with ticks, formats, a range, and a
  /// disabled slider.
  @ViewBuilder
  private static func sliderAccent() -> some View {
    VStack(spacing: .md) {
      Slider("Temperature", value: 0.6, in: 0...1, step: 0.1)
        .ticks(.everyStep)
        .tone(.accent)
      Slider("Budget", value: 0.9, in: 0...1, step: 0.01)
        .format(.percent)
        .ticks(.at([0, 0.5, 1]))
      Slider("Window", values: 200...1_200, in: 0...2_000, step: 50)
        .format(.duration)
        .ticks(.divisions(4))
      Slider("Fixed", value: 0.3, in: 0...1, step: 0.1)
        .ticks(.hidden)
        .disabled(reason: "Set by the model")
    }
    .sliderStyle(.accent)
  }

  /// The section `slider drag`: the temperature at `value`.
  @ViewBuilder
  private static func sliderDrag(_ value: Double) -> some View {
    Slider("Temperature", value: value, in: 0...1, step: 0.1)
      .ticks(.everyStep)
      .sliderStyle(.accent)
  }

  /// The preview `slider`: both looks, a range, and a disabled slider.
  @ViewBuilder
  private static func sliderPreview() -> some View {
    VStack(spacing: .sm) {
      Slider("Opacity", value: 72, step: 1).unit("%")
      Slider("Latency", values: 200...1_200, in: 0...2_000, step: 50).format(.duration)
      Slider("Temperature", value: 0.6, in: 0...1, step: 0.1).sliderStyle(.accent)
      Slider("Volume", value: 40).disabled(reason: "Muted by your admin")
    }
  }
}

// MARK: - Slider, driven

extension InputPage {
  /// The `slider drag` slider with the program owning the temperature, which starts at 0.6:
  /// the arrows or a drag along the track set another, and the line under it tells it.
  @MainActor
  package final class DrivenSlider: Application {
    private var temperature = 0.6

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Slider("Temperature", value: temperature, in: 0...1, step: 0.1)
          .ticks(.everyStep)
          .onChange { if case .single(let value) = $0 { self.temperature = value } }
          .sliderStyle(.accent)
        Text("temperature: \(temperature)")
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - Toggle

extension InputPage {
  /// The section `switch`: a toggle in three styles, on and off, disabled, and with labels. It is
  /// inert, so it draws unfocused and no key reaches it.
  @ViewBuilder
  private static func switches() -> some View {
    VStack(spacing: .sm) {
      Toggle("Wrap text", isOn: true)
        .hint("Fold lines to fit the pane")
        .help("Used by all the panes")
      Toggle("Clock on lines", isOn: false)
      Toggle("Sync preferences", isOn: true).disabled(reason: "Managed by your team")
      Toggle("Offline mode", isOn: false).disabled()
      Toggle("Auto-scroll", isOn: true).toggleStyle(.compactSwitch)
      Toggle("Show dotfiles", isOn: false).toggleStyle(.compactSwitch)
      Toggle("Group by owner", isOn: true).disabled(reason: "Locked").toggleStyle(
        .compactSwitch)
      Toggle("Telemetry", isOn: false).toggleStyle(.segmented)
      Toggle("Theme", isOn: true)
        .labels(off: "Light", on: "Dark")
        .toggleStyle(.segmented)
        .tone(.accent)
      Toggle("Mode", isOn: false)
        .labels(off: "dry", on: "live")
        .disabled()
        .toggleStyle(.segmented)
    }
    .inert()
  }

  /// Checkboxes checked, empty, mixed, and disabled with and without a reason. No section of
  /// the reference shows them: a terminal that draws its own kinds has no checkbox.
  @ViewBuilder
  private static func checkboxes() -> some View {
    VStack(spacing: .sm) {
      Toggle("Show hidden files", isOn: true)
      Toggle("Follow symbolic links", isOn: false)
      Toggle("All file types", isOn: false).mixed()
      Toggle("Sync settings", isOn: true).disabled(reason: "Managed by your team")
      Toggle("Offline mode", isOn: false).disabled()
    }
    .toggleStyle(.checkbox)
    .inert()
  }

  /// A checkbox that stands for the three under it, which differ, and a disabled one.
  @ViewBuilder
  private static func checkboxGroup() -> some View {
    CheckboxGroup(events: .constant(NotifiedEvent.samples)).inert()
  }

  /// A mixed toggle in each of the other looks: the switch, the compact one, the segment, and
  /// the word a field shows.
  @ViewBuilder
  private static func mixedToggles() -> some View {
    VStack(spacing: .sm) {
      Toggle("Word wrap", isOn: false).mixed()
      Toggle("Auto-scroll", isOn: false).mixed().toggleStyle(.compactSwitch)
      Toggle("Telemetry", isOn: false).mixed().toggleStyle(.segmented)
      Field { Toggle(isOn: false).mixed() }
    }
    .inert()
  }

  /// Toggles in a style of the catalogue's own: on, off, mixed, with a hint, and disabled for
  /// a reason. No section of the reference shows them.
  @ViewBuilder
  private static func lampToggles() -> some View {
    VStack(spacing: .sm) {
      Toggle("Recording", isOn: true)
      Toggle("Microphone", isOn: false).hint("Records what you say")
      Toggle("All channels", isOn: false).mixed()
      Toggle("Upload", isOn: true).disabled(reason: "No network")
    }
    .toggleStyle(.lamp)
    .inert()
  }

  /// The section `switch flip`: a toggle off, then on.
  @ViewBuilder
  private static func switchFlip(isOn: Bool) -> some View {
    Toggle("Wrap text", isOn: isOn).hint("Fold lines to fit the pane").inert()
  }

  /// The preview `switch`: a toggle in three styles, inert like the section.
  @ViewBuilder
  private static func switchPreview() -> some View {
    VStack(spacing: .sm) {
      Toggle("Hide blank rows", isOn: true).hint("Closes up the gaps in a report")
      Toggle("Mute the bell", isOn: true).toggleStyle(.compactSwitch)
      Toggle("Theme", isOn: true).labels(off: "Light", on: "Dark").toggleStyle(.segmented)
    }
    .inert()
  }
}

extension InputPage {
  /// A toggle with a hint and one with two named sides, each turned by the program.
  ///
  /// The first line says what the program holds and how often a toggle asked it for a
  /// state. A key or a press asks; the toggle turns because the program sets `isOn`.
  @MainActor
  package final class DrivenToggle: Application {
    private var wrap = false
    private var dark = false
    private var asked = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Text("wrap: \(wrap ? "on" : "off") theme: \(dark ? "dark" : "light") x\(asked)")
        Toggle("Wrap text", isOn: wrap)
          .hint("Fold lines to fit the pane")
          .onChange {
            self.wrap = $0
            self.asked += 1
          }
        Toggle("Theme", isOn: dark)
          .labels(off: "Light", on: "Dark")
          .onChange {
            self.dark = $0
            self.asked += 1
          }
          .toggleStyle(.segmented)
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

/// A style of a program's own: a lamp before the label, lit while the toggle is on.
private struct LampToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    let marksLamp = configuration.isFocused && configuration.label == nil
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: 1) {
        Text(configuration.isMixed ? "-" : configuration.isOn ? "●" : "○")
          .bold(marksLamp)
          .underline(marksLamp)
        if let label = configuration.label {
          Text(label)
            .bold(configuration.isFocused)
            .underline(configuration.isFocused)
        }
        if !configuration.isEnabled {
          Text("(off limits)")
        }
      }
      if let hint = configuration.hint {
        Text(hint).italic()
      }
    }
  }
}

extension ToggleStyle where Self == LampToggleStyle {
  fileprivate static var lamp: Self { Self() }
}

extension InputPage {
  /// Toggles in a style of the program's own, turned by the program: one with a label, one
  /// that a field names, and a disabled one.
  ///
  /// The first line says what the program holds and how often a toggle asked it for a state.
  package final class DrivenLamps: Application {
    private var isRecording = false
    private var isMuted = false
    private var asked = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Text(
          "recording: \(isRecording ? "on" : "off") muted: \(isMuted ? "on" : "off") "
            + "x\(asked)")
        Toggle("Recording", isOn: isRecording).onChange {
          self.isRecording = $0
          self.asked += 1
        }
        Field("Mute") {
          Toggle(isOn: isMuted).onChange {
            self.isMuted = $0
            self.asked += 1
          }
        }.fieldStyle(.row)
        Toggle("Upload", isOn: true).disabled(reason: "No network")
      }
      .toggleStyle(.lamp)
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

/// A thing the program can tell a person about.
private struct NotifiedEvent {
  static let samples = [
    Self(name: "Failed runs", notifies: true),
    Self(name: "Finished runs", notifies: false),
    Self(name: "New releases", notifies: true),
  ]

  var name: String
  var notifies: Bool
}

/// A field with a checkbox for all of `events` over one for each, and a disabled checkbox
/// under it.
private struct CheckboxGroup: View {
  let events: Binding<[NotifiedEvent]>

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Field("Notify me about") {
        VStack(alignment: .leading, spacing: 0) {
          Toggle("All events", sources: events, isOn: \.notifies)
          ForEach(Array(events.wrappedValue.enumerated()), id: \.element.name) { item in
            Toggle(
              item.element.name,
              isOn: Binding(
                get: { events.wrappedValue[item.offset].notifies },
                set: { events.wrappedValue[item.offset].notifies = $0 })
            )
            .padding(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 0))
          }
        }
      }
      Toggle("Sync settings", isOn: true).disabled(reason: "Managed by your team")
    }
    .toggleStyle(.checkbox)
  }
}

extension InputPage {
  /// Three checkboxes under the one that stands for them, whose states the program holds, and
  /// a disabled one.
  package final class DrivenCheckboxes: Application {
    private var events = NotifiedEvent.samples

    package var body: some View {
      CheckboxGroup(events: Binding(get: { self.events }, set: { self.events = $0 }))
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - Field

extension InputPage {
  /// A form of two fields around toggles, whose states the program holds: the first line
  /// says what it holds and how often a toggle asked it for a state (`xN`).
  package final class DrivenField: Application {
    private var notify = false
    private var telemetry = false
    private var asked = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Text(
          "notify: \(notify ? "on" : "off") telemetry: \(telemetry ? "on" : "off") "
            + "x\(asked)")
        VStack {
          Field("Notifications") {
            Toggle(isOn: notify).onChange {
              self.notify = $0
              self.asked += 1
            }
          }
          .hint("Email on each deploy")
          Field("Telemetry") {
            Toggle(isOn: telemetry).onChange {
              self.telemetry = $0
              self.asked += 1
            }
          }
          .warning("Needed for alerts")
          .fieldStyle(.row)
        }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
  }
}

// MARK: - Button

extension InputPage {
  /// The section `button`: every variant, the compact size, a pressed button, a busy one,
  /// and a disabled one.
  ///
  /// Keys: `⌘ ⏎` and `r` press `Deploy` and `Refresh` wherever focus is, each sending the
  /// described event `click`, the same event a left click on the button sends; a busy or
  /// disabled button sends nothing, and `Tab` moves no focus onto a button.
  @ViewBuilder
  private static func button() -> some View {
    VStack(spacing: .md) {
      HStack(spacing: .sm) {
        Button("Deploy", role: .primary).keyboardShortcut("cmd", "enter")
        Button("Refresh", icon: .repeat).keyboardShortcut("r")
        Button("Follow").pressed().buttonStyle(.plain)
        Button("Delete", role: .destructive).help("Delete this deploy")
        Button("Cancel").disabled()
      }
      HStack(spacing: .sm) {
        Button("Approve").controlSize(.sm)
        Button("Retry", icon: .repeat).controlSize(.sm)
        Button("Saving").controlSize(.sm).busy()
        Button("Publish").controlSize(.sm).disabled(reason: "Log in to publish")
        Button(icon: .more)
          .controlSize(.sm)
          .help("Other choices")
          .accessibilityLabel("Other choices")
        Button("Filter").controlSize(.sm).pressed().tone(.accent).buttonStyle(.plain)
      }
      HStack(spacing: .sm) {
        Button("Deploying", icon: .rocket, role: .primary).busy()
        Button("Rerun", icon: .repeat)
      }
    }
  }

  /// The section `button busy`: a button, working, and finished.
  ///
  /// The app sets `busy` when `click` arrives and `disabled` when the work is done; the
  /// button sends nothing in either state, and flips neither prop itself.
  @ViewBuilder
  private static func buttonBusy(step: Int) -> some View {
    switch step {
    case 0:
      Button("Save", role: .primary).controlSize(.sm)
    case 1:
      Button("Save", role: .primary).controlSize(.sm).busy()
    default:
      Button("Save", role: .primary).controlSize(.sm).disabled(reason: "Already saved")
    }
  }
}

// MARK: - Buttons

extension InputPage {
  /// The section `buttons`: joined groups, split buttons, a toolbar, and a plain group.
  ///
  /// Keys: none; a group takes no focus, and no button here declares a key. A left click on
  /// a button sends the described event `click` to it, the event `click` with the button's
  /// index sends to the group; a busy or disabled button sends nothing, and a click on a
  /// divider is the button's after it, and a click on a cap is no button's.
  @ViewBuilder
  private static func buttons() -> some View {
    VStack(spacing: .md) {
      HStack(spacing: .lg) {
        Buttons(label: "History") {
          Button("Undo", icon: .undo)
          Button("Redo", icon: .redo)
        }
        .buttonsStyle(.joined)
        Buttons(label: "Dates") {
          Button(icon: .arrowLeft).help("Previous")
          Button("Today")
          Button(icon: .arrowRight).help("Next")
        }
        .buttonsStyle(.joined)
        Buttons {
          Button("Keep")
          Button("Discard", role: .destructive)
          Button("Commit").disabled()
          Button("Saving").busy()
        }
        .controlSize(.sm)
        .buttonsStyle(.joined)
      }
      HStack(spacing: .lg) {
        Buttons {
          Button("Deploy", icon: .rocket, role: .primary)
          Button(icon: .chevronDown, role: .primary).help("Release options")
        }
        .split()
        Buttons {
          Button("Run", icon: .run)
          Button(icon: .chevronDown).help("Run options")
        }
        .split()
        .controlSize(.sm)
      }
      HStack(spacing: .lg) {
        Buttons(label: "View") {
          Button(icon: .search).help("Find")
          Button(icon: .eye).pressed().help("Preview")
          Button(icon: .more).disabled(reason: "Nothing selected").help("More")
          Button(icon: .trash, role: .destructive).help("Delete")
        }
        .buttonsStyle(.toolbar)
        Buttons(label: "Format") {
          Button("Bold", icon: .bold).pressed()
          Button("Italic", icon: .italic)
          Button("Mono", icon: .code)
        }
        .controlSize(.sm)
      }
    }
  }

  /// The preview `buttons`: a joined group, a decision group, a split button, and a
  /// toolbar.
  ///
  /// Keys: none; the clicks and described events of the section `buttons`. The groups drop
  /// children from the right as the width shrinks, and a dropped child still takes the key
  /// it declares and shows it in the key legend.
  @ViewBuilder
  private static func buttonsPreview() -> some View {
    Buttons(label: "History") {
      Button("Undo", icon: .undo)
      Button("Redo", icon: .redo)
    }
    Buttons {
      Button("Keep")
      Button("Discard", role: .destructive)
      Button("Commit").disabled(reason: "Nothing to commit")
      Button("Saving").busy()
    }
    Buttons {
      Button("Deploy", icon: .rocket, role: .primary)
      Button(icon: .chevronDown, role: .primary).help("Deploy options")
    }
    .split()
    Buttons(label: "View") {
      Button(icon: .search).help("Find")
      Button(icon: .eye).pressed().help("Preview")
      Button(icon: .more).help("More")
    }
    .buttonsStyle(.toolbar)
  }
}

// MARK: - Field

extension InputPage {
  /// The section `field`: a hint and a required mark, an error, a warning, flags without
  /// a note, and styled labels and hints.
  @ViewBuilder
  private static func field() -> some View {
    VStack(spacing: .md) {
      Field("App name") {
        Input(text: "booking-api")
      }
      .hint("Lowercase letters, numbers and hyphens")
      .required()
      .tone(.accent)
      Field("Port") {
        Input(text: "70000")
      }
      .error("Enter a valid port number")
      .fieldStyle(.stacked)
      Field("Region") {
        Picker(selection: "eu-west-1") {
          for name in ["eu-west-1", "us-east-1"] {
            Text(name).tag(name)
          }
        }
      }
      .warning("eu-west-1 is nearly at capacity")
      Field("Token") {
        Input().secret().placeholder("Required")
      }
      .error()
      Field("Sync") {
        Toggle("Sync now", isOn: true)
      }
      .warning()
      Field([span("API", .strong), span(" key")] as [TextSpan]) {
        Input(text: "vk-test-7b3d5e").secret()
      }
      .hint([span("Stored in "), span("~/.config/vale", .path)] as [TextSpan])
    }
  }

  /// The section `field row`: the label beside the control, with hints, a warning, and an
  /// error.
  @ViewBuilder
  private static func fieldRow() -> some View {
    VStack(spacing: .none) {
      Field("Auto-update") {
        Picker(selection: "daily") {
          for name in ["never", "daily", "weekly"] {
            Text(name).tag(name)
          }
        }
      }
      .hint("Looks each day, updates at boot")
      .fieldStyle(.row)
      Field("Retries") {
        Input(text: "3").stepper()
      }.fieldStyle(.row)
      Field("Endpoint") {
        Input(text: "https://ci.example.com")
      }
      .warning("Slow to respond, retrying")
      .fieldStyle(.row)
      Field("Open at login") {
        Toggle(isOn: true)
      }
      .hint("Start vale-api when you sign in")
      .fieldStyle(.row)
      Field("Telemetry") {
        Toggle(isOn: false)
      }
      .error("Turned off by your admin")
      .fieldStyle(.row)
    }
  }

  /// The section `field grid`: labels in a column of a set width, with a warning, an
  /// error, a hint, and no label.
  @ViewBuilder
  private static func fieldGrid() -> some View {
    VStack(spacing: .md) {
      Field("Name") {
        Input(text: "users")
      }
      .labelWidth(.characters(14))
      .fieldStyle(.grid)
      Field("Region") {
        Picker(selection: "eu-west-1") {
          Text("eu-west-1").tag("eu-west-1")
        }
      }
      .labelWidth(.characters(14))
      .warning("Almost at its limit")
      .fieldStyle(.grid)
      Field("Replicas") {
        Input(text: "3")
      }
      .labelWidth(.fraction(0.3))
      .error("This region allows at most 2 replicas")
      .fieldStyle(.grid)
      Field("Public") {
        Toggle(isOn: false)
      }
      .labelWidth(.characters(14))
      .hint("Visible to anyone with the URL")
      .fieldStyle(.grid)
      Field {
        Toggle("Back up daily", isOn: true)
      }
      .labelWidth(.characters(14))
      .fieldStyle(.grid)
    }
  }

  /// The section `field validate`: an error, the value fixed, and an empty value flagged.
  @ViewBuilder
  private static func fieldValidate(step: Int) -> some View {
    switch step {
    case 0:
      Field("Port") {
        Input(text: "70000")
      }
      .error("Enter a valid port number")
    case 1:
      Field("Port") {
        Input(text: "8080")
      }
    default:
      Field("Port") {
        Input(text: "")
      }
      .error()
    }
  }

  /// The preview `field`: the three looks around inputs, a picker, a toggle, and a date,
  /// with a hint, an error, and a warning.
  @ViewBuilder
  private static func fieldPreview() -> some View {
    VStack(spacing: .md) {
      Field("Service name") {
        Input(text: "booking-api")
      }
      .hint("Plain small letters, numbers, dashes")
      .required()
      Field("Port") {
        Input(text: "70000")
      }
      .error("Only 1 to 65535")
      Field("Region") {
        Picker(selection: "eu-west-1") {
          for name in ["eu-west-1", "us-east-1"] {
            Text(name).tag(name)
          }
        }
      }
      .warning("Near the limit")
      Field("Auto-update") {
        Picker(selection: "Daily") {
          for name in ["Never", "Daily", "Weekly"] {
            Text(name).tag(name)
          }
        }
      }
      .hint("Look nightly, apply on close")
      .fieldStyle(.row)
      Field("Open at sign-in") {
        Toggle(isOn: true)
      }
      .hint("Start when you sign in")
      .fieldStyle(.row)
      Field("Telemetry") {
        Toggle(isOn: false)
      }
      .error("Locked by your administrator")
      .fieldStyle(.row)
      Field("Replicas") {
        Input(text: "3")
      }
      .error("Your plan has 2 at most")
      .fieldStyle(.grid)
      Field("Due") {
        changeable(DateControl(.day("2026-10-30")))
      }.fieldStyle(.grid)
    }
  }
}
