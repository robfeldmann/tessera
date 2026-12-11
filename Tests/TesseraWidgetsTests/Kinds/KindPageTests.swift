import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The kinds that draw the fallback box: every kind but the two that draw, `row` and `col`.
/// A kind that gains a drawing of its own lowers it, and the page counts with it.
private let fallbackKindCount = 74

@Suite
struct `Kind pages` {
  @Test(arguments: KindPage.allCases)
  func `a page's kinds in code are the kinds its kind pages list`(page: KindPage) throws {
    let documented = documentedKinds(of: page)
    #expect(!documented.isEmpty, "\(page.rawValue) has no kind pages")
    guard let index = page.index else {
      #expect(documented.allSatisfy { !$0.described }, "\(page.rawValue) is not built")
      withKnownIssue("\(page.indexName) is missing: \(page.rawValue) has no kinds yet") {
        Issue.record(
          "\(page.rawValue): \(documented.map(\.wire).joined(separator: ", "))")
      }
      return
    }
    #expect(index.kinds.map(codedRecord).sorted() == documented.map(\.coded).sorted())
  }

  @Test
  func `a kind page's frontmatter reads the same whatever its lines end with`() {
    let fields = frontmatter("---\r\nwire: card\r\nswift: Card\r\n---\r\n\r\n# Card\r\n")
    #expect(fields == ["wire": "card", "swift": "Card"])
  }

  @Test
  func `the fallback count across pages is the kinds that do not draw`() {
    let total = KindPage.allCases.reduce(0) { total, page in
      if let index = page.index {
        return total + fallbackCount(index.kinds)
      }
      return total + documentedKinds(of: page).count
    }
    #expect(documentedKinds.count == 76)
    #expect(total == fallbackKindCount)
  }
}
