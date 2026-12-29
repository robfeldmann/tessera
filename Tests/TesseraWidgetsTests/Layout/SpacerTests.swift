import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite
struct `Fixed spacer drawing` {
  private struct Lettered: View {
    var body: some View {
      Text("a")
      Spacer(.lg)
      Text("b")
    }
  }

  /// The rows between two lines of text in a column with a spacer between them.
  private func rows(_ spacer: Spacer) -> Int {
    let drawn = drawnText(
      VStack(spacing: .none) {
        Text("above")
        spacer
        Text("below")
      },
      columns: 20, rows: 8
    )
    let lines = drawn.split(separator: "\n", omittingEmptySubsequences: false)
    return (lines.firstIndex { $0 == "below" } ?? 0) - 1
  }

  /// The columns between two letters in a row with a spacer between them.
  private func columns(_ spacer: Spacer) -> Int {
    let line = drawnText(
      HStack(spacing: .none) {
        Text("a")
        spacer
        Text("b")
      },
      columns: 20, rows: 1
    )
    return line.count - 2
  }

  @Test
  func `in a column it is as many blank rows as its size gives`() {
    #expect(Spacing.allCases.count == 5)
    #expect(rows(Spacer(Spacing.none)) == 0)
    #expect(rows(Spacer(.xs)) == 0)
    #expect(rows(Spacer(.sm)) == 1)
    #expect(rows(Spacer(.md)) == 1)
    #expect(rows(Spacer(.lg)) == 2)
  }

  @Test
  func `in a row it is as many blank columns as its size gives`() {
    #expect(columns(Spacer(Spacing.none)) == 0)
    #expect(columns(Spacer(.xs)) == 1)
    #expect(columns(Spacer(.sm)) == 2)
    #expect(columns(Spacer(.md)) == 3)
    #expect(columns(Spacer(.lg)) == 4)
  }

  @Test
  func `in a row it takes no row`() {
    let drawn = drawnText(
      VStack(spacing: .none) {
        HStack(spacing: .none) {
          Text("a")
          Spacer(.lg)
          Text("b")
        }
        Text("below")
      },
      columns: 12, rows: 3
    )
    #expect(drawn == "a    b\nbelow\n")
  }

  @Test
  func `of no size it takes no gap either, in a row or in a column`() {
    let row = drawnText(
      HStack(spacing: .sm) {
        Text("a")
        Spacer(Spacing.none)
        Text("b")
      },
      columns: 12, rows: 1
    )
    #expect(row == "a  b")
    let column = drawnText(
      VStack(spacing: .sm) {
        Text("a")
        Spacer(Spacing.none)
        Text("b")
      },
      columns: 12, rows: 4
    )
    #expect(column == "a\n\nb\n")
  }

  @Test
  func `a short row cuts its text and keeps the spacer's columns`() {
    let drawn = drawnText(
      HStack(spacing: .none) {
        Text("abcdefgh").lineLimit(1)
        Spacer(.lg)
        Text("z")
      },
      columns: 9, rows: 1
    )
    #expect(drawn == "abc…    z")
  }

  @Test
  func `a short column cuts its text and keeps the spacer's rows`() {
    let drawn = drawnText(
      VStack(spacing: .none) {
        Text("one\ntwo\nthree")
        Spacer(.lg)
        Text("end")
      }
      .frame(height: 4),
      columns: 8, rows: 4
    )
    #expect(drawn == "one…\n\n\nend")
  }

  @Test
  func `a row too short for its text and a button gives up the spacer's columns first`() {
    let text = { (columns: Int) in
      drawnText(
        HStack(spacing: .none) {
          Text("hello")
          Spacer(.lg)
          Text("z")
        },
        columns: columns, rows: 1
      )
    }
    #expect(text(1) == "…")
    #expect(text(4) == "he…z")
    let button = { (columns: Int) in
      drawnText(
        HStack(spacing: .none) {
          Text("hi")
          Spacer(.lg)
          Button("Save") {}
        },
        columns: columns, rows: 1
      )
    }
    #expect(button(6) == "▐Save▌")
    #expect(button(9) == "hi▐Save▌")
    #expect(button(10) == "hi▐Save▌")
  }

  @Test
  func `beside a flexible spacer it keeps its length and the other takes the rest`() {
    let row = drawnText(
      HStack(spacing: .none) {
        Text("a")
        Spacer(.lg)
        Text("b")
        Spacer()
        Text("c")
      },
      columns: 12, rows: 1
    )
    #expect(row == "a    b     c")
    let column = drawnText(
      VStack(spacing: .none) {
        Text("a")
        Spacer(.lg)
        Text("b")
        Spacer()
        Text("c")
      }
      .frame(height: 7),
      columns: 4, rows: 7
    )
    #expect(column == "a\n\n\nb\n\n\nc")
  }

  @Test
  func `alone beside a text it does not take the room a row has to spare`() {
    let drawn = drawnText(
      HStack(spacing: .none) {
        Spacer(.sm)
        Text("a")
      }
      .border(),
      columns: 12, rows: 3
    )
    #expect(drawn == "┌──────────┐\n│  a       │\n└──────────┘")
  }

  @Test
  func `in a scroll view it is rows, whichever way the view scrolls`() {
    for axes: Axis.Set in [.vertical, [.horizontal, .vertical]] {
      let drawn = drawnText(
        ScrollView(axes) {
          Text("above")
          Spacer(.lg)
          Text("below")
        },
        columns: 12, rows: 4
      )
      #expect(drawn == "above\n\n\nbelow")
    }
  }

  @Test
  func `outside a stack and in a Card in a row it is rows`() {
    #expect(
      drawnText(Spacer(.lg).border(), columns: 4, rows: 4) == "┌──┐\n│  │\n│  │\n└──┘")
    let inACard = drawnText(
      HStack(spacing: .none) {
        Card("t") { Spacer(.lg) }
      },
      columns: 6, rows: 4
    )
    let alone = drawnText(Card("t") { Spacer(.lg) }, columns: 6, rows: 4)
    #expect(inACard == alone)
  }

  @Test
  func `in a border inside a row it keeps the row's axis, and takes columns`() {
    let drawn = drawnText(
      HStack(spacing: .none) {
        Lettered().border()
      },
      columns: 8, rows: 4
    )
    #expect(drawn == "┌────┐\n│a   │\n│b   │\n└────┘")
  }

  @Test
  func `it draws no cell`() async throws {
    let picture = try await drawnPicture(
      VStack(spacing: .none) {
        TextRows("above")
        Spacer(.lg)
        TextRows("below")
      },
      columns: 12, rows: 5, profile: .roles)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      above


      below
      ── style ──
      ── legend ──
      .  default

      """
    }
  }

  @Test
  func `it is described by its size's name`() throws {
    let description = try #require(try describedRoot(Spacer(.lg)).viewDescription)
    #expect(description.role == "spacer")
    #expect(description.props == ["size": .name("lg")])
  }
}
