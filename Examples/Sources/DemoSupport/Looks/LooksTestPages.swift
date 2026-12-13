import Tessera
@_spi(Looks) import TesseraWidgets

/// The pages the `looks/test-…` fixtures and the program's tests turn in place of the open
/// looks.
///
/// Each draws its two sides itself from core views alone, with no look behind them, so the
/// program's scenarios, goldens and tests stay as they are when a look is added or settled.
@MainActor
enum LooksTestPages {
  /// A page taller than a 40x12 screen, then a page that starts without colour: the pages
  /// the scenarios turn.
  static var pair: [LooksPage] {
    [tall, modes]
  }

  /// Two sides of four rows each, one lined up in a column and one not.
  static var tall: LooksPage {
    let rows = [
      ("name", "tessera"), ("kind", "library"), ("width", "40 columns"),
      ("region", "eu-west-1"),
    ]
    return LooksPage(
      id: "tallSample", kind: "test", title: "A tall sample",
      sentence: "A stand-in with values in one column, or each one after its own name."
    ) {
      ForEach(rows, id: \.0) { name, value in
        Text(name.padding(toLength: 9, withPad: " ", startingAt: 0) + value)
      }
    } alternative: {
      ForEach(rows, id: \.0) { name, value in
        Text("\(name) \(value)")
      }
    }
  }

  /// Two ringed values, one with a mark before it, that start without colour; the ring's
  /// role and glyphs show which mode they are drawn in.
  static var modes: LooksPage {
    LooksPage(
      id: "modesSample", kind: "test", title: "A ring in every mode",
      sentence: "A stand-in whose value has no mark, or a mark before it.",
      drawing: .noColor
    ) {
      Text("0.42%").border()
    } alternative: {
      Text("! 0.42%").border()
    }
  }

  /// Twenty-four pages, too many for a 40x30 screen, with titles of every length up to the
  /// longest the list of picks takes.
  static var list: [LooksPage] {
    let titles =
      ["Short", "A title thirty characters long", "A middling title"]
      + (4...24).map { "Stand-in \($0)" }
    return titles.enumerated().map { number, title in
      LooksPage(
        id: "listSample\(number + 1)", kind: "test", title: title,
        sentence: "A stand-in for the list of picks."
      ) {
        Text("A sample")
      } alternative: {
        Text("B sample")
      }
    }
  }
}
