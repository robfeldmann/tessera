import Tessera
@_spi(Kinds) import TesseraWidgets

extension ListsPage {
  /// A page whose buttons open a sheet of models and one of sessions, with the program
  /// owning what is chosen.
  ///
  /// The sheet of models finds its rows itself. `ctrl-r` puts it in the loading state and
  /// out of it, `ctrl-d` asks whether to remove the selected model, and `ctrl-b` is
  /// disabled. `Lose model` removes the selected model with no question, as another program
  /// would while the sheet is open. The sheet of sessions has every part around its rows:
  /// the scope says how old a session may be, the tab which sessions are listed, and the
  /// chips keep those with errors or of the web repository. The two last rows say what the
  /// program holds and what the sheet told it last.
  @MainActor
  package final class DrivenSearchPanel: Application {
    private static let names = [
      "Brier", "Meadow", "Cove", "Flint", "Oak", "大きい", "Fern", "Moss", "Grove", "Stone",
      "Heron", "Starling",
    ]

    private var models = DrivenSearchPanel.names.enumerated().map { index, name in
      let model = SearchPanelRow("\(name) \(index + 1)", id: "m\(index + 1)")
        .detail(index.isMultiple(of: 2) ? "quick" : "thorough")
        .mark(SearchPanelMark(name, seed: name))
        .facts(["ctx": .number(Double(8_000 * (index + 1)))])
      return index == 3 ? model.disabled(reason: "Not on this plan") : model
    }
    private var isOpen = false
    private var browser: SessionBrowser?
    private var session = "none"
    private var model = "m2"
    private var selection = "m2"
    private var asks = false
    private var isLoading = false
    private var told = "nothing"

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Button("Change model") { self.open() }.keyboardShortcut("enter")
        Button("Open session") { self.browser = SessionBrowser() }
          .keyboardShortcut("o")
        Button("Lose model") { self.models.removeAll { $0.id == self.selection } }
          .keyboardShortcut("l")
        Spacer()
        Text("model \(model)  session \(session)")
        Text("told \(told)")
        if isOpen {
          sheet
        }
        if let browser {
          sessions(browser)
        }
      }
    }

    private var question: SearchPanelConfirm {
      let name = models.first { $0.id == selection }?.label.plainText ?? selection
      return SearchPanelConfirm("Remove \(name)?", label: "Remove")
    }

    private var sheet: some View {
      SearchPanelControl(items: models, selection: selection)
        .title("Model")
        .placeholder("Filter models…")
        .noun("models")
        .state(isLoading ? .loading : .ready)
        .current([model])
        .columns([SearchPanelColumnRecord(id: "ctx", head: "ctx", format: .num)])
        .confirm(asks ? question : nil)
        .actions([
          SearchPanelButton("Use", id: "use").keyboardShortcut("enter").primary(),
          SearchPanelButton("Remove", id: "remove").keyboardShortcut("ctrl", "d")
            .danger(),
          SearchPanelButton("Refresh", id: "refresh").keyboardShortcut("ctrl", "r"),
          SearchPanelButton("Back", id: "back").keyboardShortcut("ctrl", "b")
            .disabled(reason: "Nothing to go back to"),
        ])
        .onEdit { text, _ in self.told = "edit \(text)" }
        .onSelect {
          self.told = "select \($0)"
          self.selection = $0
        }
        .onActivate { self.choose($0) }
        .onAction { self.action($0) }
        .onClose {
          self.told = "close"
          self.isOpen = false
        }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func sessions(_ browser: SessionBrowser) -> some View {
      SearchPanelControl(items: browser.items, selection: browser.selection) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(browser.turns, id: \.self) { Text($0) }
        }
      }
      .size(.lg)
      .title("Sessions")
      .placeholder("Search sessions…")
      .noun("sessions")
      .preview(.side)
      .scopes(SessionBrowser.scopes)
      .scope(browser.scope)
      .tabs(SessionBrowser.tabs)
      .tab(browser.tab)
      .strip(browser.strip)
      .columns([SearchPanelColumnRecord(id: "turns", head: "Turns", format: .num)])
      .onEdit { text, _ in self.told = "edit \(text)" }
      .onSelect {
        self.told = "select \($0)"
        self.browser?.selection = $0
      }
      .onActivate {
        self.told = "activate \($0)"
        self.session = $0
        self.browser = nil
      }
      .onScope {
        self.told = "scope \($0)"
        self.browser?.show(scope: $0)
      }
      .onTab {
        self.told = "tab \($0)"
        self.browser?.show(tab: $0)
      }
      .onToggle {
        self.told = "toggle \($0)"
        self.browser?.toggle($0)
      }
      .onClose {
        self.told = "close"
        self.browser = nil
      }
    }

    private func open() {
      selection = model
      isOpen = true
    }

    private func choose(_ id: String) {
      told = "activate \(id)"
      model = id
      isOpen = false
    }

    private func action(_ id: String) {
      told = "action \(id)"
      switch id {
      case "use":
        model = selection
        isOpen = false
      case "refresh": isLoading.toggle()
      case "remove": asks = true
      case "cancel": asks = false
      case "ok":
        asks = false
        models.removeAll { $0.id == selection }
      default: break
      }
    }
  }
}

/// The sessions the driven picker lists, and what a person chose around them.
private struct SessionBrowser {
  private struct Session {
    var id: String
    var name: String
    var repository: String
    var turns: Int
    var days: Int
    var isPinned = false
    var hasErrors = false
  }

  static let scopes = [
    SearchPanelScopeRecord("Today", id: "1").group("Time"),
    SearchPanelScopeRecord("This week", id: "7").group("Time"),
    SearchPanelScopeRecord("Any time", id: "999").group("Time"),
    SearchPanelScopeRecord("Team", id: "team").group("Owner")
      .disabled(reason: "Needs a team plan"),
  ]
  static let tabs = [
    SearchPanelTabRecord("All", id: "all"), SearchPanelTabRecord("Pinned", id: "pinned"),
    SearchPanelTabRecord("Long", id: "long"),
  ]
  private static let sessions = [
    Session(
      id: "s1", name: "blog-feed", repository: "web", turns: 12, days: 0, isPinned: true),
    Session(
      id: "s2", name: "retry-queue", repository: "worker", turns: 31, days: 0,
      hasErrors: true),
    Session(id: "s3", name: "docs", repository: "web", turns: 4, days: 3),
    Session(
      id: "s4", name: "release", repository: "api", turns: 26, days: 5, isPinned: true),
    Session(
      id: "s5", name: "upload-test", repository: "web", turns: 18, days: 40,
      hasErrors: true),
  ]

  var selection = "s1"
  private(set) var scope = "7"
  private(set) var tab = "all"
  private var chips: Set<String> = []

  private var listed: [Session] {
    Self.sessions.filter { session in
      session.days < Int(scope) ?? 0
        && (tab != "pinned" || session.isPinned) && (tab != "long" || session.turns > 20)
        && (!chips.contains("errors") || session.hasErrors)
        && (!chips.contains("web") || session.repository == "web")
    }
  }

  var items: [SearchPanelRow] {
    listed.map { session in
      let item = SearchPanelRow("\(session.name)", id: session.id)
        .detail("\(session.repository)")
        .icon(session.isPinned ? .pin : .run)
        .facts(["turns": .number(Double(session.turns))])
      return session.hasErrors ? item.badges([Chip("error", tone: .error)]) : item
    }
  }

  var strip: SearchPanelStrip {
    let chip = { (label: Spans, id: String) in
      let item = SearchPanelStripItem(label, id: id)
      return chips.contains(id) ? item.on() : item
    }
    return SearchPanelStrip(
      label: "Only", items: [chip("Errors", "errors"), chip("Web", "web")])
  }

  /// The turns of the selected session, one to a row.
  var turns: [String] {
    guard let session = listed.first(where: { $0.id == selection }) else {
      return []
    }
    return (1...session.turns).map { "\(session.name) turn \($0)" }
  }

  mutating func show(scope: String) {
    self.scope = scope
    selectListed()
  }

  mutating func show(tab: String) {
    self.tab = tab
    selectListed()
  }

  mutating func toggle(_ chip: String) {
    chips.formSymmetricDifference([chip])
    selectListed()
  }

  /// Selects the first session when the selected one is no longer listed, so the preview
  /// shows it at once.
  private mutating func selectListed() {
    if let first = listed.first, !listed.contains(where: { $0.id == selection }) {
      selection = first.id
    }
  }
}
