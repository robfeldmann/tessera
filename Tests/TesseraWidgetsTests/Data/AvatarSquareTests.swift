import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite
struct `Square avatars` {
  @Test(
    arguments: [(false, nil, "AD"), (true, "square", "Ad")] as [(Bool, String?, String)])
  func `an avatar draws the shape it is sent as`(
    square: Bool, sent: String?, initials: String
  ) {
    let view = Avatar("Ada Lovelace").square(square)

    #expect(sentLooks(of: "avatar", in: view) == [sent.map { .name($0) }])
    #expect(drawnText(view, columns: 10, rows: 1).contains(initials))
  }

  @Test
  func `each avatar of a group has its own shape`() throws {
    let view = Avatars([AvatarsItem("Bo"), AvatarsItem("Cy", square: true)])
    let described = try describedRoot(view)
    guard case .list(let items)? = described.viewDescription?.props["items"] else {
      Issue.record("The group sends no items.")
      return
    }
    let looks = items.map { item -> DescriptionValue? in
      guard case .record(let fields) = item else {
        return nil
      }
      return fields["variant"]
    }

    #expect(looks == [nil, .name("square")])
    let drawn = drawnText(view, columns: 20, rows: 1)
    #expect(drawn.contains("BO"))
    #expect(drawn.contains("Cy"))
  }
}
