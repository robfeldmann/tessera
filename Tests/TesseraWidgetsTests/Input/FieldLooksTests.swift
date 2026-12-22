import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// What `sample` draws under `looks` at `columns` columns.
@MainActor
private func drawing<Sample: View>(
  _ looks: KindLooks, columns: Int = 40, rows: Int,
  @ViewBuilder of sample: @escaping @MainActor @Sendable () -> Sample
) async throws -> String {
  try await listScreen(
    of: { ListViewApp { sample().environment(\.kindLooks, looks).inert() } },
    columns: columns, rows: rows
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
struct `Field looks` {
  @Test
  func `a message stands after a control that keeps 16 cells, else under it`()
    async throws
  {
    func sample(columns: Int) async throws -> String {
      try await drawing(turned(\.fieldMessage), columns: columns, rows: 3) {
        Field("Port") { Well("70000") }.error("Not a port")
      }
    }
    let at40 = try await sample(columns: 40)
    assertInlineSnapshot(of: at40, as: .lines) {
      """
      Port
      │70000                    │ ✘ Not a port

      """
    }
    // 12 cells of message and a blank leave 16 at 29 columns, and 15 at 28.
    let at29 = try await sample(columns: 29)
    assertInlineSnapshot(of: at29, as: .lines) {
      """
      Port
      │70000         │ ✘ Not a port

      """
    }
    let at28 = try await sample(columns: 28)
    assertInlineSnapshot(of: at28, as: .lines) {
      """
      Port
      │70000                     │
      ✘ Not a port
      """
    }
  }

  @Test
  func `a kept hint stands under the message`() async throws {
    let kept = try await drawing(turned(\.fieldHint), rows: 4) {
      Field("Slug") { Well("My App") }.hint("a-z, 0-9 and dashes").error("Not a slug")
    }
    assertInlineSnapshot(of: kept, as: .lines) {
      """
      Slug
      │My App                                │
      ✘ Not a slug
      a-z, 0-9 and dashes
      """
    }
  }

  @Test
  func `labels at the left edge start on one column`() async throws {
    let left = try await drawing(turned(\.fieldLabelSide), rows: 2) {
      Col {
        Field("Name", variant: .grid) { Well("acme-api") }
        Field("Region", variant: .grid) { Well.select("eu-west-1") }
      }
    }
    assertInlineSnapshot(of: left, as: .lines) {
      """
      Name           acme-api
      Region         eu-west-1              ▾
      """
    }
  }

  @Test
  func `a grid well of 24 cells stays that wide, and a stacked one takes the row`()
    async throws
  {
    let narrow = try await drawing(turned(\.fieldWell), columns: 60, rows: 1) {
      Field("Region", variant: .grid) { Well.select("eu-west-1") }
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
            Region   eu-west-1            ▾
      """
    }

    func stacked(_ looks: KindLooks) async throws -> String {
      try await drawing(looks, columns: 60, rows: 2) {
        Field("Region") { Well.select("eu-west-1") }
      }
    }
    #expect(try await stacked(turned(\.fieldWell)) == (try await stacked(KindLooks())))
  }
}
