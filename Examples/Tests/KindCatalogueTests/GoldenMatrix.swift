import Foundation
import _KindCatalogue

@testable import TesseraHarness

/// One cell of the golden matrix beyond the width: the terminal a state is drawn on.
///
/// The `plain` cell is the width alone, on a terminal with no colour and Unicode glyphs: the
/// monochrome tier, where a role keeps only its text attributes. It keeps the shot name
/// `<width>`. The others name their shot `<width>-<axis>`.
enum GoldenAxis: String, CaseIterable {
  /// ASCII glyphs and no colour: every glyph family draws its ASCII fallback.
  case ascii
  /// The `derived` colour tier: the style roles' own colours, true colour, dark theme.
  case derived

  /// The terminal the cell is drawn on.
  var profile: TerminalProfile {
    switch self {
    case .ascii: TerminalProfile(colors: .none, glyphs: .ascii, theme: .dark)
    case .derived: TerminalProfile(colors: .truecolor, glyphs: .unicode, theme: .dark)
    }
  }
}

/// One golden of a state: a width and, beyond the plain cell, an axis.
struct GoldenShot: Hashable {
  var width: Int
  var axis: GoldenAxis?

  /// The shot's name: the stem of its `.txt` and `.grid.txt` files.
  var name: String {
    axis.map { "\(width)-\($0.rawValue)" } ?? "\(width)"
  }

  /// The terminal the shot is drawn on.
  var profile: TerminalProfile {
    axis?.profile ?? TerminalProfile()
  }
}

/// Which goldens each state of the catalogue has.
///
/// A state of a kind whose page says its cells are anything but `fallback` (`drawn`, or a
/// `stand-in` ring that follows the charset) changes its picture with colour and glyphs: it
/// has a shot at each width in every axis. A state of a `fallback` kind is a box whose
/// picture is not the kind's own, so it has the plain widths only.
enum GoldenMatrix {
  /// The shots of a state of a kind whose page gives `cells`.
  static func shots(cells: String?, widths: [Int]) -> [GoldenShot] {
    var shots = widths.map { GoldenShot(width: $0, axis: nil) }
    if let cells, cells != "fallback" {
      for axis in GoldenAxis.allCases {
        shots += widths.map { GoldenShot(width: $0, axis: axis) }
      }
    }
    return shots
  }

  /// A line for each way a screen breaks the promise of the cell `shot` names: an ASCII
  /// cell holds only characters up to `~`, and every cell but the `derived` one has no
  /// colour, only text attributes.
  ///
  /// - Parameters:
  ///   - textRows: The text of each row of the screen.
  ///   - styles: The style of each run of styled cells, as a grid's legend spells it.
  ///   - contentCharacters: The non-ASCII characters an ASCII cell may hold, those of the
  ///     state's own content.
  static func problems(
    textRows: [String], styles: [String], contentCharacters: String = "",
    in shot: GoldenShot
  ) -> [String] {
    var problems: [String] = []
    if shot.axis == .ascii {
      for (row, text) in textRows.enumerated()
      where text.unicodeScalars.contains(where: {
        $0.value > 0x7E && !contentCharacters.unicodeScalars.contains($0)
      }) {
        problems.append(
          "row \(row) of an ascii cell holds a character above `~`: \(text)")
      }
    }
    if shot.axis != .derived {
      for style in styles where style.contains("fg=") || style.contains("bg=") {
        problems.append("a cell with no colour is styled `\(style)`")
      }
    }
    return problems
  }

  /// A line for each way `screen` breaks the promise of the cell `shot` names.
  static func problems(
    of screen: ScreenGrid, contentCharacters: String = "", in shot: GoldenShot
  ) -> [String] {
    problems(
      textRows: screen.textRows, styles: screen.styleRuns.map(\.style),
      contentCharacters: contentCharacters, in: shot)
  }

  /// The shots of `state`, by the `cells` value its kind's page gives.
  static func shots(of state: KindState, widths: [Int]) -> [GoldenShot] {
    shots(cells: KindTable.cells(of: state.kind), widths: widths)
  }

  /// The files a state's goldens are, as `<kind>/<state>/<file>`.
  static func files(of state: KindState, cells: String?, widths: [Int]) -> [String] {
    shots(cells: cells, widths: widths).flatMap { shot in
      [
        "\(state.kind)/\(state.name)/\(shot.name).txt",
        "\(state.kind)/\(state.name)/\(shot.name).grid.txt",
      ]
    }
  }

  /// The files `states` should have, given each kind's `cells` value.
  static func expectedFiles(
    of states: [KindState], cells: (String) -> String?, widths: [Int]
  ) -> Set<String> {
    var paths: Set<String> = []
    for state in states {
      paths.formUnion(files(of: state, cells: cells(state.kind), widths: widths))
    }
    return paths
  }

  /// A line for each expected golden that `present` lacks, in path order.
  static func missing(expected: Set<String>, present: Set<String>) -> [String] {
    expected.subtracting(present).sorted().map {
      "`KindGoldens/\($0)` is missing from the matrix"
    }
  }
}
