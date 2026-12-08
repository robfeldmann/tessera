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

/// The described tree of `root`, one node a line: its role or `cells`, its key, and its
/// common props.
@MainActor
private func outline<Root: View>(_ root: Root) -> String {
  let graph = ViewGraph(root: { root }, size: TerminalSize(columns: 40, rows: 12))
  graph.layoutIfNeeded()
  var lines: [String] = []
  func append(_ node: DescribedNode, depth: Int, slot: String?) {
    var line = String(repeating: "  ", count: depth)
    if let slot {
      line += "\(slot): "
    }
    line += node.viewDescription?.role ?? "cells"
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
      root: { Card("Deploys") { Rule("today") }.tone(.warning) },
      size: TerminalSize(columns: 40, rows: 6)
    )
    graph.layoutIfNeeded()
    let overrides = graph.diagnostics.nodes.compactMap { node in
      node.viewDescription.flatMap { description in
        ["card", "rule"].contains(description.role)
          ? "\(description.role): \(node.environmentOverrides)" : nil
      }
    }
    // The names are the key paths as Swift prints them, which differ by platform. The
    // card's box sets the stack context back to none for its content.
    let nodeProps = [EnvironmentValues.nodePropsOverrideName]
    let context = String(reflecting: \EnvironmentValues.kindStackContext)
    let ruleOverrides = [context, "stackAxis"]
    #expect(overrides == ["card: \(nodeProps)", "rule: \(ruleOverrides)"])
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
}
