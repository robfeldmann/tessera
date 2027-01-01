import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite
struct `Buttons styles` {
  @Test
  func `a style reaches every group under it, and the nearest one wins`() {
    let view = VStack {
      Buttons { Button("Undo") }
      Card("Edit") { Buttons { Button("Cut") } }
      Buttons { Button("Copy") }.buttonsStyle(.joined)
      Buttons { Button("Paste") }.buttonsStyle(.automatic)
    }
    .buttonsStyle(.toolbar)

    #expect(
      sentLooks(of: "buttons", in: view) == [
        .name("toolbar"), .name("toolbar"), .name("joined"), nil,
      ])
  }

  @Test
  func `a split group stays split in a toolbar style`() {
    let split = Buttons {
      Button("Deploy")
      Button(icon: .chevronDown)
    }
    .split()
    let styled = split.buttonsStyle(.toolbar)

    #expect(sentLooks(of: "buttons", in: styled) == [.name("split")])
    #expect(
      drawnText(styled, columns: 20, rows: 1) == drawnText(split, columns: 20, rows: 1))
  }
}
