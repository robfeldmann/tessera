import InlineSnapshotTesting
import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// The Input page's kinds as the reference lists them, in its order, each prop under its
/// reference name beside the kind's.
let inputTable: [KindTableRow] = [
  KindTableRow(
    "editor",
    Editor.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("cursor", "cursor", .integer),
      TableProp("anchor", "anchor", .integer),
      decor,
      TableProp("ghost", "ghost", .string),
      TableProp("placeholder", "placeholder", .spans),
      TableProp("prompt", "prompt", .spans),
      TableProp("mode", "mode", .string),
      TableProp("lang", "language", .string),
      TableProp("highlight", "highlight", .bool),
      TableProp("readonly", "readonly", .bool),
      TableProp("sendable", "sendable", .bool),
      TableProp("typeahead", "typeahead", .bool),
      TableProp("maxLines", "maxLines", .integer),
      TableProp("nowrap", "nowrap", .bool),
      TableProp("topline", "topline", .integer),
      TableProp("followCursor", "followCursor", .bool),
      TableProp("gutter", "gutter", .list),
      TableProp("virt", "virtualText", .list),
      TableProp("variant", "variant", .name, names: spelled("field", "well")),
      buttons,
    ],
    common: ["aria"]
  ),
  KindTableRow(
    "input",
    Input.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("cursor", "cursor", .integer),
      TableProp("anchor", "anchor", .integer),
      decor,
      TableProp("ghost", "ghost", .string),
      TableProp("placeholder", "placeholder", .spans),
      TableProp("prompt", "prompt", .spans),
      TableProp("mode", "mode", .string),
      TableProp("lang", "language", .string),
      TableProp("readonly", "readonly", .bool),
      TableProp("sendable", "sendable", .bool),
      TableProp("variant", "variant", .name, names: spelled("field", "well")),
      icon,
      TableProp("keys", "keyboardShortcut", .list),
      TableProp("mono", "mono", .bool),
      TableProp("clear", "clear", .bool),
      TableProp("prefix", "prefix", .string),
      TableProp("suffix", "suffix", .string),
      TableProp("unit", "unit", .string),
      TableProp("stepper", "stepper", .bool),
      TableProp("secret", "secret", .bool),
      TableProp("reveal", "reveal", .bool),
      buttons,
    ],
    common: ["aria"]
  ),
  KindTableRow(
    "otp",
    Otp.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("length", "length", .integer),
      TableProp("group", "group", .integer),
      TableProp(
        "cursor",
        "cursor",
        [.name, .record],
        names: ["false": "absent"],
        fields: ["<n>": "cell"]
      ),
      TableProp(
        "variant", "variant", .name, names: spelled("cells", "joined", "underline")
      ),
      TableProp(
        "mask",
        "mask",
        [.name, .record],
        names: ["true": "dot", "false": "none"],
        fields: ["<character>": "character"]
      ),
      TableProp("state", "state", .name, names: spelled("error", "success")),
      TableProp("hint", "hint", .string),
      disabled,
    ]
  ),
  KindTableRow(
    "select",
    Select.self,
    props: [
      TableProp("value", "selection", .string),
      TableProp(
        "options",
        "options",
        .list,
        fields: spelled("detail", "disabled", "group", "icon", "label", "value")
      ),
      TableProp("variant", "variant", .name, names: spelled("field", "quiet")),
      TableProp("label", "label", .string),
      TableProp("placeholder", "placeholder", .string),
      TableProp("size", "controlSize", .name, names: SharedSpellings.controlSize),
      disabled,
      TableProp("open", "open", .bool),
      TableProp("active", "active", .string),
      TableProp("search", "search", .bool),
      TableProp("query", "query", .string),
      TableProp("cursor", "cursor", .integer),
      TableProp("total", "total", .integer),
      TableProp("empty", "emptyText", .string),
    ]
  ),
  KindTableRow(
    "calendar",
    CalendarView.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("month", "week")),
      day,
      TableProp("range", "range", .bool),
      TableProp("month", "month", .string),
      TableProp("today", "today", .string),
      TableProp("min", "earliest", .string),
      TableProp("max", "latest", .string),
      TableProp("weekStart", "weekStart", .name, names: spelled("mon", "sun")),
      marks,
      TableProp("cursor", "cursor", .string),
      TableProp("presets", "presets", .list, fields: spelled("id", "label")),
      TableProp("preset", "preset", .string),
      TableProp("note", "note", .string),
    ],
  ),
  KindTableRow(
    "date",
    DateView.self,
    props: [
      day,
      TableProp("range", "range", .bool),
      TableProp("open", "open", .bool),
      TableProp("placeholder", "placeholder", .string),
      TableProp("month", "month", .string),
      TableProp("today", "today", .string),
      TableProp("min", "earliest", .string),
      TableProp("max", "latest", .string),
      TableProp("weekStart", "weekStart", .name, names: spelled("mon", "sun")),
      marks,
      TableProp("cursor", "cursor", .string),
      TableProp("note", "note", .string),
    ]
  ),
  KindTableRow(
    "slider",
    Slider.self,
    props: [
      TableProp(
        "value",
        "value",
        .record,
        fields: ["<n>": "single", "{ lo, hi }": "range"]
      ),
      TableProp(
        ["min", "max"],
        "bounds",
        .record,
        fields: ["min": "lowerBound", "max": "upperBound"]
      ),
      TableProp("step", "step", .number),
      TableProp("label", "label", .string),
      TableProp("unit", "unit", .string),
      TableProp(
        "format", "format", .name, names: spelled("duration", "number", "percent")
      ),
      TableProp(
        "ticks",
        "ticks",
        [.name, .record],
        names: ["false": "hidden", "true": "everyStep"],
        fields: ["{ number }": "at", "<n>": "divisions"]
      ),
      TableProp("variant", "variant", .name, names: spelled("accent", "default")),
      disabled,
    ]
  ),
  KindTableRow(
    "switch",
    Switch.self,
    props: [
      TableProp("on", "isOn", .bool),
      TableProp(
        "variant", "variant", .name, names: spelled("compact", "default", "segment")
      ),
      TableProp("label", "label", .string),
      TableProp("hint", "hint", .string),
      TableProp("labels", "labels", .record, fields: ["<off>": "off", "<on>": "on"]),
      disabled,
    ]
  ),
  KindTableRow(
    "button",
    Button.self,
    props: [
      TableProp("text", "title", .string),
      icon,
      TableProp("keys", "keyboardShortcut", .list),
      TableProp("variant", "variant", .name, names: SharedSpellings.buttonVariant),
      TableProp("size", "controlSize", .name, names: SharedSpellings.controlSize),
      TableProp("on", "pressed", .bool),
      disabled,
      TableProp("busy", "busy", .bool),
    ]
  ),
  KindTableRow(
    "buttons",
    Buttons<EmptyView>.self,
    props: [
      TableProp(
        "variant", "variant", .name, names: spelled("joined", "split", "toolbar")
      ),
      TableProp("size", "controlSize", .name, names: SharedSpellings.controlSize),
      TableProp("label", "label", .string),
    ]
  ),
  KindTableRow(
    "field",
    Field<EmptyView>.self,
    props: [
      TableProp("label", "label", .spans),
      TableProp("hint", "hint", .spans),
      TableProp(
        "error", "error", [.name, .record], names: ["true": "flag"],
        fields: ["<text>": "message"]
      ),
      TableProp(
        "warning", "warning", [.name, .record], names: ["true": "flag"],
        fields: ["<text>": "message"]
      ),
      TableProp("required", "required", .bool),
      TableProp(
        "labelWidth", "labelWidth", .record, fields: SharedSpellings.extentFields),
      TableProp("variant", "variant", .name, names: spelled("grid", "row", "stacked")),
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

/// A disabled prop: a flag, or the reason.
private let disabled = SharedSpellings.disabled

/// The decorations of an editor's or an input's text.
private let decor = TableProp(
  "decor",
  "decor",
  .list,
  fields: ["from": "from", "to": "to", "s": "style", "fx": "effect"]
)

/// The buttons attached to an editor or an input.
private let buttons = TableProp(
  "buttons",
  "buttons",
  .list,
  fields: [
    "act": "act", "text": "text", "icon": "icon", "variant": "variant", "keys": "keys",
    "title": "help", "disabled": "disabled", "busy": "busy",
  ]
)

/// The selection of a calendar or a date field: a day, or the ends of a range.
private let day = TableProp(
  "value",
  "selection",
  .record,
  fields: ["<day>": "day", "[<from>, <to>]": "range"]
)

/// The days of a calendar or a date field that carry a dot.
private let marks = TableProp("marks", "marks", .list, fields: spelled("date", "tone"))

/// Views that together set every prop of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    Editor("let x = 1")
      .cursor(3)
      .anchor(0)
      .decor([EditorDecor(from: 0, to: 3, "strong", effect: .shimmer)])
      .ghost(" + 1")
      .placeholder("Message")
      .prompt("> ")
      .mode("INSERT")
      .language("swift")
      .highlight(false)
      .readonly()
      .sendable()
      .typeahead()
      .maxLines(8)
      .nowrap()
      .topline(2)
      .followCursor(false)
      .gutter(["1", "2"])
      .virtualText(["", "hint"])
      .variant(.field)
      .buttons([
        EditorButton("send", text: "Send", icon: .arrowUp)
          .variant(.primary)
          .keyboardShortcut("⏎")
          .help("Send it")
          .disabled(reason: "empty")
          .busy()
      ]),
    Input("deploy logs")
      .cursor(6)
      .anchor(0)
      .decor([EditorDecor(from: 0, to: 6, "typo")])
      .ghost("…")
      .placeholder("Filter")
      .prompt("/")
      .mode("search")
      .language("log")
      .readonly()
      .sendable()
      .variant(.well)
      .icon(.search)
      .keyboardShortcut("cmd", "f")
      .mono()
      .clear()
      .prefix("https://")
      .suffix(".dev")
      .unit("ms")
      .stepper()
      .secret()
      .reveal()
      .buttons([EditorButton("copy", icon: .copy)]),
    Otp("123", length: 6)
      .group(3)
      .cursor(3)
      .variant(.underline)
      .mask(.character("*"))
      .state(.error)
      .hint("Code expired")
      .disabled(),
    Otp("12")
      .withoutCursor()
      .mask(.dot)
      .disabled(reason: "locked"),
    Select(
      ["fast", SelectOption("slow", label: "Slow", detail: "200k", group: "Old")],
      selection: "fast"
    )
    .label("Model")
    .placeholder("Pick one")
    .variant(.quiet)
    .controlSize(.sm)
    .disabled(reason: "no models")
    .open()
    .active("slow")
    .search()
    .query("sl")
    .cursor(2)
    .total(40)
    .emptyText("None"),
    CalendarView(.range("2026-10-19", "2026-10-30"))
      .variant(.week)
      .presets([CalendarPreset("7d", label: "Last 7 days")])
      .preset("7d")
      .range()
      .month("2026-10")
      .today("2026-10-30")
      .earliest("2026-10-01")
      .latest("2026-10-31")
      .weekStart(.sun)
      .marks(["2026-10-12", CalendarMark("2026-10-13", tone: .error)])
      .cursor("2026-10-20")
      .note("3 days"),
    DateView(.day("2026-10-30"))
      .open()
      .placeholder("Pick a day")
      .range()
      .month("2026-10")
      .today("2026-10-30")
      .earliest("2026-10-01")
      .latest("2026-10-31")
      .weekStart(.mon)
      .marks(["2026-10-12"])
      .cursor("2026-10-20")
      .note("3 days"),
    Slider("Volume", value: 0.4, in: 0...1, step: 0.1)
      .unit("%")
      .format(.percent)
      .ticks(.divisions(4))
      .variant(.accent)
      .disabled(),
    Slider(values: 10...20)
      .ticks(.at([10, 15]))
      .disabled(reason: "locked"),
    Slider(value: 3)
      .ticks(.hidden),
    Slider(value: 3)
      .ticks(.everyStep),
    Switch("Notifications", isOn: true)
      .variant(.segment)
      .hint("Sent by email")
      .labels(off: "Quiet", on: "Loud")
      .disabled(),
    Button("Run", icon: .play)
      .keyboardShortcut("cmd", "r")
      .variant(.primary)
      .controlSize(.sm)
      .pressed()
      .disabled(reason: "busy")
      .busy(),
    Button(icon: .plus)
      .keyboardShortcut(["enter"]),
    Buttons(label: "History") { Text("Undo") }
      .variant(.split)
      .controlSize(.sm),
    Field("Email", variant: .grid) { Text("input") }
      .hint("We never share it")
      .error("Not an address")
      .warning(true)
      .required()
      .labelWidth(.characters(14)),
    Field { Text("input") }
      .error()
      .warning("Careful"),
  ]
}

/// A form field of a label too long for a narrow screen around an input.
@MainActor
private var signIn: some View {
  Field("Email address for your account sign in") {
    Input("rob@example.com")
  }
}

@MainActor
@Suite
struct `Input kinds` {
  @Test
  func `every Input kind states and describes the props its page lists`() throws {
    try checkTable(inputTable, page: .input, samples: samples)
  }

  @Test
  func `the Input page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(InputKinds.kinds) == 11)
  }

  @Test
  func `a slider's bounds describe as the two ends of its track`() throws {
    let description = try #require(
      describedRoot(Slider("Volume", value: 3, in: 1...9)).viewDescription
    )
    #expect(description.label == "Volume")
    #expect(
      description.props["bounds"]
        == .record(["lowerBound": .number(1), "upperBound": .number(9)])
    )
  }

  @Test
  func
    `a field's fallback box holds its name, its control and the control's name at 80 columns`()
  {
    assertInlineSnapshot(of: drawnText(signIn, columns: 80, rows: 5), as: .lines) {
      """
      ┌╌ field · Email address for your account sign in ╌┐
      ╎┌╌ input ╌┐                                       ╎
      ╎└╌╌╌╌╌╌╌╌╌┘                                       ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a field's fallback box cuts its heading at 40 columns`() {
    assertInlineSnapshot(of: drawnText(signIn, columns: 40, rows: 5), as: .lines) {
      """
      ┌╌ field · Email address for your acc…╌┐
      ╎┌╌ input ╌┐                           ╎
      ╎└╌╌╌╌╌╌╌╌╌┘                           ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }
}
