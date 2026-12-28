@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

extension DataPage {
  /// The files of a message, checked before it is sent. One failed to upload and its
  /// `Retry` uploads it again, the picture's `Preview` shows it until Escape, and a file
  /// taken off the draft comes back with `u`, the last one removed first.
  @MainActor
  package final class DrivenAttachments: Application {
    private var files = DraftFile.allCases
    /// The files taken off the draft, each with the place it had, the last one removed last.
    private var removed: [(file: DraftFile, place: Int)] = []
    /// The file that has focus. The page starts on the one that needs a person.
    private var focused: DraftFile? = .harbours
    private var upload = Upload.failed
    private var isPreviewing = false
    package private(set) var isFinished = false

    package var body: some View {
      // Evaluated after each change the program makes, so the upload begins at the time of
      // the press that asked for it.
      TimelineView(.none) { context in
        let start = self.begin(at: context.now)
        // Beats are counted from the program's first frame, not from the start: one more
        // beat than the upload takes, so that one comes at or after its end.
        TimelineView(
          start.map { .every(Upload.beat, until: $0 + Upload.duration + Upload.beat) }
            ?? .none
        ) { context in
          self.page(sent: start.map { min((context.now - $0) / Upload.duration, 1) })
        }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    /// The page with `sent` of the failed file uploaded, `nil` until it is sent again.
    private func page(sent: Double?) -> some View {
      DemoFrame("Draft", goal: "files to check before they are sent", quit: finish) {
        VStack(alignment: .leading, spacing: 0) {
          FillingCard("Files") { list(sent: sent) }
          Card("As they will look") { small(sent: sent) }.inset()
          if isPreviewing {
            preview()
          }
        }
        .keyBinding("u", label: "undo", priority: 2, isEnabled: !removed.isEmpty) {
          self.undo()
        }
        .pictures(Harbour.pictures)
      }
    }

    @ViewBuilder
    private func list(sent: Double?) -> some View {
      if files.isEmpty {
        TesseraWidgets.Text("No files on this draft. Press u to bring back the last one.")
          .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
      } else {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(files, id: \.self) { file in
            self.attachment(file, sent: sent)
              .removable()
              .onAction { self.take($0, on: file) }
              .focused(
                Binding(get: { self.focused }, set: { self.focused = $0 }), equals: file)
          }
        }
        .focusGroup()
        // A cell at the end, as the badge has at the start.
        .padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 1))
      }
    }

    /// The same files in the small style, with nothing to press. A failed one stands here by
    /// its name alone: a pill that says it failed offers `Retry` too.
    @ViewBuilder
    private func small(sent: Double?) -> some View {
      if files.isEmpty {
        TesseraWidgets.Text([TextSpan("Nothing attached", tokens: [.muted])])
          .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
      } else {
        Row(spacing: .xs) {
          ForEach(files, id: \.self) { file in
            self.attachment(file, sent: sent, showsFailure: false).actions([])
          }
        }
        .wrap()
        .attachmentStyle(.pill)
      }
    }

    /// `file` as it stands, with its actions.
    private func attachment(
      _ file: DraftFile, sent: Double?, showsFailure: Bool = true
    ) -> Attachment {
      let attachment = Attachment(file.rawValue, size: file.size)
      switch file {
      case .harbour:
        return attachment.actions([IconAct("preview", icon: .open, help: "Preview")])
      case .harbours:
        guard let sent else {
          return upload == .failed && showsFailure
            ? attachment.state(.error).error("Connection lost") : attachment
        }
        return sent < 1
          ? attachment.state(.uploading).progress(sent) : attachment.state(.done)
      case .notes:
        return attachment
      }
    }

    private func preview() -> some View {
      Overlay(DraftFile.harbour.rawValue, size: .sm) {
        VStack(alignment: .leading, spacing: 0) {
          TesseraWidgets.Image(
            blob: Harbour.gullQuay.rawValue, alt: Harbour.gullQuay.description
          )
          .frame(maxHeight: .lines(8))
          TesseraWidgets.Text(Harbour.gullQuay.caption).lineLimit(1)
        }
        // The picture is 32 columns wide and the card holds 36.
        .padding(EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 0))
      }
      .modal()
      .onClose { self.isPreviewing = false }
    }

    private func take(_ act: Act, on file: DraftFile) {
      switch act.name {
      case "preview": isPreviewing = true
      case "retry": upload = .asked
      case "remove":
        guard let place = files.firstIndex(of: file) else {
          return
        }
        files.remove(at: place)
        removed.append((file, place))
      default: break
      }
    }

    private func undo() {
      guard let (file, place) = removed.popLast() else {
        return
      }
      files.insert(file, at: min(place, files.count))
      focused = file
    }

    /// The time the upload began, which is `now` when it has just been asked for.
    private func begin(at now: Duration) -> Duration? {
      switch upload {
      case .failed: return nil
      case .asked:
        upload = .began(now)
        return now
      case .began(let start): return start
      }
    }

    private func finish() {
      isFinished = true
    }
  }
}

/// The files of ``DataPage/DrivenAttachments``, in the order of the draft.
private enum DraftFile: String, CaseIterable {
  case harbour = "harbour.png"
  case harbours = "harbours.csv"
  case notes = "notes.txt"

  var size: Int {
    switch self {
    case .harbour: 212_000
    case .harbours: 4_200
    case .notes: 2_000
    }
  }
}

/// How far the upload of the file that failed has come.
private enum Upload: Equatable {
  /// Asked for, and on its way from the next frame.
  case asked
  /// Sending, or sent, since a time.
  case began(Duration)
  case failed

  /// How often the page looks at how far it is.
  static let beat = Duration.milliseconds(100)
  /// The time from the press of `Retry` to the last byte.
  static let duration = Duration.seconds(3)
}
