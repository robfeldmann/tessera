import Foundation
import TesseraTerminalANSI
import TesseraTerminalCore
import Testing

@testable import TesseraTerminalBuffer

/// `changedColumns` passes over cells with the same bytes, held against a comparison of
/// their fields on buffers nobody chose.
///
/// Each seed makes the same buffers on every run and every platform. To look further than a
/// normal run does, set `TESSERA_RANDOM_SEEDS` to the number of seeds to try.
struct BufferComparisonRandomTests {
  /// SplitMix64: the same numbers from the same seed on every platform.
  private struct Generator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
      state &+= 0x9E37_79B9_7F4A_7C15
      var mixed = state
      mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
      mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
      return mixed ^ (mixed >> 31)
    }

    mutating func pick<Element>(_ elements: [Element]) -> Element {
      elements[Int.random(in: elements.indices, using: &self)]
    }
  }

  private static let seeds: Range<UInt64> = {
    let setting = ProcessInfo.processInfo.environment["TESSERA_RANDOM_SEEDS"]
    return 0..<(setting.flatMap(UInt64.init) ?? 8)
  }()

  @Test(arguments: seeds)
  func `changed columns are those whose cells differ or are always repainted`(
    seed: UInt64
  ) {
    var random = Generator(state: seed)
    for round in 0..<400 {
      let size = TerminalSize(
        columns: Int.random(in: 1...9, using: &random),
        rows: Int.random(in: 1...3, using: &random))
      // Each drawing is a seed of its own, so that leaving one out changes no other.
      var drawn = (0..<Int.random(in: 0...8, using: &random)).map { _ in random.next() }
      var later = (0..<Int.random(in: 0...2, using: &random)).map { _ in random.next() }
      // A copy still holds the strings of the first buffer; drawing apart makes its own.
      let copied = Bool.random(using: &random)

      func differs(_ drawn: [UInt64], _ later: [UInt64]) -> Bool {
        let previous = buffer(size, drawn)
        var current = copied ? previous : buffer(size, drawn)
        for drawing in later {
          draw(drawing, into: &current)
        }
        return (0..<size.rows).contains { row in
          current.changedColumns(inRow: row, since: previous)
            != changedByFields(current, previous, row: row)
        }
      }

      guard differs(drawn, later) else {
        continue
      }
      // Leaves out every drawing without which the two still differ.
      for index in drawn.indices.reversed() {
        var fewer = drawn
        fewer.remove(at: index)
        if differs(fewer, later) { drawn = fewer }
      }
      for index in later.indices.reversed() {
        var fewer = later
        fewer.remove(at: index)
        if differs(drawn, fewer) { later = fewer }
      }
      Issue.record(
        "round \(round): \(size), drawn \(drawn), then \(later), copied \(copied)")
      return
    }
  }

  #if DEBUG
    /// Fails if the quick comparison stops passing over rows that did not change, which
    /// nothing on the screen would show. Only an unoptimized build leaves the bytes between a
    /// cell's fields as they were zeroed.
    @Test func `buffers drawn apart but alike have the same bytes`() {
      let size = TerminalSize(columns: 80, rows: 25)

      // A buffer drawn in memory that held `junk` before: memory that is used again keeps
      // what it held, and two buffers seldom find the same there.
      func drawn(over junk: UInt8) -> Buffer {
        let count = size.columns * size.rows * MemoryLayout<Cell>.stride + 64
        // Several times, since an allocator may map the first block of a size anew.
        for _ in 0..<4 {
          let memory = UnsafeMutableRawPointer.allocate(byteCount: count, alignment: 16)
          memory.initializeMemory(as: UInt8.self, repeating: junk, count: count)
          memory.deallocate()
        }
        var buffer = Buffer(size: size)
        // Text short enough to be held in the cell: a longer string has storage of its own.
        let style = Style(foreground: .ansi(.red), attributes: [.bold])
        buffer.write("plain 漢字", at: TerminalPosition(column: 1, row: 1), style: style)
        return buffer
      }

      let first = drawn(over: 0xA5)
      let second = drawn(over: 0x5A)

      first.cells.withUnsafeBytes { lhs in
        second.cells.withUnsafeBytes { rhs in
          #expect(haveSameBytes(0..<(size.columns * size.rows), lhs, rhs))
        }
      }
    }
  #endif

  private func buffer(_ size: TerminalSize, _ drawings: [UInt64]) -> Buffer {
    var buffer = Buffer(size: size)
    for drawing in drawings {
      draw(drawing, into: &buffer)
    }
    return buffer
  }

  /// What `changedColumns` must answer, worked out cell by cell.
  private func changedByFields(
    _ current: Buffer, _ previous: Buffer, row: Int
  ) -> Range<Int>? {
    let changed = (0..<current.size.columns).filter { column in
      current[row, column] != previous[row, column]
        || current[row, column].diffPolicy == .alwaysRepaint
    }
    guard let first = changed.first, let last = changed.last else {
      return nil
    }
    return first..<(last + 1)
  }

  /// One change to `buffer`, the same one from the same `seed`.
  private func draw(_ seed: UInt64, into buffer: inout Buffer) {
    var random = Generator(state: seed)
    let position = TerminalPosition(
      column: Int.random(in: 0..<buffer.size.columns, using: &random),
      row: Int.random(in: 0..<buffer.size.rows, using: &random))
    let rect = Rect(
      column: position.column, row: position.row,
      columns: Int.random(in: 0...4, using: &random),
      rows: Int.random(in: 0...2, using: &random))

    switch Int.random(in: 0..<12, using: &random) {
    case 0:
      buffer.markOpaque(rect)
    case 1:
      buffer.writeRaw(
        RawTerminalPayload(
          bytes: [UInt8.random(in: 0...1, using: &random)],
          declaredWidth: UInt(rect.size.columns)),
        at: position, occupying: rect,
        repaintPolicy: random.pick([.normal, .alwaysRepaint, .opaque]))
    case 2:
      buffer.restyle(style(&random), in: rect)
    case 3:
      buffer.underfill(style(&random), in: rect)
    case 4:
      let image = DrawnPicture.Image(id: KittyImageID(rawValue: 7), width: 4, height: 4)
      buffer.add(
        DrawnPicture(
          image: Bool.random(using: &random) ? image : nil, box: rect, visible: rect))
    default:
      // Narrow, wide, combined, and too long for a string to hold in the cell.
      let text = random.pick([
        "a", "ab", " ", "é", "e\u{301}", "界", "🙂x", "👨‍👩‍👧", "👨‍👩‍👧‍👦", "hello world",
      ])
      buffer.write(text, at: position, style: style(&random))
    }
  }

  private func style(_ random: inout Generator) -> Style {
    var style = Style()
    style.foreground = random.pick([.default, .ansi(.red), .indexed(1), .rgb(1, 0, 0)])
    style.background = random.pick([.default, .default, .ansi(.red), .rgb(1, 2, 3)])
    if Int.random(in: 0..<4, using: &random) == 0 {
      style.attributes = [.bold, .reverse]
    }
    if Int.random(in: 0..<4, using: &random) == 0 {
      style.fillEnd = random.pick([.blank, .bold, .ink, .picture])
    }
    if Int.random(in: 0..<5, using: &random) == 0 {
      // Short and long, for the same reason as the text.
      let uri = random.pick(["x:a", "x:b", "https://example.com/a/very/long/path"])
      style.hyperlink = try? Hyperlink(uri: uri)
    }
    return style
  }
}
