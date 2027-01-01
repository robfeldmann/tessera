import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraWidgets
import Testing

/// A shelf of books whose keys show toasts.
@MainActor
private final class Shelf: @MainActor Application {
  let toasts = Toasts()
  var books = ["Emma", "Dune"]
  /// How the toasts that ended did, in order.
  var ended: [String] = []
  /// What the next press of `s` shows.
  var next: (Toasts) -> Void = { _ in }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(books, id: \.self) { book in Text(book) }
      Button("Delete") {
        let book = self.books[0]
        let before = self.books
        self.books.removeFirst()
        self.toasts.show("Deleted \(book)") {
          Button("Undo") { self.books = before }.keyboardShortcut("u")
        } onDismiss: {
          self.ended.append("Deleted \($0)")
        }
      }
      .keyboardShortcut("d")
      Button("Show") { self.next(self.toasts) }.keyboardShortcut("s")
      Spacer()
    }
    .toasts(toasts)
  }

  func apply(_ event: InputEvent) {}

  /// Shows a toast that says in `ended` how it ended.
  func show(
    _ text: String, tone: Tone = .success, id: Toasts.ID? = nil
  ) {
    let note: (Toasts.Reason) -> Void = { self.ended.append("\(text) \($0)") }
    toasts.show(text, tone: tone, id: id, onDismiss: note)
  }
}

/// A shelf on a screen.
@MainActor
private struct Screen {
  let shelf: Shelf
  let host: any ScenarioHost

  var rows: [String] { host.screen.textRows }

  func shows(_ text: String) -> Bool {
    rows.contains { $0.contains(text) }
  }

  func key(_ letter: Character) async throws {
    try await host.send(.key(Key(code: .character(letter))), queued: [])
  }

  /// Shows what `toasts` does, from the action of a button.
  func show(_ toasts: @escaping (Toasts) -> Void) async throws {
    shelf.next = toasts
    try await key("s")
  }

  /// Brings the screen up to date, as any event does.
  func update() async throws {
    try await key("z")
  }

  func pass(to milliseconds: Int) async throws {
    try await host.advance(to: .milliseconds(milliseconds))
  }

  /// A press and a release on the first cell of the last row that shows `text`.
  func click(on text: String) async throws {
    let rows = rows
    let row = try #require(rows.lastIndex { $0.contains(text) })
    let range = try #require(rows[row].firstRange(of: text))
    let position = TerminalPosition(
      column: rows[row].distance(from: rows[row].startIndex, to: range.lowerBound),
      row: row)
    try await host.send(
      .mouse(MouseEvent(kind: .press(.left), position: position)), queued: [])
    try await host.send(
      .mouse(MouseEvent(kind: .release(.left), position: position)), queued: [])
  }
}

@MainActor
private func onScreen(
  _ body: @escaping @MainActor (Screen) async throws -> Void
) async throws {
  let shelf = Shelf()
  var registry = ApplicationRegistry()
  registry.register("shelf", viewports: [.desktop]) { shelf }
  try await registry.withHeadlessHost(
    "shelf", at: .custom(TerminalSize(columns: 50, rows: 24))
  ) { host in
    try await body(Screen(shelf: shelf, host: host))
  }
}

private actor Index {
  func rebuild() -> Int { 12 }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Toasts, through the public API` {
  @Test(arguments: ["u", "click"])
  func `the button of a toast, by key or press, acts and ends it`(by: String)
    async throws
  {
    try await onScreen { screen in
      try await screen.key("d")
      #expect(screen.shows("Deleted Emma"))
      #expect(screen.shelf.books == ["Dune"])
      #expect(screen.shelf.toasts.current.map(\.actionLabel) == ["Undo"])
      if by == "u" {
        try await screen.key("u")
      } else {
        try await screen.click(on: "Undo")
      }
      #expect(screen.shelf.books == ["Emma", "Dune"])
      #expect(screen.shelf.ended == ["Deleted action"])
      #expect(!screen.shows("Deleted Emma"))
    }
  }

  @Test(arguments: [
    (Tone.success, 2_200), (.info, 5_200), (.error, 5_200), (.warning, 5_200),
  ])
  func `a toast stays as long as its tone gives it`(tone: Tone, milliseconds: Int)
    async throws
  {
    try await onScreen { screen in
      let shelf = screen.shelf
      try await screen.show { _ in shelf.show("Noted", tone: tone) }
      try await screen.pass(to: milliseconds - 1)
      #expect(screen.shows("Noted"))
      try await screen.pass(to: milliseconds)
      #expect(!screen.shows("Noted"))
      #expect(shelf.ended == ["Noted expired"])
    }
  }

  @Test
  func `a toast with a button stays ten seconds`() async throws {
    try await onScreen { screen in
      try await screen.key("d")
      try await screen.pass(to: 9_999)
      #expect(screen.shows("Deleted Emma"))
      try await screen.pass(to: 10_000)
      #expect(!screen.shows("Deleted Emma"))
      #expect(screen.shelf.ended == ["Deleted expired"])
    }
  }

  @Test
  func `three are on the screen and the rest wait for a place`() async throws {
    try await onScreen { screen in
      let shelf = screen.shelf
      try await screen.show { _ in
        for name in ["one", "two", "three", "four", "five"] {
          shelf.show(name, tone: .info)
        }
      }
      #expect(shelf.toasts.current.map(\.text) == ["one", "two", "three"])
      #expect(shelf.toasts.waiting.map(\.text) == ["four", "five"])
      #expect(!screen.shows("four"))
      try await screen.click(on: "two")
      #expect(shelf.ended == ["two closed"])
      #expect(shelf.toasts.current.map(\.text) == ["one", "three", "four"])
      #expect(screen.shows("four"))
    }
  }

  @Test
  func `the program closes a toast, or replaces it with one of the same identity`()
    async throws
  {
    try await onScreen { screen in
      let shelf = screen.shelf
      let note: (Toasts.Reason) -> Void = { shelf.ended.append("Uploading \($0)") }
      try await screen.show {
        $0.show("Uploading…", tone: .info, id: "upload", duration: nil, onDismiss: note)
      }
      try await screen.pass(to: 60_000)
      #expect(screen.shows("Uploading…"))
      try await screen.show { $0.show("Uploaded", id: "upload") }
      #expect(shelf.ended == ["Uploading replaced"])
      #expect(shelf.toasts.current.map(\.text) == ["Uploaded"])
      #expect(!screen.shows("Uploading…"))
      try await screen.show { $0.close("upload") }
      #expect(shelf.toasts.current.isEmpty)
      #expect(!screen.shows("Uploaded"))

      try await screen.show { _ in shelf.show("last") }
      try await screen.show { $0.closeAll() }
      #expect(shelf.ended == ["Uploading replaced", "last closed"])
    }
  }

  @Test
  func `a detached task shows toasts through the sender`() async throws {
    try await onScreen { screen in
      let index = Index()
      let sender = screen.shelf.toasts.sender
      await Task.detached {
        _ = sender.show("Indexed \(await index.rebuild()) files")
      }.value
      try await screen.update()
      #expect(screen.shows("Indexed 12 files"))
      #expect(screen.shelf.toasts.current.map(\.text) == ["Indexed 12 files"])
    }
  }
}
