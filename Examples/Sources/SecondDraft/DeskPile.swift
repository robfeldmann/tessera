@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The pile

extension PileRow {
  var id: String {
    switch self {
    case .returned: "returned"
    case .student(let student): student.name
    }
  }

  init?(id: String) {
    if id == "returned" {
      self = .returned
    } else if let student = Student.allCases.first(where: { $0.name == id }) {
      self = .student(student)
    } else {
      return nil
    }
  }
}

extension SecondDraftApp {
  var gap: some View { Words(" ").lineLimit(1) }

  private var notInYet: some View {
    Words([TextSpan("  Not in yet  \(Student.notInYet.count)", tokens: [.muted])])
      .lineLimit(1)
  }

  /// The people still to mark, and what is left to do for the one who shows, beside the
  /// pages.
  func pile(_ place: Place, at now: Duration) -> some View {
    let student = place.student.flatMap { desk.isReturned($0, at: now) ? nil : $0 }
    let count = desk.pileRows(at: now).count + (desk.toMark(at: now).isEmpty ? 1 : 0)
    // The two lines over the names, the three gaps, and the two lines under them.
    let left = bodyRows - 7
    let listRows = min(count, max(left - (student == nil ? 0 : 4), 1))
    return Col(alignment: .stretch, spacing: Spacing.none) {
      toMark(at: now)
      labEnds(at: now)
      gap
      pileList(place, at: now, words: false, rows: listRows)
      notInYet
      if let student {
        gap
        Words([TextSpan("Before you return it", tokens: [.strong])]).lineLimit(1)
        checklist(student, at: now, isFolded: false)
          .frame(height: max(bodyRows - 6 - listRows, 1))
      }
    }
  }

  /// The pile as a screen of its own, with room for a word on how each run went.
  func narrowPile(_ place: Place, at now: Duration) -> some View {
    let student = place.student.flatMap { desk.isReturned($0, at: now) ? nil : $0 }
    let isDone = desk.toMark(at: now).isEmpty
    let count = desk.pileRows(at: now).count + (isDone ? 1 : 0)
    return Col(alignment: .stretch, spacing: Spacing.none) {
      Row(alignment: .center, spacing: Spacing.none) {
        Words([TextSpan("Second Draft", tokens: [.title])]).lineLimit(1)
        labEnds(at: now)
      }
      .justify(.between)
      gap
      toMark(at: now)
      gap
      Scroll(spacing: Spacing.none) {
        pileList(place, at: now, words: true, rows: count)
        notInYet
        gap
        if let student {
          Words([TextSpan("Before you return \(student.firstName)'s", tokens: [.strong])])
            .lineLimit(1)
          checklist(student, at: now, isFolded: true)
        } else if isDone {
          allMarked
        }
      }
      .frame(height: max(bodyRows - 4, 1))
    }
  }

  private func toMark(at now: Duration) -> some View {
    Words([
      TextSpan("To mark", tokens: [.strong]),
      TextSpan("  \(desk.toMark(at: now).count)", tokens: [.muted]),
    ])
    .lineLimit(1)
  }

  private func labEnds(at now: Duration) -> some View {
    let minutes = LabClock.minutesLeft(at: now)
    return Words([
      TextSpan(
        minutes.map { "Lab ends in \($0) min" } ?? "The lab is over", tokens: [.muted])
    ])
    .lineLimit(1)
  }

  @ViewBuilder
  private func pileList(
    _ place: Place, at now: Duration, words: Bool, rows: Int
  ) -> some View {
    let isDone = desk.toMark(at: now).isEmpty
    if isDone {
      Words([TextSpan("  Nobody is waiting", tokens: [.muted])]).lineLimit(1)
    }
    focused(
      List(selection: place.row.id) {
        ForEach(desk.pileRows(at: now), id: \.id) { row in
          Item(self.pileWords(row, at: now, words: words)).id(row.id)
        }
      }
      .onSelect { id in
        if let row = PileRow(id: id) {
          self.choose(row, at: now)
        }
      }
      .onActivate { id in
        if let row = PileRow(id: id) {
          self.activate(row, at: now)
        }
      }
      // One press opens a report at 40 columns, and folds the people who have theirs back.
      .rowActivates(on: .firstPress)
      .frame(height: max(rows - (isDone ? 1 : 0), 1)),
      .pile
    )
    .tabStopName("pile")
  }

  private func pileWords(
    _ row: PileRow, at now: Duration, words: Bool
  ) -> [TextSpan] {
    switch row {
    case .returned:
      return [
        desk.showsReturned ? TextSpan("▾", ascii: "v") : TextSpan("▸", ascii: ">"),
        TextSpan(" Returned"),
        TextSpan("  \(desk.returned(at: now).count)", tokens: [.muted]),
      ]
    case .student(let student):
      let status = desk.status(for: student, at: now)
      let mark = status.mark ?? TextSpan(" ")
      let after = words ? "  \(desk.pileWords(for: student, at: now))" : ""
      return [mark, TextSpan(" \(student.name)"), .detail(after)]
    }
  }

  private func checklist(
    _ student: Student, at now: Duration, isFolded: Bool
  ) -> some View {
    focused(
      Checklist(
        phases: desk.checklist(for: student, at: now).map { phase in
          let steps = phase.steps.map {
            ChecklistItem(
              $0.title, id: $0.title, status: $0.state.status, note: $0.detail)
          }
          let checklistPhase = ChecklistPhase(
            phase.title, title: phase.title, items: steps)
          return isFolded && phase.title != "Read"
            ? checklistPhase.collapsed(true) : checklistPhase
        }
      )
      .id(student),
      .checklist
    )
    .tabStopName("checklist")
  }
}

extension ChecklistStep.State {
  fileprivate var status: ChecklistItemStatus {
    switch self {
    case .active: .active
    case .blocked: .blocked
    case .done: .done
    case .todo: .pending
    }
  }
}

// MARK: - The desk beside the pile

extension SecondDraftApp {
  /// The blank between the line beside the pile and the words after it, which a rule runs
  /// through.
  private static let besidePile = EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 0)

  private var allMarked: some View {
    Empty(
      "Everything that came in is marked", icon: .check,
      text: "Three people have not handed in yet."
    )
    .tone(.success)
  }

  /// Whether the newest message and the field stand under the report.
  func hasMessages(_ place: Place, at now: Duration) -> Bool {
    place.student.map { !desk.isReturned($0, at: now) } ?? false
  }

  /// The report of the person chosen in the pile, with the newest message under it; for the
  /// row Returned everybody who has their work back.
  @ViewBuilder
  func desk(_ place: Place, at now: Duration) -> some View {
    if let student = place.student {
      if desk.isReturned(student, at: now) {
        Col(alignment: .stretch, spacing: Spacing.none) {
          header(student, at: now).padding(Self.besidePile)
          Rule()
          gap
          report(student, rows: bodyRows - 3).padding(Self.besidePile)
        }
      } else {
        Col(alignment: .stretch, spacing: Spacing.none) {
          Col(alignment: .stretch, spacing: Spacing.none) {
            tabs(student, place, at: now)
            header(student, at: now)
            report(student, rows: bodyRows - 7)
          }
          .padding(Self.besidePile)
          Rule()
          newest(student, at: now).padding(Self.besidePile)
        }
      }
    } else {
      everybodyReturned(at: now)
    }
  }

  func header(_ student: Student, at now: Duration) -> some View {
    let status = desk.status(for: student, at: now)
    let time = LabClock.string(
      desk.returnedTime(for: student, at: now) ?? desk.runTime(for: student, at: now))
    let words =
      desk.isReturned(student, at: now) ? [TextSpan(status.words)] : status.spans
    return Words(
      [TextSpan(student.name, tokens: [.strong]), TextSpan("  ")] + words
        + [.detail(" · \(time)")]
    )
    .lineLimit(1)
  }

  /// The newest message with `student`, and the field to answer in.
  private func newest(_ student: Student, at now: Duration) -> some View {
    Col(alignment: .stretch, spacing: Spacing.none) {
      newestMessage(student, at: now, lines: 1)
      gap
      field(student, at: now)
    }
  }

  /// Everybody who has their work back, with the mark each got.
  @ViewBuilder
  private func everybodyReturned(at now: Duration) -> some View {
    let left = desk.toMark(at: now).count
    if left == 0 {
      Col(alignment: .center, spacing: Spacing.none) {
        allMarked
        gap
        grades(at: now)
      }
      .frame(width: columns - 24, height: bodyRows, alignment: .center)
    } else {
      Col(alignment: .start, spacing: Spacing.none) {
        Words([
          TextSpan("Returned", tokens: [.title]),
          TextSpan("  \(left) still to mark", tokens: [.muted]),
        ])
        .lineLimit(1)
        gap
        grades(at: now)
      }
      .padding(Self.besidePile)
    }
  }

  private func grades(at now: Duration) -> some View {
    let returned = desk.returned(at: now)
    let width = returned.map(\.name.count).max() ?? 0
    return Col(alignment: .start, spacing: Spacing.none) {
      ForEach(returned, id: \.self) { student in
        Words([
          TextSpan(student.name.padded(to: width + 3)),
          TextSpan(self.desk.grade(for: student)?.words ?? "", tokens: [.muted]),
        ])
        .lineLimit(1)
      }
    }
  }
}

extension String {
  func padded(to width: Int) -> String {
    self + String(repeating: " ", count: max(width - count, 0))
  }
}
