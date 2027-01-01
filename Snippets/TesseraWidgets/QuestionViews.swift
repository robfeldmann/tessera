// The views pictured on the Questions page: what a keeper is asked about the morning at
// the small menagerie.
import Tessera
import TesseraHarness

// snippet.plan
enum Job { case deliveries, phone, rounds }
enum Day { case friday, monday, wednesday }
enum Lock { case locked, unlocked }

struct MorningPlan: View {
  let step: Binding<Int>
  let first: Binding<Job?>
  let days: Binding<Set<Day>>
  let otherDay: Binding<String>
  let send: () -> Void

  var body: some View {
    Questions(step: step) {
      Question("What do you do first?", selection: first) {
        Text("Deliveries").tag(.deliveries).help("Book a rider")
        Text("Phone").tag(.phone)
        Text("Rounds").tag(.rounds)
      }
      .required()
      Question("Which days?", selection: days) {
        Text("Monday").tag(.monday)
        Text("Wednesday").tag(.wednesday)
        Text("Friday").tag(.friday)
      }
      .written(otherDay, prompt: "another day")
    }
    .onSubmit(send)
  }
}
// snippet.end

// snippet.choices
struct FeedingRound: View {
  let animals: [String]
  let hasPond: Bool
  let first: Binding<String?>

  var body: some View {
    Questions {
      Question("Who eats first?", selection: first) {
        for animal in animals {
          Text(animal).tag(animal)
        }
        if hasPond {
          Text("The pond").tag("pond").help("Bring the bucket")
        }
      }
    }
  }
}
// snippet.end

// snippet.words
struct HandOver: View {
  let note: Binding<String>

  var body: some View {
    Questions {
      Question("Anything for the night keeper?", text: note, prompt: "A gate, a visitor")
        .description("Read at six.")
    }
  }
}
// snippet.end

// snippet.list
struct MorningList: View {
  let first: Binding<Job?>
  let days: Binding<Set<Day>>

  var body: some View {
    Questions {
      Question("What do you do first?", selection: first) {
        Text("Deliveries").tag(.deliveries)
        Text("Phone").tag(.phone)
      }
      Question("Which days?", selection: days) {
        Text("Monday").tag(.monday)
        Text("Friday").tag(.friday)
      }
    }
    .onSubmit {}
    .questionsStyle(.list)
  }
}
// snippet.end

// snippet.inline
struct GateQuestion: View {
  let isLocked: Binding<Lock?>
  let send: () -> Void

  var body: some View {
    Questions {
      Question("Is the otter gate locked?", selection: isLocked) {
        Text("Yes").tag(.locked)
        Text("No").tag(.unlocked)
      }
    }
    .onSubmit(send)
    .questionsStyle(.inline)
  }
}
// snippet.end

final class Page<Content: View>: Application {
  let body: Content
  init(_ body: Content) { self.body = body }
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

@MainActor
func morning(step: Int) -> MorningPlan {
  MorningPlan(
    step: .constant(step), first: .constant(.deliveries), days: .constant([.monday]),
    otherDay: .constant("")
  ) {}
}

picture("questions-first", 44, 12) { morning(step: 0) }
picture("questions-several", 44, 12) { morning(step: 1) }
picture("questions-choices", 44, 12) {
  FeedingRound(animals: ["Otters", "Newts"], hasPond: true, first: .constant(nil))
}
picture("questions-words", 44, 10) { HandOver(note: .constant("")) }
picture("questions-list", 44, 16) {
  MorningList(first: .constant(.phone), days: .constant([]))
}
picture("questions-inline", 44, 6) { GateQuestion(isLocked: .constant(nil)) {} }
card("questions-card", 36, 9) {
  GateQuestion(isLocked: .constant(.locked)) {}
}

await HarnessCLI.main(registry: pages)
