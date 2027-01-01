import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraWidgets
import Testing

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A confirm, through the public API` {
  private func program() -> ProgramUnderTest {
    let program = ProgramUnderTest { program in
      Confirm(
        item: Binding(get: { program.chosen }, set: { program.chosen = $0 }),
        action: "Scuttle", role: .destructive,
        question: { "Scuttle \($0.id)?" },
        perform: { program.said.append("scuttled \($0.id)") }
      )
      .onCancel { program.said.append("kept") }
    }
    program.chosen = Berth(id: "Gull")
    return program
  }

  @Test(arguments: [KeyCode.escape, .enter])
  func `only answers no where its declaring view is disabled`(answer: KeyCode)
    async throws
  {
    let program = ProgramUnderTest { program in
      VStack(alignment: .leading) {
        Input(text: Binding(get: { program.typed }, set: { program.typed = $0 }))
        VStack {
          Confirm(
            "Scuttle?",
            isPresented: Binding(get: { program.isOpen }, set: { program.isOpen = $0 }),
            action: "Scuttle"
          ) {
            program.said.append("scuttled")
          }
          .onCancel { program.said.append("kept") }
        }
        .disabled()
      }
    }
    program.isOpen = true

    _ = try await screen(
      of: program, columns: 60, rows: 8,
      after: [.character("p"), .character("y"), answer])

    #expect(program.typed.isEmpty)
    #expect(!program.isOpen)
    #expect(program.said == ["kept"])
  }

  @Test
  func `Enter answers no to a destructive question`() async throws {
    let program = program()

    _ = try await screen(of: program, columns: 60, rows: 8, after: [.enter])

    #expect(program.said == ["kept"])
    #expect(program.chosen == nil)
  }

  @Test
  func `its key confirms, and hands over the item asked about`() async throws {
    let program = program()

    _ = try await screen(of: program, columns: 60, rows: 8, after: [.character("y")])

    #expect(program.said == ["scuttled Gull"])
    #expect(program.chosen == nil)
  }
}
