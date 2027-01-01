// The views pictured on the Image page: a keeper's pictures of the pond at the small
// menagerie.
import Tessera
import TesseraHarness

// snippet.picture
// A pond under a morning sky: sixteen pixels across, eight down.
let pond: Picture? = {
  var rgba: [UInt8] = []
  for row in 0..<8 {
    for column in 0..<16 {
      let isDuck = row == 4 && (6...8).contains(column) || row == 3 && column == 8
      let color: [UInt8] =
        isDuck ? [236, 188, 60] : row < 4 ? [132, 186, 232] : [44, 108, 148]
      rgba += color + [255]
    }
  }
  return Picture(width: 16, height: 8, rgba: rgba)
}()

struct PondPicture: View {
  var body: some View {
    if let pond {
      Image(pond, label: "Duck on the pond")
        .frame(maxHeight: 4)
    }
  }
}
// snippet.end

// snippet.bounded
struct PondThumbnail: View {
  var body: some View {
    if let pond {
      Image(pond, label: "Duck on the pond")
        .frame(maxWidth: 8, maxHeight: 2)
    }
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

picture("image-picture", 40, 4) { PondPicture() }
picture("image-bounded", 40, 2) { PondThumbnail() }
card("image-card") { PondPicture() }

await HarnessCLI.main(registry: pages)
