@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - What opens over the page

extension SecondDraftApp {
  /// Every key of the app, in the order in which the work goes, in words that fit beside the
  /// keys on the narrow screen.
  static let keys: [(key: String, does: String)] = [
    ("[ and ]", "the question or page beside it"),
    ("tab", "the next part"),
    ("enter", "open what is chosen"),
    ("shift-arrow", "select for a note"),
    ("esc", "back, or close"),
    ("a", "ask for a second try"),
    ("r", "run, or send again"),
    ("shift-J, K", "page what scrolls"),
    ("w", "write to the student"),
    ("m", "mark and return"),
    ("x", "go without a file"),
    ("n", "the next to mark"),
    ("b", "the brief"),
    ("F10", "the menus"),
    ("?", "all keys"),
    ("q", "quit"),
  ]

  /// The brief, all the keys, or the messages. Escape closes each and gives the focus back.
  @ViewBuilder
  func sheetView(_ place: Place, at now: Duration) -> some View {
    switch sheet {
    case .brief:
      Overlay("The brief") {
        ScrollView(spacing: Spacing.none) {
          MarkdownView("# \(Content.briefTitle)\n\n\(Content.brief)")
        }
        .frame(height: sheetRows(16))
        .keyBinding("b", label: "close") { self.sheet = nil }
      }
      .modal()
      .onClose { self.sheet = nil }
    case .keys:
      Overlay("All keys") {
        ScrollView(spacing: Spacing.none) {
          ForEach(Self.keys, id: \.key) { entry in
            Words([
              TextSpan(entry.key.padded(to: 12), tokens: [.strong]), TextSpan(entry.does),
            ])
          }
        }
        .frame(height: sheetRows(Self.keys.count))
        .keyBinding("?", label: "close") { self.sheet = nil }
      }
      .modal()
      .onClose { self.sheet = nil }
    case .messages:
      if let student = place.student {
        messages(student, at: now)
      }
    case nil:
      EmptyView()
    }
  }

  /// The rows of a sheet's content that wants `count`, inside its frame and with a row of
  /// the page over and under it.
  private func sheetRows(_ count: Int) -> Int {
    min(count, max(rows - 8, 3))
  }

  private func messages(_ student: Student, at now: Duration) -> some View {
    Overlay("Messages with \(student.firstName)") {
      VStack(alignment: .stretch, spacing: Spacing.none) {
        ScrollView(spacing: Spacing.none) {
          ForEach(
            Array(desk.messages(with: student, at: now).enumerated()), id: \.offset
          ) { _, message in
            self.messageView(message, with: student)
            self.gap
          }
        }
        .stick(.end)
        .frame(height: sheetRows(12))
        field(student, at: now).prefersDefaultFocus()
      }
    }
    .modal()
    .onClose { self.sheet = nil }
  }
}
