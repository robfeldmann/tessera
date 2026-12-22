import TesseraCore
import TesseraTerminalCore
import Testing

@Test
func
  `a port's maximum offset fills the viewport on a scrolled axis and is zero on the other`()
{
  let port = ScrollPort(
    offset: TerminalPosition(column: 0, row: 0),
    contentSize: TerminalSize(columns: 9, rows: 10),
    viewportSize: TerminalSize(columns: 4, rows: 3),
    scrollsRows: true,
    scrollsColumns: false
  )

  #expect(port.maximumOffset == TerminalPosition(column: 0, row: 7))
}

@Test
func `a port's maximum offset is zero when the content fits the viewport`() {
  let port = ScrollPort(
    offset: TerminalPosition(column: 0, row: 0),
    contentSize: TerminalSize(columns: 2, rows: 1),
    viewportSize: TerminalSize(columns: 4, rows: 3),
    scrollsRows: true,
    scrollsColumns: true
  )

  #expect(port.maximumOffset == TerminalPosition(column: 0, row: 0))
}

@Test
func `a port holds an offset to the content on each axis`() {
  let port = ScrollPort(
    offset: TerminalPosition(column: 0, row: 0),
    contentSize: TerminalSize(columns: 9, rows: 10),
    viewportSize: TerminalSize(columns: 4, rows: 3),
    scrollsRows: true,
    scrollsColumns: true
  )

  #expect(
    port.held(TerminalPosition(column: -2, row: 40))
      == TerminalPosition(column: 0, row: 7))
  #expect(
    port.held(TerminalPosition(column: 8, row: -1)) == TerminalPosition(column: 5, row: 0)
  )
  #expect(
    port.held(TerminalPosition(column: 3, row: 4)) == TerminalPosition(column: 3, row: 4))
}
