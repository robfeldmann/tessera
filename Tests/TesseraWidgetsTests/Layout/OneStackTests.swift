import TesseraCore
@_spi(Kinds) import TesseraLayout
import TesseraTerminalCore
import Testing

@testable @_spi(Kinds) import TesseraWidgets

@MainActor
@Suite
struct `A stack with the options hosts know` {
  @Test
  func `a stack is described as the row or the column a host lays out`() {
    #expect(
      HStack(alignment: .stretch, spacing: .sm) { EmptyView() }
        .justify(.between).wrap().viewDescription
        == Row(alignment: .stretch, spacing: .sm) { EmptyView() }
        .justify(.between).wrap().viewDescription)
    #expect(
      VStack(alignment: .end, spacing: .lg) { EmptyView() }.justify(.end).viewDescription
        == Col(alignment: .end, spacing: .lg) { EmptyView() }.justify(.end)
        .viewDescription)
    #expect(
      HStack(spacing: .md) { EmptyView() }.viewDescription
        == Row(spacing: .md) { EmptyView() }.viewDescription)
  }

  @Test
  func `a stack grows, wraps, and spreads its children`() {
    let grown = HStack(spacing: .none) {
      Text("a").grow()
      Text("b")
    }
    #expect(drawnText(grown, columns: 6, rows: 1) == "a    b")
    let spread = HStack(spacing: .none) {
      Text("a")
      Text("b")
    }
    .justify(.between)
    #expect(drawnText(spread, columns: 6, rows: 1) == "a    b")
    let wrapped = HStack(spacing: .xs) {
      Text("aaaa")
      Text("bbb")
      Text("c")
    }
    .wrap()
    #expect(drawnText(wrapped, columns: 8, rows: 2) == "aaaa bbb\nc")
  }

  @Test
  func `a row short of columns breaks between words`() {
    let picture = """
      13 active days · Less
      longest streak 13
      days
      """
    let kind = Row(alignment: .start) {
      Text("13 active days · longest streak 13 days")
      Text("Less")
    }
    let stack = HStack(spacing: 0) {
      Text("13 active days · longest streak 13 days")
      Text("Less")
    }

    #expect(drawnText(kind, columns: 24, rows: 3) == picture)
    #expect(drawnText(stack, columns: 24, rows: 3) == picture)
  }

  @Test
  func `words that do not all fit the row break before a child is lost`() {
    let row = HStack(spacing: 1) {
      Text("Save")
      Text("Open")
      Text("Quit")
      Text("Help")
    }
    let rows = drawnText(row, columns: 14, rows: 2)
    #expect(rows.contains("H"))
  }

  @Test
  func `a column short of rows cuts a long text and keeps the child after it`() {
    let picture = "a\nb\nc…\nend"

    let kind = Col {
      Text("a\nb\nc\nd\ne")
      Text("end")
    }
    let stack = VStack {
      Text("a\nb\nc\nd\ne")
      Text("end")
    }

    #expect(drawnText(kind, columns: 6, rows: 4) == picture)
    #expect(drawnText(stack, columns: 6, rows: 4) == picture)
  }

  @Test
  func `a child that shows nothing takes no gap`() {
    let row = HStack(spacing: 2) {
      Text("a")
      Text("gone").hidden(true)
      Text("b")
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "a  b")
  }

  @Test
  func `a greatest height of half the column is half of it once`() {
    let column = VStack {
      Text((1...30).map(String.init).joined(separator: "\n"))
        .frame(maxHeight: .fraction(0.5))
      Text("end")
    }
    let rows = drawnText(column, columns: 6, rows: 20).split(separator: "\n")
    #expect(rows.count == 11)
    #expect(rows.last == "end")
  }
}
