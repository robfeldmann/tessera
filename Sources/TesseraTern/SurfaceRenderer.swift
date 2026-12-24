import TernWire
import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalRendering

/// One frame of a described surface: the graph laid out and drawn at the surface's width,
/// and walked to the surface's regions with each cells node's rows.
///
/// The graph is sized to the surface's width in columns and to as many rows as its content
/// measures at that width, so Tessera's own layout pass places every node, and every cells
/// node is sent as the lines its frame holds, at its frame's width.
package struct SurfaceRenderer {
  /// The surface's width in columns.
  package var columns: Int

  /// The lowering the walk sends each described view with.
  package var lowering: Lowering

  package init(columns: Int, lowering: Lowering = Lowering()) {
    self.columns = columns
    self.lowering = lowering
  }

  /// The rows of `buffer` within `region`, each as ANSI text: its graphemes, with SGR
  /// sequences where the style changes and a reset at the end of a styled line, and no
  /// trailing unstyled blanks.
  package static func lines(of buffer: Buffer, in region: Rect) -> [String] {
    guard !region.isEmpty else {
      return []
    }
    return region.rowRange.map { row in
      var bytes: [UInt8] = []
      var style = Style()
      var end = region.maxColumn
      while end > region.origin.column, buffer[row, end - 1] == .blank {
        end -= 1
      }
      for column in region.origin.column..<end {
        let cell = buffer[row, column]
        let text: String
        switch cell.content {
        case .blank: text = " "
        case .continuation: continue
        case .grapheme(let grapheme): text = grapheme
        case .raw: text = String(repeating: " ", count: max(cell.width, 1))
        }
        // A terminal shows nothing of `fillEnd`, so it styles no line.
        var shown = cell.style
        shown.fillEnd = nil
        if shown != style {
          sgrDelta(from: style, to: shown, colorCapability: .truecolor, into: &bytes)
          style = shown
        }
        bytes.append(contentsOf: text.utf8)
      }
      if style != Style() {
        ControlSequence.resetAttributes.encode(into: &bytes)
      }
      // The bytes are UTF-8 graphemes and ASCII control sequences, so decoding never repairs.
      // swiftlint:disable:next optional_data_string_conversion
      return String(decoding: bytes, as: UTF8.self)
    }
  }

  /// Lays out and draws `graph` at the surface's width and walks it to the surface.
  @MainActor
  package func frame(of graph: ViewGraph) -> SurfaceView {
    let width = max(columns, 1)
    let rows = graph.measuredRootSize(proposing: ProposedSize(width: width, height: nil))
      .rows
    let size = TerminalSize(columns: width, rows: max(rows, 1))
    graph.resize(to: size)
    var buffer = Buffer(size: size)
    var cursor: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { buffer in
      withUnsafeMutablePointer(to: &cursor) { cursor in
        graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
      }
    }
    var regions: [NodeIdentity: Rect] = [:]
    for node in graph.diagnostics.nodes {
      regions[node.identity] = node.clip
    }
    let walk = SurfaceWalk(lowering: lowering) { identity in
      guard let region = regions[identity] else {
        return ["cols": .integer(0), "lines": .array([])]
      }
      return [
        "cols": .integer(max(region.size.columns, 0)),
        "lines": .array(Self.lines(of: buffer, in: region).map(JSONValue.string)),
      ]
    }
    return walk.view(of: graph.describedNodes())
  }
}
