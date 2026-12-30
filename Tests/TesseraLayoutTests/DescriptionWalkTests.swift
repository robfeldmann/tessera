import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

/// A described view with cells of its own around a default slot and a `footer` slot.
private struct Panel<Content: View, Footer: View>: DescribedView {
  let title: String
  let content: Content
  let footer: Footer

  var viewDescription: ViewDescription {
    ViewDescription(role: "panel", label: title)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      TextRows("┌ \(title)")
      Slot(content)
      TextRows("├")
      Slot("footer", footer)
    }
  }
}

/// A described view whose body holds a `Panel`, with its own slot inside the panel's.
private struct Card<Content: View>: DescribedView {
  let content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "card")
  }

  var body: some View {
    Panel(title: "card", content: Slot(content), footer: TextRows("card footer"))
  }
}

/// A described view whose body puts each item's row in its default slot, as a list does.
private struct Listing<Row: View>: DescribedView {
  let items: [String]
  let row: (String) -> Row

  var viewDescription: ViewDescription {
    ViewDescription(role: "listing")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(items, id: \.self) { item in
        Slot(row(item))
      }
    }
  }
}

/// An app's own view that is not described.
private struct NameRow: View {
  let name: String

  var body: some View {
    HStack(alignment: .top, spacing: 0) {
      TextRows(name)
    }
  }
}

/// An app's own view whose body is two texts.
private struct TwoTexts: View {
  var body: some View {
    TextRows("a")
    TextRows("b")
  }
}

@MainActor
private func laidOut<Root: View>(@ViewBuilder _ root: @escaping () -> Root) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: 40, rows: 12))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func outline<Root: View>(
  @ViewBuilder _ root: @escaping () -> Root
) -> String {
  let graph = laidOut(root)
  var types: [NodeIdentity: String] = [:]
  for node in graph.diagnostics.nodes {
    types[node.identity] = node.viewType
  }
  var lines: [String] = []
  func append(_ node: DescribedNode, depth: Int, slot: String?) {
    var line = String(repeating: "  ", count: depth)
    if let slot {
      line += "\(slot): "
    }
    if let description = node.viewDescription {
      line += description.role
      if let label = description.label {
        line += " \"\(label)\""
      }
      for (name, value) in description.props.sorted(by: { $0.key < $1.key }) {
        line += " \(name)=\(value)"
      }
    } else {
      line += "cells \(shortName(types[node.identity] ?? "?"))"
    }
    if let key = node.key {
      line += " key=\(key)"
    }
    if let layout = node.layout {
      if let constraint = layout.constraint {
        line += " flex=\(constraint)"
      }
      if let priority = layout.priority {
        line += " priority=\(priority)"
      }
      if let width = layout.width {
        line += " width=\(width)"
      }
      if let height = layout.height {
        line += " height=\(height)"
      }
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

private func shortName(_ reflected: String) -> String {
  let generic =
    reflected.firstIndex(of: "<").map { String(reflected[..<$0]) } ?? reflected
  let name = generic.split(separator: ".").last.map(String.init) ?? generic
  return name == "TextRows" ? "Text" : name
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DescriptionWalkTests {
  @Test
  func `a stack is described with its children, and a plain leaf is a cells node`() {
    assertInlineSnapshot(
      of: outline {
        VStack(alignment: .leading, spacing: 1) {
          HStack(alignment: .top, spacing: 2) {
            TextRows("a")
            Spacer(minLength: 3)
            TextRows("b")
          }
          Divider()
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("leading") spacing=cells(1)
        row alignment=name("top") spacing=cells(2)
          cells Text
          spacer minLength=cells(3)
          cells Text
        rule
      """
    }
  }

  @Test
  func `a described view's own cells are never sent, only what its slots hold`() {
    assertInlineSnapshot(
      of: outline {
        Panel(
          title: "Files",
          content: VStack(alignment: .leading, spacing: 0) {
            TextRows("one")
            TextRows("two")
          },
          footer: TextRows("2 files")
        )
      },
      as: .lines
    ) {
      """
      panel "Files"
        col alignment=name("leading") spacing=cells(0)
          cells Text
          cells Text
        footer: cells Text
      """
    }
  }

  @Test
  func `a kind in a kind's slot belongs to the inner kind's slot, not the outer's`() {
    let card = {
      Card(content: Panel(title: "inner", content: TextRows("x"), footer: EmptyView()))
    }
    let textRows = laidOut(card).diagnostics.nodes
      .filter { shortName($0.viewType) == "Text" }
      .map(\.frame.origin.row)

    assertInlineSnapshot(of: outline(card), as: .lines) {
      """
      card
        panel "inner"
          cells Text
      """
    }
    // In cells the slot inside the panel's slot is invisible: each text takes the next row.
    #expect(textRows == [0, 1, 2, 3, 4, 5])
  }

  @Test
  func `padding and a flexible frame are dropped, and a fixed frame keeps its cells`() {
    assertInlineSnapshot(
      of: outline {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("padded").padding(1)
          TextRows("flexible").frame(maxWidth: 20)
          TextRows("fixed").frame(width: 8)
          HStack(alignment: .top, spacing: 0) {
            TextRows("in a row")
          }
          .padding(2)
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("leading") spacing=cells(0)
        cells Text
        cells Text
        cells _LayoutContainer width=8
        row alignment=name("top") spacing=cells(0)
          cells Text
      """
    }
  }

  @Test
  func `a ZStack is one cells node, and a ForEach item carries its key`() {
    assertInlineSnapshot(
      of: outline {
        VStack(alignment: .leading, spacing: 0) {
          ZStack {
            TextRows("under")
            HStack(alignment: .top, spacing: 0) {
              TextRows("over")
            }
          }
          ForEach(["a", "b"], id: \.self) { name in
            HStack(alignment: .top, spacing: 0) {
              TextRows(name)
            }
          }
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("leading") spacing=cells(0)
        cells ZStack
        row alignment=name("top") spacing=cells(0) key=a
          cells Text
        row alignment=name("top") spacing=cells(0) key=b
          cells Text
      """
    }
  }

  @Test
  func `Flex is a row or a col by its axis`() {
    assertInlineSnapshot(
      of: outline {
        Flex(.vertical, spacing: 1) {
          TextRows("a")
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("start") spacing=cells(1) wrap=bool(false)
        cells Text
      """
    }
  }

  @Test
  func `a wrapping Flex describes its alignment and line spacing`() {
    assertInlineSnapshot(
      of: outline {
        Flex(.horizontal, spacing: 1, alignment: .center, wrap: .wrap(lineSpacing: 2)) {
          TextRows("a")
        }
      },
      as: .lines
    ) {
      """
      row alignment=name("center") lineSpacing=cells(2) spacing=cells(1) wrap=bool(true)
        cells Text
      """
    }
  }

  @Test
  func `a row in a kind's keyed slot takes the item's key, joined to a nearer one`() {
    assertInlineSnapshot(
      of: outline {
        VStack(alignment: .leading, spacing: 0) {
          Listing(items: ["x", "y"]) { item in
            HStack(alignment: .top, spacing: 0) {
              TextRows(item)
            }
          }
          Listing(items: ["z"]) { item in
            HStack(alignment: .top, spacing: 0) {
              TextRows(item)
            }
            .id("near-\(item)")
          }
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("leading") spacing=cells(0)
        listing
          row alignment=name("top") spacing=cells(0) key=x
            cells Text
          row alignment=name("top") spacing=cells(0) key=y
            cells Text
        listing
          row alignment=name("top") spacing=cells(0) key=z/near-z
            cells Text
      """
    }
  }

  @Test
  func `an item that can hold several nodes keys each by its place in the item`() {
    assertInlineSnapshot(
      of: outline {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(["a", "b"], id: \.self) { name in
            HStack(alignment: .top, spacing: 0) {
              TextRows(name)
            }
            if name == "a" {
              Divider()
              Divider()
            }
          }
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("leading") spacing=cells(0)
        row alignment=name("top") spacing=cells(0) key=a#0
          cells Text
        rule key=a#1.0
        rule key=a#1.1
        row alignment=name("top") spacing=cells(0) key=b#0
          cells Text
      """
    }
  }

  @Test
  func `a node keeps its key when a node before it in its item appears`() {
    func keyed(showsDivider: Bool) -> String {
      outline {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(["a"], id: \.self) { name in
            if showsDivider {
              Divider()
            }
            TextRows(name)
          }
        }
      }
    }

    assertInlineSnapshot(of: keyed(showsDivider: false), as: .lines) {
      """
      col alignment=name("leading") spacing=cells(0)
        cells Text key=a#1
      """
    }
    assertInlineSnapshot(of: keyed(showsDivider: true), as: .lines) {
      """
      col alignment=name("leading") spacing=cells(0)
        rule key=a#0
        cells Text key=a#1
      """
    }
  }

  @Test
  func `a made key never equals a key the app gave a sibling`() {
    assertInlineSnapshot(
      of: outline {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(["a", "a#1"], id: \.self) { item in
            TextRows(item)
            if item == "a" {
              TextRows("2")
            }
          }
          TextRows("b").id("b")
          TextRows("b again").id("b")
          TextRows("b#1").id("b#1")
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("leading") spacing=cells(0)
        cells Text key=a#0
        cells Text key=a#1
        cells Text key=a#1#0
        cells Text key=b
        cells Text key=b#2
        cells Text key=b#1
      """
    }
  }

  @Test
  func `a keyed item inside another joins the keys, outer first`() {
    assertInlineSnapshot(
      of: outline {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(["p", "q"], id: \.self) { _ in
            ForEach(["x"], id: \.self) { item in
              TextRows(item)
            }
          }
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("leading") spacing=cells(0)
        cells Text key=p/x
        cells Text key=q/x
      """
    }
  }

  @Test
  func `an app's own view, a branch, and an id pass through to the described views`() {
    let showsDivider = false
    let usesRow = true
    assertInlineSnapshot(
      of: outline {
        VStack(alignment: .leading, spacing: 0) {
          NameRow(name: "own")
          if usesRow {
            HStack(alignment: .top, spacing: 0) {
              TextRows("then")
            }
          } else {
            Divider()
          }
          if showsDivider {
            Divider()
          }
          HStack(alignment: .top, spacing: 0) {
            TextRows("keyed")
          }
          .id("k")
        }
      },
      as: .lines
    ) {
      """
      col alignment=name("leading") spacing=cells(0)
        row alignment=name("top") spacing=cells(0)
          cells Text
        row alignment=name("top") spacing=cells(0)
          cells Text
        row alignment=name("top") spacing=cells(0) key=k
          cells Text
      """
    }
  }

  @Test
  func `a fixed frame is one cells node around cells or nothing, not around a kind`() {
    assertInlineSnapshot(
      of: outline {
        HStack(alignment: .top, spacing: 0) {
          TextRows("L")
          EmptyView().frame(width: 5, height: 1)
          TwoTexts().frame(width: 10)
          HStack(alignment: .top, spacing: 0) {
            TextRows("framed")
          }
          .frame(width: 12)
          TextRows("R")
        }
      },
      as: .lines
    ) {
      """
      row alignment=name("top") spacing=cells(0)
        cells Text
        cells _LayoutContainer width=5 height=1
        cells _LayoutContainer width=10
        row alignment=name("top") spacing=cells(0) width=12
          cells Text
        cells Text
      """
    }
  }

  @Test
  func `a child carries its flex constraint and priority, the outermost first`() {
    assertInlineSnapshot(
      of: outline {
        Flex(.horizontal) {
          TextRows("name").flex(.fill(1))
          HStack(alignment: .top, spacing: 0) {
            TextRows("size")
          }
          .flex(.length(4))
          .layoutPriority(2)
          .flex(.min(1))
        }
      },
      as: .lines
    ) {
      """
      row alignment=name("start") spacing=cells(0) wrap=bool(false)
        cells Text flex=fill(1)
        row alignment=name("top") spacing=cells(0) flex=min(1) priority=2
          cells Text
      """
    }
  }

  @Test
  func `a value on a layout's only child is that layout's, as a layout reads it`() {
    let reads = LayoutReads()
    let graph = laidOut {
      Recording(reads: reads) {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("a").layoutPriority(5).flex(.fill(2))
        }
        TextRows("b")
      }
    }
    #expect(graph.describedNodes().count == 1)
    #expect(reads.priorities == [5, 0])
    #expect(reads.constraints == [.fill(2), nil])

    assertInlineSnapshot(
      of: outline {
        Flex(.horizontal) {
          VStack(alignment: .leading, spacing: 0) {
            TextRows("a").layoutPriority(5).flex(.fill(2))
          }
          TextRows("b")
        }
      },
      as: .lines
    ) {
      """
      row alignment=name("start") spacing=cells(0) wrap=bool(false)
        col alignment=name("leading") spacing=cells(0) flex=fill(2) priority=5
          cells Text
        cells Text
      """
    }
  }

  @Test
  func
    `each item of a wrapped list carries the wrapper's values, as a layout reads them`()
  {
    let reads = LayoutReads()
    _ = laidOut {
      Recording(reads: reads) {
        ForEach(["a", "b"], id: \.self) { TextRows($0) }
          .layoutPriority(2)
          .flex(.min(1))
        TextRows("c")
      }
    }
    #expect(reads.priorities == [2, 2, 0])
    #expect(reads.constraints == [.min(1), .min(1), nil])
    assertInlineSnapshot(
      of: outline {
        Flex(.horizontal) {
          ForEach(["a", "b"], id: \.self) { TextRows($0) }
            .layoutPriority(2)
            .flex(.min(1))
          TextRows("c")
        }
      },
      as: .lines
    ) {
      """
      row alignment=name("start") spacing=cells(0) wrap=bool(false)
        cells Text key=a flex=min(1) priority=2
        cells Text key=b flex=min(1) priority=2
        cells Text
      """
    }
  }

  @Test
  func `a fixed frame around several nodes sizes each of them`() {
    assertInlineSnapshot(
      of: outline {
        HStack(alignment: .top, spacing: 0) {
          ForEach(["a", "b"], id: \.self) { name in
            HStack(alignment: .top, spacing: 0) { TextRows(name) }
          }
          .frame(width: 4)
        }
      },
      as: .lines
    ) {
      """
      row alignment=name("top") spacing=cells(0)
        row alignment=name("top") spacing=cells(0) key=a width=4
          cells Text
        row alignment=name("top") spacing=cells(0) key=b width=4
          cells Text
      """
    }
  }
}

/// What a ``Recording`` layout read from its subviews, in order.
private final class LayoutReads {
  var constraints: [FlexConstraint?] = []
  var priorities: [Int] = []
}

/// An app's layout that records the priority and flex constraint of each subview.
private struct Recording: Layout {
  let reads: LayoutReads

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    reads.priorities = subviews.map(\.priority)
    reads.constraints = subviews.map { $0[FlexConstraint.self] }
    return TerminalSize(columns: 10, rows: 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    for subview in subviews {
      subview.place(at: bounds.origin, proposal: proposal)
    }
  }
}
