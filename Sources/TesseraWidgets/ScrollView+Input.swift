import TesseraCore
import TesseraTerminalCore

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
}
