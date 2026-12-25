import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Two calls of the reader's own, only the deepest with its source, over one of a library.
private let calls = [
  StackFrame(fn: "main", file: "draw.py", line: 23).app(true)
    .code(StackCode(start: 23, lines: ["lamp(colour)"], line: 23)),
  StackFrame(fn: "<module>", file: "draw.py", line: 31).app(true),
  StackFrame(fn: "run", file: "runpy.py", line: 88).app(false),
]

private let failure = StackError(type: "TypeError", message: "no lamp")

/// A line wider than the screen, so a block of it takes the focus to scroll.
private let wideSource = "lamp = harbour" + String(repeating: ".lamp", count: 8)

/// A stack trace in a graph, driven event by event.
@MainActor
private final class Session {
  let graph: ViewGraph
  private let size: TerminalSize

  init(columns: Int = 40, rows: Int = 16, _ root: @escaping @MainActor () -> some View) {
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: root, size: size)
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ event: InputEvent, at time: Duration? = nil) -> EventDisposition {
    let disposition = graph.dispatch(event, at: time)
    graph.layoutIfNeeded()
    return disposition
  }

  /// A press and its release. Every click comes at the same moment, so a second on one
  /// cell is the second press of a double-click.
  func click(column: Int, row: Int) {
    send(listClick(column: column, row: row), at: .zero)
    send(
      .mouse(
        MouseEvent(
          kind: .release(.left), position: TerminalPosition(column: column, row: row))),
      at: .zero)
  }

  /// The screen as it is drawn now.
  func screen() -> Buffer {
    var buffer = Buffer(size: size)
    var cursor: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { buffer in
      withUnsafeMutablePointer(to: &cursor) { cursor in
        graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
      }
    }
    return buffer
  }

  /// The row that shows `text`.
  func row(of text: String) -> Int? {
    let buffer = screen()
    return (0..<size.rows).first { row in
      var line = ""
      for column in 0..<size.columns {
        switch buffer[row, column].content {
        case .grapheme(let grapheme): line += grapheme
        case .blank: line += " "
        case .continuation, .raw: break
        }
      }
      return line.contains(text)
    }
  }
}

@MainActor
@Suite
struct StacktraceViewTests {
  @Test
  func
    `stacktrace sends one select and one activate for a double-click on the frame below the chosen one`()
    throws
  {
    var heard: [String] = []
    let session = Session {
      Stacktrace(error: failure, frames: calls)
        .onSelect { heard.append("select \($0)") }
        .onActivate { heard.append("activate \($0)") }
    }
    let row = try #require(session.row(of: "<module>"))

    session.click(column: 8, row: row)
    // The first press closed the source above, so the call has left the pointer.
    #expect(session.row(of: "<module>") != row)
    session.click(column: 8, row: row)

    #expect(heard == ["select 1", "activate 1"])
  }

  @Test
  func `stacktrace keeps a fill on the chosen frame without the focus`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack(spacing: 0) {
            Stacktrace(error: failure, frames: calls)
            Input()
          }
        }
      }, columns: 40, rows: 16, keys: [listKey(.tab)])
    let grid = try screen.styledGridText()

    #expect(grid.contains("bg=selection.inactive"))
    #expect(!grid.contains("bg=selection.fill"))
  }

  @Test
  func `stacktrace opens nothing below a frame without code`() throws {
    let session = Session { Stacktrace(error: failure, frames: calls) }
    let main = try #require(session.row(of: "main"))
    #expect(session.row(of: "<module>") == main + 2)

    session.send(listKey(.down))

    let module = try #require(session.row(of: "<module>"))
    #expect(session.row(of: "library frame") == module + 1)
  }

  @Test(arguments: [
    // The trace has the focus, then the block.
    ([] as [KeyCode], "TypeError: no lamp"), ([.tab], wideSource),
  ])
  func `c copies the trace or the block that has the focus`(
    keys: [KeyCode], copied: String
  ) {
    let session = Session {
      VStack(spacing: 0) {
        Stacktrace(error: failure, frames: calls)
        Code(wideSource).copyable()
      }
    }
    for key in keys {
      session.send(listKey(key))
    }

    session.send(listKey("c"))

    let text = session.graph.takeCopyRequest()?.text
    #expect(text?.hasPrefix(copied) == true, "\(text ?? "nothing")")
  }

  @Test(arguments: [false, true])
  func `c from a view that has no copy takes the first in sight`(isBlockFirst: Bool) {
    let session = Session(rows: 24) {
      VStack(spacing: 0) {
        // It takes the focus first and has no key `c`.
        Toggle("Lamps", isOn: false)
        if isBlockFirst {
          Code("x = 1").copyable()
        }
        Stacktrace(error: failure, frames: calls)
        if !isBlockFirst {
          Code("x = 1").copyable()
        }
      }
    }

    session.send(listKey("c"))

    let text = session.graph.takeCopyRequest()?.text
    #expect(
      text?.hasPrefix(isBlockFirst ? "x = 1" : "TypeError: no lamp") == true,
      "\(text ?? "nothing")")
  }
}
