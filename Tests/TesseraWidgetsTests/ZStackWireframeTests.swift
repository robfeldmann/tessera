import TesseraHarness
import TesseraLayout
import Testing

@testable import TesseraWidgets

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `ZStack wireframe` {
  @Test
  func `the anatomy is the wireframe the page draws`() async throws {
    let wireframe = try Wireframe.fence("docs/design/primitives/z-stack.md", "0")
    let screen = try await listScreen(
      of: {
        ListViewApp {
          ZStack {
            Text("status")
            Text("OK").frame(width: 2)
          }
        }
      }, columns: 6, rows: 1)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)

    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }
}
