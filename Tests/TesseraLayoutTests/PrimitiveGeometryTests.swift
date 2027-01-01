import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

/// Where the stacks, frames, and padding put a view, for each choice their modifiers offer.
@MainActor
struct PrimitiveGeometryTests {
  private func size(_ columns: Int, _ rows: Int) -> TerminalSize {
    TerminalSize(columns: columns, rows: rows)
  }

  @Test
  func `a text measures the cells of its graphemes and the rows of its lines`() {
    let expected: [(String, TerminalSize)] = [
      ("東京", size(4, 1)),
      ("東京 中文 한글", size(14, 1)),
      ("👩🏽‍💻", size(2, 1)),
      ("🇯🇵", size(2, 1)),
      ("❤️", size(2, 1)),
      ("👩🏽‍💻|🧑🏿‍🚀|🇯🇵|❤️|", size(12, 1)),
      ("e\u{0302}\u{0301}", size(1, 1)),
      ("ｱｲｳ", size(3, 1)),
      ("first line\nsecond line", size(11, 2)),
      ("", size(0, 1)),
    ]
    for (text, measured) in expected {
      #expect(measuredSize(TextRows(text), .unspecified) == measured, "\(text)")
    }
  }

  @Test(arguments: [
    (HorizontalAlignment.leading, ["a", "bbbbbbb", "cc"]),
    (.center, ["   a", "bbbbbbb", "  cc"]),
    (.trailing, ["      a", "bbbbbbb", "     cc"]),
  ])
  func `a column places a narrow child by its alignment`(
    alignment: HorizontalAlignment, rows: [String]
  ) {
    let column = VStack(alignment: alignment, spacing: 0) {
      TextRows("a")
      TextRows("bbbbbbb")
      TextRows("cc")
    }
    #expect(drawnRows(column, columns: 7, rows: 3) == rows)
  }

  @Test(arguments: [
    (VerticalAlignment.top, ["Mx", " y", " z"]),
    (.center, [" x", "My", " z"]),
    (.bottom, [" x", " y", "Mz"]),
  ])
  func `a row places a short child by its alignment`(
    alignment: VerticalAlignment, rows: [String]
  ) {
    let row = HStack(alignment: alignment, spacing: 0) {
      TextRows("M")
      TextRows("x\ny\nz")
    }
    .frame(height: 3)
    #expect(drawnRows(row, columns: 4, rows: 3) == rows)
  }

  @Test
  func `two spacers split a row and the earlier one takes the odd cell`() {
    func row(minLength: Int) -> some View {
      HStack(alignment: .top, spacing: 0) {
        TextRows("L")
        Spacer(minLength: minLength)
        TextRows("M")
        Spacer()
        TextRows("R")
      }
    }
    #expect(drawnRows(row(minLength: 0), columns: 10, rows: 1) == ["L    M   R"])
    #expect(
      drawnRows(row(minLength: 2), columns: 10, rows: 1) == ["L    M   R"],
      "a least length below the even share changes nothing")
    #expect(drawnRows(row(minLength: 6), columns: 10, rows: 1) == ["L      M R"])
  }

  @Test(arguments: [
    (Alignment.topLeading, ["Go", "", ""]),
    (.top, ["   Go", "", ""]),
    (.topTrailing, ["      Go", "", ""]),
    (.leading, ["", "Go", ""]),
    (.center, ["", "   Go", ""]),
    (.trailing, ["", "      Go", ""]),
    (.bottomLeading, ["", "", "Go"]),
    (.bottom, ["", "", "   Go"]),
    (.bottomTrailing, ["", "", "      Go"]),
  ])
  func `a frame places its child by its alignment`(alignment: Alignment, rows: [String]) {
    let framed = TextRows("Go").frame(width: 8, height: 3, alignment: alignment)
    #expect(drawnRows(framed, columns: 8, rows: 3) == rows)
    #expect(measuredSize(framed, .unspecified) == size(8, 3))
  }

  @Test
  func
    `a bounded frame is no narrower than its least and no wider than its greatest width`()
  {
    let offered = ProposedSize(width: 40, height: 1)
    #expect(measuredSize(TextRows("Go").frame(minWidth: 6), .unspecified) == size(6, 1))
    #expect(
      measuredSize(Divider().frame(width: 12).frame(maxWidth: 4), offered) == size(4, 1))
  }

  @Test
  func `padding adds its cells to each edge`() {
    let text = TextRows("Go")
    #expect(
      (0...3).map { measuredSize(text.padding($0), .unspecified) }
        == [size(2, 1), size(4, 3), size(6, 5), size(8, 7)])
    let insets = EdgeInsets(top: 0, leading: 3, bottom: 1, trailing: 0)
    #expect(measuredSize(text.padding(insets), .unspecified) == size(5, 2))
    #expect(drawnRows(text.padding(insets), columns: 5, rows: 2) == ["   Go", ""])
  }

  @Test
  func `padding inside a frame takes the frame's cells and outside it adds to them`() {
    let inside = TextRows("Go").padding(1).frame(width: 8)
    let outside = TextRows("Go").frame(width: 8).padding(1)
    #expect(measuredSize(inside, .unspecified) == size(8, 3))
    #expect(measuredSize(outside, .unspecified) == size(10, 3))
  }

  @Test
  func `the items of a list follow their data between the views around it`() {
    func list(_ names: [String]) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .top, spacing: 1) {
          TextRows("tags")
          ForEach(names, id: \.self) { TextRows($0) }
        }
        ForEach(names, id: \.self) { TextRows($0) }
        TextRows("end")
      }
    }
    var names = ["alpha", "bravo"]
    let graph = ViewGraph(root: { list(names) }, size: size(24, 5))

    func rows() -> [String] {
      graph.update()
      graph.layoutIfNeeded()
      return drawnLines(of: graph, size: size(24, 5)).map { line in
        String(line.reversed().drop { $0 == " " }.reversed())
      }
    }
    #expect(rows() == ["tags alpha bravo", "alpha", "bravo", "end", ""])
    names.append("cargo")
    #expect(rows() == ["tags alpha bravo cargo", "alpha", "bravo", "cargo", "end"])
    names.reverse()
    #expect(rows() == ["tags cargo bravo alpha", "cargo", "bravo", "alpha", "end"])
    names.removeLast(2)
    #expect(rows() == ["tags cargo", "cargo", "end", "", ""])
  }
}
