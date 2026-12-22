import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The characters an open menu of `items` draws under `looks`, at 40 columns.
@MainActor
private func drawing(
  _ looks: KindLooks, variant: MenuVariant = .default, rows: Int, items: [MenuItem]
) async throws -> String {
  try await listScreen(
    of: {
      ListViewApp {
        Menu("Run", items: items).variant(variant).open().environment(\.kindLooks, looks)
      }
    },
    columns: 40, rows: rows
  ).textRows.joined(separator: "\n")
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Menu looks` {
  @Test
  func `marks apart give the check and the icon a column each`() async throws {
    var looks = KindLooks()
    looks.menuMarks = .apart
    let menu = try await drawing(
      looks, rows: 5,
      items: [
        MenuItem("follow", label: "Tail output", icon: .history).checked(),
        MenuItem("open", label: "Open logs", icon: .list),
      ])
    assertInlineSnapshot(of: menu, as: .lines) {
      """
      ▐Run▌
      ╭──────────────────╮
      │▌ ✔ ↺ Tail output │
      │    ≡ Open logs   │
      ╰──────────────────╯
      """
    }
  }

  @Test
  func `a detail under its label makes a dense row two lines`() async throws {
    var looks = KindLooks()
    looks.menuDenseDetail = .underLabel
    let items = [MenuItem("run-now", label: "Run now").detail("On this laptop")]
    let dense = try await drawing(looks, variant: .dense, rows: 5, items: items)
    #expect(dense == (try await drawing(KindLooks(), rows: 5, items: items)))
    assertInlineSnapshot(of: dense, as: .lines) {
      """
      ▐Run▌
      ╭──────────────────╮
      │▌ Run now         │
      │▌ On this laptop  │
      ╰──────────────────╯
      """
    }
  }
}
