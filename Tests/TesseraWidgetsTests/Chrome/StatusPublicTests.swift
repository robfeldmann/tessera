import TesseraCore
import TesseraLayout
import TesseraWidgets
import Testing

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A status strip, through the public API` {
  @Test
  func `drops by priority in a narrow window and keeps a dropped button's key`()
    async throws
  {
    let program = ProgramUnderTest { program in
      Status {
        StatusItem("Harbor").layoutPriority(2)
        StatusItem("The tide is turning")
          .frame(minWidth: .characters(8))
          .layoutPriority(1)
        Spacer()
        Button("Horn") { program.said.append("horn") }.keyboardShortcut("h")
        StatusItem("04:20")
      }
    }

    let rows = try await screen(
      of: program, columns: 28, rows: 2, after: [.character("h")])

    #expect(rows.last?.contains("Harbor") == true, "\(rows)")
    #expect(rows.last?.contains("…") == true, "\(rows)")
    #expect(rows.last?.contains("04:20") == false, "\(rows)")
    #expect(program.said == ["horn"])
  }

  @Test
  func `cuts a segment to the least width of a cell frame around it and drops it first`()
    async throws
  {
    let program = ProgramUnderTest { _ in
      Status {
        StatusItem("The tide is turning").frame(minWidth: 8)
        Spacer()
        StatusItem("Harbor").layoutPriority(1)
      }
    }

    let cut = try await screen(of: program, columns: 20, rows: 2)
    #expect(cut.last?.contains("The tide") == true, "\(cut)")
    #expect(cut.last?.contains("…") == true, "\(cut)")
    #expect(cut.last?.contains("Harbor") == true, "\(cut)")

    let dropped = try await screen(of: program, columns: 12, rows: 2)
    #expect(dropped.last?.contains("The") == false, "\(dropped)")
    #expect(dropped.last?.contains("Harbor") == true, "\(dropped)")
  }
}
