import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// Five lines of different length cut to `rows` rows, beside a word, in a row.
@MainActor
private func cutColumn(rows: Int = 3) -> some View {
  HStack(alignment: .start, spacing: .sm) {
    VStack(spacing: .none) {
      TextRows("Pack the boxes tightly")
      TextRows("then close the lid")
      TextRows("and label it")
      TextRows("send them off")
      TextRows("last")
    }
    .frame(maxHeight: .lines(rows))
    TextRows("beside it")
  }
}

/// A column of `lines`, cut to `rows` rows, beside a word, in a row.
@MainActor
private func cut(
  _ lines: [String], rows: Int, spacing: Spacing = .none
) -> some View {
  HStack(alignment: .start, spacing: .sm) {
    VStack(spacing: spacing) {
      ForEach(lines, id: \.self) { TextRows($0) }
    }
    .frame(maxHeight: .lines(rows))
    TextRows("beside")
  }
}

@MainActor
@Suite
struct `A row's mark on a cut column` {
  @Test
  func `marks the end of the last visible line's text, at 80 and 40 columns`()
    async throws
  {
    for columns in [80, 40] {
      let picture = try await drawnPicture(cutColumn(), columns: columns, rows: 3)
      #expect(
        picture.rows == [
          "Pack the boxes tightly  beside it",
          "then close the lid",
          "and label it…",
        ])
    }
  }

  @Test
  func `replaces the last character of a line that fills the column`() async throws {
    let one = try await drawnPicture(cutColumn(rows: 1), columns: 40, rows: 1)
    #expect(one.rows == ["Pack the boxes tightl…  beside it"])
  }

  @Test
  func `marks the last visible line with text when a gap row is last`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        cut(["alpha", "bravo charlie", "delta"], rows: 2, spacing: .sm), columns: columns,
        rows: 2)
      #expect(picture.rows == ["alpha…         beside", ""])
    }
  }

  @Test
  func `never splits a wide character at the cut`() async throws {
    let picture = try await drawnPicture(
      cut(["ab", "abc世界", "more"], rows: 2), columns: 40, rows: 2)
    #expect(picture.rows == ["ab       beside", "abc世…"])
  }

  @Test
  func `counts glyphs drawn behind the column as its text`() async throws {
    let picture = try await drawnPicture(
      HStack(alignment: .start, spacing: .sm) {
        VStack(spacing: .none) {
          TextRows("alpha bravo")
          TextRows("cd")
          TextRows("ef")
        }
        .frame(maxHeight: .lines(2))
        .background {
          VStack(spacing: 0) {
            TextRows("··········")
            TextRows("··········")
          }
        }
        TextRows("beside")
      },
      columns: 40, rows: 2)
    #expect(picture.rows == ["alpha bravo  beside", "cd········…"])
  }

  @Test
  func `marks nothing of a column that fits`() async throws {
    for columns in [80, 40] {
      let whole = try await drawnPicture(cutColumn(rows: 5), columns: columns, rows: 5)
      #expect(
        whole.rows == [
          "Pack the boxes tightly  beside it",
          "then close the lid",
          "and label it",
          "send them off",
          "last",
        ])
    }
  }

  @Test
  func `draws the mark as the one cell it takes in ASCII and under NO_COLOR`()
    async throws
  {
    let ascii = try await drawnPicture(cutColumn(), columns: 40, rows: 3, profile: .ascii)
    #expect(ascii.rows[2] == "and label it~")
    let plain = try await drawnPicture(
      cutColumn(), columns: 40, rows: 3, profile: .noColor)
    #expect(plain.rows[2] == "and label it…")
  }

  @Test
  func `takes the style of the text it follows`() async throws {
    let red = Style(foreground: .ansi(.red))
    let picture = try await drawnPicture(
      HStack(alignment: .start, spacing: .sm) {
        VStack(spacing: .none) {
          TextRows("longer first line")
          TextRows("red").style(red)
          TextRows("hidden")
        }
        .frame(maxHeight: .lines(2))
      },
      columns: 40, rows: 2, profile: .roles)
    #expect(picture.rows == ["longer first line", "red…"])
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      longer first line
      red…
      ── style ──

      AAAA
      ── legend ──
      .  default
      A  fg=indexed(1)

      """
    }
  }

  @Test
  func `marks only a column in a row`() async throws {
    let picture = try await drawnPicture(
      VStack(spacing: .none) {
        TextRows("cut line 1 of 5")
        TextRows("cut line 2 of 5")
        TextRows("cut line 3 of 5")
      }
      .frame(maxHeight: .lines(2)),
      columns: 40, rows: 2)
    #expect(picture.rows == ["cut line 1 of 5", "cut line 2 of 5"])
  }

  @Test
  func `marks a cut column inside a cut column once for each`() async throws {
    let picture = try await drawnPicture(
      HStack(alignment: .start, spacing: .sm) {
        VStack(spacing: .none) {
          TextRows("outer line one")
          HStack(alignment: .start, spacing: .sm) {
            VStack(spacing: .none) {
              TextRows("inner one")
              TextRows("inner two")
              TextRows("inner three")
            }
            .frame(maxHeight: .lines(2))
            TextRows("beside inner")
          }
          TextRows("outer line four")
        }
        .frame(maxHeight: .lines(2))
        TextRows("beside outer")
      },
      columns: 40, rows: 2)
    #expect(
      picture.rows == [
        "outer line one             beside outer",
        "inner one…   beside inne…",
      ])
  }

  @Test
  func `marks a plain column cut in a row, and not one cut alone`() async throws {
    func column() -> some View {
      VStack {
        TextRows("alpha")
        TextRows("bravo")
        TextRows("charlie")
      }
    }
    let plain = try await drawnPicture(
      HStack(spacing: 1) {
        column().frame(maxHeight: .lines(2))
        TextRows("beside")
      }, columns: 20, rows: 2)
    #expect(plain.rows == ["alpha   beside", "bravo…"])
    let alone = try await drawnPicture(
      column().frame(maxHeight: .lines(2)), columns: 20, rows: 2)
    #expect(alone.rows == ["alpha", "bravo"])
  }

  @Test
  func `adds no second mark to a last line that is cut itself`() async throws {
    func row() -> some View {
      HStack(alignment: .top, spacing: 1) {
        VStack {
          TextRows("one")
          TextRows("two and three")
          TextRows("four")
        }
        .frame(width: 8)
        .frame(maxHeight: .lines(2))
        TextRows("beside")
      }
    }
    let unicode = try await drawnPicture(row(), columns: 20, rows: 2)
    #expect(unicode.rows == ["one      beside", "two and…"])
    let ascii = try await drawnPicture(
      row().environment(\.charset, .ascii), columns: 20, rows: 2)
    #expect(ascii.rows == ["one      beside", "two and~"])
  }

  @Test
  func `leaves the cut of a child that gives way to the child`() async throws {
    let picture = try await drawnPicture(
      HStack(spacing: 1) {
        VStack {
          TextRows("head")
          TextRows("one two three")
        }
        .frame(width: 5)
        .frame(maxHeight: .lines(2))
        TextRows("beside")
      }, columns: 20, rows: 2)
    #expect(picture.rows == ["head  beside", "one …"])
  }

  @Test
  func `breaks no invariant, cut or not, at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(of: { cutColumn() }, columns: columns, rows: 3)
      #expect(errors(in: found).isEmpty, "\(found)")
      let uncut = try await violations(
        of: { cutColumn(rows: 5) }, columns: columns, rows: 5)
      #expect(uncut.isEmpty, "\(uncut)")
    }
  }
}
