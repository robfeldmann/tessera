import TesseraCore
@_spi(Kinds) import TesseraLayout
import TesseraTerminalCore
import Testing

@testable @_spi(Kinds) import TesseraWidgets

@MainActor
@Suite
struct `A stack with the options hosts know` {
  @Test
  func `a stack is described by the options it was given and no others`() {
    let row = HStack(spacing: .sm) { EmptyView() }.stretchingChildren()
      .justify(.between).wrap().viewDescription
    #expect(row.role == "row")
    #expect(
      row.props == [
        "alignment": .name("stretch"), "spacing": .name("sm"),
        "justify": .name("between"), "wrap": .bool(true),
      ])
    let column = VStack(alignment: .trailing, spacing: .lg) { EmptyView() }
      .justify(.end).viewDescription
    #expect(column.role == "col")
    #expect(
      column.props == [
        "alignment": .name("trailing"), "spacing": .name("lg"), "justify": .name("end"),
      ])
    #expect(HStack { EmptyView() }.viewDescription.props.isEmpty)
    #expect(VStack { EmptyView() }.viewDescription.props.isEmpty)
  }

  @Test
  func `a plain row centers its children, a plain column starts them at the edge`() {
    let row = HStack {
      TextRows("a\nb\nc")
      Text("-")
    }
    #expect(drawnText(row, columns: 2, rows: 3) == "a\nb-\nc")
    let column = VStack {
      Text("abc")
      Text("-")
    }
    #expect(drawnText(column, columns: 3, rows: 2) == "abc\n-")
  }

  @Test
  func `a stack grows, wraps, and spreads its children`() {
    let grown = HStack(spacing: .none) {
      Text("a").grow()
      Text("b")
    }
    #expect(drawnText(grown, columns: 6, rows: 1) == "a    b")
    let spread = HStack(spacing: .none) {
      Text("a")
      Text("b")
    }
    .justify(.between)
    #expect(drawnText(spread, columns: 6, rows: 1) == "a    b")
    let wrapped = HStack(spacing: .xs) {
      Text("aaaa")
      Text("bbb")
      Text("c")
    }
    .wrap()
    #expect(drawnText(wrapped, columns: 8, rows: 2) == "aaaa bbb\nc")
  }

  @Test
  func `a row short of columns breaks between words`() {
    let picture = """
      13 active days · Less
      longest streak 13
      days
      """
    let named = HStack(alignment: .top) {
      Text("13 active days · longest streak 13 days")
      Text("Less")
    }
    let stack = HStack(alignment: .top, spacing: 0) {
      Text("13 active days · longest streak 13 days")
      Text("Less")
    }

    #expect(drawnText(named, columns: 24, rows: 3) == picture)
    #expect(drawnText(stack, columns: 24, rows: 3) == picture)
  }

  @Test
  func `words that do not all fit the row break before a child is lost`() {
    let row = HStack(spacing: 1) {
      Text("Save")
      Text("Open")
      Text("Quit")
      Text("Help")
    }
    let rows = drawnText(row, columns: 14, rows: 2)
    #expect(rows.contains("H"))
  }

  @Test
  func `a column short of rows cuts a long text and keeps the child after it`() {
    let picture = "a\nb\nc…\nend"

    let named = VStack {
      Text("a\nb\nc\nd\ne")
      Text("end")
    }
    let stack = VStack {
      Text("a\nb\nc\nd\ne")
      Text("end")
    }

    #expect(drawnText(named, columns: 6, rows: 4) == picture)
    #expect(drawnText(stack, columns: 6, rows: 4) == picture)
  }

  @Test
  func `a child that shows nothing takes no gap`() {
    let row = HStack(spacing: 2) {
      Text("a")
      Text("gone").hidden(true)
      Text("b")
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "a  b")
  }

  @Test
  func `a greatest height of half the column is half of it once`() {
    let column = VStack {
      Text((1...30).map(String.init).joined(separator: "\n"))
        .frame(maxHeight: .fraction(0.5))
      Text("end")
    }
    let rows = drawnText(column, columns: 6, rows: 20).split(separator: "\n")
    #expect(rows.count == 11)
    #expect(rows.last == "end")
  }

  @Test(arguments: [30, 26, 24, 20, 16])
  func `a padded or bordered address breaks and leaves room for the text after it`(
    columns: Int
  ) {
    let address = "https://example.com/a/b"
    let padded = HStack(alignment: .top, spacing: 1) {
      Text(address).padding(1)
      Text("Status")
    }
    let bordered = HStack(alignment: .top, spacing: 1) {
      Text(address).border()
      Text("Status")
    }
    #expect(drawnText(padded, columns: columns, rows: 7).contains("Status"))
    #expect(drawnText(bordered, columns: columns, rows: 7).contains("Status"))
  }

  @Test(arguments: [26, 20])
  func `padded columns leave room for the text after them`(columns: Int) {
    let row = HStack(alignment: .top, spacing: 1) {
      VStack {
        Text("first/long/path")
        Text("one")
      }
      .padding(1)
      VStack {
        Text("second/long/path")
        Text("two")
      }
      .padding(1)
      Text("ok")
    }
    #expect(drawnText(row, columns: columns, rows: 7).contains("ok"))
  }

  @Test(arguments: [(7, "S O Q H"), (6, "Sa O Q"), (5, "S O Q")])
  func `a row too short for a cell of each child keeps the first ones`(
    columns: Int, first: String
  ) {
    let row = HStack(alignment: .top, spacing: 1) {
      Text("Save")
      Text("Open")
      Text("Quit")
      Text("Help")
    }
    let rows = drawnText(row, columns: columns, rows: 4).split(separator: "\n")
    #expect(rows.first.map(String.init) == first)
  }

  @Test(arguments: [(9, "w  │  box"), (8, "wor  box")])
  func `a text left no cells does not push the box after it off the row`(
    columns: Int, first: String
  ) {
    let row = HStack(alignment: .top, spacing: 2) {
      Text("words")
      Divider()
      Text("box").frame(width: 3)
    }
    let rows = drawnText(row, columns: columns, rows: 5).split(separator: "\n")
    #expect(rows.first.map(String.init) == first)
  }

  @Test(arguments: [
    (20, "a longer… leftright"), (16, "a… leftright"), (14, "a… leftright"),
    (12, "a lo… le…ri…"),
  ])
  func `a nested row that fills is cut beside a long label as one that does not`(
    columns: Int, picture: String
  ) {
    func row(grows: Bool) -> some View {
      HStack(spacing: .xs) {
        Text("a longer title here")
        HStack(spacing: .none) {
          Text("left").grow(grows ? 1 : 0)
          Text("right")
        }
      }
    }
    #expect(drawnText(row(grows: true), columns: columns, rows: 1) == picture)
    #expect(drawnText(row(grows: false), columns: columns, rows: 1) == picture)
  }

  @Test
  func `a column shares out the height its frame gives it`() {
    let picture = "a\n\n\n\nb"
    let grown = VStack {
      Text("a").grow()
      Text("b")
    }
    let spread = VStack {
      Text("a")
      Text("b")
    }
    .justify(.between)
    #expect(shown(grown.frame(height: 5), columns: 3, rows: 8) == picture)
    #expect(shown(grown.frame(minHeight: 5), columns: 3, rows: 8) == picture)
    #expect(shown(grown.frame(minHeight: .lines(5)), columns: 3, rows: 8) == picture)
    #expect(shown(spread.frame(height: 5), columns: 3, rows: 8) == picture)
    #expect(shown(spread.frame(minHeight: 5), columns: 3, rows: 8) == picture)
    #expect(shown(spread.frame(minHeight: .lines(5)), columns: 3, rows: 8) == picture)
    // A height that is only offered is not shared out.
    #expect(shown(grown, columns: 3, rows: 8) == "a\nb")
    #expect(shown(spread, columns: 3, rows: 8) == "a\nb")
  }

  @Test
  func `a column that grows fills only a height its own column is given`() {
    let column = VStack {
      VStack { Text("a") }.border().grow()
      Text("b")
    }
    let filled = "┌─┐\n│a│\n│ │\n└─┘\nb"
    #expect(shown(column.frame(height: 5), columns: 3, rows: 8) == filled)
    #expect(shown(column.frame(minHeight: .lines(5)), columns: 3, rows: 8) == filled)
    #expect(shown(column, columns: 3, rows: 8) == "┌─┐\n│a│\n└─┘\nb")
    // Nor does a bound that is a fraction of the height offered.
    let bounded = VStack {
      VStack { Text("a") }.border().frame(maxHeight: .fraction(0.75)).grow()
      Text("b")
    }
    #expect(shown(bounded, columns: 3, rows: 8) == "┌─┐\n│a│\n└─┘\nb")
  }

  @Test
  func `a view that scrolls sideways passes on the height it is given`() {
    let view = ScrollView(.horizontal) {
      VStack {
        Text("T")
        VStack { Text("a") }.border().grow()
        Text("q")
      }
    }
    let framed = view.frame(minHeight: .fraction(1))
    #expect(shown(view, columns: 3, rows: 7) == "T\n┌─┐\n│a│\n└─┘\nq")
    #expect(shown(framed, columns: 3, rows: 7) == "T\n┌─┐\n│a│\n│ │\n│ │\n└─┘\nq")
    // The mark of what is out of sight takes the last row.
    let cut = shown(framed, columns: 2, rows: 7).split(separator: "\n")
    #expect(cut.count == 7)
    #expect(cut.prefix(6) == ["T", "┌─", "│a", "│", "└─", "q"])
  }

  @Test
  func `a child that grows takes the spare rows before a spacer`() {
    let column = VStack {
      Text("a").grow()
      Text("m")
      Spacer()
      Text("b")
    }
    #expect(shown(column.frame(height: 6), columns: 3, rows: 8) == "a\n\n\n\nm\nb")
  }

  @Test
  func `a spacer takes no share of a length that is too short`() {
    let column = VStack {
      Spacer()
      Text("a longer title here")
      Text("a longer title here")
    }
    #expect(
      drawnText(column, columns: 8, rows: 4) == "a longer\ntitle…\na longer\ntitle…")
    let row = HStack(spacing: 1) {
      Spacer()
      Text("13 active days")
      Text("two words").frame(width: 9)
    }
    #expect(
      shown(ZStack { row }, columns: 24, rows: 2) == "     13 active two words\n     days"
    )
  }

  @Test(arguments: [20, 21, 22, 23, 24])
  func `a spacer takes what wrapped text leaves`(columns: Int) {
    let row = HStack(alignment: .top, spacing: 1) {
      Text("a longer title here")
      Spacer()
      Text("Save")
    }
    let title = "a longer title"
    let spaces = String(repeating: " ", count: columns - title.count - 4)
    #expect(shown(row, columns: columns, rows: 2) == title + spaces + "Save\nhere")
  }

  @Test(arguments: ["One", "One two"])
  func `a row in a row fills by its spacer, whether or not its words break`(label: String)
  {
    let row = HStack(spacing: 1) {
      Text("Status")
      HStack(spacing: 1) {
        Text(label)
        Spacer()
        Text("Save")
      }
    }
    let spaces = String(repeating: " ", count: 30 - 7 - label.count - 4)
    #expect(shown(row, columns: 30, rows: 1) == "Status " + label + spaces + "Save")
  }

  @Test(arguments: [22, 26, 27])
  func `a bordered label keeps its width beside a word that breaks`(columns: Int) {
    let row = HStack(alignment: .top, spacing: 1) {
      Text("ok").border()
      Text("https://example.com/a/b")
    }
    #expect(shown(row, columns: columns, rows: 5).contains("│ok│"))
  }

  @Test
  func `a frame gives its height through what stands between it and the column`() {
    let column = VStack {
      Text("a").grow()
      Text("b")
    }
    #expect(
      shown(column.padding(1).frame(height: 6), columns: 5, rows: 8)
        == "\n a\n\n\n b")
    #expect(
      shown(ZStack { column }.frame(height: 4), columns: 5, rows: 8) == "a\n\n\nb")
  }

  @Test
  func `a column that neither grows nor is justified stands where its frame aligns it`() {
    let column = VStack {
      Text("a")
      Text("b")
    }
    .frame(height: 4, alignment: .bottomLeading)
    #expect(shown(ZStack { column }, columns: 3, rows: 6) == "\n\na\nb")
  }

  @Test
  func `a rule and a spacer in a row or a column run by its axis`() {
    let row = HStack(spacing: .none) {
      Text("a\nb")
      Divider()
      Text("c")
    }
    .stretchingChildren()
    #expect(shown(row, columns: 6, rows: 2) == "a│c\nb│")
    let column = VStack {
      Text("a")
      Spacer()
      Text("b")
    }
    #expect(shown(column, columns: 3, rows: 5) == "a\n\n\n\nb")
  }

  @Test
  func `a row beside a divider keeps its height in a column with rows to spare`() {
    let column = VStack {
      Text("Title")
      HStack {
        Text("a")
        Divider()
        Text("b")
      }
      Text("end")
    }
    #expect(shown(column, columns: 8, rows: 6) == "Title\na│b\nend")
  }

  @Test
  func `a bordered label beside a text of higher priority shows more than a corner`() {
    let row = HStack(alignment: .top, spacing: 1) {
      Text("https://example.com/a/b").layoutPriority(2)
      Text("two words").border()
    }
    #expect(shown(row, columns: 14, rows: 6).hasPrefix("https://ex ┌─┐\n"))
  }

  @Test
  func `a child that does not shrink keeps its own length beside spare room`() {
    let row = HStack(spacing: 1) {
      Text("a")
      Gauge(value: 0.5).shrink(0)
      Text("b")
    }
    #expect(shown(row, columns: 20, rows: 1) == "a ████░░░░ b")
  }

  @Test(arguments: [
    (
      24,
      """
      Downloading packages │ scrolled
      Status               │ scrolled
                           │ scroll
      """
    ),
    (
      60,
      """
      Downloading │ scrolled scrolled█
      packages    │ scrolled scrolled█
      Status      │ scrolled scrolled│
      """
    ),
  ])
  func `a label leaves a short scrolled text the rest and shares with a long one`(
    length: Int, drawing: String
  ) {
    let row = HStack(spacing: 1) {
      VStack {
        Text("Downloading packages")
        Text("Status")
      }
      Divider()
      ScrollView {
        Text(String(String(repeating: "scrolled ", count: 7).prefix(length)))
      }
    }
    #expect(shown(row, columns: 32, rows: 3) == drawing)
  }

  @Test
  func `a text keeps its words beside a child that fills and holds none`() {
    let column = VStack {
      HStack(spacing: 1) {
        Text("https://example.com/a/b")
        Bar()
      }
      Text("next")
    }
    #expect(shown(column, columns: 24, rows: 2) == "https://example.com/a/b\nnext")
  }

  @Test
  func `a bordered text keeps its ring beside a text that must wrap`() {
    let row = HStack(spacing: 0) {
      Text("ok").border()
      Text("Status")
    }
    #expect(shown(row, columns: 8, rows: 3) == "┌──┐Stat\n│ok│us\n└──┘")
  }

  @Test
  func `a column in a short row keeps its words beside a text that wraps`() {
    let picture = """
      alp bet
      hab abe ▐ok▌
      et  ta
      so… b
      """
    let named = HStack(spacing: .xs) {
      Text("alphabet soup")
      VStack {
        Text("betabeta")
        Text("b")
      }
      Badge("ok")
    }
    #expect(shown(named, columns: 12, rows: 4) == picture)

    let stacks = HStack(alignment: .center, spacing: 1) {
      Text("alphabet soup")
      VStack {
        Text("betabeta")
        Text("b")
      }
      Badge("ok")
    }
    #expect(shown(stacks, columns: 12, rows: 4) == picture)

    let stretching = HStack(spacing: .xs) {
      Text("alphabet soup")
      VStack {
        Text("betabeta")
        Text("b")
      }
      .stretchingChildren()
      Badge("ok")
    }
    #expect(shown(stretching, columns: 12, rows: 4) == picture)
  }

  @Test
  func `views of one line keep a cell beside a text that wraps`() {
    let badges = HStack(spacing: .xs) {
      Badge("one")
      Text("alpha beta gamma delta")
      Badge("two")
    }
    #expect(
      shown(badges, columns: 10, rows: 4) == """
            al
        ▐…▌ ph ▐…▌
            a
            b…
        """)
    let lines = HStack(spacing: .xs) {
      Text("one line").lineLimit(1)
      Text("alpha beta gamma delta")
      Text("last line").lineLimit(1)
    }
    #expect(
      shown(lines, columns: 8, rows: 4) == """
           al
        o… ph l…
           a
           b…
        """)
  }

  @Test
  func `a view of one line goes before a sibling of a higher priority is cut`() {
    let row = HStack(spacing: .xs) {
      Text("one line").lineLimit(1).layoutPriority(-1)
      Text("alpha")
    }
    #expect(shown(row, columns: 6, rows: 2) == " alpha")
  }

  @Test(arguments: [
    (10, "Uns\nave ▐Save▌\nd…"),
    (8, "U\nn ▐Save▌\n…"),
    (7, "▐Save▌"),
    (6, "▐Save▌"),
  ])
  func `a text gives way to a button that fits the row`(columns: Int, picture: String) {
    let row = HStack(spacing: .xs) {
      Text("Unsaved changes")
      Button("Save") {}
    }
    #expect(shown(row, columns: columns, rows: 3) == picture)
  }

  @Test(arguments: [
    (16, "▐Save▌ ▐Discard▌"),
    // Both do not fit, so the first stays whole and the last is cut.
    (12, "U\nn ▐Save▌ ▐Di\n…"),
  ])
  func `a text gives way to the buttons that fit the row together`(
    columns: Int, picture: String
  ) {
    let row = HStack(spacing: .xs) {
      Text("Unsaved changes")
      Button("Save") {}
      Button("Discard") {}
    }
    #expect(shown(row, columns: columns, rows: 3) == picture)
  }

  @Test(arguments: [
    (12, "… ▐No▌ ▐Yes▌"),
    (10, "▐No▌ ▐Yes▌"),
  ])
  func `a text gives way to buttons in a row of their own`(columns: Int, picture: String)
  {
    let toolbar = HStack(spacing: 1) {
      Text("Unsaved changes")
      Spacer()
      HStack(spacing: 1) {
        Button("No") {}
        Button("Yes") {}
      }
    }
    #expect(shown(toolbar, columns: columns, rows: 1) == picture)
  }

  @Test(arguments: [
    (9, "U… ▐Save▌"),
    (8, "… ▐Save▌"),
    (7, "▐Save▌"),
    (6, "▐Save▌"),
  ])
  func `a nested row lets its own text go before its button is cut`(
    columns: Int, picture: String
  ) {
    let row = HStack(spacing: 1) {
      Text("Unsaved changes")
      HStack(spacing: 1) {
        Text("now")
        Button("Save") {}
      }
    }
    #expect(shown(row, columns: columns, rows: 1) == picture)
  }

  @Test
  func `a nested row lets its own text go before a button after it is cut`() {
    let row = HStack(spacing: 1) {
      HStack(spacing: 1) {
        Button("Save") {}
        Text("now")
      }
      Button("No") {}
    }
    #expect(shown(row, columns: 12, rows: 1) == "▐Save▌ ▐No▌")
  }

  @Test
  func `a child past the edge of a row does not make the row taller`() {
    let page = VStack {
      HStack(spacing: 2) {
        Button("Save") {}
        VStack {
          Text("one")
          Text("two")
          Button("Discard") {}
          Text("four")
          Text("five")
        }
      }
      Text("ok")
    }
    #expect(shown(page, columns: 8, rows: 2) == "▐Save▌\nok")
  }

  @Test
  func `a badge gives way to a sibling of higher priority as a text does`() {
    let badge = HStack(spacing: 1) {
      Text("Status").layoutPriority(1)
      Badge("new")
    }
    #expect(shown(badge, columns: 8, rows: 1) == "Status ▐")
    let badges = HStack(spacing: 1) {
      Badge("new")
      Text("Alpha")
      Badge("12").layoutPriority(1)
    }
    #expect(shown(badges, columns: 8, rows: 1) == "▐ … ▐12▌")
  }

  @Test
  func `a badge keeps its label before a sibling of lower priority keeps its words`() {
    func row(_ badgePriority: Int, _ textPriority: Int) -> some View {
      HStack(alignment: .top, spacing: 2) {
        VStack { Text("Alpha") }.layoutPriority(textPriority)
        Badge("new").layoutPriority(badgePriority)
        HStack(alignment: .top, spacing: 0) {
          Text("bravo")
          Text("Charlie runs")
        }
      }
    }
    #expect(shown(row(2, 1), columns: 24, rows: 3).contains("▐new▌"))
    #expect(shown(row(1, 1), columns: 24, rows: 3).contains("▐new▌"))
    #expect(shown(row(0, 0), columns: 24, rows: 3).contains("▐…▌"))
  }

  @Test(arguments: [
    (19, "Title ▐mid▌ alphabe\n            t soup"),
    (17, "Title ▐mid▌ alpha\n            bet\n            soup"),
    (15, "Title ▐mid▌ alp\n            hab\n            et…"),
  ])
  func `a badge keeps its label between a higher and a lower priority`(
    columns: Int, picture: String
  ) {
    let row = HStack(alignment: .top, spacing: 1) {
      Text("Title").layoutPriority(2)
      Badge("mid").layoutPriority(1)
      Text("alphabet soup")
    }
    #expect(shown(row, columns: columns, rows: 3) == picture)
  }

  @Test(arguments: [
    (13, "▐in review▌ a\n            l\n            …"),
    (12, "▐in revi…▌ a\n           l\n           …"),
    (11, "▐in rev…▌ a\n          l\n          …"),
  ])
  func `a badge that outranks a text gives up only the cells the text needs`(
    columns: Int, picture: String
  ) {
    let row = HStack(alignment: .top, spacing: 1) {
      Badge("in review").layoutPriority(1)
      Text("alphabet soup")
    }
    #expect(shown(row, columns: columns, rows: 3) == picture)
  }

  @Test
  func `a one-line text cut after a word leaves the rest of its room to a sibling`() {
    let row = HStack(alignment: .top, spacing: 1) {
      Text("Quarterly report").lineLimit(1).layoutPriority(1)
      Text("alphabet soup here")
    }
    #expect(shown(row, columns: 14, rows: 1) == "Quarterly… al…")
    #expect(
      shown(row, columns: 14, rows: 3)
        == "Quarterly… alp\n           hab\n           et…")
  }

  @Test(arguments: [0, 1])
  func `a strut with no width at the end of a row gives it its height`(spacing: Int) {
    let page = VStack {
      HStack(spacing: spacing) {
        Text("abc")
        Text("").frame(width: 0, height: 3)
      }
      Text("below")
    }
    #expect(shown(page, columns: 12, rows: 5) == "\nabc\n\nbelow")
  }

  @Test
  func `a spacer strut gives a row its height when the text fills the width`() {
    let page = VStack {
      HStack(alignment: .top) {
        Text("abc")
        Spacer(minLength: 0).frame(height: 3)
      }
      Text("end")
    }
    #expect(shown(page, columns: 3, rows: 5) == "abc\n\n\nend")
  }

  @Test
  func `a text after the last button leaves a row that has no cell for it`() {
    let row = HStack(spacing: 1) {
      Text("3")
      Button("Save") {}
      Text("of")
      Text("9")
    }
    #expect(shown(row, columns: 11, rows: 1) == "3 ▐Save▌ of")
  }

  @Test(arguments: [
    (18, 1, "Unsaved changes D…"),
    (16, 1, "Unsaved changes"),
    (16, 0, "Unsaved… Downlo…"),
  ])
  func `a column of one row takes no more from a text than its own text would`(
    columns: Int, priority: Int, picture: String
  ) {
    let plain = HStack(spacing: 1) {
      Text("Unsaved changes").layoutPriority(priority)
      Text("Downloading now")
    }
    #expect(shown(plain, columns: columns, rows: 1) == picture)
    let column = HStack(spacing: 1) {
      Text("Unsaved changes").layoutPriority(priority)
      VStack { Text("Downloading now") }
    }
    #expect(shown(column, columns: columns, rows: 1) == picture)
  }

  @Test
  func `a column that leaves out nothing to read has no mark`() {
    let empty = HStack {
      VStack(spacing: 1) {
        Text("7")
        Text("")
      }
      Text(" items")
    }
    #expect(shown(empty, columns: 12, rows: 2) == "7 items")
    let spacer = HStack(alignment: .top) {
      VStack(spacing: 1) {
        Text("Status")
        Spacer(minLength: 1).layoutPriority(1)
      }
      Text(":")
    }
    #expect(shown(spacer, columns: 12, rows: 1) == "Status:")
    #expect(shown(spacer, columns: 12, rows: 2) == "Status:")
  }

  @Test
  func `a mark never takes the place of a text's only character`() {
    let row = HStack(alignment: .top) {
      VStack {
        Text("7")
        Text("8")
      }
      Text(" items")
    }
    #expect(shown(row, columns: 12, rows: 1) == "7 items")
  }

  @Test
  func `spacers and later texts leave a short row before the first text does`() {
    let row = HStack(spacing: .xs) {
      Text("Name")
      Text("State").grow()
      Spacer()
      Button("Save") {}
    }
    #expect(shown(row, columns: 9, rows: 1) == "N… ▐Save▌")
  }

  @Test
  func `a column in a row marks a card it leaves too few rows`() {
    let row = HStack {
      VStack {
        Card("T") {
          Text("aa")
          Text("bb")
          Text("cc")
        }
        Text("dd")
      }
      Text("s")
    }
    #expect(shown(row, columns: 14, rows: 1) == "dd…          s")
    #expect(
      shown(row, columns: 14, rows: 2) == """
        ╭            s
        dd…
        """)
    #expect(
      shown(row, columns: 14, rows: 3) == """
        ╭─ T ───────╮
        ╰───────────╯s
        dd…
        """)
  }

  @Test
  func `a column marks a scroll view only where it has no row for it`() {
    let row = HStack(alignment: .top) {
      VStack {
        ScrollView { ForEach(0..<9, id: \.self) { Text("row \($0)") } }
        Text("end")
      }
      Text("s")
    }
    #expect(shown(row, columns: 12, rows: 1) == "end…       s")
    #expect(
      shown(row, columns: 12, rows: 3) == """
        row 0     █s
        row 1     │
        end
        """)
  }

  @Test
  func `a short view that fills its height keeps its rows beside a long one`() {
    let short = Filling(name: "s", count: 2)
    let long = Filling(name: "l", count: 20)
    #expect(
      shown(
        VStack {
          short
          long
        }, columns: 4, rows: 6) == "s0\ns1\nl0\nl1\nl2\nl3")
    #expect(
      shown(
        VStack {
          long
          short
        }, columns: 4, rows: 6) == "l0\nl1\nl2\nl3\ns0\ns1")
    let capped = VStack {
      short.frame(maxHeight: .lines(3))
      long
    }
    #expect(shown(capped, columns: 4, rows: 6) == "s0\ns1\nl0\nl1\nl2\nl3")
    let boxed = VStack {
      short.border()
      long.border()
    }
    #expect(
      shown(boxed, columns: 4, rows: 9) == """
        ┌──┐
        │s0│
        │s1│
        └──┘
        ┌──┐
        │l0│
        │l1│
        │l2│
        └──┘
        """)
  }

  @Test
  func `a footer under a view that fills its height stays on the last row`() {
    let long = Filling(name: "l", count: 20)
    let parted = VStack {
      long
      Spacer()
      Text("foot")
    }
    #expect(shown(parted, columns: 4, rows: 5) == "l0\nl1\nl2\nl3\nfoot")
    let capped = VStack {
      long
      Filling(name: "s", count: 2).frame(maxHeight: .lines(4))
      Text("foot")
    }
    #expect(shown(capped, columns: 4, rows: 6) == "l0\nl1\nl2\ns0\ns1\nfoot")
  }

  /// The text `view` draws, without the empty rows under it.
  @Test
  func `a stack aligns its children in its own size on a larger screen`() {
    #expect(shown(HStack { Text("a") }, columns: 9, rows: 3) == "a")
    #expect(shown(HStack(alignment: .bottom) { Text("a") }, columns: 9, rows: 3) == "a")
    let row = HStack {
      TextRows("a\nb\nc")
      Text("-")
    }
    #expect(shown(row, columns: 9, rows: 7) == "a\nb-\nc")
    let centered = VStack(alignment: .center) {
      Text("abc")
      Text("-")
    }
    #expect(shown(centered, columns: 9, rows: 3) == "abc\n -")
    let trailing = VStack(alignment: .trailing) {
      Text("abc")
      Text("-")
    }
    #expect(shown(trailing, columns: 9, rows: 3) == "abc\n  -")
    let stretched = HStack(spacing: .xs) {
      VStack {
        Text("a")
        Text("b")
      }
      .justify(.between)
      TextRows("1\n2\n3")
    }
    .stretchingChildren()
    #expect(shown(stretched, columns: 9, rows: 6) == "a 1\n  2\nb 3")
  }

  @Test
  func `a stack a view hands more than it answered aligns in its own size`() {
    let row = HStack { Text("a") }
    // A frame places the row by its own alignment.
    let top = VStack { row.frame(height: 3, alignment: .topLeading) }
    #expect(shown(top, columns: 9, rows: 5) == "a")
    let middle = VStack { row.frame(height: 3, alignment: .leading) }
    #expect(shown(middle, columns: 9, rows: 5) == "\na")
    let bottom = VStack { row.frame(height: 3, alignment: .bottomLeading) }
    #expect(shown(bottom, columns: 9, rows: 5) == "\n\na")
    #expect(shown(_Stacked { row }, columns: 9, rows: 3) == "a")
    #expect(shown(ScrollView { row }, columns: 9, rows: 3) == "a")
    #expect(shown(List { row }, columns: 9, rows: 3) == "a")
    #expect(shown(Holder { row }, columns: 9, rows: 3) == "a")
    let pile = ZStack(alignment: .topLeading) {
      Text(" \n \n ")
      row
    }
    #expect(shown(pile, columns: 9, rows: 3) == "a")
    let page = Spacer().frame(width: 9, height: 3)
    #expect(
      shown(page.background(alignment: .topLeading) { row }, columns: 9, rows: 3) == "a")
    #expect(
      shown(page.overlay(alignment: .bottomLeading) { row }, columns: 9, rows: 3)
        == "\n\na")
    #expect(shown(Layered { row }, columns: 1, rows: 3) == "a")
  }

  @Test
  func `a child that fills the screen makes the row as tall as the screen`() {
    let row = HStack {
      Text("a")
      Filling(name: "b", count: 3)
    }
    #expect(shown(row, columns: 4, rows: 3) == " b0\nab1\n b2")
  }

  private func shown(_ view: some View, columns: Int, rows: Int) -> String {
    let text = drawnText(view, columns: columns, rows: rows)
    return String(text.reversed().drop { $0 == "\n" }.reversed())
  }
}

/// One column wide by itself, and as wide as it is offered.
private struct Bar: LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write(
      String(repeating: "=", count: region.bounds.size.columns),
      at: TerminalPosition(column: 0, row: 0))
  }
}

/// `count` numbered lines by itself, and as tall as it is offered, as a scroll view is.
private struct Filling: LeafView {
  let name: String
  let count: Int

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 3, rows: proposal.height ?? count)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    for row in 0..<min(count, region.bounds.size.rows) {
      region.write("\(name)\(row)", at: TerminalPosition(column: 0, row: row))
    }
  }
}

/// A view whose body is another view, as a program's own views are.
private struct Holder<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    content
  }
}

/// An empty page under an open layer that holds `content`, at the top of the screen.
private struct Layered<Content: View>: DescribedView {
  @ViewBuilder let content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "program")
  }

  var body: some View {
    Spacer().layer(
      isOpen: true, policy: .exclusive, placement: .screen(.top),
      closeEvent: { _ in DescribedEvent(name: "close") }, content: { content })
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}
