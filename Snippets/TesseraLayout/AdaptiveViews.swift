// The views pictured on the Divider and ViewThatFits pages: more of the keeper's reminders
// that BoxViews.swift starts.

import Tessera
import TesseraHarness

// snippet.rule
struct Handover: View {
  var body: some View {
    VStack {
      Text("Day shift: the hare is asleep.")
      Divider()
      Text("Night shift: the hare is not.")
    }
  }
}
// snippet.end

// snippet.upright
struct Shifts: View {
  var body: some View {
    HStack(spacing: 1) {
      VStack {
        Text("Day").bold()
        Text("honeybee")
        Text("hare")
      }
      Divider()
      VStack {
        Text("Night").bold()
        Text("owl")
        Text("octopus")
      }
    }
  }
}
// snippet.end

// snippet.wording
struct NextFeeding: View {
  var body: some View {
    ViewThatFits(in: .horizontal) {
      Text("Feed the octopus at 9:00")
      Text("Octopus at 9:00")
      Text("9:00")
    }
  }
}

struct ThreeWidths: View {
  var body: some View {
    VStack {
      Box { NextFeeding() }.frame(width: 28)
      Box { NextFeeding() }.frame(width: 20)
      Box { NextFeeding() }.frame(width: 10)
    }
  }
}
// snippet.end

// snippet.arrangement
struct Vitals: View {
  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 2) { facts }
      VStack { facts }
    }
  }

  @ViewBuilder var facts: some View {
    Text("Mood: curious")
    Text("Arms: 8")
    Text("Jars opened: 41")
  }
}

struct WideAndNarrow: View {
  var body: some View {
    VStack {
      Box(title: "Octopus") { Vitals() }.frame(width: 43)
      Box(title: "Octopus") { Vitals() }.frame(width: 22)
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

picture("divider-rule", 30, 3) { Handover() }
picture("divider-upright", 18, 3) { Shifts() }
picture("fits-wording", 28, 9) { ThreeWidths() }
picture("fits-arrangement", 43, 8) { WideAndNarrow() }
card("divider-card", 18, 3) { Shifts() }
card("fits-card") { ThreeWidths() }
await HarnessCLI.main(registry: pages)
