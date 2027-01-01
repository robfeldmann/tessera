@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

typealias Words = Text

// MARK: - The screen

extension SecondDraftApp {
  /// The rows of the menu bar and its hairline.
  private var menuRows: Int { isWide ? 2 : 0 }

  /// The rows of the legend and its line, or of the confirm, which has one more for what
  /// stays behind.
  private var dockRows: Int {
    guard desk.isConfirming, let student = desk.choices.last?.place.student else {
      return 2
    }
    return unsent(for: student) == nil ? 2 : 3
  }

  /// The rows between the menu bar and the dock.
  var bodyRows: Int { max(rows - menuRows - dockRows, 1) }

  /// The rows of a page that fills the screen under its tabs.
  var pageRows: Int { max(bodyRows - (isWide ? 2 : 3), 1) }

  /// The menus over the page over the dock.
  ///
  /// The menu bar comes last, so that the legend lists the keys of the page before F10, and
  /// an open menu is drawn over the page.
  func screen(at now: Duration) -> some View {
    let place = desk.place(at: now)
    let clearRows = dockRows + footRows(place, at: now)
    let layers = ZStack(alignment: .topLeading) {
      // A toast stays above the dock, and so above the messages too.
      VStack { EmptyView() }
        .frame(width: columns, height: clearRows)
        .dock()
        .padding(
          EdgeInsets(top: max(rows - clearRows, 0), leading: 0, bottom: 0, trailing: 0))
      VStack(spacing: Spacing.none) {
        content(place, at: now)
        VStack(spacing: Spacing.none) {
          if desk.isConfirming, let student = place.student {
            unsentLine(for: student)
          }
          // A confirm covers these rows while it asks.
          Rule()
          KeyLegend()
          if desk.isConfirming, let student = place.student {
            confirm(student, at: now)
          }
        }
        .dock()
      }
      .padding(EdgeInsets(top: menuRows, leading: 0, bottom: 0, trailing: 0))
      if isWide || openMenu != nil {
        menus(place, at: now)
      }
      sheetView(place, at: now)
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    showNotice(at: now)
    return appKeys(pageKeys(layers, place, at: now), place, at: now).toasts(toasts)
  }

  /// Brings the toast in line with what the desk has to tell at `now`, which comes of the
  /// time that passes and not of a press.
  private func showNotice(at now: Duration) {
    let notice = desk.notice(at: now)
    guard notice != shownNotice else {
      return
    }
    shownNotice = notice
    let id: Toasts.ID = "notice"
    if let notice {
      toasts.show(notice.text, tone: notice.isFailure ? .error : .success, id: id)
    } else {
      toasts.close(id)
    }
  }

  /// Where the rules of the desk meet the line beside the pile: over the newest message, or
  /// under the name of a person who has their work back.
  private func joints(_ place: Place, at now: Duration) -> [Int: Upright.Joint] {
    guard place.student != nil else {
      return [:]
    }
    return [hasMessages(place, at: now) ? bodyRows - 4 : 1: .right]
  }

  /// The page between the menu bar and the dock.
  ///
  /// The reports, the Data pages, Mark and return and the message field have one place in it
  /// whatever shows around them and at both widths, so that each keeps what its view holds:
  /// the caret in what is being written, the open rows.
  private func content(_ place: Place, at now: Duration) -> some View {
    let isDesk = isWide && showsReport(place)
    let partRows = max(bodyRows - headRows(place, at: now), 0)
    return HStack(alignment: .top, spacing: Spacing.none) {
      if isDesk {
        pile(place, at: now).frame(width: 23, height: bodyRows)
        Upright(rows: bodyRows, joints: joints(place, at: now))
      }
      VStack(spacing: Spacing.none) {
        if isDesk {
          deskHead(place, at: now)
        } else if isWide {
          wideHead(place, at: now)
        } else {
          narrowPart(place, at: now)
        }
        VStack(spacing: Spacing.none) {
          reports(place, at: now)
          dataPages(place)
          if place.page == .mark, let student = place.student {
            markPage(student, place, at: now)
          }
          if !isDesk, let student = place.student {
            page(student, place, at: now)
          }
          foot(place, at: now)
        }
        .frame(minHeight: .lines(partRows), maxHeight: .lines(partRows))
      }
      .frame(width: isDesk ? columns - 24 : columns, height: bodyRows)
    }
  }

  /// The rows of what stands over a page. The pile, and the marks of everybody returned, fill
  /// the screen themselves, and Mark and return has its own head.
  private func headRows(_ place: Place, at now: Duration) -> Int {
    guard let student = place.student, isWide || place.page != .pile else {
      return bodyRows
    }
    switch place.page {
    case .mark: return 0
    case .pile, .report: return isWide || !desk.isReturned(student, at: now) ? 3 : 2
    case .changes, .data, .program, .run:
      return isWide || desk.isReturned(student, at: now) ? 2 : 3
    }
  }

  /// The tabs and the person over a page. Mark and return has its own head.
  @ViewBuilder
  private func wideHead(_ place: Place, at now: Duration) -> some View {
    if let student = place.student, place.page != .mark {
      ZStack(alignment: .topTrailing) {
        tabs(student, place, at: now)
        header(student, at: now)
      }
    }
  }

  /// The page that a tab names. The reports and the Data pages stand over it, in
  /// ``reports(_:at:)`` and ``dataPages(_:)``.
  @ViewBuilder
  func page(_ student: Student, _ place: Place, at now: Duration) -> some View {
    switch place.page {
    case .run: run(student, at: now)
    case .program: program(student, place, at: now)
    case .changes: changes(student)
    case .data, .mark, .pile, .report: EmptyView()
    }
  }

  func tabs(_ student: Student, _ place: Place, at now: Duration) -> some View {
    TabBar(
      selection: place.page == .pile ? Page.report.id : place.page.id,
      items: desk.pages(for: student, at: now).map {
        TabBarItem(
          $0.words(status: desk.status(of: $0, for: student, at: now)), value: $0.id)
      }
    )
    .onSelect { id in
      if let page = Page(id: id) {
        self.open(page, at: now)
      }
    }
    .tabBarStyle(.underlined)
  }

  // MARK: - The narrow screen

  /// The pile, or what stands over another page: one step back, and the tabs of a person who
  /// is still to mark. Mark and return has its own head.
  @ViewBuilder
  private func narrowPart(_ place: Place, at now: Duration) -> some View {
    if place.page == .pile {
      narrowPile(place, at: now)
    } else if let student = place.student, place.page != .mark {
      narrowHead(
        backTo: place.page == .report ? "To mark" : "Report",
        [TextSpan(student.firstName, tokens: [.strong]), TextSpan(" ")]
          + desk.status(for: student, at: now).spans,
        at: now)
      if desk.isReturned(student, at: now) {
        gap
      } else {
        tabs(student, place, at: now)
      }
    }
  }

  /// One step back, whose work shows, and the minutes left.
  func narrowHead(
    backTo page: String, _ words: [TextSpan], at now: Duration
  ) -> some View {
    let minutes = LabClock.minutesLeft(at: now)
    return HStack(alignment: .center, spacing: Spacing.none) {
      // Escape belongs to the message while the field has the focus.
      Button(page, icon: .back) {
        self.back(at: now)
      }
      .keyboardShortcut(focus == .field ? [] : ["esc"])
      .buttonStyle(.plain)
      Words([TextSpan(" ")] + words)
        .lineLimit(1)
        .grow()
      Words([TextSpan(minutes.map { " \($0) min" } ?? " over", tokens: [.muted])])
        .lineLimit(1)
        .shrink(0)
    }
    .frame(minWidth: .fraction(1))
  }
}

// MARK: - Lines and words

/// A line from top to bottom between two parts, one column wide, with the joints of the rules
/// that meet it.
struct Upright: View {
  enum Joint: String {
    case down = "┬"
    case cross = "┼"
    case right = "├"
    case up = "┴"
  }

  let rows: Int
  var joints: [Int: Joint] = [:]

  var body: some View {
    VStack(spacing: Spacing.none) {
      ForEach(Array(0..<max(rows, 0)), id: \.self) { row in
        if let joint = joints[row] {
          Words([TextSpan(joint.rawValue, ascii: "+", tokens: [.muted])])
        } else {
          Words([TextSpan("│", ascii: "|", tokens: [.muted])])
        }
      }
    }
    .frame(width: 1)
  }
}

extension TextSpan {
  static var dot: TextSpan { .detail(" · ") }

  /// Quiet words after a name, whose dots an ASCII terminal shows as hyphens.
  static func detail(_ words: String) -> TextSpan {
    TextSpan(words, ascii: words.replacing("·", with: "-"), tokens: [.muted])
  }
}

extension Status {
  /// The mark, in its colour.
  var mark: TextSpan? {
    switch self {
    case .stopped: TextSpan("✘", ascii: "x", tokens: [.error])
    case .ran: TextSpan("✔", ascii: "v", tokens: [.success])
    case .askedAgain, .secondTryToCome, .toRun:
      TextSpan("◷", ascii: "*", tokens: [.pending])
    case .notAllSent: TextSpan("⚠", ascii: "!", tokens: [.warning])
    case .returned: nil
    }
  }

  /// The mark and the words.
  var spans: [TextSpan] {
    if case .returned(let grade) = self {
      return [TextSpan(grade.words)]
    }
    return (mark.map { [$0, TextSpan(" ")] } ?? []) + [TextSpan(words)]
  }
}

extension Page {
  /// The pages with a tab.
  static let tabbed: [Page] = [.report, .run, .program, .data, .changes]

  var title: String {
    switch self {
    case .changes: "Changes"
    case .data: "Data"
    case .mark: "Mark and return"
    case .pile: "To mark"
    case .program: "Program"
    case .report: "Report"
    case .run: "Run"
    }
  }

  var id: String { title.lowercased() }

  init?(id: String) {
    guard let page = Self.tabbed.first(where: { $0.id == id }) else {
      return nil
    }
    self = page
  }

  func words(status: Status?) -> [TextSpan] {
    [TextSpan(title)] + (status?.mark.map { [TextSpan(" "), $0] } ?? [])
  }
}

extension Desk {
  /// What the tab of `page` says beside its name: how the newest run that is over went.
  func status(of page: Page, for student: Student, at now: Duration) -> Status? {
    guard page == .run else {
      return nil
    }
    return runReachedEnd(for: student, at: now) ? .ran : .stopped
  }
}
