import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// What `sample` draws under `looks`, styles and all, at 40 columns.
@MainActor
private func drawing<Sample: View>(
  _ looks: KindLooks, rows: Int,
  @ViewBuilder of sample: @escaping @MainActor @Sendable () -> Sample
) async throws -> String {
  try await listScreen(
    of: { ListViewApp { sample().environment(\.kindLooks, looks).inert() } },
    columns: 40, rows: rows
  ).textRows.joined(separator: "\n")
}

/// The looks as drawn but for `property`, turned to its alternative.
private func turned<Look: KindLook>(
  _ property: WritableKeyPath<KindLooks, Look>
) -> KindLooks {
  var looks = KindLooks()
  looks[keyPath: property] = .alternative
  return looks
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Switch looks` {
  @Test
  func `a track stands where the box does, and a segment with words keeps its sides`()
    async throws
  {
    let marks = try await drawing(turned(\.switchMark), rows: 2) {
      Col {
        Switch("Wrap text", isOn: true)
        Switch("Clock on lines", isOn: false)
      }
    }
    assertInlineSnapshot(of: marks, as: .lines) {
      """
      Wrap text                           ━━━●
      Clock on lines                      ○───
      """
    }

    func sides(_ looks: KindLooks) async throws -> String {
      try await drawing(looks, rows: 1) {
        Switch("Theme", isOn: true).variant(.segment).labels(off: "Light", on: "Dark")
      }
    }
    #expect(try await sides(turned(\.switchMark)) == (try await sides(KindLooks())))
  }

  @Test
  func `a word stands where the box does, and a segment with words keeps its sides`()
    async throws
  {
    let words = try await drawing(turned(\.switchWord), rows: 2) {
      Col {
        Switch("Wrap text", isOn: true)
        Switch("Clock on lines", isOn: false)
      }
    }
    assertInlineSnapshot(of: words, as: .lines) {
      """
      Wrap text                             on
      Clock on lines                       off
      """
    }

    func sides(_ looks: KindLooks) async throws -> String {
      try await drawing(looks, rows: 1) {
        Switch("Theme", isOn: true).variant(.segment).labels(off: "Light", on: "Dark")
      }
    }
    #expect(try await sides(turned(\.switchWord)) == (try await sides(KindLooks())))
  }

  @Test
  func `a mark before its label leads the row, and a compact switch already leads`()
    async throws
  {
    let leading = try await drawing(turned(\.switchSide), rows: 2) {
      Switch("Wrap text", isOn: true).hint("Fold lines to fit the pane")
    }
    assertInlineSnapshot(of: leading, as: .lines) {
      """
      ☑ Wrap text
        Fold lines to fit the pane
      """
    }

    func compact(_ looks: KindLooks) async throws -> String {
      try await drawing(looks, rows: 1) {
        Switch("Auto-scroll", isOn: true).variant(.compact)
      }
    }
    #expect(try await compact(turned(\.switchSide)) == (try await compact(KindLooks())))
  }

  @Test
  func `a reason draws under a disabled switch, and an enabled one keeps its hint`()
    async throws
  {
    let reason = try await drawing(turned(\.switchReason), rows: 2) {
      Switch("Sync preferences", isOn: true)
        .hint("Across your devices")
        .disabled(reason: "Managed by your team")
    }
    assertInlineSnapshot(of: reason, as: .lines) {
      """
      Sync preferences                       ☑
      Managed by your team
      """
    }

    func enabled(_ looks: KindLooks) async throws -> String {
      try await drawing(looks, rows: 2) {
        Switch("Wrap text", isOn: true).hint("Fold lines to fit the pane")
      }
    }
    #expect(
      try await enabled(turned(\.switchReason)) == (try await enabled(KindLooks())))
  }
}
