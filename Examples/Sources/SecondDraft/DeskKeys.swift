@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The keys

extension SecondDraftApp {
  private var menusPriority: Double {
    if focus == nil {
      return isWide ? 1.5 : 0.5
    }
    return isWide && focus != .field ? 1.5 : -1
  }

  /// The keys that act on the person or the page that shows.
  ///
  /// A button on the screen that names a key takes it, and the legend then leaves it out.
  /// Where the legend is short, the keys of the view with focus come before `mark` and
  /// F10, which come before scrolling while no view has it.
  func pageKeys(_ view: some View, _ place: Place, at now: Duration) -> some View {
    let student = place.student
    let isOnRun = place.page == .run
    let extent = isOnRun ? changesExtent : reportExtent(place)
    let label = isOnRun ? "changes" : "report"
    let canPage = isWide && (isOnRun || place.page == .report) && extent.maximumOffset > 0
    return
      view
      .keyBinding("J", label: label, priority: 1, isEnabled: canPage) {
        self.page(1, at: now)
      }
      .keyBinding("K", label: label, priority: 1, isEnabled: canPage) {
        self.page(-1, at: now)
      }
      .keyBinding(
        "a", label: "ask again", priority: 4.2, isEnabled: canAsk(place, at: now)
      ) {
        self.ask(at: now)
      }
      .keyBinding("r", label: "run it", priority: 5, isEnabled: canRun(place, at: now)) {
        self.runSecondTry(at: now)
      }
      .keyBinding(
        "r", label: "try again", priority: 5, isEnabled: hasFailed(place, at: now)
      ) {
        self.desk.retry(at: now)
      }
      .keyBinding(
        "x", label: "go without it", priority: 5, isEnabled: hasFailed(place, at: now)
      ) {
        self.desk.removeFailed(at: now)
      }
      .keyBinding(
        "m", label: isOnMark(place) ? "questions" : "mark",
        priority: isWide || isOnMark(place) ? 2.5 : focus == nil ? 0.6 : -0.5,
        isEnabled: canMark(place, at: now)
      ) {
        self.openMark(at: now)
      }
      .keyBinding("w", label: "write", priority: -1, isEnabled: canWrite(at: now)) {
        self.openMessages()
      }
      .keyBinding(
        "esc", label: escapeLabel(place, at: now), priority: 2,
        isEnabled: isWide && place.page != .report && place.page != .pile
          && student != nil
      ) {
        self.back(at: now)
      }
  }

  /// The keys that work everywhere.
  func appKeys(_ view: some View, _ place: Place, at now: Duration) -> some View {
    view
      .keyBinding(
        "n", label: "next person", priority: -2,
        isEnabled: desk.nextStudent(after: place.row, at: now) != nil
      ) {
        self.next(at: now)
      }
      .keyBinding("b", label: "brief", priority: -3) { self.sheet = .brief }
      .keyBinding("f10", label: "menus", priority: menusPriority) {
        self.openMenu = "app"
      }
      .keyBinding("?", label: "all", priority: 6) { self.sheet = .keys }
      .keyBinding("q", label: "quit", priority: -4) { self.quit() }
  }

  private func isOnMark(_ place: Place) -> Bool { place.page == .mark }

  private func escapeLabel(_ place: Place, at now: Duration) -> String {
    guard isOnMark(place) else {
      return "report"
    }
    return hasFailed(place, at: now) ? "later" : "run"
  }

  /// Whether the file that failed waits for the teacher on the page that shows.
  func hasFailed(_ place: Place, at now: Duration) -> Bool {
    guard isOnMark(place), let student = place.student else {
      return false
    }
    return desk.hasFailedFile(student, at: now)
  }

  func canAsk(_ place: Place, at now: Duration) -> Bool {
    guard place.page == .run, let student = place.student else {
      return false
    }
    return desk.canAsk(student, at: now)
  }

  func canRun(_ place: Place, at now: Duration) -> Bool {
    guard place.page == .run, let student = place.student else {
      return false
    }
    return desk.canRun(student, at: now)
  }

  /// Whether `m` has somewhere to go: Mark and return, or there the questions.
  func canMark(_ place: Place, at now: Duration) -> Bool {
    guard let student = place.student else {
      return false
    }
    return isOnMark(place)
      ? desk.canEdit(student) && focus != .questions : !desk.isReturned(student, at: now)
  }
}

// MARK: - The menus

extension SecondDraftApp {
  func menus(_ place: Place, at now: Duration) -> some View {
    let pages = place.student.map { desk.pages(for: $0, at: now) } ?? []
    return MenuBar([
      MenuBarMenu(
        "Second Draft", id: "app",
        items: [
          MenuItem("keys", label: "All keys").keyboardShortcut("?"),
          "-",
          MenuItem("quit", label: "Quit").keyboardShortcut("q"),
        ]),
      MenuBarMenu(
        "File", id: "file",
        items: [MenuItem("brief", label: "Open the brief").keyboardShortcut("b")]),
      MenuBarMenu(
        "Work", id: "work",
        items: [
          MenuItem("ask", label: "Ask for a second try").keyboardShortcut("a")
            .disabled(!canAsk(place, at: now)),
          hasFailed(place, at: now)
            ? MenuItem("retry", label: "Send the failed file again").keyboardShortcut("r")
            : MenuItem("second-try", label: "Run the second try").keyboardShortcut("r")
              .disabled(!canRun(place, at: now)),
          MenuItem("mark", label: "Mark and return").keyboardShortcut("m")
            .disabled(!canMark(place, at: now)),
          MenuItem("without", label: "Go without the failed file").keyboardShortcut("x")
            .disabled(!hasFailed(place, at: now)),
          "-",
          MenuItem("next", label: "Next person").keyboardShortcut("n")
            .disabled(desk.nextStudent(after: place.row, at: now) == nil),
        ]),
      MenuBarMenu(
        "Note", id: "note",
        items: [
          MenuItem("write", label: "Write to the student").keyboardShortcut("w")
            .disabled(!canWrite(at: now)),
          MenuItem("messages", label: "All messages").disabled(!canWrite(at: now)),
        ]),
      MenuBarMenu(
        "View", id: "view",
        items: Page.tabbed.map { page in
          MenuItem(ActionName(page.id), label: page.title).radio("page").checked(
            place.page == page
          )
          .disabled(!pages.contains(page))
        }),
    ])
    .open(openMenu)
    .onToggle { id, isOpen in
      if isOpen {
        self.openMenu = id
      } else if self.openMenu == id {
        self.openMenu = nil
      }
    }
    .onAction { self.runMenuItem($0, at: now) }
    .menuBarStyle(.strip)
  }

  private func runMenuItem(_ id: String, at now: Duration) {
    openMenu = nil
    switch id {
    case "ask": ask(at: now)
    case "brief": sheet = .brief
    case "keys": sheet = .keys
    case "mark": openMark(at: now)
    case "messages": sheet = .messages
    case "next": next(at: now)
    case "quit": quit()
    case "retry": desk.retry(at: now)
    case "second-try": runSecondTry(at: now)
    case "without": desk.removeFailed(at: now)
    case "write": openMessages()
    default:
      if let page = Page(id: id) {
        open(page, at: now)
      }
    }
  }
}
