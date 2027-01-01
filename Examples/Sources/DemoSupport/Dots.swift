import Tessera

/// A picture made of dots, two in each cell, one over the other.
///
/// Without color what is behind stays blank, and the things in front of it are shades of
/// gray. Letters take the color behind them as their background.
struct Dots {
  struct Dot: Equatable {
    var color = RGB()
    /// Whether it is a wall, a sky or water, which only a terminal with color shows.
    var isBack = true
  }

  private struct Letter {
    let text: Character
    var style: Style
  }

  let columns: Int
  let rows: Int
  private var dots: [Dot]
  /// The letters in front of the dots, by the number of their cell.
  private var letters: [Int: Letter] = [:]

  /// The dots of `size` in cells.
  init(size: TerminalSize) {
    columns = max(size.columns, 0)
    rows = max(size.rows, 0) * 2
    dots = Array(repeating: Dot(), count: columns * rows)
  }

  private static func span(_ top: Dot, _ bottom: Dot, _ count: Int) -> TextSpan {
    var (mark, ascii) = (" ", " ")
    var (ink, paper) = (top.color, bottom.color)
    if top == bottom, !top.isBack {
      // In true color the mark is as good as the color behind it.
      let shades = [("░", ":"), ("▒", "+"), ("▓", "%"), ("█", "#")]
      (mark, ascii) = shades[min(Int(top.color.brightness / 64), 3)]
      ink *= 1.02
    } else if top != bottom, !(top.isBack && bottom.isBack) {
      if bottom.isBack || !top.isBack && top.color.brightness >= bottom.color.brightness {
        (mark, ascii) = ("▀", "\"")
      } else {
        (mark, ascii) = ("▄", "_")
        (ink, paper) = (paper, ink)
      }
    } else {
      paper = top.color
    }
    var span = TextSpan(
      String(repeating: mark, count: count), ascii: String(repeating: ascii, count: count)
    )
    span.style = Style(foreground: ink.color, background: paper.color)
    return span
  }

  /// Writes `text` over a row of cells, as far as there are any.
  mutating func write(
    _ text: String, at place: TerminalPosition, _ ink: RGB, isBold: Bool
  ) {
    guard (0..<rows / 2).contains(place.row) else {
      return
    }
    for (column, letter) in zip(place.column..., text)
    where (0..<columns).contains(column) {
      letters[place.row * columns + column] = Letter(
        text: letter,
        style: Style(foreground: ink.color, attributes: isBold ? [.bold] : []))
    }
  }

  /// One row of cells. Cells alike are one span.
  func spans(_ row: Int) -> [TextSpan] {
    var spans: [TextSpan] = []
    var last: (Dot, Dot)?
    var count = 0
    var (words, style) = ("", Style())
    func close() {
      if !words.isEmpty {
        var span = TextSpan(words)
        span.style = style
        spans.append(span)
      } else if let last {
        spans.append(Self.span(last.0, last.1, count))
      }
      (last, count, words) = (nil, 0, "")
    }
    for column in 0..<columns {
      let cell = (self[column, row * 2], self[column, row * 2 + 1])
      if var letter = letters[row * columns + column] {
        letter.style.background = cell.1.color.color
        if words.isEmpty || style != letter.style { close() }
        words.append(letter.text)
        style = letter.style
        continue
      }
      if let last, last == cell, words.isEmpty {
        count += 1
      } else {
        close()
        (last, count) = (cell, 1)
      }
    }
    close()
    return spans
  }

  subscript(column: Int, row: Int) -> Dot {
    get { dots[row * columns + column] }
    set { dots[row * columns + column] = newValue }
  }
}
