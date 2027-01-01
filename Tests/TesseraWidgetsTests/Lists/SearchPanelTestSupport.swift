import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

// MARK: - The page behind

/// The settings form the page of `picker` opens its sheets over, with as many fields as
/// `rows` have room for, and `picker` over it.
struct SearchPanelForm<Sheet: View>: View {
  private static var labels: [String] {
    ["Name", "Region", "Owner", "Timeout", "Notify", "Log level", "Replicas"]
  }

  var rows: Int
  @ViewBuilder var picker: Sheet

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(spacing: .md) {
        HStack(spacing: 2) {
          Text([TextSpan("Settings", tokens: [.strong])])
          Text([TextSpan("vale-api", tokens: [.muted])])
        }
        ForEach(Self.labels.prefix(max((rows - 4) / 2, 0)), id: \.self) { label in
          Field(label) {
            switch label {
            case "Name": Input(text: "vale-api")
            case "Region":
              Picker(selection: "eu-west-1") {
                Text("eu-west-1").tag("eu-west-1")
              }
            case "Owner": Input(text: "platform")
            case "Timeout": Input(text: "30 s")
            case "Notify":
              Picker(selection: "#deploys") {
                Text("#deploys").tag("#deploys")
              }
            case "Log level":
              Picker(selection: "info") {
                Text("info").tag("info")
              }
            default: Input(text: "3")
            }
          }.labelWidth(.characters(12)).fieldStyle(.grid)
        }
      }
      Spacer()
      HStack(spacing: 3) {
        Button("Save", role: .primary) {}.controlSize(.sm).keyboardShortcut("ctrl", "s")
        Button("Discard") {}.controlSize(.sm).buttonStyle(.plain)
      }
      picker
    }
  }
}

// MARK: - Sheets of the page

/// The sheets the page draws, by the names of its states.
enum SearchPanels {
  static func models(isUpdated: Bool = false, selection: String? = nil)
    -> SearchPanelControl<
      EmptyView
    >
  {
    let picker = SearchPanelControl(
      items: [
        SearchPanelRow("tidewater/clover-meadow", id: "meadow").mono()
          .mark(
            SearchPanelMark("Tidewater", seed: "tidewater", icon: .provider("tidewater"))
          )
          .detail("balanced")
          .facts(["ctx": 200_000, "price": "$3"])
          .badges([Chip("new", tone: .accent, help: "Released this month")]),
        SearchPanelRow("tidewater/clover-peak", id: "peak").mono().icon(.sparkle)
          .help("Most capable")
          .facts(["ctx": 200_000, "price": "$15"])
          .chips([SearchPanelChip("current").on().dot("success")]),
        SearchPanelRow("tidewater/clover-brook", id: "brook").mono().icon(.sparkle)
          .facts(["ctx": 200_000, "price": "$1"])
          .dot(.warning)
          .disabled(reason: "Not on this plan"),
        SearchPanelRow("hearth/otter3", id: "local-otter").mono().role("model")
          .facts(["ctx": 8_192, "price": "free"])
          .dot(.muted)
          .tone(.muted)
          .disabled(reason: "hearth is not running"),
      ],
      selection: selection ?? (isUpdated ? "lens-2" : "meadow")
    )
    .size(.md).title("Model").subtitle("Used for this session").icon(.sparkle)
    .query("cl").cursor(2).placeholder("Filter models…").noun("models")
    .current(["peak"])
    .hits(["meadow": [SearchPanelHit(10, 12)], "peak": [SearchPanelHit(10, 12)]])
    .columns([
      SearchPanelColumnRecord(id: "ctx", head: "Context", format: .num),
      SearchPanelColumnRecord(
        id: "price", head: "$/M", format: .price, priority: 50, min: 6),
    ])
    .actions([
      SearchPanelButton("Cancel", id: "close").keyboardShortcut("esc"),
      SearchPanelButton("Use", id: "use").keyboardShortcut("enter").primary(),
    ])
    guard isUpdated else {
      return picker.total(140).order([
        .group("tidewater", label: "Tidewater", count: 3), "meadow", "peak", "brook",
        .group("local", label: "Local", count: 1), "local-otter",
      ])
    }
    return
      picker.total(141)
      .itemsAdd([
        SearchPanelRow("quartz/lens-2", id: "lens-2").mono()
          .mark(SearchPanelMark("Quartz", seed: "quartz"))
          .facts(["ctx": 128_000, "price": "$5"])
      ])
      .itemsDel(["local-otter"])
      .order([
        .group("tidewater", label: "Tidewater", count: 3), "meadow", "peak", "brook",
        .group("quartz", label: "Quartz", count: 1), "lens-2",
      ])
  }

  static func noModels() -> SearchPanelControl<EmptyView> {
    models().query("juniper").cursor(7).order([]).itemsDel([
      "meadow", "peak", "brook", "local-otter",
    ])
  }

  static func services(_ state: SearchPanelState) -> SearchPanelControl<EmptyView> {
    let picker = SearchPanelControl(items: []).size(.md).title("Services").noun(
      "services"
    )
    .state(
      state)
    return switch state {
    case .loading: picker
    case .failed:
      picker
        .message([
          TextSpan("Could not load services: ", tokens: []),
          TextSpan("timeout", tokens: [.error]),
        ])
        .actions([
          SearchPanelButton("Close", id: "close").keyboardShortcut("esc"),
          SearchPanelButton("Retry", id: "retry").keyboardShortcut("enter").primary(),
        ])
    case .ready:
      picker.query("").placeholder("Search services…").empty("No services yet").total(0)
        .actions([
          SearchPanelButton("Close", id: "close").keyboardShortcut("esc"),
          SearchPanelButton("New host", id: "new").keyboardShortcut("tab").primary(),
        ])
    }
  }

  /// Twenty models in two groups, with more chips than a row has room for.
  static func crowdedChips() -> SearchPanelControl<EmptyView> {
    // swift-format-ignore
    let models: [(id: String, int: Int?, speed: Int?, context: Double, price: String)] = [
      ("clover-peak-5-5", 59, 53, 1_000_000, "$4·20"),
      ("clover-brook-5-5", 37, 194, 1_000_000, "$0.1·0.5"),
      ("clover-meadow-5-5", 55, 75, 1_000_000, "$2·10"),
      ("clover-ridge-5-2", 65, 88, 1_000_000, "$8·40"),
      ("clover-ridge-5-1", 49, 71, 1_000_000, "$10·50"),
      ("clover-peak-5", 44, 63, 1_000_000, "$5·25"),
      ("clover-meadow-5", nil, 87, 1_000_000, "$2·10"),
      ("clover-brook-4-5", nil, 51, 200_000, "$1·5"),
      ("clover-meadow-4-5", 41, 69, 200_000, "$3·15"),
      ("clover-peak-4-1", 38, 30, 200_000, "$15·75"),
      ("clover-peak-4", 36, 28, 200_000, "$15·75"),
      ("clover-meadow-4", 35, 65, 200_000, "$3·15"),
      ("clover-3-7-meadow", 33, 60, 200_000, "$3·15"),
      ("clover-3-5-brook", nil, 110, 200_000, "$0.8·4"),
      ("clover-3-5-meadow", 32, 58, 200_000, "$3·15"),
      ("clover-3-peak", 28, 25, 200_000, "$15·75"),
      ("clover-3-brook", nil, 140, 200_000, "$0.25·1.2"),
      ("clover-instant-1-2", nil, 150, 100_000, "free"),
      ("@default", nil, nil, 0, "$4·20"),
      ("@smol", nil, nil, 0, "$0.1·0.5"),
    ]
    let roles: [String: [SearchPanelChip]] = [
      "clover-peak-5-5": [
        SearchPanelChip("default").on(), SearchPanelChip("slow").on(),
        SearchPanelChip("plan").on(),
        SearchPanelChip("advisor").on(), SearchPanelChip("large").on(),
      ],
      "clover-brook-5-5": [
        SearchPanelChip("smol").on(), SearchPanelChip("commit").auto().dot("muted"),
        SearchPanelChip("vision").on(), SearchPanelChip("task").on(),
        SearchPanelChip("designer").on(),
        SearchPanelChip("explore").on(), SearchPanelChip("review").auto().dot("muted"),
        SearchPanelChip("research").on(),
        SearchPanelChip("title").on(), SearchPanelChip("summarize").on(),
      ],
      "clover-meadow-5-5": [SearchPanelChip("medium").on()],
      "clover-ridge-5-2": [SearchPanelChip("x-large").on()],
    ]
    let items = models.map { model in
      var facts: [String: SearchPanelFact] = [
        "price": .text(Spans(stringLiteral: model.price))
      ]
      facts["int"] = model.int.map { .number(Double($0)) }
      facts["speed"] = model.speed.map { .number(Double($0)) }
      facts["ctx"] = model.context > 0 ? .number(model.context) : nil
      return SearchPanelRow(Spans(stringLiteral: model.id), id: model.id).mono().facts(
        facts
      )
      .chips(roles[model.id] ?? [])
      .badges(
        model.id == "clover-meadow-5"
          ? [
            Chip("new", tone: .accent), Chip("beta", tone: .warning),
            Chip("ctx>200k", tone: .warning),
          ]
          : [])
    }
    let ids = models.map(\.id)
    return SearchPanelControl(items: items, selection: "clover-peak-5-5")
      .size(.lg).title("Select model").icon(.cpu).noun("models").query("")
      .placeholder("Search, @ for roles…").total(21)
      .columns([
        SearchPanelColumnRecord(id: "int", head: "Int", format: .num, priority: 4),
        SearchPanelColumnRecord(id: "speed", head: "t/s", format: .num, priority: 3),
        SearchPanelColumnRecord(id: "ctx", head: "Ctx", format: .num, priority: 1),
        SearchPanelColumnRecord(id: "price", head: "$/M", format: .price, priority: 2),
      ])
      .order(
        [.group("recent", label: "Recent", count: 12)]
          + ids.prefix(12).map { .item($0) }
          + [.group("all", label: "All", count: 8)]
          + ids.dropFirst(12).map { .item($0) }
      )
      .current(["clover-peak-5-5"])
  }
}

/// A page whose panel is made anew for every frame, with a key legend at the foot.
@MainActor
final class ProgramPanelPage<Panel: View>: @MainActor Application {
  let panel: () -> Panel

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("page")
      panel()
      Spacer()
      KeyLegend()
    }
  }

  init(@ViewBuilder panel: @escaping () -> Panel) {
    self.panel = panel
  }

  func apply(_ event: InputEvent) {}

  /// The lines on the screen after `keys`, each followed by the frame it makes. The last of
  /// them is the key legend.
  func lines(columns: Int = 60, rows: Int = 18, _ keys: [InputEvent] = []) async throws
    -> [String]
  {
    let screen = try await listScreen(
      of: { self }, columns: columns, rows: rows, keys: keys)
    return (0..<rows).map(screen.text)
  }
}
