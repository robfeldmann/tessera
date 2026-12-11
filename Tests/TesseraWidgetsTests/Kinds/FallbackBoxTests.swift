import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The text `view` draws at `columns` by `rows` in `charset`, a `·` for each blank cell.
@MainActor
private func drawn<Root: View>(
  _ view: Root,
  columns: Int,
  rows: Int,
  charset: Charset
) -> String {
  let size = TerminalSize(columns: columns, rows: rows)
  var environment = EnvironmentValues()
  environment.charset = charset
  let graph = ViewGraph(root: { view }, size: size, environment: environment)
  graph.layoutIfNeeded()
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<rows)
    .map { row in
      (0..<columns)
        .map { column -> String in
          if case .grapheme(let grapheme) = buffer[row, column].content {
            return grapheme
          }
          return "·"
        }
        .joined()
    }
    .joined(separator: "\n")
}

@Suite
@MainActor
struct FallbackBoxTests {
  @Test
  func `the unicode charset draws the dashed ring and the cut mark`() {
    let box = FallbackBox("card", title: "Deploys") {
      TesseraCore.Text("one")
      TesseraCore.Text("two")
      TesseraCore.Text("three")
    }
    assertInlineSnapshot(
      of: drawn(box, columns: 20, rows: 4, charset: .unicode), as: .lines
    ) {
      """
      ┌╌ card · Deploys ╌┐
      ╎one···············╎
      ╎…·················╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `the ascii charset draws the ring, the separator, and the cut mark in ascii`() {
    let box = FallbackBox("card", title: "Deploys") {
      TesseraCore.Text("one")
      TesseraCore.Text("two")
      TesseraCore.Text("three")
    }
    let text = drawn(box, columns: 20, rows: 4, charset: .ascii)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      +- card . Deploys -+
      :one···············:
      :~·················:
      +------------------+
      """
    }
    #expect(text.unicodeScalars.allSatisfy { $0.value < 0x7F || $0 == "·" })
  }
}
