// The views pictured on the Attachment page: the files a keeper sends and receives at the
// small menagerie.
import Tessera
import TesseraHarness

// snippet.file
struct FeedingPlan: View {
  var body: some View {
    Attachment("feeding-plan.pdf", size: 212_000)
  }
}
// snippet.end

// snippet.upload
struct OtterPhotoUpload: View {
  var body: some View {
    VStack(alignment: .leading, spacing: .md) {
      Attachment("otter-pups.jpg", size: 2_400_000).state(.uploading(0.3))
      Attachment("tortoise-walk.mov", size: 48_000_000).state(.processing)
      Attachment("gull-chorus.wav", size: 940_000_000).state(.failed("Too large"))
        .onRetry {}
    }
  }
}
// snippet.end

// snippet.actions
struct VetReport: View {
  var body: some View {
    Attachment("vet-report.pdf", size: 88_000)
      .state(.done)
      .actions {
        Button("Open") {}.keyboardShortcut("o")
      }
      .onRemove {}
  }
}
// snippet.end

// snippet.pills
struct LettersToSend: View {
  var body: some View {
    HStack(spacing: .sm) {
      Attachment("wombat.png").onRemove {}
      Attachment("owl.png").onRemove {}
    }
    .wrap()
    .attachmentStyle(.pill)
  }
}
// snippet.end

// snippet.tiles
struct AlbumPages: View {
  var body: some View {
    HStack(spacing: .sm) {
      Attachment("sloth.jpg", size: 310_000).state(.done)
      Attachment("newt.jpg", size: 290_000).state(.uploading(0.7))
    }
    .wrap()
    .attachmentStyle(.tile)
  }
}
// snippet.end

final class Page<Content: View>: Application {
  let body: Content

  init(_ body: Content) {
    self.body = body
  }

  func apply(_ event: InputEvent) {}
}

var pages = ApplicationRegistry()

@MainActor
func picture<Content: View>(
  _ name: String, _ columns: Int, _ rows: Int, _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, viewports: [.custom(size)]) { Page(view()) }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card. Only
// a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view()
      .frame(width: columns, height: rows)
      .frame(width: 40, height: 11, alignment: .center)
  }
}

picture("attachment-file", 60, 1) { FeedingPlan() }
picture("attachment-upload", 60, 5) { OtterPhotoUpload() }
picture("attachment-actions", 60, 1) { VetReport() }
picture("attachment-pills", 60, 1) { LettersToSend() }
picture("attachment-tiles", 40, 6) { AlbumPages() }
card("attachment-card", 34, 5) { OtterPhotoUpload() }

await HarnessCLI.main(registry: pages)
