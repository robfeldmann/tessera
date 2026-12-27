@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

extension DataPage {
  /// Three JSON files to look through: the harbours as a tree that folds, a file with a
  /// comma missing, and a reply that arrives while it is read.
  ///
  /// Each file keeps its own open rows and place. The reply starts to arrive when it is
  /// first chosen, and `r`, in the files, receives it again once it is whole.
  package final class DrivenJSON: @MainActor Application {
    private var shown = JSONFile.harbours
    private var reception = Reception.unasked
    package private(set) var isFinished = false

    package var body: some View {
      // Evaluated after each change the program makes, so the reply begins at the time of
      // the key that asked for it.
      TimelineView(.none) { context in
        let start = self.begin(at: context.now)
        // Beats are counted from the program's first frame, not from the start: one more
        // beat than the reply takes, so that one comes at or after its end.
        TimelineView(
          start.map { .every(Reply.beat, until: $0 + Reply.duration + Reply.beat) }
            ?? .none
        ) { context in
          self.page(received: start.map { Reply.received(after: context.now - $0) } ?? "")
        }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func page(received: String) -> some View {
      let isWhole = received.utf8.count == Reply.text.utf8.count
      return DemoFrame(
        "Harbours", goal: "a file to look through, a broken one and a reply arriving",
        quit: finish
      ) {
        VStack(alignment: .leading, spacing: 0) {
          Card("Files") { files(isReplyWhole: isWhole) }
            .inset()
            // Offered from the files alone: the tree it replaces could not keep the focus.
            .keyBinding(
              "r", label: "again", priority: 2, when: .focused,
              isEnabled: shown == .reply && isWhole
            ) {
              self.reception = .asked
            }
          FillingCard(shown.rawValue) {
            // All three stay, so that each keeps its open rows and its place.
            VStack(alignment: .leading, spacing: 0) {
              JSON(text: DataPage.harbours, open: 1)
                .tabStopName("content")
                .hidden(shown != .harbours)
              JSON(text: DataPage.brokenHarbour)
                .tabStopName("content")
                .hidden(shown != .broken)
              JSON(text: received)
                .partial(!isWhole)
                .tabStopName("content")
                .hidden(shown != .reply)
            }
          }
        }
      }
    }

    private func files(isReplyWhole: Bool) -> some View {
      List(selection: shown.rawValue) {
        Item(JSONFile.harbours.rawValue)
          .value("5 harbours")
          .id(JSONFile.harbours.rawValue)
        Item(JSONFile.broken.rawValue)
          .value(TextSpan("✘", ascii: "x", tokens: [.error]))
          .id(JSONFile.broken.rawValue)
        Item(JSONFile.reply.rawValue)
          .value(
            reception == .unasked
              ? nil
              : isReplyWhole ? "\(Reply.text.utf8.count) bytes" : "arriving"
          )
          .id(JSONFile.reply.rawValue)
      }
      .onSelect { self.show($0) }
      .prefersDefaultFocus()
      .tabStopName("files")
    }

    /// The time the reply began to arrive, which is `now` when it has just been asked for.
    private func begin(at now: Duration) -> Duration? {
      switch reception {
      case .unasked:
        return nil
      case .asked:
        reception = .began(now)
        return now
      case .began(let start):
        return start
      }
    }

    private func finish() {
      isFinished = true
    }

    private func show(_ id: String) {
      guard let file = JSONFile(rawValue: id) else {
        return
      }
      shown = file
      if file == .reply, reception == .unasked {
        reception = .asked
      }
    }
  }
}

/// The files of ``DataPage/DrivenJSON``, by their names.
private enum JSONFile: String {
  case broken = "broken.json"
  case harbours = "harbours.json"
  case reply = "reply.json"
}

/// How far the reply of ``DataPage/DrivenJSON`` has come.
private enum Reception: Equatable {
  /// Asked for, and on its way from the next frame.
  case asked
  /// Arriving, or arrived, since a time.
  case began(Duration)
  case unasked
}

/// The reply about one harbour, and how it arrives.
private enum Reply {
  /// How often the page looks for more of it.
  static let beat = Duration.milliseconds(100)
  /// The time from its first character to its last.
  static let duration = Duration.seconds(6)

  static let text = """
    {
      "harbour": "Skerry Point",
      "lamp": null,
      "tide": [1.7, 1.2, 0.4],
      "boats": ["Petrel", "Fulmar"],
      "note": "No lamp tonight."
    }
    """

  /// What has arrived `elapsed` after the start: at least the first character.
  static func received(after elapsed: Duration) -> String {
    let share = min(elapsed / duration, 1)
    return String(text.prefix(max(1, Int(Double(text.count) * share))))
  }
}
