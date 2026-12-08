import CustomDump
import Foundation
import KindCatalogue
import Testing

/// The catalogue against the kind table: every kind of a page has a state, a kind's states
/// have distinct names, and a state left out as a gap is not also shown.
struct CoverageTests {
  /// The pages with no states yet. A page leaves this list when its catalogue file lands,
  /// and the list never grows: a listed page that has states fails the test.
  static let pagesWithoutStates: Set<String> = [
    "Text",
    "Data",
    "Lists",
    "Motion",
    "Input",
    "Chrome",
    "Work",
    "El",
  ]

  /// Each kind page in `docs/design/kinds/`, as its reference page and wire name.
  static let kindTable: [(page: String, wire: String)] = {
    var parts = #filePath.split(omittingEmptySubsequences: false) { "/\\".contains($0) }
    parts.removeLast(4)
    let directory = (parts + ["docs", "design", "kinds"]).joined(separator: "/")
    let files = (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
    return files.filter { $0.hasSuffix(".md") }.sorted().compactMap { file in
      guard
        let data = FileManager.default.contents(atPath: "\(directory)/\(file)"),
        let text = String(data: data, encoding: .utf8)
      else {
        return nil
      }
      let fields = frontmatter(text)
      guard let page = fields["page"], let wire = fields["wire"] else {
        return nil
      }
      return (page, wire)
    }
  }()

  private static func isStateName(_ name: String) -> Bool {
    let words = name.split(separator: "-", omittingEmptySubsequences: false)
    return words.allSatisfy { word in
      !word.isEmpty && word.allSatisfy { $0.isLowercase || $0.isNumber }
    }
  }

  @Test
  func `the kind table names 74 kinds on the catalogue's nine pages`() {
    #expect(Self.kindTable.count == 74)
    #expect(Set(Self.kindTable.map(\.page)) == Set(Catalogue.pages.map(\.title)))
  }

  @Test
  func
    `every kind of a filled page has a state and every state names a kind of its page`()
  {
    var problems: [String] = []
    for page in Catalogue.pages where !Self.pagesWithoutStates.contains(page.title) {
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
  func `a page without states is listed as such and a listed page has none`() {
    var problems: [String] = []
    for page in Catalogue.pages {
      let listed = Self.pagesWithoutStates.contains(page.title)
      if listed, !page.states.isEmpty {
        problems.append("\(page.title) has states: remove it from `pagesWithoutStates`")
      }
      if !listed, page.states.isEmpty {
        problems.append("\(page.title) has no states and is not in `pagesWithoutStates`")
      }
    }
    for title in Self.pagesWithoutStates
    where !Catalogue.pages.contains(where: {
      $0.title == title
    }) {
      problems.append("`pagesWithoutStates` names `\(title)`, which is no page")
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
      }
    }
    expectNoDifference(problems, [])
  }
}

/// The fields of `text`'s frontmatter, whatever its lines end with.
private func frontmatter(_ text: String) -> [String: String] {
  let lines = text.split(whereSeparator: \.isNewline)
  guard lines.first == "---" else {
    return [:]
  }
  var fields: [String: String] = [:]
  for line in lines.dropFirst() {
    if line == "---" {
      break
    }
    guard let colon = line.firstIndex(of: ":") else {
      continue
    }
    let key = line[..<colon].trimmingCharacters(in: .whitespaces)
    fields[key] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
  }
  return fields
}
