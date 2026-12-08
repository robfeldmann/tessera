import InlineSnapshotTesting
import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// The Layout page's kinds as the reference lists them, in its order.
private let table: [KindTableRow] = [
  KindTableRow(
    "col",
    props: ["gap": .name, "align": .name, "justify": .name, "wrap": .bool]
  ),
  KindTableRow(
    "row",
    props: ["gap": .name, "align": .name, "justify": .name, "wrap": .bool]
  ),
  KindTableRow(
    "card",
    props: [
      "head": .spans, "icon": .name, "meta": .spans, "status": .name,
      "collapsible": .bool, "collapsed": .bool, "preview": [.name, .record],
      "selected": .bool, "inset": .bool, "variant": .name,
    ],
    slots: ["head", "end"],
    common: ["role", "tone", "key"]
  ),
  KindTableRow(
    "section",
    props: ["head": .spans, "collapsible": .bool, "collapsed": .bool],
    slots: ["head"],
    common: ["key"]
  ),
  KindTableRow(
    "split",
    props: [
      "variant": .name, "dir": .name, "sizes": .list, "min": [.cells, .number, .list],
      "h": .extent, "active": .integer,
    ],
    common: ["grow", "key"]
  ),
  KindTableRow(
    "scroll",
    props: [
      "variant": .name, "stick": .name, "pinned": .bool, "bar": .name, "gap": .name,
      "noun": [.string, .record],
    ]
  ),
  KindTableRow(
    "empty",
    props: [
      "variant": .name, "icon": .name, "title": .spans, "text": .spans, "frame": .bool,
      "over": .bool,
    ],
    common: ["tone"]
  ),
  KindTableRow(
    "rule",
    props: ["variant": .name, "label": .spans, "icon": .name, "time": .string],
    slots: ["end"],
    common: ["tone"]
  ),
  KindTableRow("spacer", props: ["size": .name]),
]

/// Views that together set every prop and fill every slot of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    Col(alignment: .center, spacing: .sm) { Text("a") }
      .justify(.between)
      .wrap(),
    Row(alignment: .baseline, spacing: .none) { Text("a") }
      .justify(.end)
      .wrap(),
    Card("Deploys", icon: "app-vim", meta: "3 today") {
      Text("prod is live")
    } end: {
      Text("⋯")
    }
    .status(.running)
    .collapsible()
    .collapsed()
    .preview(.lines(3))
    .selected()
    .inset()
    .variant(.bare),
    Card {
      Text("body")
    } header: {
      Text("custom head")
    },
    Section("Recent") { Text("a") }
      .collapsible()
      .collapsed(),
    Section {
      Text("a")
    } header: {
      Text("custom head")
    },
    Split(.row, sizes: [0.3, 0.7]) { Text("a") }
      .variant(.gutter)
      .height(.lines(12))
      .active(0)
      .minimums([.characters(20), nil]),
    Split { Text("a") }
      .minimum(.fraction(0.2)),
    Scroll(spacing: .xs) { Text("a") }
      .variant(.fade)
      .stick(.end)
      .pinned(false)
      .bar(.always)
      .noun("entry", plural: "entries"),
    Scroll { Text("a") }
      .noun("line"),
    Empty("No files", icon: "folder", text: "Drop some here")
      .variant(.drop)
      .framed()
      .over(),
    Rule("Checkpoint", icon: "flag", time: "12:04") { Text("undo") }
      .variant(.pin),
    Spacer(.md),
  ]
}

/// A card with a long title, a body of two lines, and a view in its `end` slot.
@MainActor
private var deploys: some View {
  Card("Deploys to production this week", icon: "app-vim", meta: "3 today") {
    Text("prod is live")
    Text("staging waits for review")
  } end: {
    Text("⋯")
  }
}

@MainActor
@Suite
struct `Layout kinds` {
  @Test
  func `every Layout kind states and describes the props and slots its page lists`()
    throws
  {
    try checkTable(table, kinds: LayoutKinds.kinds, samples: samples)
  }

  @Test
  func `the Layout page's fallback count is at most its ceiling`() {
    #expect(fallbackCount(LayoutKinds.kinds) <= 9)
  }

  @Test
  func `a card's fallback box holds its name, its title, and its slots at 80 columns`() {
    assertInlineSnapshot(of: drawnText(deploys, columns: 80, rows: 6), as: .lines) {
      """
      ┌╌ card · Deploys to production this week ╌┐
      ╎prod is live                              ╎
      ╎staging waits for review                  ╎
      ╎⋯                                         ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a card's fallback box cuts its heading at 40 columns`() {
    assertInlineSnapshot(of: drawnText(deploys, columns: 40, rows: 6), as: .lines) {
      """
      ┌╌ card · Deploys to production this …╌┐
      ╎prod is live                          ╎
      ╎staging waits for review              ╎
      ╎⋯                                     ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a fallback box draws a corner in one cell`() {
    assertInlineSnapshot(of: drawnText(deploys, columns: 1, rows: 1), as: .lines) {
      """
      ┌
      """
    }
  }
}
