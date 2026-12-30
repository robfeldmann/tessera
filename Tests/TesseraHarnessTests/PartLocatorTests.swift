import CustomDump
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

/// What the fixture kind's selection is, owned by the app as a model is.
private final class Choice {
  var selected = "one"
  var pressed: [String] = []
  /// How many times a view was asked to draw its parts again to name them.
  var partCalls = 0
}

/// A strip of three words drawn as one run of cells, whose parts are the words: a press on a
/// word selects it.
private struct Words: LeafView, DescribedView {
  static let titles = ["one", "two", "three"]
  private static let columns = [0, 4, 8]

  let choice: Choice

  var viewDescription: ViewDescription {
    ViewDescription(role: "words", label: "Words")
  }

  var pointerInterest: PointerInterest { .presses }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 13, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write("one two three", at: TerminalPosition(column: 0, row: 0))
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    choice.partCalls += 1
    return Self.titles.enumerated().map { index, title in
      DescribedPart(
        role: "word", label: title,
        rect: Rect(column: Self.columns[index], row: 0, columns: title.count, rows: 1),
        props: ["selected": .bool(title == choice.selected)])
    }
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard pointer.kind == .press(.left),
      let index = Self.titles.indices.last(where: {
        Self.columns[$0] <= pointer.position.column
      })
    else {
      return nil
    }
    return DescribedEvent(name: "select", value: .string(Self.titles[index]))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select", case .string(let title)? = event.value else {
      return .ignored
    }
    choice.selected = title
    choice.pressed.append(title)
    return .handled
  }
}

/// A one-line described view labelled `two`, like the word of that name, that takes a press
/// and an event as the word "tagged".
private struct Tag: LeafView, DescribedView {
  let choice: Choice

  var viewDescription: ViewDescription {
    ViewDescription(role: "tag", label: "two")
  }

  var pointerInterest: PointerInterest { .presses }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 3, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write("two", at: TerminalPosition(column: 0, row: 0))
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    pointer.kind == .press(.left)
      ? DescribedEvent(name: "select", value: .string("tag")) : nil
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard case .string(let title)? = event.value else {
      return .ignored
    }
    choice.pressed.append(title)
    return .handled
  }
}

/// The words strip on the first row and a described view labelled like one of its words
/// under it.
private final class DupApp: Application {
  let choice: Choice

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Words(choice: choice)
      Tag(choice: choice)
    }
  }

  init(_ choice: Choice) {
    self.choice = choice
  }

  func apply(_ event: InputEvent) {}
}

private final class WordsApp: Application {
  let choice: Choice
  let layered: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      TextRows("header")
      if layered {
        ZStack(alignment: .topLeading) { Words(choice: choice) }
          .padding(EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 0))
      } else {
        Words(choice: choice)
      }
      TextRows("chosen \(choice.selected)")
    }
  }

  init(_ choice: Choice, layered: Bool) {
    self.choice = choice
    self.layered = layered
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func registry(_ choice: Choice) -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("words", viewports: [.desktop]) { WordsApp(choice, layered: false) }
  registry.register("layered", viewports: [.desktop]) { WordsApp(choice, layered: true) }
  registry.register("dup", viewports: [.desktop]) { DupApp(choice) }
  return registry
}

@MainActor
private func play(_ source: String, _ choice: Choice) async throws -> ScenarioReport {
  let scenario = try ScenarioParser.parse(
    source, file: "t.scn", knownApps: ["words", "layered", "dup"])
  return await ScenarioPlayer.run(scenario, name: "t.scn", registry: registry(choice))
}

@MainActor
@Suite
struct PartLocatorTests {
  @Test
  func `a part is listed under its owner with a path, a place, and a label`() async throws
  {
    let choice = Choice()
    var projection: Projection?
    try await registry(choice).withHeadlessHost(
      "words", at: .custom(TerminalSize(columns: 20, rows: 4))
    ) { host in
      projection = host.projection
    }

    let parts = try #require(projection).parts
    assertInlineSnapshot(
      of: parts.map {
        "\($0.path) owner=\($0.owner ?? "-") \($0.type) \($0.role ?? "-") "
          + "\($0.label ?? "-") \($0.frame.text) clip=\($0.clip.text)"
      }.joined(separator: "\n"),
      as: .lines
    ) {
      """
      root/index(0)/index(1)/branch(false)/index(0)#word(0) owner=root/index(0)/index(1)/branch(false)/index(0) part word one 0,1,3x1 clip=0,1,3x1
      root/index(0)/index(1)/branch(false)/index(0)#word(1) owner=root/index(0)/index(1)/branch(false)/index(0) part word two 4,1,3x1 clip=4,1,3x1
      root/index(0)/index(1)/branch(false)/index(0)#word(2) owner=root/index(0)/index(1)/branch(false)/index(0) part word three 8,1,5x1 clip=8,1,5x1
      """
    }
  }

  @Test
  func `a click by a part's role and label presses the cells the part covers`()
    async throws
  {
    let choice = Choice()
    let report = try await play(
      """
      app words
      expect node role=word label=two frame 4,1,3x1
      click role=word label=two
      expect text 2 "chosen two"
      click role=word label=three
      expect text 2 "chosen three"
      """, choice)

    expectNoDifference(report.failures, [])
    expectNoDifference(choice.pressed, ["two", "three"])
  }

  @Test
  func `a part's frame is where the owner stands on screen, under a ZStack and padding`()
    async throws
  {
    let choice = Choice()
    let report = try await play(
      """
      app layered
      expect node role=word label=three frame 10,1,5x1
      click role=word label=three
      expect text 2 "chosen three"
      expect hit 10,1 role=words
      """, choice)

    expectNoDifference(report.failures, [])
    expectNoDifference(choice.pressed, ["three"])
  }

  @Test
  func `a part that matches several nodes asks for nth and a missing part says so`()
    async throws
  {
    let choice = Choice()
    let report = try await play(
      """
      app words
      click role=word
      click role=word label=four
      click role=words label=two
      """, choice)

    expectNoDifference(
      report.failures.map(\.message),
      [
        "locator `role=word` matches 3 nodes; add nth=",
        "locator `role=word label=\"four\"` matches no node, so there is nothing to press",
        "locator `role=words label=\"two\"` matches no node, so there is nothing to press",
      ])
    expectNoDifference(choice.pressed, [])
  }

  @Test
  func
    `a kind under a ZStack takes a click, an event, and a node expectation by role and label`()
    async throws
  {
    let choice = Choice()
    let report = try await play(
      """
      app layered
      expect node role=words label=Words frame 2,1,13x1
      click role=words label=Words
      event role=words select three
      expect text 2 "chosen three"
      event label=Words select two
      expect text 2 "chosen two"
      """, choice)

    expectNoDifference(report.failures, [])
    expectNoDifference(choice.pressed, ["two", "three", "two"])
  }

  @Test
  func `expect hit on a part holds only for the cells of that part`() async throws {
    let choice = Choice()
    let report = try await play(
      """
      app words
      expect hit 8,1 role=word label=three
      expect hit 0,1 role=word label=three
      """, choice)

    expectNoDifference(
      report.failures.map(\.message),
      [
        "cell 0,1 is not a cell of "
          + "`root/index(0)/index(1)/branch(false)/index(0)#word(2)`"
      ])
  }

  @Test
  func `an event sent to a part is refused naming the part and its owner`() async throws {
    let choice = Choice()
    let report = try await play(
      """
      app words
      event role=word label=two select two
      event role=word select two
      """, choice)

    let owner = "root/index(0)/index(1)/branch(false)/index(0)"
    expectNoDifference(
      report.failures.map(\.message),
      [
        "`\(owner)#word(1)` is a part of `\(owner)`, not a view that takes events; "
          + "send the event `select` to the owner `\(owner)`",
        "locator `role=word` matches 3 parts of views, which take no events; send the "
          + "event `select` to the owner",
      ])
    expectNoDifference(choice.pressed, [])
  }

  @Test
  func `nth counts nodes and parts in tree order, and an event counts nodes only`()
    async throws
  {
    let choice = Choice()
    let report = try await play(
      """
      app dup
      click label=two nth=0
      click label=two nth=1
      event label=two select tagged
      """, choice)

    expectNoDifference(report.failures, [])
    expectNoDifference(choice.pressed, ["two", "tag", "tagged"])
  }

  @Test
  func
    `parts are named when a projection is made and never for a frame or a diagnostics read`()
    async throws
  {
    let choice = Choice()
    try await registry(choice).withHeadlessHost(
      "words", at: .custom(TerminalSize(columns: 20, rows: 4))
    ) { host in
      try await host.send(.key(Key(code: .character("x"))))
      _ = host.diagnostics
      expectNoDifference(choice.partCalls, 0)
      _ = host.projection
      expectNoDifference(choice.partCalls, 1)
    }
  }
}
