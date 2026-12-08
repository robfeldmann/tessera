import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The most kinds that may draw the fallback box: every kind of the reference. A kind that
/// gains a drawing of its own lowers it.
private let fallbackCeiling = 74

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
    #expect(index.kinds.map(codedRecord).sorted() == documented)
  }

  @Test
  func `the fallback count across pages is at most its ceiling`() {
    let total = KindPage.allCases.reduce(0) { total, page in
      if let index = page.index {
        return total + fallbackCount(index.kinds)
      }
      return total + documentedKinds(of: page).count
    }
    #expect(documentedKinds.count == 74)
    #expect(total <= fallbackCeiling)
  }
}
