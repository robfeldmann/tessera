import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The size a ``MeasuringProbe``'s child last measured.
final class Measurement {
  var size = TerminalSize(columns: 0, rows: 0)
}

/// Measures its one child under `proposal`.
struct MeasuringProbe: Layout {
  let proposal: ProposedSize
  let measurement: Measurement

  func sizeThatFits(_ offered: ProposedSize, subviews: Subviews) -> TerminalSize {
    measurement.size = subviews[0].sizeThatFits(proposal)
    return measurement.size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {}
}

/// What `view` measures under `proposal`.
@MainActor
func measuredSize<Content: View>(_ view: Content, _ proposal: ProposedSize)
  -> TerminalSize
{
  let measurement = Measurement()
  let probe = MeasuringProbe(proposal: proposal, measurement: measurement)
  let graph = ViewGraph(
    root: { probe { view } }, size: TerminalSize(columns: 80, rows: 24))
  graph.layoutIfNeeded()
  return measurement.size
}

/// The rows `view` draws at `columns` by `rows`, trailing spaces trimmed.
@MainActor
func drawnRows<Content: View>(_ view: Content, columns: Int, rows: Int) -> [String] {
  let size = TerminalSize(columns: columns, rows: rows)
  let graph = ViewGraph(root: { view }, size: size)
  graph.layoutIfNeeded()
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<rows).map { row in
    let line = (0..<columns)
      .map { column -> String in
        switch buffer[row, column].content {
        case .grapheme(let grapheme): grapheme
        case .continuation: ""
        default: " "
        }
      }
      .joined()
    return String(line.reversed().drop { $0 == " " }.reversed())
  }
}
