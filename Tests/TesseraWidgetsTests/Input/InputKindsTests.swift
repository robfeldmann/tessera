import InlineSnapshotTesting
import TesseraCore
import Testing

@testable import TesseraWidgets

/// The days a week starts on, by what a host calls the two it knows; it has no name for the
/// others.
private let weekdays = [
  "mon": "monday", "sun": "sunday", "no tue": "tuesday", "no wed": "wednesday",
  "no thu": "thursday", "no fri": "friday", "no sat": "saturday",
]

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
    OneTimeCodeField.self,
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
    PickerControl.self,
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
    CalendarControl.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("month", "week")),
      day,
      TableProp("range", "range", .bool),
      TableProp("month", "month", .string),
      TableProp("today", "today", .string),
      TableProp("min", "earliest", .string),
      TableProp("max", "latest", .string),
      TableProp("weekStart", "weekStart", .name, names: weekdays),
      marks,
      TableProp("cursor", "cursor", .string),
      TableProp("presets", "presets", .list, fields: spelled("id", "label")),
      TableProp("preset", "preset", .string),
      TableProp("note", "note", .string),
    ],
  ),
  KindTableRow(
    "date",
    DateControl.self,
    props: [
      day,
      TableProp("range", "range", .bool),
      TableProp("open", "open", .bool),
      TableProp("placeholder", "placeholder", .string),
      TableProp("month", "month", .string),
      TableProp("today", "today", .string),
      TableProp("min", "earliest", .string),
      TableProp("max", "latest", .string),
      TableProp("weekStart", "weekStart", .name, names: weekdays),
      marks,
      TableProp("cursor", "cursor", .string),
      TableProp("note", "note", .string),
      disabled,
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
      TableProp("variant", "variant", .name, names: spelled("accent")),
      disabled,
    ]
  ),
  KindTableRow(
    "switch",
    ToggleControl.self,
    props: [
      TableProp("on", "isOn", .bool),
      TableProp([], "mixed", .bool),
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
    Editor(text: "let x = 1")
      .cursor(3)
      .anchor(0)
      .decor([EditorDecor(from: 0, to: 3, "strong", effect: .shimmer)])
      .suggestedText(" + 1")
      .placeholder("Message")
      .prompt("> ")
      .mode("INSERT")
      .language("swift")
      .highlight(false)
      .readOnly()
      .sendable()
      .typeahead()
      .lineLimit(8)
      .wrap(false)
      .topline(2)
      .followCursor(false)
      .gutter(["1", "2"])
      .virtualText(["", "hint"])
      .buttons([
        EditorButton("send", text: "Send", icon: .arrowUp, role: .primary)
          .keyboardShortcut("⏎")
          .help("Send it")
          .disabled(reason: "empty")
          .busy()
      ])
      .editorStyle(.field),
    Input(text: "deploy logs")
      .cursor(6)
      .anchor(0)
      .decor([EditorDecor(from: 0, to: 6, "typo")])
      .suggestedText("…")
      .placeholder("Filter")
      .prompt("/")
      .mode("search")
      .language("log")
      .readOnly()
      .sendable()
      .icon(.search)
      .keyCaps("cmd", "f")
      .mono()
      .clearable()
      .prefix("https://")
      .suffix(".dev")
      .unit("ms")
      .stepper()
      .secret()
      .revealed()
      .buttons([EditorButton("copy", icon: .copy)])
      .inputStyle(.well),
    OneTimeCodeField(text: "123", length: 6)
      .group(3)
      .cursor(3)
      .mask(.character("*"))
      .state(.error)
      .hint("Code expired")
      .disabled()
      .oneTimeCodeFieldStyle(.underline),
    OneTimeCodeField(text: "12")
      .withoutCursor()
      .mask(.dot)
      .disabled(reason: "locked"),
    Picker("Model", selection: "fast") {
      Text("fast").tag("fast")
      Section("Old") {
        Text("Slow").tag("slow").hint("200k")
      }
    }
    .placeholder("Pick one")
    .controlSize(.sm)
    .disabled(reason: "no models")
    .open()
    .active("slow")
    .searchable()
    .query("sl")
    .cursor(2)
    .total(40)
    .emptyText("None")
    .pickerStyle(.quietMenu),
    CalendarControl(.range("2026-10-19", "2026-10-30"))
      .week()
      .presets([CalendarPreset("7d", label: "Last 7 days")])
      .preset("7d")
      .range()
      .month("2026-10")
      .today("2026-10-30")
      .earliest("2026-10-01")
      .latest("2026-10-31")
      .weekStart(.sunday)
      .marks(["2026-10-12", CalendarMark("2026-10-13", tone: .error)])
      .cursor("2026-10-20")
      .note("3 days"),
    DateControl(.day("2026-10-30"))
      .disabled(reason: "locked")
      .open()
      .placeholder("Choose a day")
      .range()
      .month("2026-10")
      .today("2026-10-30")
      .earliest("2026-10-01")
      .latest("2026-10-31")
      .weekStart(.monday)
      .marks(["2026-10-12"])
      .cursor("2026-10-20")
      .note("3 days"),
    Slider("Volume", value: 0.4, in: 0...1, step: 0.1)
      .unit("%")
      .format(.percent)
      .ticks(.divisions(4))
      .disabled()
      .sliderStyle(.accent),
    Slider(values: 10...20)
      .ticks(.at([10, 15]))
      .disabled(reason: "locked"),
    Slider(value: 3)
      .ticks(.hidden),
    Slider(value: 3)
      .ticks(.everyStep),
    Toggle("All events", isOn: false).mixed(),
    Toggle("Notifications", isOn: true)
      .hint("Sent by email")
      .labels(off: "Quiet", on: "Loud")
      .disabled()
      .toggleStyle(.segmented),
    Button("Run", icon: .play, role: .primary)
      .keyboardShortcut("cmd", "r")
      .controlSize(.sm)
      .pressed()
      .disabled(reason: "busy")
      .busy(),
    Button(icon: .plus)
      .keyboardShortcut(["enter"]),
    Buttons(label: "History") { TextRows("Undo") }
      .split()
      .controlSize(.sm),
    Field("Email") { TextRows("input") }
      .hint("We never share it")
      .error("Not an address")
      .warning(true)
      .required()
      .labelWidth(.characters(14))
      .fieldStyle(.grid),
    Field { TextRows("input") }
      .error()
      .warning("Careful"),
  ]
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
    #expect(fallbackCount(InputKinds.kinds) == 0)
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
}
