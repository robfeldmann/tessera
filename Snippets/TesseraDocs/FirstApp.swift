import Tessera
import TesseraHarness

final class FeedingRound: Application {
  let animals = ["Hare", "Barn owl", "Octopus", "Chameleon"]
  var fed: Set = ["Hare", "Barn owl"]
  var isFinished = false

  var body: some View {
    VStack(spacing: 1) {
      Box(title: "Feeding round") {
        ForEach(animals, id: \.self) { animal in
          HStack {
            Text(animal)
            Spacer()
            if self.fed.contains(animal) {
              Text("fed").foreground(.ansi(.green))
            } else {
              Text("hungry").foreground(.ansi(.yellow))
            }
          }
        }
      }
      KeyLegend()
    }
    .keyBinding("f", label: "feed the next") { self.feedNext() }
    .keyBinding("q", label: "quit") { self.isFinished = true }
  }

  func feedNext() {
    if let next = animals.first(where: { !fed.contains($0) }) {
      fed.insert(next)
    }
  }

  func apply(_ event: InputEvent) {}
}

var apps = ApplicationRegistry()
let size = TerminalSize(columns: 40, rows: 8)
apps.register("feeding-round", viewports: [.custom(size)]) {
  FeedingRound()
}
await HarnessCLI.main(registry: apps)
