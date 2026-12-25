import ReplayBench
import TernWire
import Tessera
import Testing

@testable import ProgramHost

@MainActor
struct ProgramPageTests {
  private let size = TerminalSize(columns: 40, rows: 10)

  /// A surface of `rows` numbered lines over a dock of one.
  private func page(
    rows: Int, top: Int? = nil,
    dock: String = #"{"id":"hint","k":"text","p":{"text":"hint"}}"#, layer: String = ""
  ) throws -> ProgramPage {
    let lines = (0..<rows).map {
      #"{"id":"line\#($0)","k":"text","p":{"text":"line \#($0)"}}"#
    }
    let body =
      #"{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,{"id":"main","k":"col","c":["#
      + lines.joined(separator: ",")
      + #"]}],["add","dock","s:1",null,{"id":"dock","k":"col","c":["#
      + dock + #"]}],["add","layer","s:1",null,{"id":"layer","k":"col","c":["# + layer
      + "]}]]}"
    var table = SurfaceTable()
    try table.open(Open(json: JSONValue(parsing: Array(#"{"id":"s:1"}"#.utf8))))
    let faults = try table.apply(Frame(json: JSONValue(parsing: Array(body.utf8))))
    #expect(faults.isEmpty)
    return ProgramPage(
      content: .init(top: top, size: size), command: "test", surface: table.surfaces.last,
      log: [], scroll: ScrollMemo()
    ) {}
  }

  private func node(at row: Int, in page: ProgramPage) -> String? {
    NodeHit.node(at: TerminalPosition(column: 1, row: row), in: page, size: size)
  }

  @Test
  func `the main region starts at the top and the dock lies on the host's row`() throws {
    let page = try page(rows: 3)
    #expect(node(at: 0, in: page) == "line0")
    #expect(node(at: 2, in: page) == "line2")
    #expect(node(at: 8, in: page) == "hint")
    #expect(node(at: 9, in: page) == nil)
  }

  @Test
  func `a main region taller than its place shows its end above the dock`() throws {
    let page = try page(rows: 30)
    #expect(node(at: 7, in: page) == "line29")
    #expect(node(at: 8, in: page) == "hint")
    #expect(node(at: 0, in: page) == "line22")
    #expect(page.scroll.overflow == 22)
  }

  @Test
  func `a scrolled main region is cut off at the dock`() throws {
    let page = try page(rows: 30, top: 5)
    #expect(node(at: 0, in: page) == "line5")
    #expect(node(at: 7, in: page) == "line12")
    #expect(node(at: 8, in: page) == "hint")
  }

  @Test
  func `a card at the caret of the program's field is over the main region`() throws {
    let page = try page(
      rows: 3,
      dock: #"{"id":"entry","k":"editor","p":{"text":"/mo","cursor":3}}"#,
      layer: #"""
        {"id":"card","k":"overlay","p":{"anchor":{"caret":"entry"}},"c":[
          {"id":"choice","k":"text","p":{"text":"model"}}]}
        """#)
    #expect(node(at: 8, in: page) == "entry")
    let found = (0..<8).compactMap { row in
      (0..<10).lazy.compactMap { column in
        NodeHit.node(
          at: TerminalPosition(column: column, row: row), in: page, size: size)
      }.first { $0 == "choice" }
    }
    #expect(found == ["choice"])
  }

  @Test
  func `a node with a key of its own is still found by its id`() throws {
    let page = try page(
      rows: 1, dock: #"{"id":"hint","k":"text","p":{"text":"hint","key":"k7"}}"#)
    #expect(node(at: 8, in: page) == "hint")
  }
}
