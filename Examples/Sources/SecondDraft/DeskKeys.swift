@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The keys

extension SecondDraftApp {
  private var menusPriority: KeyLegendPriority {
    if focus == nil {
      return isWide ? 515 : 505
    }
    return isWide && focus != .field ? 515 : 490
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
      .keyBinding("J", label: label, priority: 510, isEnabled: canPage) {
        self.page(1, at: now)
      }
      .keyBinding("K", label: label, priority: 510, isEnabled: canPage) {
        self.page(-1, at: now)
      }
      .keyBinding(
        "a", label: "ask again", priority: 542, isEnabled: canAsk(place, at: now)
      ) {
        self.ask(at: now)
      }
      .keyBinding("r", label: "run it", priority: 550, isEnabled: canRun(place, at: now))
    {
      self.runSecondTry(at: now)
    }
      .keyBinding(
        "r", label: "try again", priority: 550, isEnabled: hasFailed(place, at: now)
      ) {
        self.desk.retry(at: now)
      }
      .keyBinding(
        "x", label: "go without it", priority: 550, isEnabled: hasFailed(place, at: now)
      ) {
        self.desk.removeFailed(at: now)
      }
      .keyBinding(
        "m", label: markLabel(place), priority: markPriority(place),
        isEnabled: canMark(place, at: now)
      ) {
        self.openMark(at: now)
      }
      .keyBinding("w", label: "write", priority: 490, isEnabled: canWrite(at: now)) {
        self.openMessages()
      }
      .keyBinding(
        "esc", label: escapeLabel(place, at: now), priority: 520,
        isEnabled: isWide && place.page != .report && place.page != .pile
          && student != nil
      ) {
        self.back(at: now)
      }
  }

  /// The keys that work everywhere.
  ///
  /// Those that a menu shows too are here for a narrow screen, which has no menu bar.
  func appKeys(_ view: some View, _ place: Place, at now: Duration) -> some View {
    view
      .keyBinding(
        "n", label: "next person", priority: 480,
        isEnabled: desk.nextStudent(after: place.row, at: now) != nil
      ) {
        self.next(at: now)
      }
      .keyBinding("b", label: "brief", priority: 470) { self.sheet = .brief }
      .keyBinding("f10", label: "menus", priority: menusPriority) {
        self.openMenu = "app"
      }
      .keyBinding("?", label: "all", priority: 560) { self.sheet = .keys }
      .keyBinding("q", label: "quit", priority: 460) { self.quit() }
  }

  private func markLabel(_ place: Place) -> String {
    isOnMark(place) ? "questions" : "mark"
  }

  private func markPriority(_ place: Place) -> KeyLegendPriority {
    isWide || isOnMark(place) ? 525 : focus == nil ? 506 : 495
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
          MenuItem("All keys") { self.sheet = .keys }.keyboardShortcut("?")
            .keyLegend("all", priority: 560),
          .separator,
          MenuItem("Quit") { self.quit() }.keyboardShortcut("q")
            .keyLegend("quit", priority: 460),
        ]),
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem("Open the brief") { self.sheet = .brief }.keyboardShortcut("b")
            .keyLegend("brief", priority: 470)
        ]),
      MenuBarMenu(
        "Work", id: "work",
        items: [
          MenuItem("Ask for a second try") { self.ask(at: now) }.keyboardShortcut("a")
            .keyLegend("ask again", priority: 542)
            .disabled(!canAsk(place, at: now)),
          hasFailed(place, at: now)
            ? MenuItem("Send the failed file again") { self.desk.retry(at: now) }
              .keyboardShortcut("r").keyLegend("try again", priority: 550)
            : MenuItem("Run the second try") { self.runSecondTry(at: now) }
              .keyboardShortcut("r").keyLegend("run it", priority: 550)
              .disabled(!canRun(place, at: now)),
          MenuItem("Mark and return") { self.openMark(at: now) }.keyboardShortcut("m")
            .keyLegend(markLabel(place), priority: markPriority(place))
            .disabled(!canMark(place, at: now)),
          MenuItem("Go without the failed file") { self.desk.removeFailed(at: now) }
            .keyboardShortcut("x").keyLegend("go without it", priority: 550)
            .disabled(!hasFailed(place, at: now)),
          .separator,
          MenuItem("Next person") { self.next(at: now) }.keyboardShortcut("n")
            .keyLegend("next person", priority: 480)
            .disabled(desk.nextStudent(after: place.row, at: now) == nil),
        ]),
      MenuBarMenu(
        "Note", id: "note",
        items: [
          MenuItem("Write to the student") { self.openMessages() }.keyboardShortcut("w")
            .keyLegend("write", priority: 490)
            .disabled(!canWrite(at: now)),
          MenuItem("All messages") { self.sheet = .messages }
            .disabled(!canWrite(at: now)),
        ]),
      MenuBarMenu(
        "View", id: "view",
        items: Page.tabbed.map { page in
          MenuItem(page.title) { self.open(page, at: now) }
            .radio()
            .checked(place.page == page)
            .disabled(!pages.contains(page))
        }),
    ])
    .open(Binding(get: { self.openMenu }, set: { self.openMenu = $0 }))
    .menuBarStyle(.strip)
  }
}
