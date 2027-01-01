import TesseraCore
import Testing

@testable import TesseraWidgets

@MainActor
@Suite
struct `Avatar groups` {
  @Test
  func `a group sends everything its avatars were given`() throws {
    let view = Avatars([
      Avatar(seed: "ci", icon: .branch, blob: "0a1b").status(.success)
    ])
    let described = try describedRoot(view)
    guard case .list(let items)? = described.viewDescription?.props["items"] else {
      Issue.record("The group sends no items.")
      return
    }

    #expect(
      items == [
        .record([
          "blob": .string("0a1b"), "icon": IconName.branch.descriptionValue,
          "seed": .string("ci"), "status": Tone.success.descriptionValue,
        ])
      ])
    #expect(
      drawnText(view, columns: 10, rows: 1)
        == drawnText(Avatar(icon: .branch), columns: 10, rows: 1))
  }
}
