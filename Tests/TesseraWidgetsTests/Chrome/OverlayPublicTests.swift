import TesseraCore
import TesseraLayout
import TesseraTerminalInput
import TesseraWidgets
import Testing

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `An overlay, through the public API` {
  @Test
  func `opens about an item, and Escape clears the item and reports the close`()
    async throws
  {
    let program = ProgramUnderTest { program in
      VStack(alignment: .leading) {
        Button("Open") { program.chosen = Berth(id: "North") }.keyboardShortcut("o")
        Overlay(
          item: Binding(get: { program.chosen }, set: { program.chosen = $0 }),
          title: { "Berth \($0.id)" },
          content: { berth in
            Text("\(berth.id) is free.")
          }
        )
        .onDismiss { program.said.append("closed") }
      }
    }

    let open = try await screen(
      of: program, columns: 60, rows: 12, after: [.character("o")])
    #expect(open.contains { $0.contains("Berth North") }, "\(open)")
    #expect(open.contains { $0.contains("North is free.") }, "\(open)")

    let closed = try await screen(of: program, columns: 60, rows: 12, after: [.escape])
    #expect(!closed.contains { $0.contains("Berth North") }, "\(closed)")
    #expect(program.chosen == nil)
    #expect(program.said == ["closed"])
  }

  @Test
  func `still closes and blocks the page where its declaring view is disabled`()
    async throws
  {
    let program = ProgramUnderTest { program in
      VStack(alignment: .leading) {
        Input(text: Binding(get: { program.typed }, set: { program.typed = $0 }))
        VStack {
          Overlay(
            "Saving",
            isPresented: Binding(get: { program.isOpen }, set: { program.isOpen = $0 }),
            content: { Text("Please wait.") },
            foot: {
              Button("Go") { program.said.append("went") }.keyboardShortcut("g")
            }
          )
          .onDismiss { program.said.append("closed") }
        }
        .disabled()
      }
    }
    program.isOpen = true

    _ = try await screen(
      of: program, columns: 60, rows: 12,
      after: [.character("p"), .character("g"), .escape])

    #expect(program.typed.isEmpty)
    #expect(!program.isOpen)
    #expect(program.said == ["closed"])
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `An overlay about an item, under a title of its own or none` {
  @Test(arguments: ["Details", nil])
  func `shows the item and clears it on Escape`(title: String?) async throws {
    let program = ProgramUnderTest { program in
      VStack(alignment: .leading) {
        if let title {
          Overlay(title, item: program.chosenBinding) { Text("\($0.id) is free.") }
        } else {
          Overlay(item: program.chosenBinding) { Text("\($0.id) is free.") }
        }
      }
    }
    program.chosen = Berth(id: "North")

    let open = try await screen(of: program, columns: 60, rows: 12)
    #expect(open.contains { $0.contains("North is free.") }, "\(open)")
    if let title {
      #expect(open.contains { $0.contains(title) }, "\(open)")
    }
    _ = try await screen(of: program, columns: 60, rows: 12, after: [.escape])

    #expect(program.chosen == nil)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `An overlay sized to a share that is none, all or no number` {
  @Test(arguments: [Double.nan, .infinity, 0, -1])
  func `still opens and closes`(fraction: Double) async throws {
    let program = ProgramUnderTest { program in
      VStack(alignment: .leading) {
        Overlay(
          "Saving",
          isPresented: Binding(get: { program.isOpen }, set: { program.isOpen = $0 }),
          size: .fraction(fraction)
        ) {
          Text("Please wait.")
        }
        Overlay(
          "Drawer", isPresented: .constant(true), side: .bottom, size: .fraction(fraction)
        ) {
          Text("More.")
        }
        .modal(false)
      }
    }
    program.isOpen = true

    _ = try await screen(of: program, columns: 60, rows: 12, after: [.escape])

    #expect(!program.isOpen)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `What an overlay with a binding reports as it closes` {
  /// An overlay about an item, with a key for each way the program can change it.
  private func program(refusing: Bool = false) -> ProgramUnderTest {
    let program = ProgramUnderTest { program in
      Overlay(
        "Berth",
        item: Binding(
          get: { program.chosen },
          set: {
            if !refusing {
              program.chosen = $0
            }
          }),
        content: { berth in Text(berth.id) },
        foot: { _ in
          Button("Next") { program.chosen = Berth(id: "South") }.keyboardShortcut("n")
          Button("Done") { program.chosen = nil }.keyboardShortcut("d")
        }
      )
      .onDismiss { program.said.append("closed") }
    }
    program.chosen = Berth(id: "North")
    return program
  }

  @Test
  func `once when the program closes it, and nothing for another item`() async throws {
    let swapped = program()

    _ = try await screen(of: swapped, columns: 60, rows: 12, after: [.character("n")])
    #expect(swapped.said.isEmpty)

    let closed = program()
    _ = try await screen(
      of: closed, columns: 60, rows: 12, after: [.character("n"), .character("d")])
    #expect(closed.chosen == nil)
    #expect(closed.said == ["closed"])
  }

  @Test
  func `once when the user closes it`() async throws {
    let program = program()

    _ = try await screen(of: program, columns: 60, rows: 12, after: [.escape])

    #expect(program.chosen == nil)
    #expect(program.said == ["closed"])
  }

  @Test
  func `nothing while the binding refuses to close it`() async throws {
    let program = program(refusing: true)

    let screen = try await screen(
      of: program, columns: 60, rows: 12, after: [.escape, .escape])

    #expect(screen.contains { $0.contains("North") }, "\(screen)")
    #expect(program.said.isEmpty)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A sheet beside the page that holds nothing to focus` {
  /// A field, and a sheet that F2 opens.
  private func program(opensAtOnce: Bool) -> ProgramUnderTest {
    let program = ProgramUnderTest { program in
      VStack(alignment: .leading) {
        Input(text: Binding(get: { program.typed }, set: { program.typed = $0 }))
        Button("Notes") { program.isOpen = true }.keyboardShortcut("f2")
        Overlay(
          "Notes",
          isPresented: Binding(get: { program.isOpen }, set: { program.isOpen = $0 }),
          side: .trailing
        ) { Text("Otters nap.") }
        .modal(false)
      }
    }
    program.isOpen = opensAtOnce
    return program
  }

  @Test(arguments: [false, true])
  func `leaves typing to the page, and Escape closes it`(opensAtOnce: Bool) async throws {
    let typing = program(opensAtOnce: opensAtOnce)
    let keys: [KeyCode] = (opensAtOnce ? [] : [.function(2)]) + [.character("b")]

    let open = try await screen(of: typing, columns: 80, rows: 10, after: keys)

    #expect(typing.typed == "b")
    #expect(open.contains { $0.contains("Otters") }, "\(open)")

    let closing = program(opensAtOnce: opensAtOnce)
    let closed = try await screen(
      of: closing, columns: 80, rows: 10, after: keys + [.escape])

    #expect(!closing.isOpen)
    #expect(!closed.contains { $0.contains("Otters") }, "\(closed)")
  }
}
