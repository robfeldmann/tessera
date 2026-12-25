@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The strip under the run

extension SecondDraftApp {
  private var fromTheBrief: some View {
    Words(Content.briefSentence).lineLimit(1)
  }

  /// What comes next: the sentence of the brief and the request, then the answer and the
  /// file as they arrive, and at last the way to Mark and return.
  @ViewBuilder
  func strip(_ student: Student, at now: Duration) -> some View {
    if isWriting {
      Col(alignment: .stretch, spacing: Spacing.none) {
        overTheField(student, at: now)
        Words([TextSpan("To \(student.firstName)", tokens: [.strong])]).lineLimit(1)
        field(student, at: now)
      }
    } else {
      switch desk.strip(for: student, at: now) {
      case .brief:
        step(fromTheBrief, "Ask for a second try", key: "a") { self.ask(at: now) }
      case .reading:
        exchange(student, at: now) { Spinner(Content.reading) }
      case .answered:
        exchange(student, at: now) { EmptyView() }
      case .uploading(let step):
        exchange(student, at: now) {
          Attachment("draw.py").state(.uploading).progress(Double(step) / 20)
        }
      case .here:
        exchange(student, at: now) {
          Attachment("draw.py").state(.done).meta("Here")
          if isWide {
            Button("Run the second try", role: .primary) { self.runSecondTry(at: now) }
              .keyboardShortcut("r")
          }
        }
      case .running:
        exchange(student, at: now) {
          Attachment("draw.py").state(.done).meta("Here")
        }
      case .ended(let words), .asked(let words):
        step(Words(words).lineLimit(1), "Mark and return", key: "m") {
          self.openMark(at: now)
        }
      case nil:
        EmptyView()
      }
    }
  }

  /// The line over the field while a message is written: the sentence of the brief while
  /// there is nothing newer to go by, the file once it is here, else the newest message.
  @ViewBuilder
  private func overTheField(_ student: Student, at now: Duration) -> some View {
    switch desk.strip(for: student, at: now) {
    case .brief:
      if isWide {
        fromTheBrief
      }
    case .here:
      Attachment("draw.py").state(.done).meta("Here")
    case .answered, .asked, .ended, .reading, .running, .uploading, nil:
      newestMessage(student, at: now, lines: 1)
    }
  }

  /// Whether the narrow run has a strip: only while a message is written or something
  /// arrives. The legend has the key of every other step.
  func hasNarrowStrip(_ student: Student, at now: Duration) -> Bool {
    switch desk.strip(for: student, at: now) {
    case .answered, .here, .reading, .uploading: true
    case .asked, .brief, .ended, .running, nil: isWriting
    }
  }

  /// A sentence over the one thing to do next.
  private func step(
    _ words: some View, _ title: String, key: String, action: @escaping () -> Void
  ) -> some View {
    Col(alignment: .start, spacing: Spacing.none) {
      words
      gap
      Button(title, role: .primary, action: action).keyboardShortcut(key)
    }
  }

  /// The newest message at the top of the strip, and what follows it on its last rows.
  private func exchange(
    _ student: Student, at now: Duration, @ViewBuilder after: () -> some View
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      newestMessage(student, at: now, lines: isWide ? 1 : 3)
      Spacer()
      Row(alignment: .end, spacing: .sm) { after() }
    }
    .frame(height: isWide ? 3 : 4)
  }

  // MARK: - Messages

  /// The newest message with `student`, run together with its sender and time and cut to
  /// `lines` lines.
  func newestMessage(_ student: Student, at now: Duration, lines: Int) -> some View {
    let message = desk.messages(with: student, at: now).last
    let words =
      message.map { message in
        [
          TextSpan(
            message.sender == .teacher ? "You" : student.firstName, tokens: [.strong]),
          TextSpan("  \(LabClock.string(message.time))  ", tokens: [.muted]),
          TextSpan(message.text),
        ]
      } ?? [TextSpan("No messages with \(student.firstName) yet", tokens: [.muted])]
    return Words(words).lineLimit(lines)
  }

  /// One message, whole.
  func messageView(_ message: DeskMessage, with student: Student) -> some View {
    let isOwn = message.sender == .teacher
    return Message(
      side: isOwn ? .end : .start, author: isOwn ? "You" : student.name,
      time: LabClock.string(message.time)
    ) {
      Words(message.text)
    } avatar: {
      if !isOwn {
        Avatar(student.initials)
      }
    }
    .messageStyle(.flat)
  }

  /// The field of the message to `student`. Enter sends it, and Escape keeps the draft.
  ///
  /// The narrow screen breaks the message into rows, so that its start stays in sight.
  func field(_ student: Student, at now: Duration) -> some View {
    let draft = Binding(
      get: { self.desk.draft(for: student) },
      set: { self.desk.setDraft($0, at: now) })
    let placeholder = "Write to \(student.firstName)…"
    return Col(alignment: .stretch, spacing: Spacing.none) {
      if isWide {
        focused(
          Input(draft).placeholder(placeholder).onSubmit { self.send(at: now) }, .field)
      } else {
        focused(
          Editor(draft).placeholder(placeholder).maxLines(3)
            .onSubmit { self.send(at: now) }, .field)
      }
    }
    .tabStopName("message")
    .keyBinding(
      "esc", label: "keep for later", priority: 3, when: .focused,
      isEnabled: sheet != .messages
    ) {
      self.endWriting()
    }
  }
}

extension Student {
  var initials: String { String(name.split(separator: " ").compactMap(\.first)) }
}
