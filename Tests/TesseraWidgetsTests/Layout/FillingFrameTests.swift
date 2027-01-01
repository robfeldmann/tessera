import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The row of `view`, drawn 12 columns by 9 rows, that starts with `text`.
@MainActor
private func row(of text: String, in view: some View) -> Int? {
  drawnText(view, columns: 12, rows: 9)
    .split(separator: "\n", omittingEmptySubsequences: false)
    .firstIndex { $0.hasPrefix(text) }
}

@MainActor
@Suite
struct `A frame with an infinite maximum` {
  private var filler: some View {
    Text("a").frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var sentence: String {
    "The octopus opened the jar again and gave the lid to the keeper, who thanked it"
  }

  @Test
  func `fills the space between a title and a footer with its border`() {
    let screen = VStack {
      Text("title")
      HStack(spacing: 1) {
        Text("a").frame(maxWidth: .infinity, maxHeight: .infinity).border()
        Text("b\nc").frame(maxWidth: .infinity, maxHeight: .infinity).border()
      }
      Text("footer")
    }

    #expect(
      drawnText(screen, columns: 11, rows: 7) == """
        title
        ┌───┐ ┌───┐
        │a  │ │b  │
        │   │ │c  │
        │   │ │   │
        └───┘ └───┘
        footer
        """)
  }

  @Test
  func `shares a row equally and leaves a fixed neighbor its width`() {
    let row = HStack(spacing: 0) {
      Text("longer").frame(maxWidth: .infinity).border()
      Text("fix").frame(width: 3)
      Text("b").frame(maxWidth: .infinity).border()
    }

    #expect(
      drawnText(row, columns: 23, rows: 3) == """
        ┌────────┐   ┌────────┐
        │longer  │fix│b       │
        └────────┘   └────────┘
        """)
  }

  @Test
  func `shares a column equally and leaves a fixed neighbor its height`() {
    let column = VStack(spacing: 0) {
      Text("a\nb").frame(maxHeight: .infinity).border()
      Text("fix")
      Text("c").frame(maxHeight: .infinity).border()
    }

    #expect(
      drawnText(column, columns: 5, rows: 9) == """
        ┌─┐
        │a│
        │b│
        └─┘
        fix
        ┌─┐
        │c│
        │ │
        └─┘
        """)
  }

  @Test(arguments: [
    (Alignment.topLeading, "ab\n\n"),
    (.center, "\n ab\n"),
    (.bottomTrailing, "\n\n  ab"),
  ])
  func `places a view and a column at its alignment`(alignment: Alignment, drawn: String)
  {
    let text = Text("ab")
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    let column = VStack { Text("ab") }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)

    #expect(drawnText(text, columns: 4, rows: 3) == drawn)
    #expect(drawnText(column, columns: 4, rows: 3) == drawn)
  }

  @Test
  func `gives a column in it the height to share out`() {
    let column = VStack {
      Text("a").grow()
      Text("b")
    }
    .frame(maxHeight: .infinity)

    #expect(drawnText(column, columns: 1, rows: 4) == "a\n\n\nb")
  }

  @Test
  func `is as tall as its view when it is offered no height`() {
    let scrolled = ScrollView {
      Text("a\nb").frame(maxWidth: .infinity, maxHeight: .infinity).border()
      Text("below")
    }

    #expect(row(of: "below", in: scrolled) == 4)
  }

  @Test
  func `is as tall as the tallest view of a row offered no height`() {
    let panes = HStack(spacing: 0) {
      Text("a").frame(maxHeight: .infinity).border()
      Text("b\nc\nd").border()
    }
    let drawn = """
      ┌─┐┌─┐
      │a││b│
      │ ││c│
      │ ││d│
      └─┘└─┘
      """

    #expect(drawnText(ScrollView { panes }, columns: 7, rows: 7).hasPrefix(drawn))
    #expect(
      drawnText(ScrollView { VStack { panes } }, columns: 7, rows: 7).hasPrefix(drawn))
    #expect(drawnText(VStack { panes.wrap() }, columns: 6, rows: 7).hasPrefix(drawn))
  }

  @Test
  func `is as wide as the widest view of a column offered no width`() {
    let column = VStack {
      Text("a").frame(maxWidth: .infinity).border()
      Text("wide").border()
    }

    #expect(
      drawnText(ScrollView(.horizontal) { column }, columns: 9, rows: 6)
        .hasPrefix(
          """
          ┌────┐
          │a   │
          └────┘
          ┌────┐
          │wide│
          └────┘
          """))
  }

  @Test
  func `fills the width of a column`() {
    let screen = VStack {
      Text("a").frame(maxWidth: .infinity, alignment: .trailing)
      Text("b")
    }

    #expect(drawnText(screen, columns: 5, rows: 2) == "    a\nb")
  }

  @Test
  func `centers a message on the screen`() {
    let message = VStack(alignment: .center) {
      Text("Nothing here")
      Text("Go home")
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

    #expect(
      drawnText(message, columns: 18, rows: 6) == "\n\n   Nothing here\n     Go home\n\n")
  }

  @Test
  func `keeps a finite maximum on the other axis as a limit`() {
    let screen = VStack {
      Text("a").frame(maxWidth: .infinity, maxHeight: 3).border()
      Text("below")
    }

    #expect(
      drawnText(screen, columns: 6, rows: 7) == """
        ┌────┐
        │a   │
        └────┘
        below



        """)
  }

  @Test
  func `gives up rows before a neighbor that has a height of its own`() {
    let screen = VStack {
      Text("a\nb\nc\nd").frame(maxHeight: .infinity).border()
      Text("below")
    }

    #expect(
      drawnText(screen, columns: 5, rows: 4) == """
        ┌──┐
        │a…│
        └──┘
        below
        """)
  }

  @Test
  func `fills the pane of a split`() {
    let split = SplitView(.vertical, sizes: [1, 1]) {
      Text("a").frame(maxHeight: .infinity, alignment: .bottomLeading)
      Text("below")
    }

    #expect(
      drawnText(split, columns: 12, rows: 7) == """
        ╭──────────╮
        │          │
        │ a        │
        ├──────────┤
        │ below    │
        │          │
        ╰──────────╯
        """)
  }

  @Test
  func `scrolls a view taller than the pane of a split`() {
    let split = SplitView(.vertical, sizes: [1, 1]) {
      Text((1...9).map(String.init).joined(separator: "\n"))
        .frame(maxHeight: .infinity)
      Text("below")
    }
    let plain = SplitView(.vertical, sizes: [1, 1]) {
      Text((1...9).map(String.init).joined(separator: "\n"))
      Text("below")
    }

    #expect(
      drawnText(split, columns: 12, rows: 9) == drawnText(plain, columns: 12, rows: 9))
  }

  @Test
  func `leaves every other frame call its meaning`() {
    let cells = 2
    #expect(
      drawnText(
        HStack(spacing: 0) {
          Text("abcd").lineLimit(1).frame(maxWidth: 3)
          Text("abcd").lineLimit(1).frame(maxWidth: cells)
          Text("abcd").lineLimit(1).frame(maxWidth: .characters(2))
          Text("a").frame(minWidth: 2)
          Text("a").frame(maxWidth: .max)
          Text("a").frame(maxWidth: FrameLimit(cells))
        }, columns: 20, rows: 1) == "ab…a…a…a aa")
  }

  @Test
  func `takes the spare rows of a column`() {
    let views: [(name: String, view: any View)] = [
      (
        "beside a text",
        HStack {
          filler
          Text("b")
        }
      ),
      (
        "beside a button",
        HStack {
          filler
          Button("Go") {}
        }
      ),
      (
        "in a border, beside a fixed height",
        HStack {
          filler.border()
          Text("side").frame(height: 3)
        }
      ),
      (
        "beside a column",
        HStack {
          filler
          VStack {
            Text("b")
            Text("c")
          }
        }
      ),
      ("of three rows", Text("a").frame(minHeight: 3, maxHeight: .infinity)),
      ("of one row", Text("a").frame(minHeight: 1, maxHeight: .infinity)),
      (
        "in layers",
        ZStack {
          filler
          Text("b")
        }
      ),
      (
        "in a padded row",
        HStack {
          filler
          Text("b")
        }.padding(1).border()
      ),
      (
        "beside a divider",
        HStack {
          filler
          Divider()
          Text("b")
        }
      ),
      ("over a background", filler.background { Text("b") }.frame(minHeight: 1)),
      (
        "of views from a list",
        ForEach(["a"], id: \.self) { Text($0) }
          .frame(minHeight: 1, maxHeight: .infinity)
      ),
    ]
    for (name, view) in views {
      let screen = VStack {
        Text("top")
        AnyView(view)
        Text("foot")
      }
      #expect(row(of: "foot", in: screen) == 8, "\(name)")
    }
  }

  @Test
  func `leaves a row its height when it cannot fill there`() {
    func screen(_ view: some View) -> some View {
      VStack {
        Text("top")
        HStack {
          view
          Divider()
          Text("b")
        }
        Text("foot")
      }
    }

    #expect(row(of: "foot", in: screen(filler.frame(height: 2))) == 3)
    #expect(row(of: "foot", in: screen(Text("a").overlay { filler })) == 2)
    #expect(row(of: "foot", in: screen(Text("a").background { filler })) == 2)
    #expect(row(of: "foot", in: screen(ScrollView { filler }.frame(height: 1))) == 2)
    #expect(row(of: "foot", in: screen(HStack { filler }.wrap())) == 2)
    #expect(row(of: "foot", in: screen(HStack { filler.hidden(true) })) == 2)
    #expect(row(of: "foot", in: screen(HStack { filler.hidden(false) })) == 8)
  }

  @Test
  func `keeps one row of its view in a column that is too short`() {
    func screen(_ view: some View) -> some View {
      VStack {
        view.frame(maxHeight: .infinity)
        Text("1")
        Text("2")
        Text("3")
      }
    }

    #expect(drawnText(screen(Text("a")), columns: 3, rows: 3) == "a\n1\n2")
    #expect(drawnText(screen(Text("a\nb\nc")), columns: 3, rows: 4) == "a…\n1\n2\n3")
    #expect(drawnText(screen(EmptyView()), columns: 3, rows: 3) == "1\n2\n3")
  }

  /// The columns each box of `row`, drawn `columns` wide, takes in its first line.
  private func widths(_ row: some View, columns: Int) -> [Int] {
    drawnText(row, columns: columns, rows: 12)
      .split(separator: "\n", omittingEmptySubsequences: false)[0]
      .split(separator: " ").map(\.count)
  }

  private func pane(_ text: String, minWidth: Int? = nil) -> some View {
    Text(text).frame(minWidth: minWidth, maxWidth: .infinity).border()
  }

  @Test
  func `shares a row equally however long its texts are`() {
    let two = HStack(alignment: .top, spacing: 1) {
      pane("Inbox")
      pane(sentence)
    }
    #expect(widths(two, columns: 60).sorted() == [29, 30])
    #expect(widths(two, columns: 31) == [15, 15])
    #expect(widths(two, columns: 101) == [50, 50])

    let three = HStack(alignment: .top, spacing: 1) {
      pane("a")
      pane(sentence)
      pane("two words")
    }
    #expect(widths(three, columns: 62) == [20, 20, 20])
  }

  @Test
  func `shares what a least width leaves of a row`() {
    let row = HStack(alignment: .top, spacing: 1) {
      pane("a")
      pane("b", minWidth: 28)
      pane(sentence)
    }
    #expect(widths(row, columns: 62) == [15, 30, 15])
    #expect(widths(row, columns: 122) == [40, 40, 40])
  }

  @Test
  func `leaves a neighbor its own width when texts are long`() {
    let row = HStack(alignment: .top, spacing: 1) {
      pane(sentence)
      Text("at noon").border()
      pane("b")
    }
    #expect(widths(row, columns: 51) == [20, 9, 20])
  }

  @Test
  func `shares a row with a neighbor too long for it`() {
    let row = HStack(alignment: .top, spacing: 1) {
      pane("a")
      Text(sentence).border()
      pane(sentence)
    }
    let widths = widths(row, columns: 62)
    #expect(widths[0] == widths[2])
    #expect(widths[1] >= widths[0])
  }

  @Test
  func `leaves a row that wraps its own width`() {
    let row = HStack(alignment: .top, spacing: 1) {
      HStack(spacing: 1) {
        Text("owl")
        Text("hare")
        Text("fox").frame(maxWidth: .infinity)
      }
      .wrap()
      Text("notes").frame(maxWidth: .infinity).border()
    }
    let first = drawnText(row, columns: 24, rows: 4).split(separator: "\n")[0]
    #expect(first.hasPrefix("owl hare fox ┌"))
  }

  @Test
  func `leaves a neighbor its width when the view that fills is hidden`() {
    let row = HStack(alignment: .top, spacing: 1) {
      HStack(spacing: 1) {
        Text("owl and hare")
        Text("fox").frame(maxWidth: .infinity).hidden(true)
      }
      Text("notes").frame(maxWidth: .infinity).border()
    }
    #expect(drawnText(row, columns: 24, rows: 4).hasPrefix("owl and hare ┌"))
  }

  @Test
  func `leaves the spare columns to a neighbor that grows`() {
    let row = HStack(alignment: .top, spacing: 1) {
      pane("a")
      Text("b").grow()
      Text("c").border()
    }
    #expect(widths(row, columns: 20) == [3, 1, 3])
  }

  @Test
  func `shares a column equally unless a view needs more rows`() {
    func heights(_ lines: [Int], rows: Int) -> [Int] {
      let column = VStack {
        ForEach(lines.indices, id: \.self) { index in
          Text(Array(repeating: "x", count: lines[index]).joined(separator: "\n"))
            .frame(maxHeight: .infinity).border()
        }
      }
      let drawn = drawnText(column, columns: 5, rows: rows).split(separator: "\n")
      let tops = drawn.indices.filter { drawn[$0].hasPrefix("┌") }
      return zip(tops, tops.dropFirst() + [drawn.count]).map { $1 - $0 }
    }
    #expect(heights([1, 4], rows: 12) == [6, 6])
    #expect(heights([1, 7, 1], rows: 17) == [4, 9, 4])
    #expect(heights([1, 7], rows: 10) == [3, 7])
  }
}
