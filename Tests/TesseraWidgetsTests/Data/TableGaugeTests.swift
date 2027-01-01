import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private struct Animal: Identifiable {
  let id: Int
  let name: String
  let fed: Double?
}

private let animals = [
  Animal(id: 1, name: "Otter", fed: 4),
  Animal(id: 2, name: "Owl", fed: 6),
  Animal(id: 3, name: "Hippo", fed: 40),
  Animal(id: 4, name: "Vole", fed: -1),
  Animal(id: 5, name: "Newt", fed: nil),
  Animal(id: 6, name: "Eel", fed: .nan),
]

/// Six animals and how many of their 8 meals they have had.
@MainActor private final class Feeding: @MainActor Application {
  var sort: TableSort<Int>?
  var sorts = false

  var body: some View {
    Table(animals) {
      TableColumn("Animal", value: \.name)
      TableColumn("Fed") {
        .gauge($0.fed, in: 0...8, thresholds: Thresholds(warn: 6, bad: 7))
      }.sortable(by: 0).priority(1)
    }
    .sortOrder(
      sorts ? Binding(get: { self.sort }, set: { self.sort = $0 }) : .constant(nil))
  }

  func apply(_ event: InputEvent) {}
}

/// The rows under the header of the table `app` shows in `columns` cells.
@MainActor private func rows(
  of app: Feeding = Feeding(), columns: Int, profile: TerminalProfile = listNoColour,
  keys: [InputEvent] = []
) async throws -> [String] {
  let screen = try await listScreen(
    of: { app }, columns: columns, rows: 8, profile: profile, keys: keys)
  return (2..<8).map { screen.text(ofRow: $0) }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TableGaugeTests {
  @Test
  func `a level reads in its range, with a mark past a threshold`() async throws {
    #expect(
      try await rows(columns: 40) == [
        "Otter   ━━━━────",
        "Owl     ━━━━━━── ⚠",
        "Hippo   ━━━━━━━━ ✘",
        "Vole    ────────",
        "Newt    ╌╌╌╌╌╌╌╌",
        "Eel     ────────",
      ])
  }

  @Test
  func `a narrow table keeps the level and its mark`() async throws {
    #expect(
      try await rows(columns: 12).prefix(3) == [
        "━━━━────",
        "━━━━━━── ⚠",
        "━━━━━━━━ ✘",
      ])
    #expect(
      try await rows(columns: 6).prefix(3) == [
        "━━━───",
        "━━━─ ⚠",
        "━━━━ ✘",
      ])
  }

  @Test
  func `without Unicode the level and its mark still read`() async throws {
    #expect(
      try await rows(columns: 40, profile: listAscii).prefix(2) == [
        "Otter   ====----",
        "Owl     ======-- [!]",
      ])
  }

  @Test
  func `a gauge is the cell a host is sent for the same share of one`() {
    #expect(
      TableCell.gauge(5.2, in: 0...8, thresholds: Thresholds(warn: 6), tone: .info)
        == .meter(0.65, tone: .info, thresholds: Thresholds(warn: 0.75)))
    #expect(
      TableCell.gauge(0.62, thresholds: Thresholds(bad: .infinity))
        == .meter(0.62, thresholds: Thresholds()))
    #expect(TableCell.gauge(nil) == .meter())
  }

  @Test
  func `sorting by a gauge column asks the program and moves no row`() async throws {
    let app = Feeding()
    app.sorts = true
    let shown = try await rows(
      of: app, columns: 40, keys: [listKey(.tab), listKey(.up), listKey(.enter)])
    #expect(app.sort == TableSort(0))
    #expect(
      shown.map { $0.dropFirst(2).prefix(5) }
        == ["Otter", "Owl  ", "Hippo", "Vole ", "Newt ", "Eel  "])
  }
}
