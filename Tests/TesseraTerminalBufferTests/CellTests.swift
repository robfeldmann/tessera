import CustomDump
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@Test(arguments: [UInt(Int.max), UInt.max])
func `writing over a raw cell declared wider than any screen replaces it`(
  declaredWidth: UInt
) {
  let position = TerminalPosition(column: 1, row: 0)
  var buffer = Buffer(size: TerminalSize(columns: 3, rows: 1))
  buffer.writeRaw(
    RawTerminalPayload(bytes: [], declaredWidth: declaredWidth),
    at: position,
    occupying: Rect(column: 1, row: 0, columns: 1, rows: 1)
  )

  buffer.write("a", at: position)

  expectNoDifference(buffer.cell(row: 0, column: 1), Cell(character: "a"))
}
