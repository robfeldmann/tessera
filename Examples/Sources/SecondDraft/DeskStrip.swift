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
        if isWide {
          fromTheBrief
        }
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

  /// The rows the strip takes under the narrow run, which has one only while a message is
  /// written or something arrives. The legend has the key of every other step.
  func narrowStripRows(_ student: Student, at now: Duration) -> Int {
    if isWriting {
      return 2
    }
    return switch desk.strip(for: student, at: now) {
    case .answered, .here, .reading, .uploading: 4
    case .asked, .brief, .ended, .running, nil: 0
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
  func field(_ student: Student, at now: Duration) -> some View {
    focused(
      Input(
        Binding(
          get: { self.desk.draft(for: student) },
          set: { self.desk.setDraft($0, at: now) })
      )
      .placeholder("Write to \(student.firstName)…")
      .onSubmit { self.send(at: now) },
      .field
    )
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
