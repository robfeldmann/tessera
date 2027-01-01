// The views pictured on the Message page: what the keepers of a small menagerie tell each
// other over the day.
import Tessera
import TesseraHarness

// snippet.one
struct OwlReport: View {
  var body: some View {
    Message("Noor Lindqvist", time: "15:04") {
      Text("The owl is out again. It is on the gift shop.")
    } avatar: {
      Avatar("Noor Lindqvist")
    }
  }
}
// snippet.end

// snippet.sides
struct OtterTalk: View {
  var body: some View {
    VStack {
      Message("Ida Berg", time: "15:21") {
        Text("Have the otters had their fish?")
      } avatar: {
        Avatar("Ida Berg")
      }
      Message(time: "15:22", side: .trailing) {
        Text("Twice. They are very convincing.")
      }
    }
  }
}
// snippet.end

// snippet.continued
struct GooseAlarm: View {
  var body: some View {
    VStack {
      Message("Sami Okoye", time: "16:40") {
        Text("A goose has the gate key.")
      } avatar: {
        Avatar("Sami Okoye")
      }
      Message("Sami Okoye") { Text("I am negotiating.") }
        .continued()
        .status("Edited")
    }
  }
}
// snippet.end

// snippet.pending
struct NightNote: View {
  var body: some View {
    Message(side: .trailing) { Text("Lock the wombat in.") }
      .pending()
  }
}
// snippet.end

// snippet.reactions
struct HatchNews: View {
  let reactions: Binding<[MessageReaction]>

  var body: some View {
    Message("Noor Lindqvist", time: "08:12") {
      Text("Three newts hatched overnight.")
    } avatar: {
      Avatar("Noor Lindqvist")
    }
    .reactions(reactions)
  }
}
// snippet.end

// snippet.actions
struct FeedingSwap: View {
  var reply: () -> Void = {}
  var remove: () -> Void = {}

  var body: some View {
    Message("Ida Berg", time: "11:30") {
      Text("Who can feed the sloth at noon?")
    } avatar: {
      Avatar("Ida Berg")
    }
    .actions {
      Button("Reply") { reply() }.keyboardShortcut("r")
      Button("Delete", role: .destructive) { remove() }
    }
    .copyable()
  }
}
// snippet.end

// snippet.bubble
struct BubbleRound: View {
  var body: some View {
    OtterTalk().messageStyle(.bubble)
  }
}
// snippet.end

// snippet.flat
struct FlatRound: View {
  var body: some View {
    OtterTalk().messageStyle(.flat)
  }
}
// snippet.end

// snippet.thread
struct KeeperLine: Identifiable {
  let id: Int
  let text: String
}

struct KeeperThread: View {
  let draft: Binding<String>
  let lines = [
    KeeperLine(id: 1, text: "Gates open."),
    KeeperLine(id: 2, text: "The sloth is awake. Briefly."),
    KeeperLine(id: 3, text: "Who moved the penguin sign?"),
    KeeperLine(id: 4, text: "Not me."),
    KeeperLine(id: 5, text: "Lunch for the tortoise is done."),
    KeeperLine(id: 6, text: "He is still eating it."),
  ]

  var body: some View {
    VStack {
      ScrollView {
        ForEach(lines) { line in
          Message("Sami Okoye") {
            Text(line.text)
          } avatar: {
            Avatar("Sami Okoye")
          }
          .copyable()
        }
      }
      .noun("message")
      .followsEnd()
      .focusGroup()
      Input(text: draft)
        .prefersDefaultFocus()
    }
  }
}
// snippet.end

// snippet.window
struct LongThread: View {
  let lines: [KeeperLine]
  /// How many of the newest lines are shown.
  let shown: Binding<Int>

  var body: some View {
    VStack {
      if shown.wrappedValue < lines.count {
        Button("Load older") { shown.wrappedValue += 100 }
      }
      ScrollView {
        ForEach(lines.suffix(shown.wrappedValue)) { line in
          Message("Sami Okoye") {
            Text(line.text)
          }
          .copyable()
        }
      }
      .noun("message")
      .followsEnd()
      .focusGroup()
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

final class Hatchery: Application {
  private var reactions = [
    MessageReaction("Congratulations", count: 4, isOn: true),
    MessageReaction("Names?", count: 2),
  ]

  var body: some View {
    HatchNews(
      reactions: Binding(get: { self.reactions }, set: { self.reactions = $0 }))
  }

  func apply(_ event: InputEvent) {}
}

final class Answering: Application {
  private var draft = ""

  var body: some View {
    KeeperThread(draft: Binding(get: { self.draft }, set: { self.draft = $0 }))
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

picture("message-one", 45, 4) { OwlReport() }
picture("message-sides", 45, 6) { OtterTalk() }
picture("message-continued", 45, 6) { GooseAlarm() }
picture("message-pending", 45, 3) { NightNote() }
pages.register(
  "message-reactions", viewports: [.custom(TerminalSize(columns: 45, rows: 5))]
) {
  Hatchery()
}
picture("message-actions", 45, 4) { FeedingSwap() }
picture("message-bubble", 45, 6) { BubbleRound() }
picture("message-flat", 45, 7) { FlatRound() }
pages.register(
  "message-thread", after: ["key Shift+Tab", "key ArrowUp"],
  viewports: [.custom(TerminalSize(columns: 40, rows: 10))]
) { Answering() }
card("message-card", 34) { OtterTalk() }

await HarnessCLI.main(registry: pages)
