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
          Confirm("Löschen?", action: "Löschen")
          KeyLegend()
        }
        .wording(.long)
      }, columns: 60, rows: 3)

    assertInlineSnapshot(of: screen.textRows.joined(separator: "\n"), as: .lines) {
      """
      ────────────────────────────────────────────────────────────
       ⚠ Löschen?  ❯ [Löschen  y]   Doch lieber abbrechen  esc
      ← move · ⏎ press · y löschen · esc doch lieber abbrechen
      """
    }
  }

  @Test
  func `a status chip is as wide as its word is on the terminal`() async throws {
    let screen = try await screen(
      of: { Card("Build") { TesseraCore.Text("x") }.status(.running).wording(.long) },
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
}
