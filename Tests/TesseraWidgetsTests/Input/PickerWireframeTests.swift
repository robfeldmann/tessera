import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

private let tab = listKey(.tab)
private let enter = listKey(.enter)
private let down = listKey(.down)

private func type(_ text: String) -> [InputEvent] {
  text.map { listKey($0) }
}

// MARK: - Options

@ChoiceBuilder<String>
private var models: ChoiceGroup<String> {
  Section("Anthropic") {
    Text("Heron 4.5").tag("sonnet").hint("$3 / $15").icon(.provider("anthropic"))
    Text("Opus 4.1").tag("opus").hint("$15 / $75").icon(.provider("anthropic"))
    Text("Haiku 4.5").tag("haiku").hint("$1 / $5")
    Text("Sonnet 3").tag("legacy").hint("retired").disabled()
  }
  Text("auto").tag("auto")
}

@ChoiceBuilder<String>
private var matches: ChoiceGroup<String> {
  Section("Anthropic") {
    Text("Heron 4.5").tag("sonnet").hint("200k").icon(.provider("anthropic"))
    Text("Sonnet 4").tag("sonnet4").hint("200k").icon(.provider("anthropic"))
  }
  Section("Perplexity") {
    Text("Sonar Pro").tag("sonar").hint("200k").icon(.provider("perplexity"))
  }
}

private let regions = [
  "af-south-1", "ap-east-1", "ap-northeast-1", "ap-northeast-2", "ap-northeast-3",
  "ap-south-1", "ap-south-2", "ap-southeast-1", "ap-southeast-2", "ap-southeast-3",
  "ap-southeast-4", "ca-central-1", "eu-central-1", "eu-north-1", "eu-south-1",
  "eu-west-1", "eu-west-2", "eu-west-3", "il-central-1", "me-central-1", "me-south-1",
  "sa-east-1", "us-east-1", "us-west-2",
].map { Text($0).tag($0) }

// MARK: - The settings form

/// The page's settings form: a title, the fields one under another with their labels in one
/// column, and the buttons on the last row.
private struct PickerForm<Fields: View>: View {
  @ViewBuilder var fields: Fields

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(spacing: .md) {
        Text([
          TextSpan("Settings", tokens: [.strong]), TextSpan("  ", tokens: []),
          TextSpan("acme-api", tokens: [.muted]),
        ])
        fields
      }
      Spacer()
      HStack(spacing: 3) {
        Button("Save", role: .primary) {}.controlSize(.sm).keyboardShortcut("ctrl", "s")
        Button("Discard") {}.controlSize(.sm).buttonStyle(.plain)
      }
    }
  }
}

@MainActor
private func field(_ label: String, @ViewBuilder _ control: () -> some View) -> some View
{
  Field(label, content: control).labelWidth(.characters(12)).fieldStyle(.grid)
}

@MainActor
private func notify() -> some View {
  field("Notify") {
    Picker(selection: "#deploys") {
      for name in ["#deploys", "#alerts"] {
        Text(name).tag(name)
      }
    }
  }
}

@MainActor
private func logLevel() -> some View {
  field("Log level") {
    Picker(selection: "info") {
      for name in ["info", "debug"] {
        Text(name).tag(name)
      }
    }
  }
}

@MainActor
private func owner() -> some View {
  field("Owner") { Input(text: "platform") }
}

@MainActor
private func timeout() -> some View {
  field("Timeout") { Input(text: "30 s") }
}

@MainActor
private func defaultForm() -> some View {
  PickerForm {
    field("Review") {
      Picker("Model", selection: "sonnet") {
        models
      }
    }
    field("Zone") {
      Picker(selection: nil) {
        for name in ["us-east-1", "eu-west-1"] {
          Text(name).tag(name)
        }
      }
      .controlSize(.sm).placeholder("Select a zone…")
    }
    field("Fallback") {
      Picker(selection: "haiku") {
        for name in ["haiku", "sonnet"] {
          Text(name).tag(name)
        }
      }.disabled()
    }
    timeout()
    notify()
    logLevel()
  }
}

/// The form with the model to review by first, which the menu states open.
@MainActor
private func modelForm(_ style: PickerStyle) -> some View {
  PickerForm {
    field("Review") {
      Picker("Model", selection: "sonnet") {
        models
      }.pickerStyle(style)
    }
    field("Region") {
      Picker(selection: "eu-west-1") {
        Text("eu-west-1").tag("eu-west-1")
      }
    }
    owner()
    timeout()
    notify()
    logLevel()
  }
}

@MainActor
private func chosenForm() -> some View {
  PickerForm {
    field("Review") {
      Picker("Model", selection: "opus") {
        models
      }
    }
    field("Draft") {
      Picker("Model", selection: "opus") {
        models
      }.pickerStyle(.quietMenu)
    }
    owner()
    timeout()
    notify()
    logLevel()
  }
}

/// The form whose first field is searched, over the fields under its menu.
@MainActor
private func searchForm(@ViewBuilder _ first: () -> some View) -> some View {
  PickerForm {
    first()
    field("Region") {
      Picker(selection: "eu-west-1") {
        Text("eu-west-1").tag("eu-west-1")
      }
    }
    owner()
    timeout()
    notify()
  }
}

@MainActor
private func modelSearch() -> some View {
  searchForm {
    field("Review") {
      Picker("Model", selection: "sonnet") {
        matches
      }.searchable().total(24)
    }
  }
}

/// The searched field just opened, over every model.
@MainActor
private func emptySearch() -> some View {
  searchForm {
    field("Review") {
      Picker("Model", selection: "sonnet") {
        models
      }.searchable()
    }
  }
}

@MainActor
private func projectSearch() -> some View {
  searchForm {
    field("Project") {
      Picker("Repo", selection: "acme-api") {
        for name in ["acme-api", "acme-web", "acme-docs"] {
          Text(name).tag(name)
        }
      }
      .searchable()
      .placeholder("Find a project…")
      .pickerStyle(.quietMenu)
    }
  }
}

@MainActor
private func noMatchSearch() -> some View {
  searchForm {
    field("Review") {
      Picker("Model", selection: String?.none) {

      }
      .searchable().total(24).emptyText("Nothing found")
    }
  }
}

@MainActor
private func statesForm() -> some View {
  PickerForm {
    field("Branch") {
      Picker("Branch", selection: "feature/very-long-branch-name-for-the-release-train") {
        for name in ["feature/very-long-branch-name-for-the-release-train", "main"] {
          Text(name).tag(name)
        }
      }
      .controlSize(.sm)
    }
    field("Effort") {
      Picker("Effort", selection: "high") {
        for name in ["low", "high"] {
          Text(name).tag(name)
        }
      }
      .controlSize(.sm)
      .disabled(reason: "Locked by the plan")
      .pickerStyle(.quietMenu)
    }
    field("Base") {
      Picker(selection: "main") {
        Text("main").tag("main").icon(.branch)
      }
      .controlSize(.sm)
      .pickerStyle(.quietMenu)
    }
    field("Host") {
      Picker(selection: String?.none) {

      }
      .placeholder("Pick a host")
      .pickerStyle(.quietMenu)
    }
    notify()
    logLevel()
  }
}

@MainActor
private func emptyForm() -> some View {
  PickerForm {
    field("Host") {
      Picker(selection: String?.none) {

      }
      .placeholder("Pick a host")
      .pickerStyle(.quietMenu)
    }
    field("Region") {
      Picker(selection: "eu-west-1") {
        Text("eu-west-1").tag("eu-west-1")
      }
    }
    owner()
    timeout()
  }
}

@MainActor
private func previewForm() -> some View {
  PickerForm {
    field("Region") {
      Picker(selection: "eu-west-1") {
        for name in ["eu-west-1", "us-east-1"] {
          Text(name).tag(name)
        }
      }
    }
    field("Review") {
      Picker("Model", selection: "sonnet") {
        Text("Sonnet 4.5").tag("sonnet")
      }
      .pickerStyle(.quietMenu)
    }
    field("Model") {
      Picker(selection: "sonnet") {
        Text("Sonnet 4.5").tag("sonnet").hint("default")
        Text("Opus 4.1").tag("opus").hint("deep")
        Text("Haiku 4.5").tag("haiku").hint("fast")
      }
    }
    timeout()
    notify()
    logLevel()
  }
}

@MainActor
private func longForm() -> some View {
  PickerForm {
    field("Region") {
      Picker(selection: "eu-west-1") {
        for option in regions {
          option
        }
      }
    }
    field("Zone") {
      Picker(selection: "eu-west-1a") {
        Text("eu-west-1a").tag("eu-west-1a")
      }
    }
    owner()
    timeout()
    notify()
    logLevel()
  }
}

/// The form that stands low in its window, so the last menu has no room under its field.
@MainActor
private func lowForm() -> some View {
  PickerForm {
    field("Name") { Input(text: "acme-api") }
    field("Region") {
      Picker(selection: "eu-west-1") {
        Text("eu-west-1").tag("eu-west-1")
      }
    }
    owner()
    timeout()
    field("Notify") {
      Picker(selection: "#deploys") {
        for name in ["#alerts", "#deploys", "#incidents", "#random", "nobody"] {
          Text(name).tag(name)
        }
      }
    }
  }
}

// MARK: - The looks

/// The two triggers side by side in each state, as the page's first wireframe has them;
/// under 80 columns, the field trigger alone.
private struct Triggers: View {
  var labelWidth: Int
  var showsQuiet: Bool

  private var picker: Picker<String> {
    Picker(selection: "eu-west-1") {
      for name in ["eu-west-1", "us-east-1"] {
        Text(name).tag(name)
      }
    }
  }

  private var error: some View {
    HStack(spacing: 0) {
      TextRows("").frame(width: labelWidth + 1, alignment: .leading)
      Text([TextSpan("Pick another region", tokens: [.error])])
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 0) {
        TextRows("").frame(width: labelWidth + 1, alignment: .leading)
        Text([TextSpan("field", tokens: [.muted])])
          .frame(width: 32, alignment: .leading)
        if showsQuiet {
          Text([TextSpan("quiet", tokens: [.muted])])
        }
      }
      TextRows("")
      row("At rest")
      TextRows("")
      row("Focus")
      TextRows("")
      row("Invalid", isInvalid: true)
      error
      row("  focused", isInvalid: true)
      error
      row("Disabled", isDisabled: true)
      TextRows("")
      HStack(spacing: 0) {
        Text([TextSpan("sm", tokens: [.muted])])
          .frame(width: labelWidth, alignment: .leading)
        picker.controlSize(.sm)
      }
    }
  }

  private func row(
    _ label: String, isInvalid: Bool = false, isDisabled: Bool = false
  ) -> some View {
    HStack(spacing: 0) {
      Text([TextSpan(label, tokens: [.muted])])
        .frame(width: labelWidth, alignment: .leading)
      picker.disabled(isDisabled)
        .environment(\.isFieldInvalid, isInvalid)
        .frame(width: 24)
      if showsQuiet {
        picker.disabled(isDisabled).pickerStyle(.quietMenu)
          .environment(\.isFieldInvalid, isInvalid)
          .padding(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 0))
      }
    }
  }
}

// MARK: - Pinning

/// The screen of `root` under `wireframe`'s size, after `keys`.
@MainActor
private func screen<Root: View>(
  _ wireframe: Wireframe, profile: TerminalProfile, keys: [InputEvent],
  of root: @escaping @MainActor () -> Root
) async throws -> ScreenGrid {
  try await listScreen(
    of: { ListViewApp(root) }, columns: wireframe.columns, rows: wireframe.rowCount,
    profile: profile, keys: keys)
}

/// Where `screen` is not `wireframe`. A `▏` of the wireframe, `|` in ASCII, is where the
/// terminal's own cursor stands: it holds `screen` to a shown cursor there, over a blank
/// cell.
private func difference(
  of screen: ScreenGrid, from wireframe: Wireframe, caret: (column: Int, row: Int)? = nil
) -> String? {
  var wireframe = wireframe
  if let caret {
    if screen.cursor.column != caret.column || screen.cursor.row != caret.row {
      return "the cursor is at \(screen.cursor), not \(caret)"
    }
    // The page's mark for the cursor is over a blank cell of the well, styled as the cell
    // after it.
    var characters = Array(wireframe.rows[caret.row])
    if ["▏", "|"].contains(characters[caret.column]) {
      characters[caret.column] = " "
      wireframe.rows[caret.row] = String(characters)
      for keyPath in [\Wireframe.styled, \Wireframe.monochrome] {
        guard var style = wireframe[keyPath: keyPath]?.rows[caret.row] else {
          continue
        }
        var letters = Array(style)
        if caret.column < letters.count {
          letters[caret.column] = letters[caret.column + 1]
        }
        style = String(letters)
        wireframe[keyPath: keyPath]?.rows[caret.row] = style
      }
    }
  }
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true).map {
    "\($0)"
  }
}

/// A state of the form: the wireframe that draws it, what brings it there, and where the
/// cursor stands.
private struct State: Sendable, CustomTestStringConvertible {
  var wireframe: Wireframe
  var keys: [InputEvent] = []
  var profile = listProbe
  var caret: (column: Int, row: Int)?
  var form: @MainActor @Sendable () -> AnyView

  var testDescription: String { wireframe.id ?? wireframe.path }

  init<Form: View>(
    _ wireframe: Wireframe, keys: [InputEvent] = [], profile: TerminalProfile = listProbe,
    caret: (column: Int, row: Int)? = nil,
    form: @escaping @MainActor @Sendable () -> Form
  ) {
    self.wireframe = wireframe
    self.keys = keys
    self.profile = profile
    self.caret = caret
    self.form = { AnyView(form()) }
  }
}

private func states() throws -> [State] {
  try [
    State(
      Wireframe.fence("docs/design/kinds/select.md", "default-80")
    ) { defaultForm().inert() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "default-40")
    ) { defaultForm().inert() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "ascii-closed-80"),
      profile: listProbeASCII
    ) { defaultForm().inert() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "menu-80"), keys: [enter, down]
    ) { modelForm(.menu) },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "menu-40"), keys: [enter, down]
    ) { modelForm(.menu) },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "menu-34"), keys: [enter, down]
    ) { modelForm(.menu) },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "ascii-open-40"),
      keys: [enter, down], profile: listProbeASCII
    ) {
      modelForm(.menu)
    },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "mono-80"), keys: [enter, down],
      profile: listNoColour
    ) { modelForm(.menu) },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "menu-quiet-80"),
      keys: [enter, down, down]
    ) { modelForm(.quietMenu) },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "menu-quiet-40"),
      keys: [enter, down, down]
    ) { modelForm(.quietMenu) },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "menu-chosen-80")
    ) { chosenForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "menu-chosen-40")
    ) { chosenForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "search-80"),
      keys: [enter] + type("son"),
      caret: (25, 2)
    ) { modelSearch() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "search-40"),
      keys: [enter] + type("son"),
      caret: (25, 2)
    ) { modelSearch() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "ascii-search-40"),
      keys: [enter] + type("son"), profile: listProbeASCII, caret: (29, 2)
    ) {
      modelSearch()
    },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "search-empty-80"), keys: [enter],
      caret: (22, 2)
    ) { emptySearch() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "search-empty-40"), keys: [enter],
      caret: (22, 2)
    ) { emptySearch() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "search-quiet-80"), keys: [enter],
      caret: (16, 4)
    ) { projectSearch() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "search-quiet-40"), keys: [enter],
      caret: (16, 4)
    ) { projectSearch() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "search-none-80"),
      keys: [enter] + type("gpt-9"), caret: (27, 2)
    ) { noMatchSearch() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "search-none-40"),
      keys: [enter] + type("gpt-9"), caret: (27, 2)
    ) { noMatchSearch() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "states-80")
    ) { statesForm().inert() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "states-40")
    ) { statesForm().inert() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "empty-80"), keys: [enter]
    ) { emptyForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "empty-40"), keys: [enter]
    ) { emptyForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "preview-80"),
      keys: [tab, tab, enter, down]
    ) { previewForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "preview-40"),
      keys: [tab, tab, enter, down]
    ) { previewForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "long-80"), keys: [enter]
    ) { longForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "long-40"), keys: [enter]
    ) { longForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "above-80"),
      keys: [tab, tab, tab, tab, enter]
    ) { lowForm() },
    State(
      Wireframe.fence("docs/design/kinds/select.md", "above-40"),
      keys: [tab, tab, tab, tab, enter]
    ) { lowForm() },
  ]
}

// MARK: - The page's wireframes

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Picker in the wireframes of its page` {
  @Test(arguments: try states())
  fileprivate func `the settings form is the page's wireframe`(state: State) async throws
  {
    let wireframe = state.wireframe
    let screen = try await screen(
      wireframe, profile: state.profile, keys: state.keys, of: state.form)
    let difference = difference(of: screen, from: wireframe, caret: state.caret)
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: try [
      Wireframe.fence("docs/design/kinds/select.md", "looks-80"),
      Wireframe.fence("docs/design/kinds/select.md", "looks-40"),
    ])
  func `the triggers in each state are the page's wireframe`(wireframe: Wireframe)
    async throws
  {
    let isWide = wireframe.columns >= 80
    let labelWidth = isWide ? 12 : 10
    // A screen has one focused view, and the wireframe draws focus in four places: each is
    // a screen of its own, and its cells are taken from it.
    let spans: [(row: Int, columns: Range<Int>, tabs: Int)] =
      isWide
      ? [
        (4, 0..<40, 2), (4, 40..<80, 3), (8, 0..<40, 6), (8, 40..<80, 7),
      ]
      : [(4, 0..<40, 1), (8, 0..<40, 3)]
    var composed: ScreenGrid?
    for span in spans {
      let focused = try await screen(
        wireframe, profile: listProbe, keys: Array(repeating: tab, count: span.tabs)
      ) {
        Triggers(labelWidth: labelWidth, showsQuiet: isWide)
      }
      if composed == nil {
        composed = focused
      } else {
        composed?.rows[span.row].replaceSubrange(
          span.columns, with: focused.rows[span.row][span.columns])
      }
    }
    let difference = difference(of: try #require(composed), from: wireframe)
    #expect(difference == nil, "\(difference ?? "")")
  }
}
