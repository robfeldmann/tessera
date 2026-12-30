import Foundation
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Where the text of a page stands in the source it was read from.
@Suite
struct `Markdown origins` {
  /// What the source holds where `run` says it stands.
  private func text(_ run: MarkdownRun, in source: String) -> String? {
    run.origin.flatMap { origin in
      let range = origin.source(of: 0..<run.text.utf8.count)
      return String(bytes: Array(source.utf8)[range], encoding: .utf8)
    }
  }

  @Test
  func `each row of wrapped prose stands where its words are`() throws {
    let source = "One **bold** 港 word\nand *more* words to wrap, [a link](to) and on.\n"
    let pieces = [MarkdownPiece](MarkdownDocument(source))
    guard case .prose(let lines) = try #require(pieces.first) else {
      Issue.record("not prose")
      return
    }

    let runs = MarkdownWrap(lines, width: 12, charset: .unicode).rows.flatMap(\.runs)

    #expect(runs.contains { $0.text.contains("港") })
    for run in runs where run.origin != nil {
      #expect(text(run, in: source) == run.text)
    }
    #expect(runs.filter { $0.origin == nil }.map(\.text).joined().contains("(to)"))
  }

  @Test
  func `each line of a wrapped cell stands where its words are`() throws {
    let source = """
      | Harbour | Note |
      | --- | --- |
      | Gull Quay | The 港 lamp stands far out |
      """
    let pieces = [MarkdownPiece](MarkdownDocument(source))
    guard case .table(let grid, _, _) = try #require(pieces.first) else {
      Issue.record("not a table")
      return
    }
    let wrap = MarkdownTableWrap(grid, widths: [9, 8], total: 24)

    let second = wrap.lines.flatMap { wrap.cells(of: $0) }.filter { $0.column >= 12 }

    #expect(second.count == 5)
    for run in second.flatMap(\.runs) {
      #expect(text(run, in: source) == run.text)
    }
  }
}
