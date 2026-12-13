import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

private let oneRow: KindLooks = {
  var looks = KindLooks()
  looks.colXs = .oneRow
  return looks
}()

@MainActor
private func column(_ spacing: Spacing) -> some View {
  Col(spacing: spacing) {
    Text("first")
    Text("second")
    Text("third")
  }
}

@MainActor
@Suite
struct `Col kind with an xs gap of one row` {
  @Test
  func `leaves one blank row between lines an xs gap apart at 80 and 40 columns`()
    async throws
  {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        column(.xs).environment(\.kindLooks, oneRow), columns: columns, rows: 5)
      #expect(picture.rows == ["first", "", "second", "", "third"])
    }
  }

  @Test
  func `draws the same blank rows under NO_COLOR and in ASCII`() async throws {
    for profile in [PictureProfile.noColor, .ascii] {
      let picture = try await drawnPicture(
        column(.xs).environment(\.kindLooks, oneRow), columns: 40, rows: 5,
        profile: profile)
      #expect(picture.rows == ["first", "", "second", "", "third"])
    }
  }

  @Test
  func `leaves every other gap of a column and of a row as it is`() async throws {
    for (spacing, rows) in [
      (Spacing.none, ["first", "second", "third"]),
      (.sm, ["first", "", "second", "", "third"]),
      (.md, ["first", "", "second", "", "third"]),
      (.lg, ["first", "", "", "second", "", "", "third"]),
    ] {
      let picture = try await drawnPicture(
        column(spacing).environment(\.kindLooks, oneRow), columns: 40, rows: rows.count)
      #expect(picture.rows == rows, "\(spacing)")
    }
    let row = try await drawnPicture(
      Row(spacing: .xs) {
        Text("a")
        Text("b")
      }
      .environment(\.kindLooks, oneRow),
      columns: 40, rows: 1)
    #expect(row.rows == ["a b"])
  }

  @Test
  func `keeps xs at no blank row in the default looks`() async throws {
    let picture = try await drawnPicture(
      column(.xs).environment(\.kindLooks, KindLooks()), columns: 40, rows: 3)
    #expect(picture.rows == ["first", "second", "third"])
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { column(.xs).environment(\.kindLooks, oneRow) }, columns: columns, rows: 5)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}
