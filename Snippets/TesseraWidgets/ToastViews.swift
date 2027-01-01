// The views pictured on the Toasts page: the keeper of the night house is told what got done.

import Tessera
import TesseraHarness

// snippet.undo
final class FeedingRound: Application {
  private let toasts = Toasts()
  private var waiting = ["Otters", "Owl", "Newt"]

  var body: some View {
    VStack(alignment: .leading) {
      Button("Feed the \(waiting.first ?? "keeper")") { self.feed() }
        .keyboardShortcut("f")
      ForEach(waiting, id: \.self) { Text($0) }
      Spacer()
    }
    .toasts(toasts)
  }

  func apply(_ event: InputEvent) {}

  private func feed() {
    guard let fed = waiting.first else {
      return
    }
    let before = waiting
    waiting.removeFirst()
    toasts.show("Fed the \(fed)") {
      Button("Undo") { self.waiting = before }.keyboardShortcut("u")
    }
  }
}
// snippet.end

// snippet.tones
final class EveningReport: Application {
  private let toasts = Toasts()

  var body: some View {
    VStack(alignment: .leading) {
      Button("Report") { self.report() }.keyboardShortcut("r")
      Spacer()
    }
    .toasts(toasts)
  }

  func apply(_ event: InputEvent) {}

  private func report() {
    toasts.show("Everyone is fed")
    toasts.show("The newt is still out", tone: .warning)
    toasts.show("The gate is open", detail: "since 04:12", tone: .error)
  }
}
// snippet.end

// snippet.replace
final class NightLog: Application {
  private let toasts = Toasts()

  var body: some View {
    VStack(alignment: .leading) {
      Button("Send the log") {
        self.toasts.show("Sending the log…", tone: .info, id: "log", duration: nil)
      }
      .keyboardShortcut("s")
      Button("The log arrived") { self.toasts.show("Log sent", id: "log") }
        .keyboardShortcut("a")
      Spacer()
    }
    .toasts(toasts)
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

actor Pantry {
  func countedHerring() -> Int { 12 }
}

// snippet.sender
final class Stocktake: Application {
  private let toasts = Toasts()
  private let pantry = Pantry()

  var body: some View {
    VStack(alignment: .leading) {
      Button("Count the herring") { self.count() }.keyboardShortcut("c")
      Spacer()
    }
    .toasts(toasts)
  }

  func apply(_ event: InputEvent) {}

  private func count() {
    let sender = toasts.sender
    Task.detached { [pantry] in
      sender.show("\(await pantry.countedHerring()) herring left")
    }
  }
}
// snippet.end

// snippet.dismiss
final class Gatehouse: Application {
  private let toasts = Toasts()
  private var isInside = true
  private var log = ["The owl is inside."]

  var body: some View {
    VStack(alignment: .leading) {
      Button("Let the owl out") { self.release() }.keyboardShortcut("o")
      ForEach(log, id: \.self) { Text($0) }
      Spacer()
    }
    .toasts(toasts)
  }

  func apply(_ event: InputEvent) {}

  private func release() {
    isInside = false
    let undo = { Button("Undo") { self.isInside = true }.keyboardShortcut("u") }
    toasts.show("The owl is out", action: undo) { reason in
      // Only a release that was not taken back goes in the log.
      if reason != .action {
        self.log.append("The owl flew out.")
      }
    }
  }
}
// snippet.end

var pages = ApplicationRegistry()

@MainActor
func use<App: Application>(
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String],
  _ app: @escaping @MainActor () -> App
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)], make: app)
}

use("toasts-undo", 44, 12, after: ["key f"]) { FeedingRound() }
use("toasts-tones", 44, 14, after: ["key r"]) { EveningReport() }
use("toasts-sending", 34, 8, after: ["key s"]) { NightLog() }
use("toasts-arrived", 34, 8, after: ["key s", "key a"]) { NightLog() }
use("toasts-card", 40, 11, after: ["key f"]) { FeedingRound() }
await HarnessCLI.main(registry: pages)
