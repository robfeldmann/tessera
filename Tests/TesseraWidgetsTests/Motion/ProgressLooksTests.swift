import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let spinner: KindLooks = {
  var looks = KindLooks()
  looks.progressIndeterminate = .spinner
  return looks
}()

@MainActor
@Suite
struct `Progress kind with a spinner for an unknown fraction` {
  @Test
  func `draws the first frame before the label at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner),
        columns: columns, rows: 1)
      #expect(picture.text == "⠋ Preparing…", "\(columns) columns")
    }
  }

  @Test
  func `draws the spinner in accent and the label in secondary, and a line in ASCII`()
    async throws
  {
    let picture = try await drawnPicture(
      ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner),
      columns: 40, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ⠋ Preparing…
      ── style ──
      A.BBBBBBBBBB
      ── legend ──
      .  default
      A  fg=accent
      B  fg=secondary

      """
    }
    let plain = try await drawnPicture(
      ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner),
      columns: 40, rows: 1, profile: .noColor)
    assertInlineSnapshot(of: plain.styles, as: .lines) {
      """
      ── chars ──
      ⠋ Preparing…
      ── style ──
      A.BBBBBBBBBB
      ── legend ──
      .  default
      A  bold
      B  dim

      """
    }
    let ascii = try await drawnPicture(
      ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner),
      columns: 40, rows: 1, profile: .ascii)
    #expect(ascii.text == "| Preparing…")
  }

  @Test
  func `starts a wrapped label two cells in and draws the spinner alone with no label`()
    async throws
  {
    let wrapped = try await drawnPicture(
      ProgressView(nil, label: "Preparing the backup archive").environment(
        \.kindLooks, spinner),
      columns: 16, rows: 3)
    assertInlineSnapshot(of: wrapped.text, as: .lines) {
      """
      ⠋ Preparing the
        backup archive

      """
    }
    let bare = try await drawnPicture(
      ProgressView().environment(\.kindLooks, spinner), columns: 40, rows: 1)
    #expect(bare.text == "⠋")
  }

  @Test
  func `keeps the bar for a known fraction`() async throws {
    let looks = try await drawnPicture(
      ProgressView(0.5, label: "half").environment(\.kindLooks, spinner), columns: 20,
      rows: 1)
    let drawn = try await drawnPicture(
      ProgressView(0.5, label: "half"), columns: 20, rows: 1)
    #expect(looks.rows == drawn.rows)
    #expect(looks.styles == drawn.styles)
  }

  @Test
  func `draws the sliding bar in the default looks`() async throws {
    let picture = try await drawnPicture(
      ProgressView(nil, label: "wait").environment(\.kindLooks, KindLooks()), columns: 20,
      rows: 1)
    #expect(picture.text == "█████░░░░░░░░░░ wait")
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner) },
        columns: columns, rows: 1)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}

extension String {
  fileprivate func trimmingSuffix() -> String {
    var text = self
    while text.last == " " {
      text.removeLast()
    }
    return text
  }
}
