import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A kind that draws the tone its body reads, or `none`.
private struct ToneProbe: KindView {
  static var role: String { "toneProbe" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] { [] }

  var body: some View {
    EnvironmentReader { environment in
      TesseraCore.Text(environment.commonProps.tone.map { "\($0)" } ?? "none")
    }
  }
}

/// An app's own view whose body is a kind.
private struct Deploys: View {
  var body: some View {
    Rule("deploys")
  }
}

/// An app's own view whose body is two kinds.
private struct TwoRules: View {
  var body: some View {
    Rule("a")
    Rule("b")
  }
}

/// How many states a ``SerialLeaf`` made, and the model that says whether the leaf is
/// hidden.
private final class HidingModel {
  var hidden = false
  var statesMade = 0
  var clicks = 0
}

/// A leaf that draws the serial its state was made with, so a state that survives draws
/// the same serial and a remounted one draws the next.
private struct SerialLeaf: LeafView {
  typealias NodeState = Int

  let model: HidingModel

  func makeState() -> Int {
    model.statesMade += 1
    return model.statesMade
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Int,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Int,
    environment: EnvironmentValues
  ) {
    region.write("\(state)", at: TerminalPosition(column: 0, row: 0))
  }
}

/// A kind that counts the clicks it receives and holds a ``SerialLeaf``.
private struct ClickProbe: KindView {
  static var role: String { "clickProbe" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] { [] }

  let model: HidingModel

  var body: some View {
    SerialLeaf(model: model)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    model.clicks += 1
    return .handled
  }
}

/// A row of a probe between two texts, which hides when the model says so.
private struct HidingRow: View {
  let model: HidingModel

  var body: some View {
    Row(spacing: .xs) {
      TesseraCore.Text("a")
      ClickProbe(model: model).hidden(model.hidden)
      TesseraCore.Text("b")
    }
  }
}

/// A probe hidden when the model says so, beside a column whose probe hides with it.
private struct HidingProbes: View {
  let model: HidingModel

  var body: some View {
    Row(spacing: .xs) {
      ClickProbe(model: model).hidden(model.hidden)
      Col { ClickProbe(model: model) }.hidden(model.hidden)
    }
  }
}

/// Three rules in a row, the middle one holding a rule of its own and hidden when the
/// model says so, above a rule whose `end` slot holds only a rule that hides with it.
private struct HidingRules: View {
  let model: HidingModel

  var body: some View {
    Col {
      Row {
        Rule("a")
        Rule("b") { Rule("inner") }.hidden(model.hidden)
        Rule("c")
      }
      Rule("slot") { Rule("only").hidden(model.hidden) }
    }
  }
}

/// The text `graph` draws now, each line's trailing spaces trimmed.
@MainActor
private func text(of graph: ViewGraph, columns: Int, rows: Int) -> String {
  var buffer = Buffer(size: TerminalSize(columns: columns, rows: rows))
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<rows)
    .map { row in
      let line = (0..<columns)
        .map { column -> String in
          if case .grapheme(let grapheme) = buffer[row, column].content {
            return grapheme
          }
          return " "
        }
        .joined()
      return String(line.reversed().drop { $0 == " " }.reversed())
    }
    .joined(separator: "\n")
}

/// The described tree of `root`, one node a line: its role or `cells`, its key, and its
/// common props.
@MainActor
private func outline<Root: View>(_ root: Root) -> String {
  let graph = ViewGraph(root: { root }, size: TerminalSize(columns: 40, rows: 12))
  return outline(of: graph)
}

/// The described tree of `graph` after a layout, one node a line: its role or `cells`, its
/// label when `labels` is `true`, its key, and its common props.
@MainActor
private func outline(of graph: ViewGraph, labels: Bool = false) -> String {
  graph.layoutIfNeeded()
  var lines: [String] = []
  func append(_ node: DescribedNode, depth: Int, slot: String?) {
    var line = String(repeating: "  ", count: depth)
    if let slot {
      line += "\(slot): "
    }
    line += node.viewDescription?.role ?? "cells"
    if labels, let label = node.viewDescription?.label {
      line += " \(label)"
    }
    if let key = node.key {
      line += " key=\(key)"
    }
    for (name, value) in node.nodeProps.sorted(by: { $0.key < $1.key }) {
      line += " \(name)=\(value)"
    }
    lines.append(line)
    for child in node.children {
      append(child, depth: depth + 1, slot: nil)
    }
    for (name, nodes) in node.slots.sorted(by: { $0.key < $1.key }) {
      for child in nodes {
        append(child, depth: depth + 1, slot: name)
      }
    }
  }
  for node in graph.describedNodes() {
    append(node, depth: 0, slot: nil)
  }
  return lines.joined(separator: "\n")
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CommonPropsTests {
  @Test
  func `each common prop describes on the kind's node under its Swift name`() {
    let card = Card("Deploys") { Rule("today") }
      .role("ops.card")
      .tone(.warning)
      .mark(.pick)
      .help("Today's deploys")
      .accessibilityLabel("deploys")
      .link("https://example.com/deploys")
      .grow(2)
      .shrink()
      .basis(.fraction(0.5))
      .frame(minWidth: .characters(10), maxHeight: .lines(4))
    assertInlineSnapshot(of: outline(card), as: .lines) {
      #"""
      card accessibilityLabel=string("deploys") basis=record(["fraction": TesseraCore.DescriptionValue.number(0.5)]) grow=number(2.0) help=string("Today\'s deploys") link=string("https://example.com/deploys") mark=name("pick") maxHeight=record(["lines": TesseraCore.DescriptionValue.cells(4)]) minWidth=record(["characters": TesseraCore.DescriptionValue.cells(10)]) role=string("ops.card") shrink=number(1.0) tone=name("warning")
        rule
      """#
    }
  }

  @Test
  func `a kind in a slot keeps its own props and none of its holder's`() {
    let card = Card("Deploys") {
      Rule("today").tone(.info)
      Rule("yesterday")
    }
    .tone(.warning)
    assertInlineSnapshot(of: outline(card), as: .lines) {
      """
      card tone=name("warning")
        rule tone=name("info")
        rule
      """
    }
  }

  @Test
  func `a modifier inside or around a ForEach gives each kind its props`() {
    let col = Col {
      ForEach(["a", "b"], id: \.self) { name in
        Rule(name).help(name)
      }
      .tone(.success)
    }
    assertInlineSnapshot(of: outline(col), as: .lines) {
      """
      col
        rule key=a help=string("a") tone=name("success")
        rule key=b help=string("b") tone=name("success")
      """
    }
  }

  @Test
  func `of two modifiers of one prop the nearer the view wins`() {
    let rules = Col {
      Rule("nearer").tone(.info).tone(.warning)
      Rule("cleared").tone(nil).tone(.warning)
      Rule("bounds")
        .frame(minWidth: .characters(4))
        .frame(minWidth: .characters(9), maxWidth: .characters(20))
    }
    assertInlineSnapshot(of: outline(rules), as: .lines) {
      """
      col
        rule tone=name("info")
        rule
        rule maxWidth=record(["characters": TesseraCore.DescriptionValue.cells(20)]) minWidth=record(["characters": TesseraCore.DescriptionValue.cells(4)])
      """
    }
  }

  @Test
  func `a view that is not a kind gives the props to the first node the walk makes`() {
    let views = Col {
      TesseraCore.Text("plain").help("a tooltip")
      VStack { Rule("in a stack") }.tone(.warning)
      Deploys().tone(.error)
      TwoRules().link("https://example.com")
    }
    assertInlineSnapshot(of: outline(views), as: .lines) {
      """
      col
        cells help=string("a tooltip")
        col tone=name("warning")
          rule
        rule tone=name("error")
        rule link=string("https://example.com")
        rule link=string("https://example.com")
      """
    }
  }

  @Test
  func `a hidden prop describes as given and a nearer modifier wins`() {
    let col = Col {
      Rule("shown").hidden(false)
      Rule("overridden").hidden(false).hidden(true).hidden(false)
    }
    assertInlineSnapshot(of: outline(col), as: .lines) {
      """
      col
        rule hidden=bool(false)
        rule hidden=bool(false)
      """
    }
    #expect(CommonProps(hidden: true).describedProps == ["hidden": .bool(true)])
  }

  @Test
  func `a hidden child between two shown ones in a row leaves one gap`() {
    let row = Row(spacing: .sm) {
      TesseraCore.Text("a")
      Col { TesseraCore.Text("hidden") }.hidden()
      TesseraCore.Text("b")
    }
    #expect(drawnText(row, columns: 20, rows: 1) == "a  b")
  }

  @Test
  func `a hidden child between two shown ones in a column leaves one gap`() {
    let col = Col(spacing: .md) {
      TesseraCore.Text("a")
      Row { TesseraCore.Text("hidden") }.hidden()
      TesseraCore.Text("b")
    }
    #expect(drawnText(col, columns: 10, rows: 3) == "a\n\nb")
  }

  @Test
  func `a hidden child between two shown ones in a wrapping row leaves one gap`() {
    let row = Row(spacing: .sm) {
      TesseraCore.Text("a")
      TesseraCore.Text("hidden").hidden()
      TesseraCore.Text("b")
    }
    .wrap()
    #expect(drawnText(row, columns: 20, rows: 1) == "a  b")
  }

  @Test
  func `a hidden child at a wrapping row's line break takes no room, gap or line`() {
    // Counted, the hidden child would not fit after `aaa` and would start a second line,
    // taking `bbb` with it; the text under the row shows how many lines the row takes.
    let col = Col(spacing: .none) {
      Row(spacing: .sm) {
        TesseraCore.Text("aaa")
        TesseraCore.Text("hidden").hidden()
        TesseraCore.Text("bbb")
      }
      .wrap()
      TesseraCore.Text("z")
    }
    #expect(drawnText(col, columns: 8, rows: 3) == "aaa  bbb\nz\n")
  }

  @Test
  func `a hidden child that grows or has a frame takes nothing`() {
    let row = Row(spacing: .xs) {
      TesseraCore.Text("a")
      TesseraCore.Text("grows").grow().hidden()
      TesseraCore.Text("grew").hidden().grow(3)
      TesseraCore.Text("framed").frame(minWidth: .characters(8)).hidden()
      TesseraCore.Text("bounded").hidden().frame(minWidth: .characters(8))
      TesseraCore.Text("b")
    }
    #expect(drawnText(row, columns: 20, rows: 1) == "a b")
  }

  @Test
  func `a hidden view stays mounted, so its state is the same shown again`() {
    let model = HidingModel()
    let graph = ViewGraph(
      root: { HidingRow(model: model) }, size: TerminalSize(columns: 10, rows: 1))
    #expect(text(of: graph, columns: 10, rows: 1) == "a 1 b")

    model.hidden = true
    graph.update()
    #expect(text(of: graph, columns: 10, rows: 1) == "a b")

    model.hidden = false
    graph.update()
    #expect(text(of: graph, columns: 10, rows: 1) == "a 1 b")
    #expect(model.statesMade == 1)
  }

  @Test
  func `a hidden view stays in the described tree in its place, with all it holds`() {
    let model = HidingModel()
    let graph = ViewGraph(
      root: { HidingRules(model: model) }, size: TerminalSize(columns: 40, rows: 4))
    assertInlineSnapshot(of: outline(of: graph, labels: true), as: .lines) {
      """
      col
        row
          rule a
          rule b hidden=bool(false)
            end: rule inner
          rule c
        rule slot
          end: rule only hidden=bool(false)
      """
    }

    model.hidden = true
    graph.update()
    assertInlineSnapshot(of: outline(of: graph, labels: true), as: .lines) {
      """
      col
        row
          rule a
          rule b hidden=bool(true)
            end: rule inner
          rule c
        rule slot
          end: rule only hidden=bool(true)
      """
    }
  }

  @Test
  func `a hidden view and all it holds take no events until shown`() throws {
    let model = HidingModel()
    let graph = ViewGraph(
      root: { HidingProbes(model: model) }, size: TerminalSize(columns: 10, rows: 1))
    graph.layoutIfNeeded()
    let row = try #require(graph.describedNodes().first)
    let probe = try #require(row.children.first).identity
    let inner = try #require(row.children.last?.children.first).identity
    let click = DescribedEvent(name: "click")
    #expect(try graph.deliver(click, to: probe) == .handled)
    #expect(try graph.deliver(click, to: inner) == .handled)
    #expect(model.clicks == 2)

    model.hidden = true
    graph.update()
    graph.layoutIfNeeded()
    #expect(throws: EventDeliveryError.hidden(probe)) {
      try graph.deliver(click, to: probe)
    }
    #expect(throws: EventDeliveryError.hidden(inner)) {
      try graph.deliver(click, to: inner)
    }
    #expect(model.clicks == 2)

    model.hidden = false
    graph.update()
    graph.layoutIfNeeded()
    #expect(try graph.deliver(click, to: probe) == .handled)
    #expect(try graph.deliver(click, to: inner) == .handled)
    #expect(model.clicks == 4)
  }

  @Test
  func `a kind's body reads its own props and not its holder's`() {
    #expect(drawnText(ToneProbe().tone(.warning), columns: 10, rows: 1) == "warning")
    let card = Card("c") { ToneProbe() }.tone(.warning)
    #expect(drawnText(card, columns: 12, rows: 3).contains("none"))
  }

  @Test
  func `an idle update of kinds with common props lays nothing out`() {
    let size = TerminalSize(columns: 40, rows: 6)
    let graph = ViewGraph(
      root: {
        Card("Deploys") { Rule("today").tone(.info).help("today") }
          .tone(.warning)
          .frame(minWidth: .characters(10))
      },
      size: size
    )
    var buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }

    graph.update()

    #expect(graph.statistics.invalidationReasons.values == [.updateRequested])
    #expect(!graph.needsLayout)
    #expect(!graph.needsRender)
  }

  @Test
  func `only the kind's own node records the common props among its overrides`() {
    let graph = ViewGraph(
      root: { Overlay("Deploys") { Rule("today") }.tone(.warning) },
      size: TerminalSize(columns: 40, rows: 6)
    )
    graph.layoutIfNeeded()
    let overrides = graph.diagnostics.nodes.compactMap { node in
      node.viewDescription.flatMap { description in
        ["overlay", "rule"].contains(description.role)
          ? "\(description.role): \(node.environmentOverrides)" : nil
      }
    }
    // The names are the key paths as Swift prints them, which differ by platform. The
    // overlay's box sets the stack context back to none for its content.
    let nodeProps = [String(reflecting: \EnvironmentValues.nodeProps)]
    let context = String(reflecting: \EnvironmentValues.kindStackContext)
    let ruleOverrides = [context, "stackAxis"]
    #expect(overrides == ["overlay: \(nodeProps)", "rule: \(ruleOverrides)"])
  }

  @Test
  func `the common props table covers the reference's and states each prop`() {
    let listed = Set(
      commonPropsTable.flatMap(\.references).map { String($0.prefix { $0 != "." }) }
    )
    #expect(listed.isDisjoint(with: commonPropsElsewhere.keys))
    #expect(listed.union(commonPropsElsewhere.keys) == referenceCommonProps)
    let stated = CommonProps.props.map { prop in
      StatedProp(
        name: prop.name, kinds: prop.kinds, names: prop.names, fields: prop.fields)
    }
    let expected = commonPropsTable.map { prop in
      StatedProp(
        name: prop.name,
        kinds: prop.kinds,
        names: Set(prop.names.values),
        fields: Set(prop.fields.values)
      )
    }
    #expect(stated == expected)
  }

  @Test
  func `each item of a ForEach under a common modifier lays out in its row or column`() {
    let rows = listModifiers.map { modifier in
      let row = drawnText(Row { modifier.wrap(letters()) }, columns: 12, rows: 3)
      let col = drawnText(Col { modifier.wrap(letters()) }, columns: 12, rows: 4)
      let column = col.split(separator: "\n").filter { !$0.isEmpty }.joined(
        separator: "/")
      return "\(modifier.name): \(row.split(separator: "\n").first ?? "") | \(column)"
    }
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      role: abc | a/b/c
      tone: abc | a/b/c
      mark: abc | a/b/c
      help: abc | a/b/c
      accessibilityLabel: abc | a/b/c
      link: abc | a/b/c
      hidden(false): abc | a/b/c
      grow: abc | a/b/c
      shrink: abc | a/b/c
      basis: abc | a/b/c
      frame: a b c | a/b/c
      if: abc | a/b/c
      group: <abc | </a/b/c
      """
    }
  }

  @Test
  func `each item of a hidden ForEach is hidden and keeps its place in the tree`() {
    let row = Row {
      TesseraCore.Text("x")
      letters().hidden()
      TesseraCore.Text("y")
    }
    #expect(drawnText(row, columns: 12, rows: 1) == "xy")
  }

  @Test
  func `a ForEach under common modifiers keys each node by its item and place`() {
    let row = Row {
      ForEach(["a", "b"], id: \.self) { name in
        Rule(name)
        Rule("\(name)!")
      }
      .frame(minWidth: .characters(2))
      .hidden(false)
      .tone(.success)
    }
    assertInlineSnapshot(of: outline(row), as: .lines) {
      """
      row
        rule key=a#0 hidden=bool(false) minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)]) tone=name("success")
        rule key=a#1 hidden=bool(false) minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)]) tone=name("success")
        rule key=b#0 hidden=bool(false) minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)]) tone=name("success")
        rule key=b#1 hidden=bool(false) minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)]) tone=name("success")
      """
    }
  }

  @Test
  func `an item under a common modifier keeps its state when one is inserted before it`()
  {
    let model = ListModel()
    let graph = ViewGraph(
      root: { SerialList(model: model) }, size: TerminalSize(columns: 10, rows: 1))
    #expect(text(of: graph, columns: 10, rows: 1) == "12")

    model.names.insert("z", at: 0)
    graph.update()
    #expect(text(of: graph, columns: 10, rows: 1) == "312")
    #expect(model.hiding.statesMade == 3)
  }

  @Test
  func `a nearer frame or hidden inside each item of a list wins as it does on one view`()
  {
    func bar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
      Row {
        content()
        TesseraCore.Text("|")
      }
    }
    let cases: [(name: String, oneByOne: AnyView, list: AnyView)] = [
      (
        "nearest frame",
        AnyView(
          bar {
            TesseraCore.Text("a").frame(minWidth: .characters(2)).frame(
              minWidth: .characters(6))
            TesseraCore.Text("b").frame(minWidth: .characters(2)).frame(
              minWidth: .characters(6))
            TesseraCore.Text("c").frame(minWidth: .characters(2)).frame(
              minWidth: .characters(6))
          }),
        AnyView(
          bar {
            ForEach(["a", "b", "c"], id: \.self) {
              TesseraCore.Text($0).frame(minWidth: .characters(2))
            }
            .frame(minWidth: .characters(6))
          })
      ),
      (
        "nearest hidden",
        AnyView(
          bar {
            TesseraCore.Text("a").hidden(false).hidden(true)
            TesseraCore.Text("b").hidden(false).hidden(true)
            TesseraCore.Text("c").hidden(false).hidden(true)
          }),
        AnyView(
          bar {
            ForEach(["a", "b", "c"], id: \.self) { TesseraCore.Text($0).hidden(false) }
              .hidden(true)
          })
      ),
      (
        "nearest frame described",
        AnyView(
          Row {
            Item("a").frame(minWidth: .characters(2)).frame(minWidth: .characters(6))
            Item("b").frame(minWidth: .characters(2)).frame(minWidth: .characters(6))
            Item("c").frame(minWidth: .characters(2)).frame(minWidth: .characters(6))
          }),
        AnyView(
          Row {
            ForEach(["a", "b", "c"], id: \.self) {
              Item($0).frame(minWidth: .characters(2))
            }
            .frame(minWidth: .characters(6))
          })
      ),
      (
        "fallback box",
        AnyView(
          Row {
            Attachment("xyz", size: 10).frame(maxWidth: .characters(2))
            Attachment("xyz", size: 10).frame(maxWidth: .characters(2))
            Attachment("xyz", size: 10).frame(maxWidth: .characters(2))
          }),
        AnyView(
          Row {
            ForEach(0..<3, id: \.self) { _ in Attachment("xyz", size: 10) }.frame(
              maxWidth: .characters(2))
          })
      ),
    ]
    func unkeyed(_ outline: String) -> String {
      outline.replacing(/\ key=\S+/, with: "")
    }
    for (name, oneByOne, list) in cases {
      #expect(
        drawnText(list, columns: 40, rows: 2)
          == drawnText(oneByOne, columns: 40, rows: 2),
        "\(name) drawn")
      #expect(unkeyed(outline(list)) == unkeyed(outline(oneByOne)), "\(name) described")
    }
    assertInlineSnapshot(
      of: cases.map {
        "\($0.name):\n\(drawnText($0.oneByOne, columns: 40, rows: 2))\n\(unkeyed(outline($0.oneByOne)))"
      }
      .joined(separator: "\n"),
      as: .lines
    ) {
      """
      nearest frame:
      a b c |

      row
        cells minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
        cells minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
        cells minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
        cells
      nearest hidden:
      abc|

      row
        cells hidden=bool(false)
        cells hidden=bool(false)
        cells hidden=bool(false)
        cells
      nearest frame described:
        a   b   c

      row
        item minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
        item minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
        item minWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
      fallback box:
      ┌╌ attachme…╌┐┌╌ attachm…╌┐┌╌ attachm…╌┐
      └╌╌╌╌╌╌╌╌╌╌╌╌┘└╌╌╌╌╌╌╌╌╌╌╌┘└╌╌╌╌╌╌╌╌╌╌╌┘
      row
        attachment maxWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
        attachment maxWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
        attachment maxWidth=record(["characters": TesseraCore.DescriptionValue.cells(2)])
      """
    }
  }
}

/// Three texts, one for each letter.
private typealias Letters = ForEach<[String], String, TupleView<TesseraCore.Text>>

private func letters() -> Letters {
  ForEach(["a", "b", "c"], id: \.self) { TesseraCore.Text($0) }
}

/// A view whose body is a list: a text before the letters.
private struct GroupedLetters: View {
  var body: some View {
    TesseraCore.Text("<")
    letters()
  }
}

@ViewBuilder
private func shown(_ list: Letters) -> some View {
  if Bool(true) {
    list
  }
}

/// A common modifier around a list of three texts, named for the table.
private struct ListModifier {
  let name: String
  let wrap: (Letters) -> AnyView
}

@MainActor
private let listModifiers: [ListModifier] = [
  ListModifier(name: "role") { AnyView($0.role("app.item")) },
  ListModifier(name: "tone") { AnyView($0.tone(.success)) },
  ListModifier(name: "mark") { AnyView($0.mark(.pick)) },
  ListModifier(name: "help") { AnyView($0.help("item")) },
  ListModifier(name: "accessibilityLabel") { AnyView($0.accessibilityLabel("item")) },
  ListModifier(name: "link") { AnyView($0.link("https://example.com")) },
  ListModifier(name: "hidden(false)") { AnyView($0.hidden(false)) },
  ListModifier(name: "grow") { AnyView($0.grow(0)) },
  ListModifier(name: "shrink") { AnyView($0.shrink()) },
  ListModifier(name: "basis") { AnyView($0.basis(.content)) },
  ListModifier(name: "frame") { AnyView($0.frame(minWidth: .characters(2))) },
  ListModifier(name: "if") { AnyView(shown($0).tone(.success)) },
  ListModifier(name: "group") { _ in AnyView(GroupedLetters().tone(.success)) },
]

/// The names of the items of a ``SerialList`` and the states its leaves made.
private final class ListModel {
  var names = ["a", "b"]
  let hiding = HidingModel()
}

/// A row of a ``SerialLeaf`` for each name, under a common modifier.
private struct SerialList: View {
  let model: ListModel

  var body: some View {
    Row {
      ForEach(model.names, id: \.self) { _ in
        SerialLeaf(model: model.hiding)
      }
      .tone(.info)
    }
  }
}
