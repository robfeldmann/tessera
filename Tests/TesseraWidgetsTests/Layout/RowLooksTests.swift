import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

private let ellipsis: KindLooks = {
  var looks = KindLooks()
  looks.rowCutMark = .ellipsis
  return looks
}()

/// A column of five lines cut to three rows, beside a word, in a row.
@MainActor
private func cutColumn(rows: Int = 3) -> some View {
  Row(alignment: .start, spacing: .sm) {
    Col(spacing: .none) {
      Text("cut line 1 of 5")
      Text("cut line 2 of 5")
      Text("cut line 3 of 5")
      Text("cut line 4 of 5")
      Text("cut line 5 of 5")
    }
    .frame(maxHeight: .lines(rows))
    Text("beside it")
  }
}

@MainActor
@Suite
struct `Row kind with a mark on a cut column` {
  @Test
  func `marks the last cell of the last row a column is cut at, at 80 and 40 columns`()
    async throws
  {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        cutColumn().environment(\.kindLooks, ellipsis), columns: columns, rows: 3)
      #expect(
        picture.rows == [
          "cut line 1 of 5  beside it",
          "cut line 2 of 5",
          "cut line 3 of …",
        ])
    }
  }

  @Test
  func `marks a cut after one row and none of a column that fits`() async throws {
    let one = try await drawnPicture(
      cutColumn(rows: 1).environment(\.kindLooks, ellipsis), columns: 40, rows: 1)
    #expect(one.rows == ["cut line 1 of …  beside it"])
    let whole = try await drawnPicture(
      cutColumn(rows: 5).environment(\.kindLooks, ellipsis), columns: 40, rows: 5)
    #expect(
      whole.rows == [
        "cut line 1 of 5  beside it",
        "cut line 2 of 5",
        "cut line 3 of 5",
        "cut line 4 of 5",
        "cut line 5 of 5",
      ])
  }

  @Test
  func `draws the mark as the one cell it takes in ASCII and under NO_COLOR`()
    async throws
  {
    let ascii = try await drawnPicture(
      cutColumn().environment(\.kindLooks, ellipsis), columns: 40, rows: 3,
      profile: .ascii)
    #expect(ascii.rows[2] == "cut line 3 of ~")
    let plain = try await drawnPicture(
      cutColumn().environment(\.kindLooks, ellipsis), columns: 40, rows: 3,
      profile: .noColor)
    #expect(plain.rows[2] == "cut line 3 of …")
  }

  @Test
  func `marks only a column in a row`() async throws {
    let picture = try await drawnPicture(
      Col(spacing: .none) {
        Text("cut line 1 of 5")
        Text("cut line 2 of 5")
        Text("cut line 3 of 5")
      }
      .frame(maxHeight: .lines(2))
      .environment(\.kindLooks, ellipsis),
      columns: 40, rows: 2)
    #expect(picture.rows == ["cut line 1 of 5", "cut line 2 of 5"])
  }

  @Test
  func `marks nothing in the default looks`() async throws {
    let picture = try await drawnPicture(
      cutColumn().environment(\.kindLooks, KindLooks()), columns: 40, rows: 3)
    #expect(
      picture.rows == [
        "cut line 1 of 5  beside it",
        "cut line 2 of 5",
        "cut line 3 of 5",
      ])
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { cutColumn().environment(\.kindLooks, ellipsis) }, columns: columns, rows: 3)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}
