import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// The Chrome page's kinds as the reference lists them, in its order, each prop under its
/// reference name beside the kind's.
///
/// The reference lists a segment's plain `text` and its styled `spans` apart; one prop
/// holds both. A segment's `min` and `actions`, a toast's and a segment's `tone`, and a
/// status strip's and an overlay's `aria` are props every kind takes.
let chromeTable: [KindTableRow] = [
  KindTableRow(
    "status",
    Status<EmptyView>.self,
    props: [TableProp("transparent", "transparent", .bool)],
    common: ["aria"]
  ),
  KindTableRow(
    "seg",
    Seg<EmptyView>.self,
    props: [
      TableProp(["text", "spans"], "text", .spans),
      icon,
      TableProp("side", "side", .name, names: spelled("left", "right")),
      TableProp("priority", "priority", .number),
    ],
    common: ["tone", "min", "actions"]
  ),
  KindTableRow(
    "toast",
    Toast.self,
    props: [
      TableProp("text", "text", .string),
      TableProp("sub", "sub", .string),
      TableProp("ttl", "ttl", .integer),
    ],
    common: ["tone"]
  ),
  KindTableRow(
    "overlay",
    Overlay<EmptyView, EmptyView, EmptyView>.self,
    props: [
      TableProp(
        "anchor",
        "anchor",
        [.name, .record],
        names: spelled("bottom", "center", "top"),
        fields: ["{caret}": "caret", "{node, side?}": "node"]
      ),
      TableProp("side", "side", .name, names: spelled("bottom", "left", "right")),
      TableProp("variant", "variant", .name, names: spelled("edge", "inset")),
      TableProp(
        "size",
        "size",
        [.name, .record],
        names: spelled("full", "lg", "md", "sm"),
        fields: ["<number>": "fraction"]
      ),
      TableProp("modal", "modal", .bool),
      TableProp("head", "head", .spans),
      icon,
      TableProp("meta", "meta", .spans),
    ],
    slots: ["end": "end", "foot": "foot"],
    common: ["aria"]
  ),
]

/// An icon prop, as every kind that takes one lists it.
private let icon = TableProp(
  "icon",
  "icon",
  [.name, .record],
  names: SharedSpellings.icon,
  fields: SharedSpellings.iconFields
)

/// Views that together set every prop and fill every slot of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    Status { Seg("main") }
      .transparent(),
    Seg("main", icon: .folder, side: .right, priority: 3) { Text("a") },
    Seg(icon: .terminal),
    Toast("Saved", sub: "disk full")
      .ttl(1_500),
    Overlay(
      "Delete 3 notes?",
      icon: .trash,
      meta: "undo later",
      anchor: .node("main.draft", side: .above),
      side: .right,
      variant: .inset,
      size: .fraction(0.5)
    ) {
      Text("body")
    } end: {
      Text("x")
    } foot: {
      Text("Cancel")
    }
    .modal(),
    Overlay(anchor: .caret("dock.draft"), size: .full) { Text("a") },
    Overlay(anchor: .node("main.draft"), size: .sm) { Text("a") },
    Overlay(anchor: .bottom, size: .md) { Text("a") },
    Overlay(anchor: .top, size: .lg) { Text("a") },
    Overlay(anchor: .center, side: .bottom) { Text("a") },
    Overlay(side: .left) {
      Text("a")
    } end: {
      Text("x")
    },
    Overlay {
      Text("a")
    } foot: {
      Text("ok")
    },
  ]
}

/// A dialog with a title, an icon, a body, and a view in each of its slots.
@MainActor
private var confirm: some View {
  Overlay(
    "Delete the 3 selected notes from the Deploys list?",
    icon: .trash,
    meta: "undo later",
    side: .right,
    size: .full
  ) {
    Text("This can't be undone.")
  } end: {
    Text("x")
  } foot: {
    Text("Cancel  Delete")
  }
  .modal()
}

@MainActor
@Suite
struct `Chrome kinds` {
  @Test
  func `every Chrome kind states and describes the props and slots its page lists`()
    throws
  {
    try checkTable(chromeTable, page: .chrome, samples: samples)
  }

  @Test
  func `the Chrome page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(ChromeKinds.kinds) == 4)
  }

  @Test
  func `an overlay anchored to a node describes the node's id and side`() throws {
    let overlay = Overlay(anchor: .node("main.draft", side: .above)) { Text("a") }
    let description = try #require(describedRoot(overlay).viewDescription)
    #expect(
      description.props["anchor"]
        == .record([
          "node": .record(["id": .string("main.draft"), "side": .name("above")])
        ])
    )
  }

  @Test
  func `a toast's text is a prop and not its description's label`() throws {
    let description = try #require(describedRoot(Toast("Saved")).viewDescription)
    #expect(description.label == nil)
    #expect(description.props["text"] == .string("Saved"))
  }

  @Test
  func
    `an overlay's fallback box holds its name, its title, and its slots at 80 columns`()
  {
    assertInlineSnapshot(of: drawnText(confirm, columns: 80, rows: 8), as: .lines) {
      """
      ┌╌ overlay · Delete the 3 selected notes from the Deploys list? ╌┐
      ╎end:                                                            ╎
      ╎x                                                               ╎
      ╎This can't be undone.                                           ╎
      ╎foot:                                                           ╎
      ╎Cancel  Delete                                                  ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `an overlay's fallback box cuts its heading at 40 columns`() {
    assertInlineSnapshot(of: drawnText(confirm, columns: 40, rows: 8), as: .lines) {
      """
      ┌╌ overlay · Delete the 3 selected no…╌┐
      ╎end:                                  ╎
      ╎x                                     ╎
      ╎This can't be undone.                 ╎
      ╎foot:                                 ╎
      ╎Cancel  Delete                        ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }
}
