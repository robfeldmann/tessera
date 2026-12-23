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

extension ScrollView: _ProgramKeyView {
  /// A scroll view's keys are on offer while it holds the focused view, and while no view
  /// takes focus.
  package var isFocusScoped: Bool { true }

  package var offeredWithoutFocus: Bool { true }

  package var keysAreFallback: Bool { true }

  /// The keys that move the view, declared while the content overflows an axis the view
  /// scrolls.
  ///
  /// One entry stands for them in the legend: Page Down, or Right for a view that scrolls
  /// columns only.
  package var programKeys: [KeyDeclaration] {
    guard offersKeys, let port else {
      return []
    }
    let rows = port.scrollsRows && port.maximumOffset.row > 0
    let columns = port.scrollsColumns && port.maximumOffset.column > 0
    var keys: [KeyDeclaration] = []
    func declare(_ code: KeyCode, _ name: String, listed: Bool = false) {
      keys.append(
        KeyDeclaration(
          KeyPattern(code), label: "scroll",
          event: DescribedEvent(name: "scroll", value: .string(name)),
          isListed: listed))
    }
    if rows {
      declare(.up, "up")
      declare(.down, "down")
      declare(.pageUp, "pageUp")
      declare(.pageDown, "pageDown", listed: true)
    }
    if columns {
      declare(.left, "left")
      declare(.right, "right", listed: !rows)
    }
    if rows || columns {
      declare(.home, "home")
      declare(.end, "end")
    }
    return keys
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard let port, event.name == "scroll", case .string(let name)? = event.value else {
      return .ignored
    }
    let offset = port.offset
    let maximum = port.maximumOffset
    let page = max(port.viewportSize.rows - 1, 1)
    let target: TerminalPosition
    switch name {
    case "up": target = TerminalPosition(column: offset.column, row: offset.row - 1)
    case "down": target = TerminalPosition(column: offset.column, row: offset.row + 1)
    case "left": target = TerminalPosition(column: offset.column - 1, row: offset.row)
    case "right": target = TerminalPosition(column: offset.column + 1, row: offset.row)
    case "pageUp":
      target = TerminalPosition(column: offset.column, row: offset.row - page)
    case "pageDown":
      target = TerminalPosition(column: offset.column, row: offset.row + page)
    case "home": target = TerminalPosition(column: 0, row: 0)
    case "end": target = maximum
    default: return .ignored
    }
    return scroll(to: target)
  }
}
