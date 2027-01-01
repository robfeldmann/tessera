// The views pictured on the JSON page: what the vet of the keeper's menagerie sends back.
import Tessera
import TesseraHarness

// snippet.report
struct VetReport: View {
  let reply: String

  var body: some View {
    JSON(text: reply)
      .expanded(depth: 1)
  }
}
// snippet.end

// snippet.arriving
struct VetOnTheLine: View {
  let received: String
  let isComplete: Bool

  var body: some View {
    JSON(text: received)
      .expanded(depth: 1)
      .partial(!isComplete)
  }
}
// snippet.end

let report = #"""
  {"animal": "owl",
   "visit": {"weight": 1.4, "awake": false,
             "diet": ["mice", "beetles", "crickets", "one moth"]}}
  """#

let started = """
  {
    "animal": "chameleon",
    "found": false,
    "last seen": "on the gre
  """

// The report with a comma missing after the weight.
let smudged = """
  {
    "animal": "owl",
    "weight": 1.4
    "awake": false
  }
  """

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
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String] = [],
  _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)]) { Page(view()) }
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

picture("json-report", 36, 5) { VetReport(reply: report) }
picture(
  "json-unfolded", 36, 9,
  after: [
    "key ArrowDown", "key ArrowDown", "key ArrowDown", "key ArrowDown", "key ArrowRight",
  ]
) { VetReport(reply: report) }
picture("json-arriving", 36, 4) { VetOnTheLine(received: started, isComplete: false) }
picture("json-mistake", 40, 7) { VetOnTheLine(received: smudged, isComplete: true) }
card("json-card", 36) { VetReport(reply: report) }
await HarnessCLI.main(registry: pages)
