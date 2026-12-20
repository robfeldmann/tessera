import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

extension ScrollView {
  package func scroll(to offset: TerminalPosition) -> EventDisposition {
    guard let port, let target = binding ?? nodeOffset else {
      return .ignored
    }
    let held = port.held(offset)
    guard held != port.offset else {
      return .ignored
    }
    target.wrappedValue = held
    return port.held(target.wrappedValue) != port.offset ? .handled : .ignored
  }

  /// A notch of the wheel moves the content one row, or one column for a sideways turn, so
  /// a turn on an axis the view does not scroll, or past an end, moves nothing.
  package func wheel(_ direction: MouseScrollDirection) -> EventDisposition {
    guard let port else {
      return .ignored
    }
    let offset = port.offset
    let column = offset.column
    let row = offset.row
    switch direction {
    case .down: return scroll(to: TerminalPosition(column: column, row: row + 1))
    case .left: return scroll(to: TerminalPosition(column: column - 1, row: row))
    case .right: return scroll(to: TerminalPosition(column: column + 1, row: row))
    case .up: return scroll(to: TerminalPosition(column: column, row: row - 1))
    }
  }
}
