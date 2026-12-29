import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable @_spi(Kinds) import TesseraWidgets

/// Thirty rows, each its own number.
@MainActor private var long: some View {
  TextRows((1...30).map { "n\($0)" }.joined(separator: "\n"))
}

/// `long` in at most half of the rows it is offered.
@MainActor private var half: some View {
  long.frame(maxHeight: .fraction(0.5))
}

/// The rows of `long` that `view` shows on a screen of 20.
@MainActor
private func shown(_ view: some View) -> Int {
  drawnText(view, columns: 20, rows: 20)
    .split(separator: "\n")
    .count { $0.contains(#/n\d/#) }
}

@MainActor
@Suite
struct `A fraction is of what the parent offers, once` {
  @Test
  func `in a parent that offers all it has`() {
    #expect(shown(half) == 10)
    #expect(shown(HStack { half }) == 10)
    #expect(shown(HStack(alignment: .stretch) { half }) == 10)
    #expect(
      shown(
        HStack {
          half
          Text("a")
        }) == 10)
    #expect(shown(VStack { half }) == 10)
    #expect(
      shown(
        VStack {
          half
          Text("a")
        }) == 10)
    #expect(shown(ZStack { half }) == 10)
    #expect(
      shown(
        ZStack {
          Text("a")
          half
        }) == 10)
    #expect(shown(ViewThatFits { half }) == 10)
    #expect(shown(half.background { Text("a") }) == 10)
    #expect(shown(TextRows("aaaa").frame(height: 20).overlay { half }) == 10)
  }

  @Test
  func `in a parent that keeps some of it`() {
    #expect(shown(half.padding(1)) == 9)
    #expect(shown(half.border()) == 9)
    #expect(shown(ZStack { half.padding(1) }) == 9)
    #expect(shown(HStack { half.padding(1) }) == 9)
    #expect(
      shown(
        VStack {
          half.padding(1)
          Text("a")
        }) == 9)
    #expect(shown(Card("Log") { half }) == 9)
    #expect(shown(Box(title: "Log") { half }) == 9)
    #expect(shown(half.frame(height: 16)) == 8)
    #expect(shown(ZStack { half }.frame(maxHeight: 16)) == 8)
  }

  @Test
  func `in another fraction`() {
    #expect(shown(ZStack { half }.frame(maxHeight: .fraction(0.5))) == 5)
    #expect(shown(VStack { half }.frame(maxHeight: .fraction(0.5))) == 5)
    #expect(
      shown(
        VStack {
          VStack {
            half
            Text("a")
          }.frame(maxHeight: .fraction(0.5))
        }) == 5)
    #expect(shown(half.padding(1).frame(maxHeight: .fraction(0.5))) == 4)
  }

  @Test
  func `in a child cut to fewer rows than its own fraction`() {
    // Of 20 rows the text takes two, so what is in the child is of the 18 it is cut to.
    #expect(
      shown(
        VStack {
          Text("a\na").layoutPriority(1)
          VStack { long.frame(minHeight: .lines(100), maxHeight: .fraction(1)) }
            .padding(1)
            .frame(minHeight: .fraction(1), maxHeight: .fraction(1))
        }) == 16)
  }

  @Test
  func `a least height takes no more than is offered`() {
    #expect(
      drawnText(
        VStack {
          Card("Log") { Text("one").frame(minHeight: .fraction(1)) }
          Text("under")
        }, columns: 20, rows: 20
      ).split(separator: "\n", omittingEmptySubsequences: false)[3].contains("under"))
  }

  @Test
  func `in a parent that offers no height it bounds nothing`() {
    #expect(shown(ScrollView { half }) == 20)
    #expect(shown(ScrollView { ZStack { half } }) == 20)
    #expect(shown(ScrollView { half.padding(1) }) == 19)
    // The body of an overlay scrolls, between the two rows of its edges.
    #expect(shown(Overlay("Log", size: .sm) { half }) == 18)
  }

  @Test
  func `in a pane, and beside a taller sibling`() {
    // Each of the two panes has five rows.
    #expect(
      shown(
        SplitView(.vertical) {
          half
          Text("a")
        }) == 2)
    #expect(
      shown(
        HStack {
          half
          TextRows((1...20).map { _ in "a" }.joined(separator: "\n"))
        }) == 10)
  }

  @Test
  func `a scroll view in one stops at its content`() {
    /// The rows a scroll view of `count` rows takes above a text, of 20.
    func rows(_ count: Int, limit: Extent?) -> Int {
      let content = TextRows((1...count).map { "n\($0)" }.joined(separator: "\n"))
      let lines = drawnText(
        VStack {
          if let limit {
            ScrollView { content }.frame(maxHeight: limit)
          } else {
            ScrollView { content }
          }
          Text("under")
        }, columns: 20, rows: 20
      ).split(separator: "\n", omittingEmptySubsequences: false)
      return lines.firstIndex { $0.contains("under") } ?? -1
    }
    #expect(rows(3, limit: .fraction(0.5)) == 3)
    #expect(rows(30, limit: .fraction(0.5)) == 10)
    #expect(rows(3, limit: .lines(10)) == 3)
    #expect(rows(30, limit: .lines(10)) == 10)
    #expect(rows(3, limit: nil) == 19)
  }

  @Test
  func `along a row as down a column`() {
    let wide = Text(String(repeating: "x", count: 30)).lineLimit(1)
      .frame(maxWidth: .fraction(0.5))
    func columns(_ view: some View) -> Int {
      drawnText(view, columns: 20, rows: 5).count { $0 != " " && $0 != "\n" }
    }
    #expect(columns(wide) == 10)
    #expect(columns(ZStack { wide }) == 10)
    #expect(columns(wide.padding(1)) == 9)
    #expect(columns(HStack { wide.padding(1) }) == 9)
    #expect(columns(VStack { wide }) == 10)
  }
}
