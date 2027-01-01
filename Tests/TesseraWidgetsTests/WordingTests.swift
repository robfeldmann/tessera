import InlineSnapshotTesting
@_spi(Kinds) import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Words longer than the English ones they stand in for, and two that are two cells a letter.
extension Wording {
  fileprivate static let long: Self = {
    var words = Self()
    words.card.running = "実行中です"
    words.confirm.cancel = "Doch lieber abbrechen"
    words.empty.noResults = { "Für „\($0)“ wurde leider nichts gefunden" }
    words.empty.noResultsAdvice = "Schreibweise prüfen und neu suchen."
    words.legend.cancel = "doch lieber abbrechen"
    return words
  }()
}

/// A wording with a sentence of its own in each group, as a `body` that builds one has.
private func fresh() -> Wording {
  var words = Wording()
  words.code.lines = { "\($0)-\($1)" }
  words.lines.more = { "\($0)" }
  words.searchPanel.none = { $0 ?? "" }
  return words
}

/// A drawing made of the library's own words has room for whatever a program puts in their
/// place: nothing is measured by the English ones.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct WordingTests {
  @Test
  func `a button and its key in the legend show the whole of a longer word`() async throws
  {
    let screen = try await screen(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Confirm("Löschen?", action: "Löschen") {}
          KeyLegend()
        }
        .wording(.long)
      }, columns: 60, rows: 3)

    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ← move · ⏎ press · y löschen · esc doch lieber abbrechen
      ────────────────────────────────────────────────────────────
       ⚠ Löschen?  ❯ [Löschen  y]   Doch lieber abbrechen  esc
      """
    }
  }

  @Test
  func `a status chip is as wide as its word is on the terminal`() async throws {
    let screen = try await screen(
      of: { Card("Build") { TextRows("x") }.status(.running).wording(.long) },
      columns: 40, rows: 3)

    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ╭─ Build ─────────────── ⠋ 実行中です ─╮
      │ x                                    │
      ╰──────────────────────────────────────╯
      """
    }
  }

  @Test
  func `an empty search draws the program's sentence around the query`() async throws {
    let screen = try await screen(
      of: { Empty.search(text: "deploy").wording(.long) }, columns: 50, rows: 4)

    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """

          Für „deploy“ wurde leider nichts gefunden
             Schreibweise prüfen und neu suchen.

      """
    }
  }

  @Test
  func `a key is labelled with the title of a button as the program's words write it`()
    async throws
  {
    var words = Wording()
    words.legend.buttonTitle = { "\($0)!" }
    let sheet = SearchPanelControl(items: [SearchPanelRow("Eins", id: "one")])
      .title("Zahlen")
      .actions([SearchPanelButton("Neu", id: "new").keyboardShortcut("ctrl", "n")])
    let views: [(AnyView, String)] = [
      (AnyView(Button("Speichern") {}.keyboardShortcut("s")), "Speichern!"),
      (AnyView(Confirm("Weg damit?", action: "Löschen") {}), "Löschen!"),
      (
        AnyView(Menu("Mehr", items: [MenuItem(act: "Eins")]).keyboardShortcut("m")),
        "Mehr!"
      ),
      (AnyView(sheet), "Neu!"),
    ]

    for (view, label) in views {
      let screen = try await screen(
        of: {
          VStack(alignment: .leading, spacing: 0) {
            view
            DeclaredKeysReader {
              Array(Set($0.map(\.declaration.label))).sorted()
            } content: { labels in
              ForEach(labels, id: \.self) { TextRows($0) }
            }
          }
          .wording(words)
        }, columns: 120, rows: 20)
      let rows = screen.textRows
      #expect(rows.contains { $0.contains(label) }, "\(rows.joined(separator: "\n"))")
    }
  }

  @Test
  func `a search panel counts its rows as the program's words do`() async throws {
    var words = Wording()
    words.searchPanel.count = { "\($0 / 1_000).\($0 % 1_000)" }
    let screen = try await screen(
      of: {
        SearchPanelControl(items: [SearchPanelRow("Eins", id: "one")])
          .title("Zahlen")
          .order([.group("small", label: "Klein", count: 1_234), "one"])
          .wording(words)
      }, columns: 60, rows: 16)

    #expect(screen.textRows.contains { $0.contains("Klein 1.234") })
  }

  @Test
  func `a stack trace leaves room for a longer word on its button`() async throws {
    var words = Wording()
    words.stacktrace.copy = "In die Zwischenablage"
    let trace = Stacktrace(
      StackError(type: "TypeError", message: "kaputt"),
      frames: [StackFrame(function: "main", file: "a.js", line: 1)])
    for style in [StacktraceStyle.mono, .split] {
      let screen = try await screen(
        of: { trace.stacktraceStyle(style).wording(words) }, columns: 40, rows: 8)
      let rows = screen.textRows
      #expect(rows.contains { $0.contains("TypeError") && $0.contains("kaputt") })
      #expect(rows.contains { $0.contains("[In die Zwischenablage  c]") })
    }
  }

  @Test
  func `a stack trace is measured again for a new word and copied in English`() {
    var trace = Stacktrace(frames: [StackFrame(function: nil, file: "a.js", line: 1)])
    var state = StacktraceState()
    state.reconcile(with: trace)
    let (width, list, text) = (state.longestCall, state.list, state.copyText)

    var environment = EnvironmentValues()
    environment.wording = fresh()
    trace.takeStyle(from: environment)
    state.reconcile(with: trace)
    #expect(state.list == list)

    environment.wording.stacktrace.anonymous = "<ohne Namen, unbekannt>"
    environment.wording.stacktrace.error = "Fehler"
    trace.takeStyle(from: environment)
    state.reconcile(with: trace)
    #expect(
      state.longestCall
        == width + "<ohne Namen, unbekannt>".count - "<anonymous>".count)
    #expect(state.title == "Fehler")
    #expect(state.copyText == text)
    #expect(text == "Error\n    at <anonymous> (a.js:1)")
  }

  @Test
  func `a tile cuts a word for its file that is wider than its frame`() async throws {
    var words = Wording()
    words.attachment.file = "Unbekannte Datei"
    let screen = try await screen(
      of: {
        Attachment("notes").attachmentStyle(.tile).wording(words)
      }, columns: 20, rows: 6)

    #expect(screen.textRows.contains { $0.contains("Unbekannte Da…") })
  }

  @Test
  func `a tile cuts the title of its button between the caps`() async throws {
    var words = Wording()
    words.attachment.retry = "Erneut versuchen"
    let screen = try await screen(
      of: {
        Attachment("notes.txt").state(.failed("Kein Netz")).onAction { _ in }
          .attachmentStyle(.tile).wording(words)
      }, columns: 20, rows: 8, profile: TerminalProfile(glyphs: .ascii))

    #expect(screen.textRows.contains { $0.contains("[Erneut versuc~]") })
  }

  @Test
  func `a diff marks where its longer sentence for no changes is cut`() async throws {
    var words = Wording()
    words.diff.noChanges = "Zwischen den Fassungen gibt es keine Änderungen"
    let screen = try await screen(
      of: { Diff("").wording(words) }, columns: 40, rows: 2)

    #expect(screen.textRows.contains("Zwischen den Fassungen gibt es keine Än…"))
  }

  @Test
  func `a stack trace names its error once where its button does not fit`() async throws {
    var words = Wording()
    words.stacktrace.copy = "Copier dans le presse-papiers"
    let trace = Stacktrace(
      StackError(type: "TypeError", message: "cassé"),
      frames: [StackFrame(function: "main", file: "a.js", line: 1)])
    let screen = try await screen(
      of: { trace.wording(words) }, columns: 40, rows: 8)

    let rows = screen.textRows.filter { $0.contains("TypeError") }
    #expect(rows.count == 1)
    #expect(rows.first?.contains("─ ✘ TypeError ─") == true)
  }

  @Test
  func `a person who cannot see a split view is told of its divider`() {
    var words = Wording()
    words.splitView.resizePanes = "Bereiche anpassen"
    let panes = ["a", "b"].map {
      SplitViewPane(id: $0, sizing: .init(minimum: .cells(2), ideal: 10))
    }
    let graph = ViewGraph(
      root: {
        SplitView(panes: .constant(panes)) {
          TextRows("a")
          TextRows("b")
        }
        .wording(words)
      }, size: TerminalSize(columns: 21, rows: 3))
    graph.layoutIfNeeded()

    let divider = graph.diagnostics.nodes.first {
      $0.viewDescription?.role == "separator"
    }
    #expect(divider?.viewDescription?.label == "Bereiche anpassen")
  }

  // MARK: - Work a new word asks for

  @Test
  func `code is laid out again for the sentence it holds and no other`() {
    var code = Code(Array(repeating: "let a = 1", count: 100).joined(separator: "\n"))
    var state = CodeState()
    func laid() -> Int {
      state.reconcile(with: code, tabWidth: 2, width: 40, height: nil)
      return state.linesLaid
    }
    let first = laid()
    code.wording = fresh()
    #expect(laid() == first)
    code.wording.code.moreCharacters = { "+\($0)" }
    #expect(laid() == 2 * first)
  }

  @Test
  func `a search panel measures its rows again for the words in them and no other`() {
    var sent = SearchPanelViewState.Sent()
    sent.items = [SearchPanelRow("Eins", id: "one")]
    sent.order = [.group("small", label: "Klein", count: 1_234), "one"]
    var state = SearchPanelViewState()
    var words = fresh()
    _ = state.adopt(sent, hasItems: true, wording: Wording())
    let first = state.catalog
    _ = state.adopt(sent, hasItems: true, wording: words)
    #expect(state.catalog === first)
    words.searchPanel.count = { "\($0) Zeilen" }
    _ = state.adopt(sent, hasItems: true, wording: words)
    #expect(
      state.catalog.groupWidth == first.groupWidth + "1234 Zeilen".count - "1,234".count)
  }
}
