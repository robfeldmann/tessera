// The views pictured on the pages of Text, Icon, KeyCaps, and Badge: more of the keeper's
// reminders that BoxViews.swift starts.

import Tessera
import TesseraHarness

// snippet.note
struct NightNote: View {
  var body: some View {
    Text("The octopus opened the lid again. Weigh it down with the big rock.")
  }
}
// snippet.end

// snippet.tokens
struct FeedingReport: View {
  var body: some View {
    VStack {
      Text("Owl ", TextSpan("fed", tokens: [.success]))
      Text("Otter ", TextSpan("hungry", tokens: [.warning]), " since noon")
      Text("Goat ", TextSpan("ate the list", tokens: [.strong, .error]))
      Text(TextSpan("Written by the night keeper", tokens: [.muted]))
    }
  }
}
// snippet.end

// snippet.sign
struct Doors: View {
  var body: some View {
    VStack {
      Text(TextSpan("●", ascii: "*", tokens: [.success]), " Aviary closed")
      Text(TextSpan("○", ascii: "o", tokens: [.error]), " Goat pen open")
    }
  }
}
// snippet.end

// snippet.cuts
struct LostProperty: View {
  let found = "One left boot, size nine, chewed by the goat"

  var body: some View {
    VStack {
      Text(found).truncationMode(.tail)
      Text(found).truncationMode(.head)
      Text(found).truncationMode(.middle)
    }
    .lineLimit(1)
  }
}
// snippet.end

// snippet.path
struct LastPhoto: View {
  var body: some View {
    Text(TextSpan("photos/aviary/night/2026/owl-awake.png", tokens: [.path]))
      .lineLimit(1)
      .truncationMode(.middle)
  }
}
// snippet.end

// snippet.limit
struct Diary: View {
  var body: some View {
    Text(
      "The penguins marched to the gate, saw the rain, and marched back. Nobody was told why."
    )
    .lineLimit(2)
  }
}
// snippet.end

// snippet.wrap
struct TagNumber: View {
  let tag = "Read tag OWL-7731-NORTH"

  var body: some View {
    VStack(spacing: 1) {
      Text(tag)
      Text(tag).wrap(.character)
      Text(tag).wrap(.none)
    }
  }
}
// snippet.end

// snippet.icons
struct Rounds: View {
  var body: some View {
    VStack {
      HStack(spacing: 1) {
        Icon(.check).tone(.success)
        Text("Owl counted")
      }
      HStack(spacing: 1) {
        Icon(.warning).tone(.warning)
        Text("Otter pool is low")
      }
      HStack(spacing: 1) {
        Icon(.clock).tone(.muted)
        Text("Goats at noon")
      }
    }
  }
}
// snippet.end

// snippet.label
struct Moonlight: View {
  var body: some View {
    HStack(spacing: 1) {
      Text("Aviary")
      Icon(.moon).accessibilityLabel("Lights out")
    }
  }
}
// snippet.end

// snippet.keys
struct GateHelp: View {
  var body: some View {
    HStack(spacing: 2) {
      KeyCaps("ctrl", "shift", "g")
      Text("Lock every gate")
    }
  }
}
// snippet.end

// snippet.keyspan
struct GateHint: View {
  var body: some View {
    Text("Press ", TextSpan("ctrl+g", tokens: [.key]), " before the goats notice.")
  }
}
// snippet.end

// snippet.badges
struct Residents: View {
  var body: some View {
    VStack {
      HStack(spacing: 1) {
        Text("Owl  ")
        Badge("awake").tone(.success)
      }
      HStack(spacing: 1) {
        Text("Otter")
        Badge("moulting").tone(.muted)
      }
      HStack(spacing: 1) {
        Text("Goat ")
        Badge("missing").tone(.error)
      }
    }
  }
}
// snippet.end

// snippet.tones
struct Tones: View {
  var body: some View {
    VStack(spacing: 1) {
      HStack(spacing: 1) {
        Badge("plain")
        Badge("accent").tone(.accent)
        Badge("info").tone(.info)
        Badge("success").tone(.success)
      }
      HStack(spacing: 1) {
        Badge("warning").tone(.warning)
        Badge("error").tone(.error)
        Badge("pending").tone(.pending)
      }
      HStack(spacing: 1) {
        Badge("muted").tone(.muted)
        Badge("user").tone(.user)
      }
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

picture("text-note", 30, 3) { NightNote() }
picture("text-tokens", 28, 4) { FeedingReport() }
picture("text-sign", 16, 2) { Doors() }
picture("text-cuts", 28, 3) { LostProperty() }
picture("text-path", 28, 1) { LastPhoto() }
picture("text-limit", 32, 2) { Diary() }
picture("text-wrap", 16, 7) { TagNumber() }
picture("icon-rounds", 26, 3) { Rounds() }
picture("icon-label", 10, 1) { Moonlight() }
picture("keycaps-gate", 30, 1) { GateHelp() }
picture("keycaps-narrow", 9, 2) { KeyCaps("ctrl", "shift", "g") }
picture("keycaps-text", 38, 1) { GateHint() }
picture("badge-residents", 18, 3) { Residents() }
picture("badge-tones", 40, 5) { Tones() }
picture("badge-narrow", 9, 1) { Badge("moulting").tone(.warning) }
card("text-card") { FeedingReport() }
card("icon-card") { Rounds() }
card("keycaps-card") { GateHelp() }
card("badge-card") { Residents() }
await HarnessCLI.main(registry: pages)
