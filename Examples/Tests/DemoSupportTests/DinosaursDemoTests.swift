import Foundation
import Testing

@testable import DemoSupport

struct DinosaursDemoTests {
  @Test
  func `the tree holds each dinosaur of the table once`() {
    #expect(
      Relative.family.flatMap(\.dinosaurs).sorted() == Dinosaur.all.map(\.name).sorted())
  }

  @Test(arguments: Dinosaur.all.map(\.json))
  func `a museum card is JSON`(text: String) throws {
    #expect(try JSONSerialization.jsonObject(with: Data(text.utf8)) is [String: Any])
  }
}
