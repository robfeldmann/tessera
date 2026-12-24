import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - The page behind

/// The settings form the page of `picker` opens its sheets over, with as many fields as
/// `rows` have room for, and `picker` over it.
struct PickerForm<Sheet: View>: View {
  private static var labels: [String] {
    ["Name", "Region", "Owner", "Timeout", "Notify", "Log level", "Replicas"]
  }

  var rows: Int
  @ViewBuilder var picker: Sheet

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Col(spacing: .md) {
        HStack(spacing: 2) {
          TesseraWidgets.Text([TextSpan("Settings", tokens: [.strong])])
          TesseraWidgets.Text([TextSpan("acme-api", tokens: [.muted])])
        }
        ForEach(Self.labels.prefix(max((rows - 4) / 2, 0)), id: \.self) { label in
          Field(label, variant: .grid) {
            switch label {
            case "Name": Input("acme-api")
            case "Region": Select(["eu-west-1"], selection: "eu-west-1")
            case "Owner": Input("platform")
            case "Timeout": Input("30 s")
            case "Notify": Select(["#deploys"], selection: "#deploys")
            case "Log level": Select(["info"], selection: "info")
            default: Input("3")
            }
          }.labelWidth(.characters(12))
        }
      }
      Spacer()
      HStack(spacing: 3) {
        Button("Save") {}.variant(.primary).controlSize(.sm).keyboardShortcut("ctrl", "s")
        Button("Discard") {}.variant(.quiet).controlSize(.sm)
      }
      picker
    }
  }
}

// MARK: - Sheets of the page

/// The sheets the page draws, by the names of its states.
enum PickerSheets {
  static func models(isUpdated: Bool = false, selection: String? = nil) -> Picker<
    EmptyView
  > {
    let picker = Picker(
      items: [
        PickerItem("anthropic/claude-sonnet", id: "sonnet").mono()
          .mark(PickerMark("Anthropic", seed: "anthropic", icon: .provider("anthropic")))
          .detail("balanced")
          .facts(["ctx": 200_000, "price": "$3"])
          .badges([Chip("new", tone: .accent, help: "Released this month")]),
        PickerItem("anthropic/claude-opus", id: "opus").mono().icon(.sparkle)
          .help("Most capable")
          .facts(["ctx": 200_000, "price": "$15"])
          .chips([PickerChip("current").on().dot("success")]),
        PickerItem("anthropic/claude-haiku", id: "haiku").mono().icon(.sparkle)
          .facts(["ctx": 200_000, "price": "$1"])
          .dot(.warning)
          .disabled(reason: "Not on this plan"),
        PickerItem("ollama/llama3", id: "local-llama").mono().role("model")
          .facts(["ctx": 8_192, "price": "free"])
          .dot(.muted)
          .tone(.muted)
          .disabled(reason: "ollama is not running"),
      ],
      selection: selection ?? (isUpdated ? "gpt-4o" : "sonnet")
    )
    .size(.md).title("Model").subtitle("Used for this session").icon(.sparkle)
    .query("cl").cursor(2).placeholder("Filter models…").noun("models")
    .current(["opus"])
    .hits(["sonnet": [PickerHit(10, 12)], "opus": [PickerHit(10, 12)]])
    .columns([
      PickerColumn(id: "ctx", head: "Context", format: .num),
      PickerColumn(id: "price", head: "$/M", format: .price, priority: 50, min: 6),
    ])
    .actions([
      PickerAction("Cancel", id: "close").keyboardShortcut("esc"),
      PickerAction("Use", id: "use").keyboardShortcut("enter").primary(),
    ])
    guard isUpdated else {
      return picker.total(140).order([
        .group("anthropic", label: "Anthropic", count: 3), "sonnet", "opus", "haiku",
        .group("local", label: "Local", count: 1), "local-llama",
      ])
    }
    return
      picker.total(141)
      .itemsAdd([
        PickerItem("openai/gpt-4o", id: "gpt-4o").mono()
          .mark(PickerMark("OpenAI", seed: "openai"))
          .facts(["ctx": 128_000, "price": "$5"])
      ])
      .itemsDel(["local-llama"])
      .order([
        .group("anthropic", label: "Anthropic", count: 3), "sonnet", "opus", "haiku",
        .group("openai", label: "OpenAI", count: 1), "gpt-4o",
      ])
  }

  static func noModels() -> Picker<EmptyView> {
    models().query("mistral").cursor(7).order([]).itemsDel([
      "sonnet", "opus", "haiku", "local-llama",
    ])
  }

  static func services(_ state: PickerState) -> Picker<EmptyView> {
    let picker = Picker(items: []).size(.md).title("Services").noun("services").state(
      state)
    return switch state {
    case .loading: picker
    case .error:
      picker
        .message([
          TextSpan("Could not load services: ", tokens: []),
          TextSpan("timeout", tokens: [.error]),
        ])
        .actions([
          PickerAction("Close", id: "close").keyboardShortcut("esc"),
          PickerAction("Retry", id: "retry").keyboardShortcut("enter").primary(),
        ])
    case .ready:
      picker.query("").placeholder("Search services…").empty("No services yet").total(0)
        .actions([
          PickerAction("Close", id: "close").keyboardShortcut("esc"),
          PickerAction("New host", id: "new").keyboardShortcut("tab").primary(),
        ])
    }
  }

  /// Twenty models in two groups, with more chips than a row has room for.
  static func crowdedChips() -> Picker<EmptyView> {
    // swift-format-ignore
    let models: [(id: String, int: Int?, speed: Int?, context: Double, price: String)] = [
      ("claude-opus-5-5", 59, 53, 1_000_000, "$4·20"),
      ("claude-haiku-5-5", 37, 194, 1_000_000, "$0.1·0.5"),
      ("claude-sonnet-5-5", 55, 75, 1_000_000, "$2·10"),
      ("claude-fable-5-2", 65, 88, 1_000_000, "$8·40"),
      ("claude-fable-5-1", 49, 71, 1_000_000, "$10·50"),
      ("claude-opus-5", 44, 63, 1_000_000, "$5·25"),
      ("claude-sonnet-5", nil, 87, 1_000_000, "$2·10"),
      ("claude-haiku-4-5", nil, 51, 200_000, "$1·5"),
      ("claude-sonnet-4-5", 41, 69, 200_000, "$3·15"),
      ("claude-opus-4-1", 38, 30, 200_000, "$15·75"),
      ("claude-opus-4", 36, 28, 200_000, "$15·75"),
      ("claude-sonnet-4", 35, 65, 200_000, "$3·15"),
      ("claude-3-7-sonnet", 33, 60, 200_000, "$3·15"),
      ("claude-3-5-haiku", nil, 110, 200_000, "$0.8·4"),
      ("claude-3-5-sonnet", 32, 58, 200_000, "$3·15"),
      ("claude-3-opus", 28, 25, 200_000, "$15·75"),
      ("claude-3-haiku", nil, 140, 200_000, "$0.25·1.2"),
      ("claude-instant-1-2", nil, 150, 100_000, "free"),
      ("@default", nil, nil, 0, "$4·20"),
      ("@smol", nil, nil, 0, "$0.1·0.5"),
    ]
    let roles: [String: [PickerChip]] = [
      "claude-opus-5-5": [
        PickerChip("default").on(), PickerChip("slow").on(), PickerChip("plan").on(),
        PickerChip("advisor").on(), PickerChip("large").on(),
      ],
      "claude-haiku-5-5": [
        PickerChip("smol").on(), PickerChip("commit").auto().dot("muted"),
        PickerChip("vision").on(), PickerChip("task").on(), PickerChip("designer").on(),
        PickerChip("explore").on(), PickerChip("review").auto().dot("muted"),
        PickerChip("research").on(),
        PickerChip("title").on(), PickerChip("summarize").on(),
      ],
      "claude-sonnet-5-5": [PickerChip("medium").on()],
      "claude-fable-5-2": [PickerChip("x-large").on()],
    ]
    let items = models.map { model in
      var facts: [String: PickerFact] = [
        "price": .text(Spans(stringLiteral: model.price))
      ]
      facts["int"] = model.int.map { .number(Double($0)) }
      facts["speed"] = model.speed.map { .number(Double($0)) }
      facts["ctx"] = model.context > 0 ? .number(model.context) : nil
      return PickerItem(Spans(stringLiteral: model.id), id: model.id).mono().facts(facts)
        .chips(roles[model.id] ?? [])
        .badges(
          model.id == "claude-sonnet-5"
            ? [
              Chip("new", tone: .accent), Chip("beta", tone: .warning),
              Chip("ctx>200k", tone: .warning),
            ]
            : [])
    }
    let ids = models.map(\.id)
    return Picker(items: items, selection: "claude-opus-5-5")
      .size(.lg).title("Select model").icon(.cpu).noun("models").query("")
      .placeholder("Search, @ for roles…").total(21)
      .columns([
        PickerColumn(id: "int", head: "Int", format: .num, priority: 4),
        PickerColumn(id: "speed", head: "t/s", format: .num, priority: 3),
        PickerColumn(id: "ctx", head: "Ctx", format: .num, priority: 1),
        PickerColumn(id: "price", head: "$/M", format: .price, priority: 2),
      ])
      .order(
        [.group("recent", label: "Recent", count: 12)]
          + ids.prefix(12).map { .item($0) }
          + [.group("all", label: "All", count: 8)]
          + ids.dropFirst(12).map { .item($0) }
      )
      .current(["claude-opus-5-5"])
  }
}
