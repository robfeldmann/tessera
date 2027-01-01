// The views pictured on the ANSIText page: what the menagerie's test run printed, colors
// and all.
import Tessera
import TesseraHarness

let green = "\u{1B}[32m"
let red = "\u{1B}[31m"
let bold = "\u{1B}[1m"
let plain = "\u{1B}[0m"

let run = """
  Feeding tests for 5 animals
  \(green)✓\(plain) the owl gets mice
  \(green)✓\(plain) the lion gets meat
  \(green)✓\(plain) the goat gets hay
  \(red)✗\(plain) the seal gets fish
    pantry holds no .fish: see \u{1B}]8;;https://example.org/pantry\u{1B}\\the pantry list\u{1B}]8;;\u{1B}\\
  \(green)✓\(plain) the sloth gets leaves
  \(bold)\(red)1 of 5 failed\(plain)
  """

// snippet.output
struct TestRun: View {
  var body: some View {
    ANSIText(run)
  }
}
// snippet.end

// snippet.rewrite
struct Delivery: View {
  var body: some View {
    // Each carriage return writes the line again from its start.
    ANSIText(
      "Unloading hay   10%\rUnloading hay   60%\rUnloading hay   \(green)done\(plain)")
  }
}
// snippet.end

// snippet.columns
struct Narrow: View {
  var body: some View {
    ANSIText("The seal waits by the pool while the fish cart crosses town.")
      .columns(24)
  }
}
// snippet.end

// snippet.preview
final class Peek: Application {
  var isExpanded = false

  var body: some View {
    ANSIText(run)
      .preview(
        lines: 3,
        isExpanded: Binding(get: { self.isExpanded }, set: { self.isExpanded = $0 })
      )
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.follow
struct Tail: View {
  var body: some View {
    ANSIText(run)
      .followsEnd()
      .frame(height: 4)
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
  pages.register(name, viewports: [.custom(size)]) {
    Page(view())
  }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card.
// Only a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view().frame(width: columns, height: rows).frame(
      width: 40, height: 11, alignment: .center)
  }
}

@MainActor
func use<App: Application>(
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String],
  _ app: @escaping @MainActor () -> App
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)], make: app)
}

picture("ansitext-output", 46, 8) { TestRun() }
picture("ansitext-rewrite", 30, 1) { Delivery() }
picture("ansitext-columns", 46, 3) { Narrow() }
picture("ansitext-preview", 46, 4) { ANSIText(run).preview(lines: 3) }
use("ansitext-preview-open", 46, 9, after: ["key Enter"]) { Peek() }
picture("ansitext-follow", 46, 4) { Tail() }
card("ansitext-card", 30, 7) {
  ANSIText(
    "\(green)✓\(plain) the owl gets mice\n\(red)✗\(plain) the seal gets fish\n\(bold)\(red)1 of 2 failed\(plain)"
  )
}

await HarnessCLI.main(registry: pages)
