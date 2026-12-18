import CustomDump
import Foundation
import InlineSnapshotTesting
import SnapshotTesting
import SnapshotTestingCustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

// MARK: Fixtures

/// What the fixture views were told, one line each, and what the apps show of it.
private final class Told {
  var lines: [String] = []
  var menuOpen = true
  var offset = 0
  var showsPad = false
  var activations = 0

  /// What was told, less the releases that end each click.
  var withoutReleases: [String] {
    lines.filter { !$0.contains(": release") }
  }
}

/// A view that asks for the pointer input it is given, may take focus, and records every
/// pointer event it is sent with the position relative to its top-left cell and the click
/// count it carries.
private struct Pad: DescribedView {
  let name: String
  let told: Told
  var width = 5
  var interest: PointerInterest = [.presses, .wheel]
  var takesFocus = false
  var closesMenu = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "pad", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var pointerInterest: PointerInterest {
    interest
  }

  var body: some View {
    Text(name + String(repeating: ".", count: max(0, width - name.count)))
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let kind =
      switch pointer.kind {
      case .press: "press"
      case .drag: "drag"
      case .release: "release"
      case .move: "move"
      case .scroll(let direction): "scroll-\(PointerName.name(of: direction))"
      }
    let place =
      "\(pointer.position.column),\(pointer.position.row)"
      + (pointer.isInside ? "" : " outside")
      + (pointer.clickCount > 1 ? " x\(pointer.clickCount)" : "")
    return DescribedEvent(name: kind, value: .string(place))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard case .string(let place) = event.value else {
      return .ignored
    }
    told.lines.append("\(name): \(event.name) \(place)")
    if closesMenu, event.name == "press", place.hasSuffix("outside") {
      told.menuOpen = false
    }
    if event.name == "press", !place.hasSuffix("outside") {
      told.activations += 1
    }
    if event.name == "scroll-down" {
      told.offset += 1
    } else if event.name == "scroll-up" {
      told.offset = max(0, told.offset - 1)
    }
    return .handled
  }
}

/// A focusable pad, a pad beside it, and the last thing either was told.
private final class PadsApp: Application {
  let told: Told

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Pad(name: "go", told: told, takesFocus: true)
      Pad(name: "other", told: told)
      Text("last \(told.lines.last ?? "-")")
      Text("taken \(told.activations)")
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {}
}

/// A pad that a wider pad is drawn over, so no cell of it is hit.
private final class CoveredApp: Application {
  let told: Told

  var body: some View {
    ZStack {
      Pad(name: "under", told: told, width: 4)
      Pad(name: "over", told: told, width: 10)
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {}
}

/// A pad whose centre is drawn over by a narrower one.
private final class PartlyApp: Application {
  let told: Told

  var body: some View {
    ZStack {
      Pad(name: "under", told: told, width: 10)
      Pad(name: "over", told: told, width: 6)
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {}
}

/// A list that scrolls under the wheel and shows its offset.
private final class ListApp: Application {
  let told: Told

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Pad(name: "list", told: told, interest: .wheel)
      Text("offset \(told.offset)")
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {}
}

/// Two pads, the first of which a drag that starts on it stays with.
private final class DragApp: Application {
  let told: Told

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Pad(name: "grab", told: told)
      Pad(name: "other", told: told)
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {}
}

/// A menu that closes on a press outside it, over a list.
private final class MenuApp: Application {
  let told: Told

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if told.menuOpen {
        Pad(
          name: "menu", told: told, interest: [.presses, .outsidePresses],
          closesMenu: true)
      }
      Pad(name: "list", told: told)
      Text(told.menuOpen ? "menu open" : "menu closed")
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {}
}

/// An app that shows a pad that wants presses only after the key `m`.
private final class TrackedApp: Application {
  let told: Told

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("tracked")
      if told.showsPad {
        Pad(name: "pad", told: told, interest: .presses)
      }
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("m") {
      told.showsPad = true
    }
  }
}

/// An app that shows a pad that wants hover motion after the key `m`.
private final class HoverApp: Application {
  let told: Told

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("hover")
      if told.showsPad {
        Pad(name: "pad", told: told, interest: [.presses, .motion])
      }
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("m") {
      told.showsPad = true
    }
  }
}

@MainActor
private func registry(_ told: Told) -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("pads", viewports: [.desktop]) { PadsApp(told: told) }
  registry.register("covered", viewports: [.desktop]) { CoveredApp(told: told) }
  registry.register("partly", viewports: [.desktop]) { PartlyApp(told: told) }
  registry.register("list", viewports: [.desktop]) { ListApp(told: told) }
  registry.register("drag", viewports: [.desktop]) { DragApp(told: told) }
  registry.register("menu", viewports: [.desktop]) { MenuApp(told: told) }
  registry.register("tracked", viewports: [.desktop]) { TrackedApp(told: told) }
  registry.register("hover", viewports: [.desktop]) { HoverApp(told: told) }
  return registry
}

private let apps = [
  "pads", "covered", "partly", "list", "drag", "menu", "tracked", "hover",
]

private func parse(_ source: String) throws -> Scenario {
  try ScenarioParser.parse(source, file: "t.scn", knownApps: apps)
}

@MainActor
private func play(_ source: String, told: Told = Told()) async throws -> ScenarioReport {
  await ScenarioPlayer.run(try parse(source), name: "t.scn", registry: registry(told))
}

private func failures(_ report: ScenarioReport) -> String {
  report.failures.map { "\($0.line) \($0.verb): \($0.message)" }.joined(separator: "\n")
}

private func parseMessage(_ source: String) -> String? {
  do {
    _ = try parse(source)
    return nil
  } catch let error as ScenarioParseError {
    return error.message
  } catch {
    return "\(error)"
  }
}

// MARK: Parsing

struct PointerStatementParserTests {
  private static func spelled(_ statement: Statement) -> String {
    func time(_ time: Duration?) -> String {
      time.map { " at \(PointerName.milliseconds($0))ms" } ?? ""
    }
    switch statement {
    case .click(let button, let target, let at):
      return "click \(PointerName.name(of: button)) \(target)\(time(at))"
    case .clickTwice(let button, let target, let at):
      return "double-click \(PointerName.name(of: button)) \(target)\(time(at))"
    case .wheel(let direction, let count, let target, let at):
      return "wheel \(PointerName.name(of: direction)) \(count) \(target)\(time(at))"
    case .drag(let button, let from, let to, let at):
      return "drag \(PointerName.name(of: button)) \(from) to \(to)\(time(at))"
    default:
      return "\(statement)"
    }
  }

  private func statement(_ line: String) throws -> Statement {
    try #require(try parse("app pads\n" + line).lines.first?.statement)
  }

  @Test
  func `click, double-click, wheel, and drag take a selector or a cell and a time`()
    throws
  {
    assertInlineSnapshot(
      of: try [
        statement("click label=go"),
        statement("click 3,1"),
        statement("click right label=go"),
        statement("click middle 3,1 at 40ms"),
        statement("double-click label=go"),
        statement("double-click 3,1 at 2s"),
        statement("wheel down role=pad label=other"),
        statement("wheel up 3 0,0"),
        statement("drag label=go to role=pad label=other"),
        statement("drag right 0,0 to 4,1 at 10ms"),
      ].map(Self.spelled), as: .customDump
    ) {
      """
      [
        [0]: #"click left label="go""#,
        [1]: "click left 3,1",
        [2]: #"click right label="go""#,
        [3]: "click middle 3,1 at 40ms",
        [4]: #"double-click left label="go""#,
        [5]: "double-click left 3,1 at 2000ms",
        [6]: #"wheel down 1 role=pad label="other""#,
        [7]: "wheel up 3 0,0",
        [8]: #"drag left label="go" to role=pad label="other""#,
        [9]: "drag right 0,0 to 4,1 at 10ms"
      ]
      """
    }
  }

  @Test
  func `a malformed pointer statement is a parse error that says what it expects`() {
    let messages = [
      "click",
      "click label=go at",
      "click label=go at soon",
      "click 3,x",
      "double-click right",
      "wheel sideways label=go",
      "wheel down 0 label=go",
      "wheel down",
      "drag label=go",
      "drag label=go to",
      "drag to label=go",
      "expect hit 3,1",
      "expect hit x,y label=go",
      "expect mouse-tracking press",
      "expect mouse-tracking",
    ].map { "\($0) => \(parseMessage("app pads\n" + $0) ?? "parsed")" }

    assertInlineSnapshot(of: messages, as: .customDump) {
      """
      [
        [0]: "click => usage: click [BUTTON] TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; BUTTON is left, middle, right; TIME is 250ms or 2s",
        [1]: "click label=go at => usage: click [BUTTON] TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; BUTTON is left, middle, right; TIME is 250ms or 2s",
        [2]: "click label=go at soon => usage: click [BUTTON] TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; BUTTON is left, middle, right; TIME is 250ms or 2s",
        [3]: "click 3,x => locator term `3,x` is not key=value; accepted keys: type, layout, role, label, id, text, focused, focusable, nth",
        [4]: "double-click right => usage: double-click [BUTTON] TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; BUTTON is left, middle, right; TIME is 250ms or 2s",
        [5]: "wheel sideways label=go => usage: wheel up|down|left|right [N] TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; TIME is 250ms or 2s",
        [6]: "wheel down 0 label=go => a wheel count is a whole number of at least 1, got `0`",
        [7]: "wheel down => usage: wheel up|down|left|right [N] TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; TIME is 250ms or 2s",
        [8]: "drag label=go => usage: drag [BUTTON] TARGET to TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; BUTTON is left, middle, right; TIME is 250ms or 2s",
        [9]: "drag label=go to => usage: drag [BUTTON] TARGET to TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; BUTTON is left, middle, right; TIME is 250ms or 2s",
        [10]: "drag to label=go => usage: drag [BUTTON] TARGET to TARGET [at TIME]; TARGET is X,Y (column, row) or a selector; BUTTON is left, middle, right; TIME is 250ms or 2s",
        [11]: "expect hit 3,1 => usage: expect hit X,Y SEL (the cell is column, then row)",
        [12]: "expect hit x,y label=go => usage: expect hit X,Y SEL (the cell is column, then row)",
        [13]: "expect mouse-tracking press => usage: expect mouse-tracking none|buttons|motion",
        [14]: "expect mouse-tracking => usage: expect mouse-tracking none|buttons|motion"
      ]
      """
    }
  }
}

// MARK: Playing

@MainActor
struct PointerStatementPlayerTests {
  @Test
  func `a click by selector focuses the view and activates it`() async throws {
    let told = Told()

    let report = try await play(
      """
      app pads
      size 20x6
      expect focused none
      click label=go
      expect focused label=go
      expect text "taken 1"
      expect text "last go: release 2,0"
      """, told: told)

    expectNoDifference(failures(report), "")
    expectNoDifference(told.withoutReleases, ["go: press 2,0"])
  }

  @Test
  func
    `a click by cell reaches the view under the cell and a right click is not a left one`()
    async throws
  {
    let told = Told()

    let report = try await play(
      """
      app pads
      size 20x6
      click 1,1
      click right 3,0
      expect focused none
      """, told: told)

    expectNoDifference(failures(report), "")
    expectNoDifference(told.withoutReleases, ["other: press 1,0", "go: press 3,0"])
    expectNoDifference(
      report.trace.map(\.event.summary),
      ["resize 20x6", "mouse press left 1,1", "mouse press right 3,0"])
    expectNoDifference(
      report.trace.map { $0.queued?.map(\.summary) },
      [nil, ["mouse release left 1,1"], ["mouse release right 3,0"]])
  }

  @Test
  func `a selector resolves to its centre, or to the first cell that is hit`()
    async throws
  {
    let told = Told()

    // `under` is 10 cells wide and its centre is (5,0); `over` is drawn in front of
    // columns 0 to 5, so the first cell of `under` that a press hits is (6,0).
    let report = try await play(
      """
      app partly
      size 20x6
      click label=under
      """, told: told)

    expectNoDifference(failures(report), "")
    expectNoDifference(told.withoutReleases, ["under: press 6,0"])
  }

  @Test
  func `a click on a view that is covered fails and names what covers it`() async throws {
    let told = Told()

    let report = try await play(
      """
      app covered
      size 20x6
      click label=under
      expect hit 1,0 label=under
      expect hit 1,0 label=over
      """, told: told)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      3 click: no press reaches `root/index(0)/index(0)` (Pad "under"): at 2,0, its centre, `root/index(0)/index(1)` (Pad "over") covers it
      4 expect hit: a press at 1,0 reaches `root/index(0)/index(1)`, not `root/index(0)/index(0)`
      """
    }
    #expect(told.lines.isEmpty)
  }

  @Test
  func `a click on a selector that matches nothing fails like focus does`() async throws {
    let report = try await play("app pads\nclick label=nobody\n")

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      2 click: locator `label="nobody"` matches no node, so there is nothing to press
      """
    }
  }

  @Test
  func
    `a double click delivers the second press with count 2 and two clicks deliver 1 and 1`()
    async throws
  {
    let double = Told()
    let doubleReport = try await play(
      "app pads\nsize 20x6\ndouble-click label=go\n", told: double)
    let plain = Told()
    let plainReport = try await play(
      "app pads\nsize 20x6\nclick label=go\nclick label=go\n", told: plain)

    expectNoDifference(failures(doubleReport), "")
    expectNoDifference(failures(plainReport), "")
    expectNoDifference(double.withoutReleases, ["go: press 2,0", "go: press 2,0 x2"])
    expectNoDifference(plain.withoutReleases, ["go: press 2,0", "go: press 2,0"])
  }

  @Test
  func `times on clicks decide whether the second press is a double click`() async throws
  {
    let near = Told()
    let far = Told()
    let doubled = Told()

    let nearReport = try await play(
      "app pads\nsize 20x6\nclick label=go at 0ms\nclick label=go at 200ms\n", told: near)
    let farReport = try await play(
      "app pads\nsize 20x6\nclick label=go at 0ms\nclick label=go at 2s\n", told: far)
    let doubledReport = try await play(
      "app pads\nsize 20x6\ndouble-click label=go at 5s\nclick label=go at 5300ms\n",
      told: doubled)

    expectNoDifference(failures(nearReport), "")
    expectNoDifference(failures(farReport), "")
    expectNoDifference(failures(doubledReport), "")
    expectNoDifference(near.withoutReleases, ["go: press 2,0", "go: press 2,0 x2"])
    expectNoDifference(far.withoutReleases, ["go: press 2,0", "go: press 2,0"])
    expectNoDifference(
      doubled.withoutReleases, ["go: press 2,0", "go: press 2,0 x2", "go: press 2,0 x3"])
  }

  @Test
  func `a wheel turn over a list scrolls it`() async throws {
    let told = Told()

    let report = try await play(
      """
      app list
      size 20x6
      wheel down label=list
      wheel down 2 label=list
      expect text "offset 3"
      wheel up 3,0
      expect text "offset 2"
      """, told: told)

    expectNoDifference(failures(report), "")
    expectNoDifference(
      told.withoutReleases,
      [
        "list: scroll-down 2,0", "list: scroll-down 2,0", "list: scroll-down 2,0",
        "list: scroll-up 3,0",
      ])
  }

  @Test
  func `a drag reaches only the view that took the press, wherever it ends`() async throws
  {
    let told = Told()

    let report = try await play(
      """
      app drag
      size 20x6
      drag label=grab to 2,1
      """, told: told)

    expectNoDifference(failures(report), "")
    expectNoDifference(
      told.lines,
      ["grab: press 2,0", "grab: drag 2,1 outside", "grab: release 2,1 outside"])
  }

  @Test
  func `a click outside an open menu closes it`() async throws {
    let told = Told()

    let report = try await play(
      """
      app menu
      size 20x6
      expect text "menu open"
      click label=list
      expect text "menu closed"
      """, told: told)

    expectNoDifference(failures(report), "")
    expectNoDifference(told.withoutReleases, ["menu: press 2,1 outside"])
  }
}

// MARK: Reading a hit

@MainActor
struct PointerHitTests {
  @Test
  func `expect hit passes for the view a press reaches and fails naming the other`()
    async throws
  {
    let report = try await play(
      """
      app covered
      size 20x6
      expect hit 1,0 label=over
      expect hit 1,0 label=under
      expect hit 15,3 label=over
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      4 expect hit: a press at 1,0 reaches `root/index(0)/index(1)`, not `root/index(0)/index(0)`
      5 expect hit: a press at 15,3 reaches no view
      """
    }
  }

  @Test
  func `hit prints the view a press reaches and the chain it is offered along`() async {
    let text = await run("hit", "menu", "1,1", "20x6", "--pretty")
    let json = await run("hit", "menu", "1,1", "20x6")
    let nowhere = await run("hit", "menu", "19,5", "20x6", "--pretty")
    let outside = await run("hit", "menu", "30,1", "20x6", "--pretty")

    assertInlineSnapshot(of: text, as: .customDump) {
      #"""
      CommandOutput(
        exitCode: 0,
        stdout: """
          hit menu at 1,1 on 20x6
          reaches: root/index(0)/index(1) (Pad, role pad) label "list" asks presses, wheel
          chain, innermost first:
            root/index(0)/index(1)/body/index(0) (Text, role text) label "list."
            root/index(0)/index(1)/body (TupleView)
            root/index(0)/index(1) (Pad, role pad) label "list" asks presses, wheel
            root/index(0) (VStack, role col)
            root (TupleView)
          offered a press, in order:
            root/index(0)/index(0)/index(0)/index(0) (Pad, role pad) label "menu" asks presses, outside-presses
            root/index(0)/index(1) (Pad, role pad) label "list" asks presses, wheel
          
          """,
        stderr: ""
      )
      """#
    }
    assertInlineSnapshot(of: json, as: .customDump) {
      #"""
      CommandOutput(
        exitCode: 0,
        stdout: """
          {"app":"menu","chain":[{"asks":[],"label":"list.","path":"root/index(0)/index(1)/body/index(0)","role":"text","type":"Text"},{"asks":[],"path":"root/index(0)/index(1)/body","type":"TupleView"},{"asks":["presses","wheel"],"label":"list","path":"root/index(0)/index(1)","role":"pad","type":"Pad"},{"asks":[],"path":"root/index(0)","role":"col","type":"VStack"},{"asks":[],"path":"root","type":"TupleView"}],"command":"hit","exitCode":0,"offered":[{"asks":["presses","outside-presses"],"label":"menu","path":"root/index(0)/index(0)/index(0)/index(0)","role":"pad","type":"Pad"},{"asks":["presses","wheel"],"label":"list","path":"root/index(0)/index(1)","role":"pad","type":"Pad"}],"position":"1,1","reaches":{"asks":["presses","wheel"],"label":"list","path":"root/index(0)/index(1)","role":"pad","type":"Pad"},"size":"20x6"}
          
          """,
        stderr: ""
      )
      """#
    }
    assertInlineSnapshot(of: nowhere, as: .customDump) {
      #"""
      CommandOutput(
        exitCode: 0,
        stdout: """
          hit menu at 19,5 on 20x6
          reaches: nothing
          offered a press, in order:
            root/index(0)/index(0)/index(0)/index(0) (Pad, role pad) label "menu" asks presses, outside-presses
          
          """,
        stderr: ""
      )
      """#
    }
    assertInlineSnapshot(of: outside, as: .customDump) {
      #"""
      CommandOutput(
        exitCode: 2,
        stdout: "",
        stderr: """
          error: cell 30,1 is outside the 20x6 screen
          
          """
      )
      """#
    }
  }

  private func run(_ arguments: String...) async -> CommandOutput {
    await HarnessCLI.run(
      arguments: arguments, registry: registry(Told()), inputIsTerminal: false,
      outputIsTerminal: false, configuration: .default, executableName: "tessera")
  }
}

// MARK: Mouse tracking

@MainActor
struct PointerTrackingStatementTests {
  @Test
  func `tracking is requested only while a view asks for pointer input`() async throws {
    let report = try await play(
      """
      app tracked
      size 20x6
      expect mouse-tracking none
      key m
      expect mouse-tracking buttons
      expect mouse-tracking none
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      6 expect mouse-tracking: the application asks the terminal for buttons pointer tracking
      """
    }
  }

  @Test
  func `a view that asks for hover motion asks for motion tracking`() async throws {
    let report = try await play(
      """
      app hover
      size 20x6
      expect mouse-tracking none
      key m
      expect mouse-tracking motion
      """)

    expectNoDifference(failures(report), "")
  }
}

// MARK: Trace and replay

@MainActor
struct PointerTraceTests {
  private let source = """
    app pads
    size 20x6
    click label=go
    double-click role=pad label=other
    wheel down role=pad label=other
    drag label=go to role=pad label=other
    """

  private func records(_ source: String, told: Told = Told()) async throws
    -> [TraceRecord]
  {
    let report = try await play(source, told: told)
    expectNoDifference(failures(report), "")
    return report.trace
  }

  private func replay(
    _ records: [TraceRecord], app: String, told: Told = Told()
  ) async -> ScenarioReport {
    await Replayer.replay(
      text: TraceFile.text(of: records), file: "run.trace.jsonl", app: app,
      registry: registry(told))
  }

  @Test
  func `a pointer step is recorded with its cell, button, time, and routing`()
    async throws
  {
    let records = try await records(source)

    assertInlineSnapshot(of: records.map(\.event.summary), as: .customDump) {
      """
      [
        [0]: "resize 20x6",
        [1]: "mouse press left 2,0",
        [2]: "mouse press left 2,1",
        [3]: "mouse scroll down 2,1",
        [4]: "mouse press left 2,0"
      ]
      """
    }
    assertInlineSnapshot(of: records.dropFirst().first?.line ?? "", as: .lines) {
      #"""
      {"cost":{"bodies":4,"bytes":38,"measures":52,"placements":20,"renders":4},"dispatch":[{"described":"press \"2,0\"","disposition":"handled","event":"mouse press left 2,0","handledBy":"root/index(0)/index(0)","path":["root/index(0)/index(0)"],"stage":"hit"},{"described":"release \"2,0\"","disposition":"handled","event":"mouse release left 2,0","handledBy":"root/index(0)/index(0)","path":["root/index(0)/index(0)"],"stage":"captured"}],"drew":true,"event":{"button":"left","kind":"press","position":"2,0","type":"mouse"},"focus":[{"cause":"click","to":"root/index(0)/index(0)"}],"nodes":{"added":[],"changed":["root","root/index(0)","root/index(0)/index(2)"],"removed":[]},"queued":[{"button":"left","kind":"release","position":"2,0","type":"mouse"}],"reasons":["layoutEnvironmentChanged","layoutViewChanged","renderEnvironmentChanged","renderRequested","renderViewChanged","updateRequested"],"rows":[2,3],"seq":1,"version":4}
      """#
    }
    assertInlineSnapshot(
      of: records.compactMap(\.dispatch).flatMap(\.self), as: .customDump
    ) {
      """
      [
        [0]: TraceRecord.Dispatch(
          event: "mouse press left 2,0",
          disposition: "handled",
          handledBy: "root/index(0)/index(0)",
          stage: "hit",
          described: #"press "2,0""#,
          path: [
            [0]: "root/index(0)/index(0)"
          ]
        ),
        [1]: TraceRecord.Dispatch(
          event: "mouse release left 2,0",
          disposition: "handled",
          handledBy: "root/index(0)/index(0)",
          stage: "captured",
          described: #"release "2,0""#,
          path: [
            [0]: "root/index(0)/index(0)"
          ]
        ),
        [2]: TraceRecord.Dispatch(
          event: "mouse press left 2,1",
          disposition: "handled",
          handledBy: "root/index(0)/index(1)",
          stage: "hit",
          described: #"press "2,0""#,
          path: [
            [0]: "root/index(0)/index(1)"
          ]
        ),
        [3]: TraceRecord.Dispatch(
          event: "mouse release left 2,1",
          disposition: "handled",
          handledBy: "root/index(0)/index(1)",
          stage: "captured",
          described: #"release "2,0""#,
          path: [
            [0]: "root/index(0)/index(1)"
          ]
        ),
        [4]: TraceRecord.Dispatch(
          event: "mouse press left 2,1",
          disposition: "handled",
          handledBy: "root/index(0)/index(1)",
          stage: "hit",
          described: #"press "2,0 x2""#,
          path: [
            [0]: "root/index(0)/index(1)"
          ]
        ),
        [5]: TraceRecord.Dispatch(
          event: "mouse release left 2,1",
          disposition: "handled",
          handledBy: "root/index(0)/index(1)",
          stage: "captured",
          described: #"release "2,0 x2""#,
          path: [
            [0]: "root/index(0)/index(1)"
          ]
        ),
        [6]: TraceRecord.Dispatch(
          event: "mouse scroll down 2,1",
          disposition: "handled",
          handledBy: "root/index(0)/index(1)",
          stage: "hit",
          described: #"scroll-down "2,0""#,
          path: [
            [0]: "root/index(0)/index(1)"
          ]
        ),
        [7]: TraceRecord.Dispatch(
          event: "mouse press left 2,0",
          disposition: "handled",
          handledBy: "root/index(0)/index(0)",
          stage: "hit",
          described: #"press "2,0""#,
          path: [
            [0]: "root/index(0)/index(0)"
          ]
        ),
        [8]: TraceRecord.Dispatch(
          event: "mouse drag left 2,1",
          disposition: "handled",
          handledBy: "root/index(0)/index(0)",
          stage: "captured",
          described: #"drag "2,1 outside""#,
          path: [
            [0]: "root/index(0)/index(0)"
          ]
        ),
        [9]: TraceRecord.Dispatch(
          event: "mouse release left 2,1",
          disposition: "handled",
          handledBy: "root/index(0)/index(0)",
          stage: "captured",
          described: #"release "2,1 outside""#,
          path: [
            [0]: "root/index(0)/index(0)"
          ]
        )
      ]
      """
    }
  }

  @Test
  func `a recorded pointer scenario replays clean, times and all`() async throws {
    let recorded = Told()
    let records = try await records(source, told: recorded)

    let replayed = Told()
    let report = await replay(records, app: "pads", told: replayed)

    expectNoDifference(report.failures.map(\.message), [])
    expectNoDifference(replayed.lines, recorded.lines)
    #expect(replayed.lines.contains("other: press 2,0 x2"))
  }

  @Test
  func `a routing change is reported as a difference in the outcome`() async throws {
    var records = try await records("app pads\nsize 20x6\nclick label=go\n")
    records[1].dispatch?[0].handledBy = "root/index(0)/index(1)"
    records[1].dispatch?[0].stage = "ancestor"
    records[1].dispatch?[0].described = "press 4,4"

    let report = await replay(records, app: "pads")

    assertInlineSnapshot(of: report.failures.map(\.message), as: .customDump) {
      """
      [
        [0]: "the way the step routed its events differs from the recording"
      ]
      """
    }
  }

  @Test
  func `a double click that is replayed without its times would not carry count 2`()
    async throws
  {
    var records = try await records("app pads\nsize 20x6\ndouble-click label=go\n")
    for index in records.indices {
      records[index].event.at = nil
    }

    let report = await replay(records, app: "pads")

    #expect(!report.failures.isEmpty)
  }

  @Test
  func `a version 3 trace holds mouse events replay refuses, and says to record again`()
    async throws
  {
    var records = try await records("app pads\nsize 20x6\nclick label=go\n")
    for index in records.indices where records[index].event.type == "mouse" {
      records[index].event.type = "other"
      records[index].event.kind = nil
      records[index].event.detail = "mouse"
      records[index].event.button = nil
      records[index].event.position = nil
      records[index].event.modifiers = nil
      records[index].event.at = nil
      records[index].version = 3
    }

    let report = await replay(records, app: "pads")

    assertInlineSnapshot(of: report.failures.map(\.message), as: .customDump) {
      """
      [
        [0]: "step 1 holds an event replay cannot deliver: mouse (not replayable); a mouse event recorded before trace version 4 keeps no cell or time, so record the scenario again"
      ]
      """
    }
  }

  @Test
  func `a mouse event with a modifier survives the trace file`() throws {
    let event = MouseEvent(
      kind: .press(.right), position: TerminalPosition(column: 3, row: 2),
      modifiers: [.control, .shift])
    let record = TraceRecord(
      seq: 1, event: TraceEvent(.mouse(event), at: .milliseconds(1_250)), drew: false,
      reasons: [], nodes: .init(added: [], changed: [], removed: []), rows: [],
      cost: StepCost(bodies: 0, bytes: 0, measures: 0, placements: 0, renders: 0))

    let read = try TraceFile.records(in: record.line + "\n")

    expectNoDifference(read, [record])
    #expect(read[0].event.inputEvent == .mouse(event))
    #expect(read[0].event.at == 1_250)
  }
}
