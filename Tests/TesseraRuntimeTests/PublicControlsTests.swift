import Tessera
import Testing

/// Every public form of the buttons and the toggle, written as a program writes it, with
/// `import Tessera` alone.
@MainActor
struct PublicControlsTests {
  @Test
  func `disabled written on a control keeps its type`() {
    // The control's own `disabled(_:)` wins over the one every view takes, so what follows
    // may be the control's too.
    let button = Button("Save") {}.disabled().busy()
    let toggle = Toggle("Wrap", isOn: true).disabled().hint("Fold long lines")
    _ = (button, toggle)
  }

  @Test
  func `every public form of a button compiles`() {
    let buttons: [Button] = [
      Button("Save"),
      Button("Save", icon: .plus, role: .primary) {},
      Button(icon: .trash, role: .destructive) {},
      Button("Refresh").keyboardShortcut("r"),
      Button("Deploy").keyboardShortcut("cmd", "enter"),
      Button("Deploy").keyboardShortcut(["cmd", "enter"]),
      Button("Follow").pressed().busy(false),
      Button("Publish").disabled(reason: "Log in first").disabled(false),
    ]
    let group = Buttons(label: "Pane actions") {
      Button(icon: .trash) {}
    }
    _ = (buttons, group.buttonsStyle(.automatic).buttonsStyle(.joined))
    _ = group.buttonsStyle(.toolbar).buttonStyle(.plain).buttonStyle(.automatic)
      .disabled()
    _ = (ButtonRole.allCases, EnabledReader().disabled())
  }

  @Test
  func `every public form of a toggle compiles`() {
    struct Event { var notifies = false }
    let toggles: [Toggle] = [
      Toggle(isOn: true),
      Toggle("Wrap", isOn: .constant(false)),
      Toggle("All", sources: .constant([Event()]), isOn: \.notifies),
      Toggle("Some", isOn: true).mixed().labels(off: "Never", on: "Always"),
      Toggle("Sync", isOn: false).disabled(reason: "Managed by your team").onChange { _ in
      },
    ]
    _ = toggles[0].toggleStyle(.automatic).toggleStyle(.switch).toggleStyle(
      .compactSwitch)
    _ = toggles[0].toggleStyle(.checkbox).toggleStyle(.segmented).toggleStyle(
      LampToggleStyle())
  }

  @Test
  func `every public form of the facts and figures compiles`() {
    let facts = KeyValueView([
      KeyValueItem("Species", "Red panda"),
      KeyValueItem("Health", "Good", icon: .check, tone: .success),
      KeyValueItem("Snack", TextSpan("apples", tokens: [.strong])),
    ])
    let figures = Stats([
      StatsItem("Visitors", value: "412"),
      StatsItem("Animals fed", value: "38", sub: "of 41", tone: .warning),
    ])
    _ = (facts, figures, KeyValueViewStyle.automatic)
    _ = facts.keyValueViewStyle(.grid).keyValueViewStyle(.inline)
  }

  @Test
  func `every public form of an avatar and a group of them compiles`() {
    let keepers = [
      Avatar("Ada Lovelace"), Avatar("feeder"), Avatar(icon: .branch),
      Avatar(), Avatar("Ben", icon: .check).status(.success).controlSize(.xs),
    ]
    let groups = [
      Avatars(keepers), Avatars(keepers, max: 3, label: "keepers").controlSize(.lg),
    ]
    var wording = Wording()
    wording.avatars.more = { "\($0) more" }
    _ = (groups, wording)
  }

  @Test
  func `every public form of a gauge compiles`() {
    let parts = [
      GaugePart(3, token: .info), .gap(1),
      GaugePart(2, token: .warning, hatch: true),
    ]
    let gauges = [
      Gauge(value: 0.7),
      Gauge(value: nil),
      Gauge("Water", value: 5.2, in: 0...8),
      Gauge(parts: parts, in: 0...10),
      Gauge("Feed", parts: parts, value: 5, in: 0...10),
    ]
    let full = Gauge(value: 0.7)
      .thresholds(Thresholds(warn: 0.8, bad: 0.95))
      .marks([GaugeMark(at: 0.9, tone: .error, icon: .warning)])
      .currentValueLabel("70%")
      .total("of the tank")
      .steps(10)
      .controlSize(.lg)
    _ = (gauges, GaugeStyle.automatic)
    _ = full.gaugeStyle(.bar).gaugeStyle(.blocks).gaugeStyle(.ring)
    _ = (ControlSize.sm, ControlSize.md, ControlSize.lg)
  }

  @Test
  func `every public form of a chart compiles`() {
    let gaps: [Double?] = [1, nil, 3]
    let bar = ChartBar(3, label: "Mon", tone: .warning).help("3 feeds")
    let point = ChartValue(2, label: "noon").help("2 naps")
    let series = [
      ChartSeries("owls", token: .info, values: [point, nil, 4]),
      ChartSeries(values: [1.0, 2]),
      ChartSeries(values: gaps),
    ]
    let charts = [
      Chart(bars: [bar]),
      Chart(bars: [1.0, 2]),
      Chart(spark: [bar]),
      Chart(spark: [1.0, 2]),
      Chart(line: [point]),
      Chart(line: [1.0, 2]),
      Chart(line: gaps),
      Chart(lines: series),
      Chart(area: [point]),
      Chart(area: [1.0, 2]),
      Chart(area: gaps),
      Chart(areas: series),
      Chart(donut: [ChartSegment(2, label: "naps", token: .success).help("2 naps")]),
      Chart(heatmap: [[0.5, nil]]),
    ]
    let full = Chart(line: [1.0, 2])
      .controlSize(.lg)
      .token(.info)
      .summary("Naps")
      .unit("h")
      .lastValue(false)
      .lastValue("2 h")
      .labels(["a", "b"])
      .domain(0...4)
      .domain(min: 0)
      .marks([ChartMark(3, tone: .error, label: "limit")])
      .total("2 h")
      .caption("today")
      .rows(["dusk"])
      .columns([ChartColumn(at: 0, label: "Mon")])
      .cellHelp([["quiet"]])
    var wording = Wording()
    wording.chart.thousand = " mille"
    _ = (charts, wording)
    _ = full.chartLineStyle(.braille).chartLineStyle(.joined)
  }

  @Test
  func `every public form of an attachment compiles`() {
    let states: [AttachmentState] = [
      .idle, .uploading, .uploading(0.3), .processing, .processing(0.5), .done, .failed,
      .failed("Too large"),
    ]
    let files = [
      Attachment("feeding-plan.pdf"),
      Attachment("otter-pups.jpg", size: 2_400_000).state(states[2]).detail("3 pages"),
      Attachment("vet-report.pdf")
        .onRemove {}
        .onRetry {}
        .actions { Button("Open") {}.keyboardShortcut("o").help("Open the report") },
    ]
    _ = (files, AttachmentStyle.automatic)
    _ = files[0].attachmentStyle(.chip).attachmentStyle(.pill).attachmentStyle(.tile)
  }

  @Test
  func `every public form of an image compiles`() {
    let picture = Picture(width: 1, height: 1, rgba: [0, 0, 0, 255])
    #expect(picture?.width == 1)
    _ = picture.map { Image($0, label: "A newt").frame(maxHeight: 4) }
  }

  @Test
  func `the words of the controls are the program's to change`() {
    var wording = Wording()
    wording.legend.press = "appuyer"
    wording.attachment.retry = "Réessayer"
    wording.image.unnamed = "Image sans titre"
    wording.legend.buttonTitle = \.self
    wording.legend.toggle = "basculer"
    wording.legend.choose = "choisir"
    wording.toggle.off = "Non"
    wording.toggle.on = "Oui"
    #expect(wording != Wording())
  }
}

private struct EnabledReader: View {
  var body: some View {
    EnvironmentReader { environment in
      Text(environment.isEnabled ? "on" : "off")
    }
  }
}

private struct LampToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    let state = configuration.isMixed ? "-" : configuration.isOn ? "*" : "o"
    let extras = [
      configuration.label, configuration.hint,
      configuration.isFocused ? "focused" : nil,
      configuration.isEnabled ? nil : "off limits",
    ]
    return BuiltInToggleStyle.switch.makeBody(configuration: configuration)
      .help(([state] + extras.compactMap(\.self)).joined(separator: " "))
  }
}

/// Every public form of the picker and the slider, written as a program writes it, with
/// `import Tessera` alone.
@MainActor
struct PublicChoiceControlsTests {
  private enum Theme { case light, dark }

  @Test
  func `every form of a picker and a slider is written publicly`() {
    var theme = Theme.light
    var chosen: Theme?
    let binding = Binding(get: { theme }, set: { theme = $0 })
    @ChoiceBuilder<Theme> var options: ChoiceGroup<Theme> {
      Text("Light").tag(.light)
      Section("Night") {
        Text("Dark").tag(.dark).icon(.plus).hint("For night").disabled(false)
          .disabled(reason: "Not yet")
      }
    }
    let picker = Picker("Theme", selection: binding) {
      options
    }
    .placeholder("Pick one").searchable().controlSize(.sm).axis(.horizontal)
    .disabled().disabled(reason: "Log in first").onChange { _ in }
    _ = Picker(selection: theme) {
      options
    }
    _ = Picker(selection: Binding(get: { chosen }, set: { chosen = $0 })) {
      options
    }
    _ = Picker("Fruit", selection: "apple") {
      for name in ["apple", "pear"] {
        Text(name).tag(name)
      }
    }
    _ = picker.pickerStyle(.automatic).pickerStyle(.menu).pickerStyle(.quietMenu)
      .pickerStyle(.radioGroup).pickerStyle(.segmented)

    var level = 4.0
    var range = 2.0...6.0
    let slider = Slider("Level", value: level, in: 0...10, step: 1).unit("%")
      .format(.duration).ticks(.divisions(4)).disabled().disabled(reason: "Locked")
      .onChange { value in
        if case .single(let number) = value { level = number }
        if case .range(let bounds) = value { range = bounds }
      }
    _ = Slider(values: range)
    _ = Slider(values: range, in: 0...10)
    _ = Slider(value: Binding(get: { level }, set: { level = $0 }))
    _ = Slider(values: Binding(get: { range }, set: { range = $0 }))
    _ = slider.ticks(.at([0, 50])).sliderStyle(.automatic).sliderStyle(.accent)

    var wording = Wording()
    wording.picker.noOptions = "Aucune"
    wording.picker.nothingFound = "Rien"
    wording.picker.search = "Chercher"
    wording.picker.select = "Choisir"
    wording.legend.open = "ouvrir"
    wording.legend.close = "fermer"
    wording.legend.move = "aller"
    wording.legend.cancel = "annuler"
    wording.legend.lower = "moins"
    wording.legend.higher = "plus"
    wording.legend.otherThumb = "autre"
    #expect(wording != Wording())
  }

  @Test
  func `every public form of a list compiles`() {
    enum Room { case den, pond }
    var room = Room.den
    var chosen: Room?
    let required = List(selection: Binding(get: { room }, set: { room = $0 })) {
      Text("Rooms")
      Item("Den").detail("Dry").value("2").icon(.moon).hint("d").hint(["g", "d"]).id(
        Room.den)
      Item("Pond").disabled().onSelect {}.id(Room.pond)
    }
    .empty("No rooms").max(lines: 3).onSelect { _ in }.onActivate { _ in }
    _ = required.rowActivates(on: .firstPress).rowActivates(on: .secondPress)
    _ = List(selection: Binding(get: { chosen }, set: { chosen = $0 })) {
      ForEach([Room.den, .pond], id: \.self) { Item("\($0)") }
    }
    _ = List(selection: room) { Item("Den").id(Room.den) }.onSelect { room = $0 }
    _ = List { Text("Den") }

    var wording = Wording()
    wording.legend.page = "Seite"
    _ = Text("Den").wording(wording)
  }
}

/// The text entry views, written as a program writes them, with `import Tessera` alone.
@MainActor
struct PublicTextEntryTests {
  @Test
  func `a command palette, a file finder and a recipe picker are written publicly`() {
    enum Command: Hashable { case open, reload, quit }
    struct File: Hashable { var path: String }
    var (command, file, query) = (Command.open, File?.none, "")
    let palette = SearchPanel(items: [
      SearchPanelItem("Open…", value: Command.open).icon(.file).badges([Chip("ctrl o")]),
      SearchPanelItem("Reload", value: .reload).disabled(reason: "Nothing is open"),
      SearchPanelItem("Quit", value: .quit).tone(.error).help("Leaves the app"),
    ])
    .placeholder("Type a command").noun("commands")
    .onActivate { command = $0 }.onClose {}
    let files = [File(path: "Package.swift"), File(path: "README.md")]
    let finder = SearchPanel(
      items: files.map { SearchPanelItem($0.path, value: $0) },
      selection: Binding {
        file
      } set: {
        file = $0
      }
    ) {
      Text(file?.path ?? "")
    }
    .title("Files").icon(.file).size(.lg).preview(.side)
    .query(
      Binding {
        query
      } set: {
        query = $0
      }
    ).matched(to: query)
    .state(.failed).message("The disk is away").onEdit { _ in }.onSelect { _ in }
    let recipes = SearchPanel(
      items: [
        SearchPanelItem("Soup", value: 1).detail("Starter").mark(SearchPanelMark("Soup"))
          .chips([SearchPanelChip("vegan").on()]),
        SearchPanelItem("Cake", value: 2).dot(.warning).disabled(),
      ], selection: 1
    )
    .subtitle("Tonight").layout(.cards).current([1]).empty("No recipes")
    .actions([
      SearchPanelAction("Cook", role: .primary) { (id: Int) in _ = id }
        .keyboardShortcut("enter"),
      SearchPanelAction("Delete", role: .destructive) { (id: Int) in _ = id }
        .keyboardShortcut("ctrl", "d"),
      SearchPanelAction("New") {}.keyboardShortcut(["ctrl", "n"]).trailing().pressed(),
      SearchPanelAction("Import") {}.disabled(reason: "Offline").disabled(false),
    ])
    var wording = Wording()
    wording.searchPanel.actions = "Actions"
    wording.searchPanel.clearSearch = "Effacer"
    wording.searchPanel.count = { "\($0)" }
    wording.searchPanel.matches = { "\($0) sur \($1)" }
    wording.searchPanel.noMatches = { _, query in "Rien pour \(query)" }
    wording.searchPanel.none = { _ in "Rien" }
    _ = (palette, finder, recipes, wording, command)
  }

  @Test
  func `a sign-in form is written publicly`() {
    var email = ""
    var password = ""
    var code = ""
    var retries = 3
    var isRevealed = false
    var problem: String?
    let form = VStack(alignment: .leading, spacing: .md) {
      Field("Email") {
        Input(text: Binding(get: { email }, set: { email = $0 }))
          .placeholder(problem).placeholder(nil).placeholder("you@example.com").icon(
            .search
          ).clearable().keyCaps("/")
          .onSubmit {}
      }
      .hint("The one you signed up with").required()
      Field("Password") {
        Input(text: Binding(get: { password }, set: { password = $0 }))
          .secret().revealed(isRevealed)
          .buttons {
            Button("Show") { isRevealed.toggle() }
          }
          .characterLimit(64)
      }
      .error("Wrong password").error(problem != nil).error(problem).error(nil)
      .warning("Caps Lock is on").warning(false).warning(problem).warning(nil)
      .hint(problem).hint(nil)
      Field("Code") {
        OneTimeCodeField(text: Binding(get: { code }, set: { code = $0 }), length: 6)
          .group(3).mask(.visible).mask(.dot).mask(.character("*")).hint(
            "From your phone"
          )
          .hint(problem)
          .state(.error).disabled(false).onChange { _ in }
      }
      .labelWidth(.characters(12))
      Input(text: "\(retries)")
        .stepper(onIncrement: { retries += 1 }, onDecrement: { retries -= 1 }).unit(
          "times"
        )
        .prefix("up to").suffix("in all").keyCaps(["ctrl", "r"])
    }
    problem = nil
    _ = form.fieldStyle(.automatic).fieldStyle(.stacked).fieldStyle(.grid).fieldStyle(
      .row)
    _ = form.inputStyle(.automatic).inputStyle(.field)
    _ = form.oneTimeCodeFieldStyle(.automatic)

    var wording = Wording()
    wording.input.show = "Montrer"
    wording.input.hide = "Cacher"
    wording.oneTimeCodeField.cell = { "case \($0)" }
    wording.legend.submit = "envoyer"
    wording.legend.clear = "vider"
    #expect(wording != Wording())
  }

  @Test
  func `a note editor with a Send button is written publicly`() {
    var draft = ""
    let isSending = false
    let editor = Editor(text: Binding(get: { draft }, set: { draft = $0 }))
      .placeholder("Write a note").lineLimit(8).lineNumbers().wrap(false)
      .suggestedText(draft.isEmpty ? nil : " and more")
      .buttons {
        if isSending {
          Button("Stop", role: .destructive) {}
        } else {
          Button("Send", icon: .arrowUp, role: .primary) { draft = "" }
            .keyboardShortcut("ctrl", "s").disabled(reason: "Nothing to send").busy(false)
        }
        ForEach(["Fast", "Slow"], id: \.self) { mode in
          Button(mode) {}.pressed()
        }
      }
      .onChange { _ in }.onSubmit {}
    _ = editor.readOnly().disabled().disabled(reason: "Archived")
      .editorStyle(.automatic).editorStyle(.field).editorStyle(.well).characterLimit(500)
  }

  @Test
  func `a reply is explored as JSON publicly`() {
    let reply = JSON(text: #"{"animal": "owl"}"#).expanded(depth: 2)
    _ = reply.partial().partial(false)

    var wording = Wording()
    wording.json.mistake = { "\($0):\($1) \($2)" }
    wording.json.commaMissing = "virgule manquante"
    wording.lines.inText = { "(\($0) lignes)" }
    wording.legend.openBranch = "ouvrir"
    wording.legend.out = "sortir"
    #expect(wording != Wording())
  }

  @Test
  func `the views a program waits with are written publicly`() {
    let progress: [ProgressView] = [
      ProgressView(),
      ProgressView("Looking for otters"),
      ProgressView(value: 0.4),
      ProgressView("3 of 12 pods", value: 3, total: 12),
    ]
    let timers: [Elapsed] = [
      Elapsed(), Elapsed(.seconds(150)).format(.clock),
      Elapsed(stopped: .milliseconds(7_500)).format(.short),
    ]
    let rates = [Rate(), Rate(42.3, unit: "tok/s")]
    let skeletons = [
      Skeleton(), Skeleton(.text).lines(3), Skeleton(.rows).rows(3),
      Skeleton(.card).tiles(3), Skeleton(.avatar), Skeleton(.block),
    ]
    let shimmer = Shimmer("Fetching the sticks")
    for style in [SpinnerStyle.automatic, .braille, .dots, .orbit, .starburst] {
      _ = progress[0].spinnerStyle(style)
    }
    for style in [SkeletonStyle.automatic, .pulse, .shimmer, .wire] {
      _ = skeletons[0].skeletonStyle(style)
    }
    for style in [ShimmerStyle.automatic, .classic, .kitt] {
      _ = shimmer.shimmerStyle(style)
    }
    _ = (timers, rates)

    var wording = Wording()
    wording.decimalSeparator = ","
    wording.units.second = " s"
    #expect(wording != Wording())
  }

  @Test
  func `a table that is chosen from, picked in, sorted, and read is written publicly`() {
    enum Trait { case name, weight }
    struct Animal: Identifiable {
      var id: Int
      var name: String
      var weight: Double
    }
    let animals = [Animal(id: 1, name: "otter", weight: 9)]
    var picked: Set<Int> = []
    var sort: TableSort<Trait>? = TableSort(.weight, order: .reverse)

    @ColumnBuilder<TableColumn<Animal>>
    func columns() -> [TableColumn<Animal>] {
      TableColumn("Animal", value: \.name).grow().truncationMode(.middle)
        .sortable(by: Trait.name)
      TableColumn("Weight") { "\($0.weight) kg" }.trailing().priority(-1)
        .sortable(by: Trait.weight)
      if !animals.isEmpty {
        TableColumn("Mood") { _ in .badge("calm", tone: .success) }
        TableColumn("") { _ in .button(Button("Feed") {}) }
      }
    }

    _ = Table(animals, columns: columns).empty("All out")
    _ = Table(animals, selection: 1, columns: columns).onSelect { (_: Int) in }
      .onActivate { _ in }.rowDisabled { $0.weight > 100 }
    _ = Table(animals, selection: .constant(1), columns: columns)
    _ = Table(animals, selection: .constant(nil), columns: columns)
    _ = Table(["ant", "bee"], id: \.self) { TableColumn("Animal", value: \.self) }
    _ = Table(["ant", "bee"], id: \.self, selection: .constant("bee")) {
      TableColumn("Animal", value: \.self)
    }
    let table = Table(
      animals, selection: Binding(get: { picked }, set: { picked = $0 }), columns: columns
    )
    .sortOrder(Binding(get: { sort }, set: { sort = $0 }))
    .selectionBar(hint: "for the night") {
      Button("Feed") {}
      Button("Release", role: .destructive) {}
    }
    _ = table
    sort = nil
    picked = []

    var wording = Wording()
    wording.table.clear = "Vider"
    wording.table.selected = { "\($0) choisis" }
    wording.legend.sort = "trier"
    #expect(wording != Wording())
  }
}

/// The date picker, written as a program writes it, with `import Tessera` alone.
@MainActor
struct PublicDatePickerTests {
  @Test
  func `every public form of a date picker compiles`() throws {
    let first = try #require(CalendarDay(year: 2_026, month: 10, day: 6))
    let last = try #require(CalendarDay(year: 2_026, month: 10, day: 27))
    #expect(CalendarDay(year: 2_026, month: 2, day: 30) == nil)
    #expect((last.year, last.month, last.day) == (2_026, 10, 27))
    var day = first
    var due: CalendarDay?
    var stay: ClosedRange<CalendarDay>?
    var month = CalendarMonth(of: first)
    var isOpen = false
    let one = Binding(get: { day }, set: { day = $0 })
    let optional = Binding(get: { due }, set: { due = $0 })
    let range = Binding(get: { stay }, set: { stay = $0 })

    let pickers = [
      DatePicker("Opens", selection: one),
      DatePicker("Opens", selection: one, in: first...last),
      DatePicker("Opens", selection: one, in: first...),
      DatePicker("Opens", selection: one, in: ...last),
      DatePicker("Due", selection: optional),
      DatePicker("Due", selection: optional, in: first...last),
      DatePicker("Due", selection: optional, in: first...),
      DatePicker("Due", selection: optional, in: ...last),
      DatePicker("Stay", selection: range),
      DatePicker("Stay", selection: range, in: first...last),
      DatePicker("Stay", selection: range, in: first...),
      DatePicker("Stay", selection: range, in: ...last),
      DatePicker(selection: .constant(first)),
      DatePicker(selection: .constant(nil as CalendarDay?)),
      DatePicker(selection: .constant(first...last)),
    ]
    let full = pickers[0]
      .today(first).marks([last: .warning]).note("Closed on Friday").placeholder(
        "Any day"
      )
      .month(Binding(get: { month }, set: { month = $0 }))
      .open(Binding(get: { isOpen }, set: { isOpen = $0 }))
      .disabled().disabled(reason: "Set by your plan").disabled(false)
    _ = full.datePickerStyle(.automatic).datePickerStyle(.field).datePickerStyle(
      .calendar)
    _ = Text("\(month.year) \(month.month)")
    #expect(CalendarMonth(year: 2_026, month: 13) == nil)
    (day, due, stay, isOpen) = (last, last, first...last, true)
  }
}
