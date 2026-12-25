@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The keys

extension SecondDraftApp {
  /// The keys that act on the person or the page that shows.
  ///
  /// A button on the screen that names a key takes it, and the legend then leaves it out.
  /// Where the legend is short, moving and scrolling come before `m` and F10.
  func pageKeys(_ view: some View, _ place: Place, at now: Duration) -> some View {
    let student = place.student
    let isOnRun = place.page == .run
    let extent = isOnRun ? changesExtent : reportExtent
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
      .keyBinding("a", label: "ask again", priority: 4, isEnabled: canAsk(place, at: now))
    {
      self.ask(at: now)
    }
      .keyBinding("r", label: "run it", priority: 5, isEnabled: canRun(place, at: now)) {
        self.runSecondTry(at: now)
      }
      .keyBinding(
        "m", label: "mark", priority: isWide ? 2.5 : -0.5, isEnabled: canMark(place)
      ) {
        self.openMark(at: now)
      }
      .keyBinding("w", label: "write", priority: -1, isEnabled: canWrite(at: now)) {
        self.openMessages()
      }
      .keyBinding(
        "esc", label: isOnMark(place) ? "run" : "report", priority: 2,
        isEnabled: isOnMark(place)
          || isWide && place.page != .report && place.page != .pile && student != nil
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
      .keyBinding("f10", label: "menus", priority: isWide && focus != .field ? 1.5 : -1) {
        self.openMenu = "app"
      }
      .keyBinding("?", label: "all", priority: 6) { self.sheet = .keys }
      .keyBinding("q", label: "quit", priority: -4) { self.quit() }
  }

  private func isOnMark(_ place: Place) -> Bool { place.page == .mark }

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

  func canMark(_ place: Place) -> Bool {
    guard place.page != .mark, let student = place.student else {
      return false
    }
    return desk.canEdit(student)
  }
}

// MARK: - The menus

extension SecondDraftApp {
  func menus(_ place: Place, at now: Duration) -> some View {
    let pages = place.student.map { desk.pages(for: $0, at: now) } ?? []
    return Menubar([
      MenubarMenu(
        "Second Draft", id: "app",
        items: [
          MenuItem("keys", label: "All keys").keyboardShortcut("?"),
          "-",
          MenuItem("quit", label: "Quit").keyboardShortcut("q"),
        ]),
      MenubarMenu(
        "File", id: "file",
        items: [MenuItem("brief", label: "Open the brief").keyboardShortcut("b")]),
      MenubarMenu(
        "Work", id: "work",
        items: [
          MenuItem("ask", label: "Ask for a second try").keyboardShortcut("a")
            .disabled(!canAsk(place, at: now)),
          MenuItem("second-try", label: "Run the second try").keyboardShortcut("r")
            .disabled(!canRun(place, at: now)),
          MenuItem("mark", label: "Mark and return").keyboardShortcut("m")
            .disabled(!canMark(place)),
          "-",
          MenuItem("next", label: "Next person").keyboardShortcut("n")
            .disabled(desk.nextStudent(after: place.row, at: now) == nil),
        ]),
      MenubarMenu(
        "Note", id: "note",
        items: [
          MenuItem("write", label: "Write to the student").keyboardShortcut("w")
            .disabled(!canWrite(at: now)),
          MenuItem("messages", label: "All messages").disabled(!canWrite(at: now)),
        ]),
      MenubarMenu(
        "View", id: "view",
        items: Page.tabbed.map { page in
          MenuItem(Act(page.id), label: page.title).radio("page").checked(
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
    .menubarStyle(.strip)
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
    case "second-try": runSecondTry(at: now)
    case "write": openMessages()
    default:
      if let page = Page(id: id) {
        open(page, at: now)
      }
    }
  }
}
