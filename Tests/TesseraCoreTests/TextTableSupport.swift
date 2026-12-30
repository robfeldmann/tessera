import TesseraTerminalBuffer
import TesseraTerminalCore

@testable import TesseraCore

/// The styles a text table names: `.` unstyled, `B` bold, `I` italic, `?` any other style.
let textTableBold = Style(attributes: [.bold])
let textTableItalic = Style(attributes: [.italic])

/// Measures and draws `text` at every width in `widths`, one block of rows per width.
///
/// Each block's first row is labelled with the proposed width and the measured size, then
/// shows the cells drawn inside the proposed width (`·` is a blank cell, a wide grapheme
/// shows once over its two cells) and each cell's style. `height` is the proposed height.
func textTable(
  _ text: TextRows,
  widths: ClosedRange<Int>,
  height: Int? = nil,
  environment: EnvironmentValues = EnvironmentValues()
) -> String {
  var rows: [String] = []
  for width in widths {
    var state: Void = ()
    let size = text.sizeThatFits(
      ProposedSize(width: width, height: height), state: &state, environment: environment)
    let canvas = TerminalSize(columns: widths.upperBound + 1, rows: max(size.rows, 1))
    let buffer = withTestFrame(size: canvas) { frame in
      frame.withRenderRegion(
        in: Rect(origin: TerminalPosition(column: 0, row: 0), size: size)
      ) { region in
        text.render(in: &region, state: &state, environment: environment)
      }
    }.buffer

    for row in 0..<size.rows {
      var characters = ""
      var styles = ""
      for column in 0..<width {
        let cell = buffer[row, column]
        switch cell.content {
        case .blank:
          characters += "·"
        case .continuation:
          break
        case .grapheme(let grapheme):
          characters += grapheme
        case .raw:
          characters += "?"
        }
        let style: Character =
          switch cell.style {
          case Style(): "."
          case textTableBold: "B"
          case textTableItalic: "I"
          default: "?"
          }
        styles.append(style)
      }
      let label =
        row == 0
        ? "\(width < 10 ? " " : "")\(width) \(size.columns)x\(size.rows)" : "      "
      rows.append("\(label)  |\(characters)|  |\(styles)|")
    }
    if size.rows == 0 {
      rows.append("\(width < 10 ? " " : "")\(width) \(size.columns)x0")
    }
  }
  return rows.joined(separator: "\n")
}
