import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

private let stepped: KindLooks = {
  var looks = KindLooks()
  looks.spacerSizes = .stepped
  return looks
}()

/// A line, a spacer of `size`, and another line.
@MainActor
private func spaced(_ spacer: SpacerView) -> some View {
  Col(spacing: .none) {
    Text("above")
    spacer
    Text("below")
  }
}

/// The blank rows a spacer leaves between two lines under `looks`.
@MainActor
private func blankRows(_ spacer: SpacerView, in looks: KindLooks) async throws -> Int {
  let picture = try await drawnPicture(
    spaced(spacer).environment(\.kindLooks, looks), columns: 40, rows: 8)
  var rows = picture.rows
  while rows.last?.isEmpty == true { rows.removeLast() }
  return rows.count - 2
}

@MainActor
@Suite
struct `SpacerView kind with sizes that step` {
  @Test
  func `leaves one blank row for sm, two for md and three for lg at 80 and 40 columns`()
    async throws
  {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        Col(spacing: .none) {
          Text("sm below")
          SpacerView(.sm)
          Text("md below")
          SpacerView(.md)
          Text("lg below")
          SpacerView(.lg)
          Text("end")
        }
        .environment(\.kindLooks, stepped),
        columns: columns, rows: 10)
      #expect(
        picture.rows == [
          "sm below", "", "md below", "", "", "lg below", "", "", "", "end",
        ])
    }
  }

  @Test
  func `leaves none and xs no blank row and a spacer with no size two`() async throws {
    #expect(try await blankRows(SpacerView(.none), in: stepped) == 0)
    #expect(try await blankRows(SpacerView(.xs), in: stepped) == 0)
    #expect(try await blankRows(SpacerView(), in: stepped) == 2)
  }

  @Test
  func `draws the same blank rows under NO_COLOR and in ASCII`() async throws {
    for profile in [PictureProfile.noColor, .ascii] {
      let picture = try await drawnPicture(
        spaced(SpacerView(.lg)).environment(\.kindLooks, stepped), columns: 40, rows: 5,
        profile: profile)
      #expect(picture.rows == ["above", "", "", "", "below"])
    }
  }

  @Test
  func `leaves the gap of a column at the md size one blank row`() async throws {
    let picture = try await drawnPicture(
      Col(spacing: .md) {
        Text("above")
        Text("below")
      }
      .environment(\.kindLooks, stepped),
      columns: 40, rows: 3)
    #expect(picture.rows == ["above", "", "below"])
  }

  @Test
  func `keeps sm and md at one blank row in the default looks`() async throws {
    #expect(try await blankRows(SpacerView(.sm), in: KindLooks()) == 1)
    #expect(try await blankRows(SpacerView(.md), in: KindLooks()) == 1)
    #expect(try await blankRows(SpacerView(.lg), in: KindLooks()) == 2)
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { spaced(SpacerView(.lg)).environment(\.kindLooks, stepped) },
        columns: columns, rows: 8)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}
