import CustomDump
import Foundation
import Testing
import _KindCatalogue

/// The catalogue against the kind table: every kind has a state, a kind's states have
/// distinct names, and a state left out as a gap is not also shown.
struct CoverageTests {
  /// Each kind page in `docs/design/kinds/`, as its reference page and wire name.
  static let kindTable: [(page: String, wire: String)] = KindTable.entries.map {
    ($0.page, $0.wire)
  }

  private static func isStateName(_ name: String) -> Bool {
    let words = name.split(separator: "-", omittingEmptySubsequences: false)
    return words.allSatisfy { word in
      !word.isEmpty && word.allSatisfy { $0.isLowercase || $0.isNumber }
    }
  }

  @Test
  func `the kind table names 64 kinds on the catalogue's eight pages`() {
    #expect(Self.kindTable.count == 64)
    #expect(Set(Self.kindTable.map(\.page)) == Set(Catalogue.pages.map(\.title)))
  }

  @Test
  func `every kind has a state and every state names a kind of its page`() {
    var problems: [String] = []
    for page in Catalogue.pages {
      let kinds = Set(Self.kindTable.filter { $0.page == page.title }.map(\.wire))
      let shown = Set(page.states.map(\.kind))
      for kind in kinds.subtracting(shown).sorted() {
        problems.append("\(page.title): `\(kind)` has no state")
      }
      for kind in shown.subtracting(kinds).sorted() {
        problems.append("\(page.title): `\(kind)` is not a kind of this page")
      }
      for gap in page.gaps where !kinds.contains(gap.kind) {
        problems.append(
          "\(page.title): the gap `\(gap.kind)/\(gap.name)` names no kind of it")
      }
    }
    expectNoDifference(problems, [])
  }

  @Test
  func `a kind's states and gaps have distinct names in the reference's spelling`() {
    var problems: [String] = []
    var seen: Set<String> = []
    for state in Catalogue.states {
      if !seen.insert(state.appName).inserted {
        problems.append("`\(state.appName)` is named twice")
      }
      if !Self.isStateName(state.name) {
        problems.append("`\(state.appName)` is not lowercase words joined by hyphens")
      }
    }
    for page in Catalogue.pages {
      var gaps: Set<String> = []
      for gap in page.gaps {
        let name = "kinds/\(gap.kind)/\(gap.name)"
        if seen.contains(name) {
          problems.append("`\(name)` is both a state and a gap")
        }
        if !gaps.insert(name).inserted {
          problems.append("the gap `\(name)` is listed twice")
        }
        if !Self.isStateName(gap.name) {
          problems.append("the gap `\(name)` is not lowercase words joined by hyphens")
        }
      }
    }
    expectNoDifference(problems, [])
  }
}
