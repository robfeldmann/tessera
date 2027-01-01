import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

@MainActor
struct SearchPanelRowsTests {
  /// The columns of the first cells of `texts` in the line that holds `label`.
  private func places(of texts: [String], beside label: String, in lines: [String])
    -> [Int?]
  {
    let line = lines.first { $0.contains(label) } ?? ""
    return texts.map { text in
      line.range(of: text).map { line.distance(from: line.startIndex, to: $0.lowerBound) }
    }
  }

  // MARK: Columns

  @Test
  func `facts stand under the heads of their columns`() async throws {
    let page = ProgramPanelPage {
      SearchPanel(items: [
        SearchPanelItem("soup", value: 0).facts("hot", "4"),
        SearchPanelItem("bread", value: 1).facts("warm", "12"),
      ])
      .columns {
        SearchPanelColumn("Served")
        SearchPanelColumn("For").trailing()
      }
    }
    let lines = try await page.lines()
    let heads = places(of: ["Served", "For"], beside: "Served", in: lines)
    let soup = places(of: ["hot", " 4 "], beside: "soup", in: lines)
    let bread = places(of: ["warm", "12 "], beside: "bread", in: lines)
    #expect(heads[0] != nil && soup[0] == heads[0] && bread[0] == heads[0])
    // The numbers end where their head does.
    #expect(heads[1] != nil && soup[1] == heads[1].map { $0 + 1 })
    #expect(bread[1] == heads[1].map { $0 + 1 })
  }

  @Test
  func `a row may have fewer facts than columns, or more`() async throws {
    let page = ProgramPanelPage {
      SearchPanel(items: [
        SearchPanelItem("few", value: 0).facts("one"),
        SearchPanelItem("many", value: 1).facts("uno", "dos", "tres"),
        SearchPanelItem("gap", value: 2).facts("", "two"),
        SearchPanelItem("none", value: 3),
      ])
      .columns {
        SearchPanelColumn("First")
        SearchPanelColumn("Second")
      }
    }
    let lines = try await page.lines()
    let heads = places(of: ["First", "Second"], beside: "First", in: lines)
    #expect(places(of: ["one"], beside: "few", in: lines) == [heads[0]])
    #expect(places(of: ["uno", "dos"], beside: "many", in: lines) == heads)
    #expect(places(of: ["two"], beside: "gap", in: lines) == [heads[1]])
    #expect(!lines.contains { $0.contains("tres") })
  }

  @Test
  func `a narrow panel leaves out the column with the smallest priority`() async throws {
    let page = ProgramPanelPage {
      SearchPanel(items: [SearchPanelItem("minestrone", value: 0).facts("a", "b", "c")])
        .columns {
          SearchPanelColumn("Preparation").priority(1)
          SearchPanelColumn("Portions")
          SearchPanelColumn("Difficulty").priority(2)
        }
    }
    func heads(_ columns: Int) async throws -> [String] {
      let text = try await page.lines(columns: columns).joined()
      return ["Preparation", "Portions", "Difficulty"].filter(text.contains)
    }
    #expect(try await heads(60) == ["Preparation", "Portions", "Difficulty"])
    #expect(try await heads(44) == ["Portions", "Difficulty"])
    #expect(try await heads(32) == ["Portions"])
  }

  @Test(arguments: [false, true])
  func `facts follow the columns that are written with if and for`(isLong: Bool)
    async throws
  {
    let days = ["Mon", "Tue"]
    let page = ProgramPanelPage {
      SearchPanel(items: [
        SearchPanelItem("soup", value: 0).facts(isLong ? "hot" : "4", "a", "b")
      ])
      .columns {
        if isLong {
          SearchPanelColumn("Served")
        } else {
          SearchPanelColumn("For")
        }
        for day in days {
          SearchPanelColumn(day)
        }
        if isLong {
          SearchPanelColumn("Unused")
        }
      }
    }
    let lines = try await page.lines()
    let heads = places(
      of: [isLong ? "Served" : "For", "Mon", "Tue"], beside: "Mon", in: lines)
    #expect(heads.allSatisfy { $0 != nil })
    #expect(
      places(of: [isLong ? "hot" : "4", " a ", " b"], beside: "soup", in: lines)
        == [heads[0], heads[1].map { $0 - 1 }, heads[2].map { $0 - 1 }])
    #expect(lines.contains { $0.contains("Unused") } == isLong)
  }

  // MARK: Sections

  private func dishes() -> [SearchPanelItem<Int>] {
    [
      SearchPanelItem("leek", value: 0).section("Soups"),
      SearchPanelItem("onion", value: 1).section("Soups"),
      SearchPanelItem("pie", value: 2).section("Mains"),
      SearchPanelItem("stew", value: 3),
    ]
  }

  private func headers(in lines: [String]) -> [String] {
    lines.filter { $0.contains("Soups") || $0.contains("Mains") }.map { line in
      line.filter { $0.isLetter || $0.isNumber || $0 == " " }
        .trimmingCharacters(in: .whitespaces)
    }
  }

  @Test
  func `rows next to each other share the header of their section`() async throws {
    let lines = try await ProgramPanelPage { SearchPanel(items: self.dishes()) }.lines()
    #expect(headers(in: lines) == ["Soups 2", "Mains 2"])
  }

  @Test
  func `the keys go past a header to the next row`() async throws {
    var opened: [Int] = []
    let page = ProgramPanelPage {
      SearchPanel(items: self.dishes()).onActivate { opened.append($0) }
    }
    _ = try await page.lines([listKey(.down), listKey(.down), listKey(.enter)])
    #expect(opened == [2])
  }

  @Test
  func `a section whose rows are apart has a header for each part`() async throws {
    let page = ProgramPanelPage {
      SearchPanel(
        items: self.dishes() + [SearchPanelItem("pea", value: 4).section("Soups")])
    }
    #expect(headers(in: try await page.lines()) == ["Soups 2", "Mains 2", "Soups 1"])
  }

  @Test
  func `a search leaves no header without rows`() async throws {
    let page = ProgramPanelPage { SearchPanel(items: self.dishes()) }
    #expect(headers(in: try await page.lines("pie".map { listKey($0) })) == ["Mains 1"])
  }
}
