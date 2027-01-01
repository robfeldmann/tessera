@_spi(Kinds) import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Checklist view` {
  @Test
  func `the key that leaves a capsule takes its word from the wording`() {
    var environment = EnvironmentValues()
    environment.wording.legend.leave = "weiter"
    var list = ChecklistControl(
      mode: .hud,
      phases: [
        ChecklistControlPhase("a", items: [ChecklistControlStep("Send it", id: "1")])
      ])
    list.takeStyle(from: environment)
    var state = list.viewState
    state.reconcile(with: list)
    _ = state.press()
    list.viewState = state

    let tab = list.keyBindings.first { $0.key == KeyPattern(.tab) }
    #expect(tab?.label == "weiter")
  }

  @Test(arguments: [1, 9, 14, 24, 80])
  func `the rows counted and laid out in part are those of the whole list`(
    columns: Int
  ) {
    let phases = [
      ChecklistControlPhase(
        "a", title: "Pack the van before the doors open",
        items: [
          ChecklistControlStep("Crate", id: "1", status: .done),
          ChecklistControlStep("Straps and the long ramp", id: "2", status: .failed),
          ChecklistControlStep("Ramp\nand rope", id: "3", status: .cancelled),
          ChecklistControlStep("帆布を積む", id: "4", status: .ask, note: "by noon"),
          ChecklistControlStep("Seal", id: "5", note: "with the red tape, not the blue"),
          ChecklistControlStep("", id: "6", status: .failed),
        ]),
      ChecklistControlPhase(
        "b", title: "Drive", items: [ChecklistControlStep("Go", id: "7")]),
    ]
    let list = ChecklistControl(phases: phases)
    var state = list.viewState
    state.reconcile(with: list)
    let layout = ChecklistLayout(
      phases: phases, note: nil, state: state, environment: EnvironmentValues(),
      showsFocus: true)

    let whole = layout.rows(columns: columns)

    #expect(layout.height(columns: columns) == whole.count)
    for first in 0..<whole.count {
      let window = first..<first + 3
      #expect(
        layout.rows(columns: columns, in: window)
          == Array(whole.dropFirst(first).prefix(3)), "from row \(first)")
    }
    let drive = whole.firstIndex { $0.target == .phase(1) } ?? -1
    #expect(layout.headRows(ofPhase: 1, columns: columns).lowerBound == drive)
  }

  @Test
  func `a checklist in a scroll view keeps the phase under the cursor in sight`()
    async throws
  {
    let phases = (1...9).map { phase in
      ChecklistControlPhase(
        "\(phase)", title: "Phase \(phase)",
        items: (1...3).map {
          ChecklistControlStep(
            "A step long enough for two rows, \($0)", id: "\($0)")
        })
    }
    var registry = ApplicationRegistry()
    registry.register("view", viewports: [.desktop]) {
      ListViewApp { ScrollView { ChecklistControl(phases: phases) } }
    }
    try await registry.withHeadlessHost(
      "view", at: .custom(TerminalSize(columns: 30, rows: 8)), terminal: listProbe
    ) { host in
      try await host.send(listKey(.tab), queued: [])
      for place in 2...9 {
        try await host.send(listKey(.down), queued: [])
        #expect(shown(host.screen).contains("Phase \(place)"), "down to \(place)")
      }
      for place in (1...8).reversed() {
        try await host.send(listKey(.up), queued: [])
        #expect(shown(host.screen).contains("Phase \(place)"), "up to \(place)")
      }
    }
  }
}

/// The text a screen shows, its rows joined.
@MainActor
private func shown(_ screen: ScreenGrid) -> String {
  screen.rows.map { row in
    String(row.filter { !$0.isContinuation }.map(\.cell.character))
  }
  .joined(separator: "\n")
}
