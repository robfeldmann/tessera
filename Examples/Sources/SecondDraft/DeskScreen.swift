@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

typealias Words = TesseraWidgets.Text

// MARK: - The screen

extension SecondDraftApp {
  /// The rows of the menu bar and its hairline.
  private var menuRows: Int { isWide ? 2 : 0 }

  /// The rows between the menu bar and the dock.
  var bodyRows: Int { max(rows - menuRows - 2, 1) }

  /// The rows of a page that fills the screen under its tabs.
  var pageRows: Int { max(bodyRows - (isWide ? 2 : 3), 1) }

  /// The menus over the page over the dock.
  ///
  /// The menu bar comes last, so that the legend lists the keys of the page before F10, and
  /// an open menu is drawn over the page.
  func screen(at now: Duration) -> some View {
    let place = desk.place(at: now)
    let layers = ZStack(alignment: .topLeading) {
      Col(alignment: .stretch, spacing: Spacing.none) {
        content(place, at: now)
        Col(alignment: .stretch, spacing: Spacing.none) {
          if desk.isConfirming, let student = place.student {
            confirm(student, at: now)
          } else {
            Rule()
            KeyLegend()
          }
        }
        .dock()
      }
      .padding(EdgeInsets(top: menuRows, leading: 0, bottom: 0, trailing: 0))
      if isWide || openMenu != nil {
        menus(place, at: now)
      }
      sheetView(place, at: now)
      if let notice = desk.notice(at: now) {
        TimelineView(.at(notice.since + notice.duration)) { context in
          if context.now < notice.since + notice.duration {
            Toast(notice.text).tone(notice.isFailure ? .error : .success)
          }
        }
        .id(notice.since)
      }
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    return appKeys(pageKeys(layers, place, at: now), place, at: now)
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
  /// The reports and the Data pages have one place in it whatever shows around them and at
  /// both widths, so that each keeps what its view holds: a note that is being written, the
  /// open rows.
  private func content(_ place: Place, at now: Duration) -> some View {
    let isDesk = isWide && showsReport(place)
    return Row(alignment: .start, spacing: Spacing.none) {
      if isDesk {
        pile(place, at: now).frame(width: 23, height: bodyRows)
        Upright(rows: bodyRows, joints: joints(place, at: now))
      }
      Col(alignment: .stretch, spacing: Spacing.none) {
        if isDesk {
          deskHead(place, at: now)
        } else if isWide {
          wideHead(place, at: now)
        } else {
          narrowPart(place, at: now)
        }
        reports(place, at: now)
        dataPages(place)
        if isDesk {
          deskFoot(place, at: now)
        } else if let student = place.student {
          page(student, place, at: now)
        }
      }
      .frame(width: isDesk ? columns - 24 : columns, height: bodyRows)
    }
  }

  /// Mark and return, or the tabs and the person over another page.
  @ViewBuilder
  private func wideHead(_ place: Place, at now: Duration) -> some View {
    if let student = place.student {
      if place.page == .mark {
        markPage(student, place, at: now)
      } else {
        ZStack(alignment: .topTrailing) {
          tabs(student, place, at: now)
          header(student, at: now)
        }
      }
    }
  }

  /// The page that a tab names. The reports and the Data pages stand over it, in
  /// ``reports(_:at:)`` and ``dataPages(_:)``.
  @ViewBuilder
  func page(_ student: Student, _ place: Place, at now: Duration) -> some View {
    switch place.page {
    case .run: run(student, at: now).frame(height: pageRows)
    case .program: program(student, place, at: now)
    case .changes: changes(student)
    case .data, .mark, .pile, .report: EmptyView()
    }
  }

  func tabs(_ student: Student, _ place: Place, at now: Duration) -> some View {
    Tabs(
      desk.pages(for: student, at: now).map {
        TabsItem($0.words(status: desk.status(of: $0, for: student, at: now)), id: $0.id)
      },
      selection: place.page == .pile ? Page.report.id : place.page.id
    )
    .onSelect { id in
      if let page = Page(id: id) {
        self.open(page, at: now)
      }
    }
    .tabsStyle(.underline)
  }

  // MARK: - The narrow screen

  /// The pile or Mark and return, or what stands over another page: one step back, and the
  /// tabs of a person who is still to mark.
  @ViewBuilder
  private func narrowPart(_ place: Place, at now: Duration) -> some View {
    if place.page == .pile {
      narrowPile(place, at: now)
    } else if let student = place.student {
      if place.page == .mark {
        markPage(student, place, at: now)
      } else {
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
  }

  /// One step back, whose work shows, and the minutes left.
  func narrowHead(
    backTo page: String, _ words: [TextSpan], at now: Duration
  ) -> some View {
    let minutes = LabClock.minutesLeft(at: now)
    return Row(alignment: .center, spacing: Spacing.none) {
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
    Col(spacing: Spacing.none) {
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
