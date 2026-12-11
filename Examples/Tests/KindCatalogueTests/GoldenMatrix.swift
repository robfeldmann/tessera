import Foundation
import KindCatalogue

@testable import TesseraHarness

/// One cell of the golden matrix beyond the width: the terminal a state is drawn on.
///
/// The `plain` cell is the width alone, on a terminal with no colour; it keeps the shot name
/// `<width>`. The others name their shot `<width>-<axis>`.
enum GoldenAxis: String, CaseIterable {
  /// ASCII glyphs and no colour: every glyph family draws its ASCII fallback.
  case ascii
  /// The `derived` colour tier: the style roles' own colours, true colour, dark theme.
  case derived
  /// The `monochrome` colour tier: no colour, so a role keeps only its text attributes.
  case monochrome

  /// The terminal the cell is drawn on.
  var profile: TerminalProfile {
    switch self {
    case .ascii: TerminalProfile(colors: .none, glyphs: .ascii, theme: .dark)
    case .derived: TerminalProfile(colors: .truecolor, glyphs: .unicode, theme: .dark)
    case .monochrome: TerminalProfile(colors: .none, glyphs: .unicode, theme: .dark)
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
/// A state of a kind whose page says `cells: drawn` is drawn in its own cells, so colour and
/// glyphs change its picture: it has a shot at each width in every axis. Any other state is a
/// fallback box, whose picture depends on neither, so it has the three plain widths only.
enum GoldenMatrix {
  /// The shots of a state of a kind whose page gives `cells`.
  static func shots(cells: String?, widths: [Int]) -> [GoldenShot] {
    var shots = widths.map { GoldenShot(width: $0, axis: nil) }
    if cells == "drawn" {
      for axis in GoldenAxis.allCases {
        shots += widths.map { GoldenShot(width: $0, axis: axis) }
      }
    }
    return shots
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
