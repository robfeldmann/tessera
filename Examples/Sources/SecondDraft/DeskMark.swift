@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - Mark and return

extension SecondDraftApp {
  /// The page of `m`: the questions, the files that go back and the letter, side by side or,
  /// on the narrow screen, one at a time.
  @ViewBuilder
  func markPage(_ student: Student, _ place: Place, at now: Duration) -> some View {
    if isWide {
      let left = 52
      // The names stand over a blank row.
      let partRows = max(bodyRows - 2, 1)
      Col(alignment: .stretch, spacing: Spacing.none) {
        Words([
          TextSpan("Mark and return", tokens: [.title]),
          .detail("  \(student.name) · \(tryWords(student, at: now))"),
        ])
        .lineLimit(1)
        gap
        Row(alignment: .start, spacing: Spacing.none) {
          questions(student, at: now, columns: left - 1)
            .padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 1))
            .frame(width: left, height: partRows)
          Upright(rows: partRows)
          besideQuestions(student, at: now, rows: partRows)
            .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 0))
            .frame(width: columns - left - 1, height: partRows)
        }
      }
    } else {
      Col(alignment: .stretch, spacing: Spacing.none) {
        markHead(student, at: now)
        markTabs(student, place, at: now)
        switch place.part {
        case .questions:
          questions(student, at: now, columns: columns).frame(height: pageRows)
        case .goesBack:
          goesBack(student, at: now).frame(height: pageRows, alignment: .topLeading)
        case .letter:
          letter(student, at: now, rows: pageRows)
        }
      }
    }
  }

  /// Which try is marked, and when it came: `second try, 15:21`.
  private func tryWords(_ student: Student, at now: Duration) -> String {
    if let time = desk.secondTryTime(for: student, at: now) {
      return "second try, \(LabClock.string(time))"
    }
    return "first try, \(LabClock.string(desk.runTime(for: student, at: now)))"
  }

  private func besideQuestions(
    _ student: Student, at now: Duration, rows: Int
  ) -> some View {
    // A file takes two rows, and a blank row stands between the files and the letter.
    let fileRows = SentFile.allCases.count * 2
    return Col(alignment: .stretch, spacing: Spacing.none) {
      Words([TextSpan("What goes back", tokens: [.title])])
      goesBack(student, at: now).frame(height: fileRows, alignment: .topLeading)
      gap
      Words([TextSpan("The letter", tokens: [.title])])
      letter(student, at: now, rows: rows - fileRows - 3)
    }
  }

  /// Asks before the work is sent, in the place of the legend.
  func confirm(_ student: Student, at now: Duration) -> some View {
    Confirm(
      desk.confirmQuestion(for: student, isNarrow: !isWide, at: now), action: "Send"
    )
    .onConfirm { self.sendBack(at: now) }
    .onCancel { self.cancelSend(at: now) }
  }

  // MARK: - The narrow page

  /// The way back to the run, whose work this is, and the minutes left.
  private func markHead(_ student: Student, at now: Duration) -> some View {
    let isSecond = desk.secondTryTime(for: student, at: now) != nil
    return narrowHead(
      backTo: "Run",
      [
        TextSpan(student.firstName, tokens: [.strong]),
        .detail(isSecond ? ", second try" : ", first try"),
      ], at: now)
  }

  private func markTabs(
    _ student: Student, _ place: Place, at now: Duration
  ) -> some View {
    let sending = desk.outgoing(for: student, at: now).filter { $0.state != .removed }
    let count =
      desk.canEdit(student)
      ? desk.tickedFiles(for: student, at: now).count : sending.count
    return Tabs(
      MarkPart.allCases.map { part in
        TabsItem(
          [TextSpan(part.title)]
            + (part == .goesBack ? [TextSpan(" \(count)", tokens: [.muted])] : []),
          id: part.title)
      },
      selection: place.part.title
    )
    .onSelect { id in
      if let part = MarkPart.allCases.first(where: { $0.title == id }) {
        self.openPart(part, at: now)
      }
    }
    .tabsStyle(.underline)
  }

  // MARK: - The questions

  /// The four questions, or their answers once the work is on its way.
  @ViewBuilder
  private func questions(
    _ student: Student, at now: Duration, columns: Int
  ) -> some View {
    if desk.canEdit(student) {
      focused(
        Questions(
          items: Content.questions(for: student).enumerated().map { index, question in
            Question(
              id: String(index), prompt: question.prompt,
              choices: question.choices.map { QuestionChoice($0) }
            )
            .multi(question.allowsMany)
            .required()
          },
          step: question,
          answers: shownAnswers(student),
          submit: "Send back"
        )
        .onChange { id, answer in self.answer(id, answer, of: student, at: now) }
        .onSelect { self.question = Int($0) ?? 0 }
        .onAction { act, id in
          if let left = Int(id) {
            self.question = act == "back" ? left - 1 : left + 1
          }
        }
        .onSubmit { _ in self.askToSend(at: now) },
        .questions
      )
      .questionsStyle(.list)
      .tabStopName("questions")
      .id(student)
    } else {
      answers(student, columns: columns)
    }
  }

  private func shownAnswers(_ student: Student) -> [String: QuestionAnswer] {
    var shown: [String: QuestionAnswer] = [:]
    for (index, question) in Content.questions(for: student).enumerated() {
      let choices = desk.answers(for: student)[index].map { question.choices[$0] }
      if question.allowsMany {
        shown[String(index)] = .many(choices)
      } else if let choice = choices.first {
        shown[String(index)] = .one(choice)
      }
    }
    return shown
  }

  /// Hands the desk the choices that `answer` adds to the question's answer or takes away.
  private func answer(
    _ id: String, _ answer: QuestionAnswer, of student: Student, at now: Duration
  ) {
    let questions = Content.questions(for: student)
    guard let index = Int(id), questions.indices.contains(index) else {
      return
    }
    question = index
    let values =
      switch answer {
      case .many(let values): values
      case .one(let value): [value]
      }
    let chosen = Set(values.compactMap { questions[index].choices.firstIndex(of: $0) })
    let changed = chosen.symmetricDifference(desk.answers(for: student)[index])
    for choice in changed where questions[index].allowsMany || chosen.contains(choice) {
      desk.answer(question: index, choice: choice, at: now)
    }
  }

  /// The answers as text: beside each question where both fit on a row, and under it where
  /// they do not.
  private func answers(_ student: Student, columns: Int) -> some View {
    let questions = Array(Content.questions(for: student).enumerated())
    let answers = desk.answers(for: student)
    let tick = TextSpan("✔ ", ascii: "v ", tokens: [.success])
    return Col(alignment: .stretch, spacing: Spacing.none) {
      ForEach(questions, id: \.offset) { index, question in
        let words = answers[index].map { question.choices[$0] }.joined(separator: ", ")
        let fits = question.prompt.count + words.count + 4 <= columns
        Row(alignment: .start, spacing: Spacing.none) {
          Words([tick])
          Col(alignment: .stretch, spacing: Spacing.none) {
            Words(
              [TextSpan(question.prompt, tokens: [.muted])]
                + (fits ? [TextSpan("  \(words)")] : []))
            if !fits {
              Words(words)
            }
          }
        }
      }
    }
  }

  // MARK: - The files

  /// A toggle for each file that can go back; once they are on their way, how far each is.
  private func goesBack(_ student: Student, at now: Duration) -> some View {
    Col(alignment: .stretch, spacing: Spacing.none) {
      if desk.canEdit(student) {
        ForEach(SentFile.allCases, id: \.self) { file in
          self.toggle(file, for: student, at: now)
        }
      } else {
        ForEach(
          desk.outgoing(for: student, at: now).filter { $0.state != .removed }, id: \.file
        ) { outgoing in
          self.attachment(outgoing, at: now)
        }
      }
    }
  }

  private func toggle(
    _ file: SentFile, for student: Student, at now: Duration
  ) -> some View {
    let isFirst = file == SentFile.allCases.first
    return focused(
      Toggle(
        desk.label(of: file, for: student, at: now),
        isOn: Binding(
          get: { self.desk.isTicked(file, for: student, at: now) },
          set: { _ in self.desk.toggleFile(file, at: now) })
      )
      .hint(desk.name(of: file, for: student, at: now))
      .disabled(!desk.isEnabled(file, for: student, at: now)),
      .file(file)
    )
    .toggleStyle(.checkbox)
    .tabStopName(isFirst ? "files" : "next file")
  }

  private func attachment(_ outgoing: Outgoing, at now: Duration) -> some View {
    let attachment = TesseraWidgets.Attachment(outgoing.name)
    return switch outgoing.state {
    case .waiting: attachment.state(.idle).meta("Waiting")
    case .uploading(let step):
      attachment.state(.uploading).progress(Double(step) / 20)
    case .sent, .removed: attachment.state(.done).meta("Sent")
    case .failed:
      attachment.state(.error).error("The connection was lost").removable()
        .onAction { act in
          if act == "retry" {
            self.desk.retry(at: now)
          } else if act == "remove" {
            self.desk.removeFailed(at: now)
          }
        }
    }
  }

  // MARK: - The letter

  /// The letter, which the teacher edits in place until it is sent.
  @ViewBuilder
  private func letter(_ student: Student, at now: Duration, rows: Int) -> some View {
    if desk.canEdit(student) {
      Scroll(spacing: Spacing.none) {
        focused(
          Doc(desk.letter(for: student, at: now)).edit()
            .onChange { self.desk.editLetter($0, at: now) },
          .letter
        )
        .tabStopName("letter")
      }
      .frame(height: max(rows, 1))
      .id(student)
    } else {
      focused(
        Scroll(spacing: Spacing.none) {
          Md(desk.letter(for: student, at: now))
        }
        .noun("line"),
        .letter
      )
      .frame(height: max(rows, 1))
      .id(student)
    }
  }
}

extension MarkPart {
  var title: String {
    switch self {
    case .questions: "Questions"
    case .goesBack: "Goes back"
    case .letter: "Letter"
    }
  }
}
