import Tessera
import TesseraWidgets

// MARK: - What stands under a page

extension SecondDraftApp {
  /// The rows of what comes next under the wide run.
  static let stripRows = 3

  private var fromTheBrief: some View {
    Words(Content.briefSentence).lineLimit(1)
  }

  /// What stands under the report and the run, down to the dock: the newest message and the
  /// field to answer in, or on the run what comes next.
  ///
  /// The field has one place in it, on both pages and at both widths, so that a message that
  /// is being written keeps its caret.
  @ViewBuilder
  func foot(_ place: Place, at now: Duration) -> some View {
    if let student = place.student, footRows(place, at: now) > 0 {
      let isDesk = isWide && showsReport(place)
      let inset =
        isDesk ? Self.besidePile : EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)
      let hasField = isDesk || isWriting
      if isWide, !isDesk {
        runRule
      } else {
        Rule()
      }
      VStack(spacing: Spacing.none) {
        if isDesk {
          newestMessage(student, at: now, lines: 1)
          gap
        } else if isWriting {
          overTheField(student, place, at: now)
          Words([TextSpan("To \(student.firstName)", tokens: [.strong])]).lineLimit(1)
        } else {
          strip(student, at: now)
        }
      }
      .frame(height: isWide ? Self.stripRows - (hasField ? 1 : 0) : nil)
      .padding(inset)
      if hasField {
        field(student, at: now).padding(inset)
      }
    }
  }

  /// How many rows ``foot(_:at:)`` has with its rule. The field of the narrow screen has
  /// three at most, which are counted while something is written.
  func footRows(_ place: Place, at now: Duration) -> Int {
    guard let student = place.student else {
      return 0
    }
    switch place.page {
    case .pile, .report:
      if isWide {
        return hasMessages(place, at: now) ? Self.stripRows + 1 : 0
      }
      return isWriting ? 6 : 0
    case .run:
      if isWide {
        return Self.stripRows + 1
      }
      return isWriting ? 6 : hasNarrowStrip(student, at: now) ? 5 : 0
    case .changes, .data, .mark, .program:
      return 0
    }
  }

  /// What comes next: the sentence of the brief and the request, then the answer and the
  /// file as they arrive, and at last the way to Mark and return.
  @ViewBuilder
  private func strip(_ student: Student, at now: Duration) -> some View {
    switch desk.strip(for: student, at: now) {
    case .brief:
      step(fromTheBrief, "Ask for a second try", key: "a") { self.ask(at: now) }
    case .reading:
      exchange(student, at: now) {
        // A `ProgressView`'s own label is drawn secondary, and this line is what to read.
        HStack(spacing: 1) {
          ProgressView()
          Text(Content.reading)
        }
      }
    case .answered:
      exchange(student, at: now) { EmptyView() }
    case .uploading(let step):
      exchange(student, at: now) {
        Attachment("draw.py").state(.uploading(Double(step) / 20))
      }
    case .here:
      exchange(student, at: now) {
        Attachment("draw.py").state(.done).detail("Here")
        if isWide {
          Button("Run the second try", role: .primary) { self.runSecondTry(at: now) }
            .keyboardShortcut("r")
        }
      }
    case .running:
      exchange(student, at: now) {
        Attachment("draw.py").state(.done).detail("Here")
      }
    case .ended(let words), .asked(let words):
      step(Words(words).lineLimit(1), "Mark and return", key: "m") {
        self.openMark(at: now)
      }
    case nil:
      EmptyView()
    }
  }

  /// The line over the field while a message is written. On the run it is the sentence of
  /// the brief while there is nothing newer to go by, and the file once it is here; else it
  /// is the newest message.
  @ViewBuilder
  private func overTheField(
    _ student: Student, _ place: Place, at now: Duration
  ) -> some View {
    switch place.page == .run ? desk.strip(for: student, at: now) : nil {
    case .brief:
      if isWide {
        fromTheBrief
      }
    case .here:
      Attachment("draw.py").state(.done).detail("Here")
    case .answered, .asked, .ended, .reading, .running, .uploading, nil:
      newestMessage(student, at: now, lines: 1)
    }
  }

  /// Whether the narrow run has a strip: only while a message is written or something
  /// arrives. The legend has the key of every other step.
  private func hasNarrowStrip(_ student: Student, at now: Duration) -> Bool {
    switch desk.strip(for: student, at: now) {
    case .answered, .here, .reading, .uploading: true
    case .asked, .brief, .ended, .running, nil: isWriting
    }
  }

  /// A sentence over the one thing to do next.
  private func step(
    _ words: some View, _ title: String, key: String, action: @escaping () -> Void
  ) -> some View {
    VStack(alignment: .leading, spacing: Spacing.none) {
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
      HStack(alignment: .bottom, spacing: .sm) { after() }
    }
    .frame(height: isWide ? Self.stripRows : 4)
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
      isOwn ? "You" : student.name, time: LabClock.string(message.time),
      side: isOwn ? .trailing : .leading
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
  /// The wide screen has one row for it. The narrow one breaks the message into rows, so that
  /// its start stays in sight.
  func field(_ student: Student, at now: Duration) -> some View {
    let draft = Binding(
      get: { self.desk.draft(for: student) },
      set: { self.desk.setDraft($0, at: now) })
    let words = "Write to \(student.firstName)"
    return focused(
      Editor(text: draft)
        .placeholder([TextSpan("\(words)…", ascii: "\(words)...")])
        .lineLimit(isWide ? 1 : 3)
        .wrap(!isWide)
        .onSubmit { self.send(at: now) },
      .field
    )
    .tabStopName("message")
    .keyBinding(
      "esc", label: "keep for later", priority: 530, when: .focused,
      isEnabled: sheet != .messages
    ) {
      self.endWriting()
    }
  }
}

extension Student {
  var initials: String { String(name.split(separator: " ").compactMap(\.first)) }
}
