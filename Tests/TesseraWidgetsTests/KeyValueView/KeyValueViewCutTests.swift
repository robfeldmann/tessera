import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private let story =
  "The quick brown fox jumps over the lazy dog and keeps running until supper"

private let pairs = (1...8).map { KeyValueItem("k\($0)", "v\($0)") }

private let log = (1...30).map { "line \($0)" }

@MainActor
@Suite
struct `KeyValueView cut by height` {
  @Test(arguments: [KeyValueViewStyle.grid, .inline], [1, 2])
  func `a pair cut by height ends in a mark on its own line`(
    style: KeyValueViewStyle, rows: Int
  ) {
    let view = KeyValueView([
      KeyValueItem("Home", story), KeyValueItem("Naps", "3"),
    ])
    .keyValueViewStyle(style)

    let lines = drawnText(view, columns: 30, rows: rows)
      .split(separator: "\n", omittingEmptySubsequences: false)

    #expect(lines.count == rows)
    #expect(lines.first?.hasSuffix("…") == true, "\(lines)")
    if rows == 2 {
      #expect(lines.last?.hasPrefix("Naps") == true, "\(lines)")
    }
  }

  @Test(arguments: [KeyValueViewStyle.grid, .inline])
  func `a list short of rows in a stack marks its cut`(style: KeyValueViewStyle) {
    let view = VStack(alignment: .leading) {
      KeyValueView([KeyValueItem("Home", story)]).keyValueViewStyle(style)
      Text("after")
    }

    let text = drawnText(view, columns: 30, rows: 2)

    #expect(text.contains("…"), "\(text)")
  }

  @Test(arguments: [KeyValueViewStyle.grid, .inline], [10, 12])
  func `a list above a scrolling view keeps every pair`(
    style: KeyValueViewStyle, rows: Int
  ) {
    let view = VStack(alignment: .leading) {
      KeyValueView(pairs).keyValueViewStyle(style)
      ScrollView {
        VStack(alignment: .leading) {
          ForEach(log, id: \.self) { Text($0) }
        }
      }
    }

    let text = drawnText(view, columns: 24, rows: rows)

    for pair in 1...8 {
      #expect(text.contains("k\(pair)"), "\(text)")
    }
  }

  @Test(arguments: [KeyValueViewStyle.grid, .inline], [10, 12])
  func `a list beside a card with a long list keeps every pair`(
    style: KeyValueViewStyle, rows: Int
  ) {
    let view = VStack(alignment: .leading) {
      KeyValueView(pairs).keyValueViewStyle(style)
      Card("Log") {
        VStack(alignment: .leading) {
          ForEach(log, id: \.self) { Text($0) }
        }
      }
    }

    let text = drawnText(view, columns: 24, rows: rows)

    for pair in 1...8 {
      #expect(text.contains("k\(pair)"), "\(text)")
    }
  }

  @Test(arguments: [8, 12])
  func `a stacked key whose value has no row ends in a mark`(columns: Int) {
    let view = KeyValueView([KeyValueItem("Home", story)])

    let text = drawnText(view, columns: columns, rows: 1)

    #expect(text == "Home…")
  }
}
