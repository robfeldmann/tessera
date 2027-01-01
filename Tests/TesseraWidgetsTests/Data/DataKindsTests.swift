import InlineSnapshotTesting
import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The Data page's kinds as the reference lists them, in its order, each prop under its
/// reference name beside the kind's.
let dataTable: [KindTableRow] = [
  KindTableRow(
    "kv",
    KeyValueView.self,
    props: [
      TableProp(
        "items", "items", .list,
        fields: ["k": "key", "v": "value", "icon": "icon", "tone": "tone"]),
      TableProp("layout", "layout", .name, names: spelled("grid", "inline")),
    ]
  ),
  KindTableRow(
    "stats",
    Stats.self,
    props: [
      TableProp(
        "items",
        "items",
        .list,
        fields: [
          "label": "label", "value": "value", "sub": "sub", "tone": "tone",
        ]
      )
    ]
  ),
  KindTableRow(
    "table",
    TableControl.self,
    props: [
      TableProp(
        "cols",
        "columns",
        .list,
        fields: [
          "id": "id", "head": "head", "align": "alignment", "truncate": "truncation",
          "priority": "priority", "grow": "grow", "mono": "monospaced",
          "sortable": "sortable",
        ]
      ),
      TableProp(
        "rows",
        "rows",
        .list,
        fields: [
          "id": "id", "cells": "cells", "disabled": "disabled", "menu": "menu",
          "title": "help",
        ]
      ),
      TableProp("selectable", "selectable", .bool),
      TableProp("selected", "selected", .string),
      TableProp("empty", "empty", .spans),
      TableProp(
        "sort", "sort", .record, fields: ["col": "column", "dir": "direction"]
      ),
      TableProp("multi", "multi", .bool),
      TableProp("picked", "picked", .list),
      TableProp("variant", "variant", .name, names: spelled("bar", "check")),
      TableProp("bar", "bar", .list, fields: buttonFields),
      TableProp("hint", "hint", .spans),
    ]
  ),
  KindTableRow(
    "tree",
    TreeControl.self,
    props: [
      TableProp(
        "nodes",
        "nodes",
        .list,
        fields: [
          "id": "id", "label": "label", "icon": "icon", "open": "open",
          "children": "children", "tone": "tone",
        ]
      )
    ]
  ),
  KindTableRow(
    "json",
    JSON.self,
    props: [
      TableProp(
        "value",
        "value",
        [.bool, .integer, .list, .name, .number, .record, .string],
        names: spelled("null"),
        keyed: true
      ),
      TableProp("open", "open", .integer),
      TableProp("partial", "partial", .bool),
    ]
  ),
  KindTableRow(
    "badge",
    Badge.self,
    props: [TableProp("text", "text", .string)],
    common: ["tone"]
  ),
  KindTableRow(
    "kbd",
    KeyCaps.self,
    props: [TableProp("keys", "keys", .list)],
    common: ["aria"]
  ),
  KindTableRow(
    "icon",
    Icon.self,
    props: [
      TableProp(
        "name",
        "name",
        [.name, .record],
        names: SharedSpellings.icon,
        fields: SharedSpellings.iconFields
      )
    ],
    common: ["tone", "aria"]
  ),
  KindTableRow(
    "avatar",
    Avatar.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("circle", "square")),
      TableProp("text", "text", .string),
      TableProp("seed", "seed", .string),
      icon,
      TableProp("blob", "blob", .string),
      TableProp("size", "controlSize", .name, names: size),
      TableProp("status", "status", .name, names: SharedSpellings.tone),
    ],
    common: ["title"]
  ),
  KindTableRow(
    "avatars",
    Avatars.self,
    props: [
      TableProp(
        "items",
        "items",
        .list,
        fields: [
          "variant": "variant", "text": "text", "seed": "seed", "icon": "icon",
          "blob": "blob", "status": "status", "title": "help",
        ]
      ),
      TableProp("max", "max", .integer),
      TableProp("size", "controlSize", .name, names: size),
      TableProp("label", "label", .string),
    ]
  ),
  KindTableRow(
    "image",
    Image.self,
    props: [
      TableProp("blob", "blob", .string),
      TableProp("builtin", "builtin", .name, names: spelled("omp")),
      TableProp("alt", "alt", .string),
      TableProp("w", "width", .integer),
      TableProp("h", "height", .integer),
      TableProp("path", "path", .string),
    ],
    common: ["max", "title", "href"]
  ),
  KindTableRow(
    "carousel",
    CarouselControl<EmptyView>.self,
    props: [
      TableProp("index", "index", .integer),
      TableProp("loop", "loop", .bool),
      TableProp("variant", "variant", .name, names: spelled("arrows", "peek", "strip")),
      TableProp(
        "h",
        "slideHeight",
        .record,
        fields: ["<n>": "pixels", "<n>ch": "characters", "<n>lines": "lines"]
      ),
    ],
    common: ["title", "aria", "tone", "key"]
  ),
  KindTableRow(
    "attachment",
    Attachment.self,
    props: [
      TableProp("name", "name", .string),
      TableProp(
        "variant", "variant", .name, names: spelled("chip", "pill", "tile")
      ),
      TableProp("ext", "fileExtension", .string),
      TableProp("mime", "mime", .string),
      TableProp("size", "size", .integer),
      TableProp("meta", "meta", .string),
      TableProp("blob", "blob", .string),
      TableProp("path", "path", .string),
      TableProp(
        "state",
        "state",
        .name,
        names: spelled("done", "error", "idle", "processing", "uploading")
      ),
      TableProp("progress", "progress", .number),
      TableProp("error", "error", .string),
      TableProp("removable", "removable", .bool),
      TableProp("actions", "actions", .list, fields: SharedSpellings.iconActFields),
    ],
    common: ["href"]
  ),
]

/// The reference's spellings of an avatar's size.
private let size = SharedSpellings.controlSize

/// The reference's fields of a small button.
private let buttonFields = [
  "act": "act", "text": "text", "icon": "icon", "keys": "keys", "variant": "variant",
  "disabled": "disabled", "title": "help",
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
    KeyValueView(
      [KeyValueItem("Branch", "main"), KeyValueItem("Commit", "8c5e52d")])
      .keyValueViewStyle(.inline),
    Stats([
      StatsItem("Error rate", value: "0.42%", sub: "past 15 min", tone: .warning),
      StatsItem("Latency", value: "182 ms"),
    ]),
    TableControl(
      columns: [
        TableControlColumn(
          "name",
          head: "Name",
          alignment: .center,
          truncation: .middle,
          priority: 2,
          grow: 1,
          monospaced: true,
          sortable: true
        ),
        TableControlColumn("state"),
      ],
      rows: [
        TableControlRow(
          "alpha",
          cells: ["name": "alpha", "state": .badge("live", tone: .success)],
          help: "The first",
          menu: ["copy"]
        ),
        TableControlRow("beta", cells: ["name": "beta"]).disabled(),
        TableControlRow("gamma").disabled(reason: "Locked"),
      ]
    )
    .selectable()
    .selected("alpha")
    .empty("No rows")
    .sort(TableControlSort("name", .descending))
    .multi()
    .picked(["alpha", "beta"])
    .bar([
      TableControlButton("Delete", action: "delete", icon: .folder, role: .destructive)
        .keyboardShortcut("⌫")
        .disabled()
        .help("Delete the rows")
    ])
    .hint("2 picked")
    .tableStyle(.check),
    TreeControl([
      TreeNode(
        "src", id: "src", icon: .folder, children: [TreeNode("main.swift", id: "main")]
      )
      .open(),
      TreeNode("README", id: "readme"),
    ]),
    JSON(["build": 412, "ok": true, "steps": ["lint", .null]]).expanded(depth: 2),
    JSON(text: "{").partial(),
    Badge("beta"),
    KeyCaps("⌘", "K"),
    Icon(.folder),
    Avatar("Ada Lovelace", seed: "ada", icon: .folder, blob: "0a1b")
      .square()
      .controlSize(.lg)
      .status(.success),
    Avatars(
      items: [
        AvatarsItem(
          "Ada", seed: "ada", icon: .folder, blob: "0a1b", square: true,
          status: .success, help: "Ada Lovelace"
        ),
        AvatarsItem("Grace"),
      ],
      max: 3,
      label: "2 reviewers"
    ).controlSize(.sm),
    Image(blob: "0a1b", alt: "Build graph") { TextRows("caption") }
      .naturalSize(width: 480, height: 240)
      .path("/tmp/graph.png"),
    Image(builtin: .omp, alt: "Logo"),
    Carousel(index: 1) {
      Image(blob: "0a1b")
      Image(blob: "1c2d")
    }
    .loop()
    .slideHeight(.lines(10))
    .carouselStyle(.strip),
    Carousel { TextRows("slide") }
      .slideHeight(.characters(40)),
    Carousel { TextRows("slide") }
      .slideHeight(.pixels(200)),
    Attachment("report.pdf", size: 2_400_000, mime: "application/pdf")
      .fileExtension("pdf")
      .detail("PDF")
      .blob("0a1b")
      .path("/tmp/report.pdf")
      .state(.uploading(0.62))
      .removable()
      .actions([IconAct("share", icon: .folder, help: "Share")])
      .attachmentStyle(.tile),
    Attachment("notes.csv").state(.failed("Too large")),
  ]
}

@MainActor
@Suite
struct `Data kinds` {
  @Test
  func `every Data kind states and describes the props and slots its page lists`()
    throws
  {
    try checkTable(dataTable, page: .data, samples: samples)
  }

  @Test
  func `the Data page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(DataKinds.kinds) == 0)
  }

  @Test
  func `the kinds with a name or a label use it as their description's label`()
    throws
  {
    let labels: [(any View, String?)] = [
      (Attachment("report.pdf"), "report.pdf"),
      (Avatar("Ada"), nil),
      (Avatars([Avatar("Ada")], label: "1 reviewer"), "1 reviewer"),
      (Image(blob: "0a1b", alt: "Build graph"), nil),
      (Badge("beta"), nil),
    ]
    for (view, label) in labels {
      #expect(try describedRoot(view).viewDescription?.label == label)
    }
  }

  @Test
  func `a kind leaves out a prop it was not given`() throws {
    let description = try #require(
      describedRoot(TableControl(columns: [TableControlColumn("name")], rows: []))
        .viewDescription
    )
    #expect(Set(description.props.keys) == ["columns"])
  }

  @Test
  func
    `a table's sort, a column and a disabled row describe under their Swift field names`()
  {
    #expect(
      TableControlSort("name", .descending).descriptionValue
        == .record(["column": .string("name"), "direction": .name("descending")])
    )
    #expect(
      TableControlColumn("name", alignment: .center, monospaced: true).descriptionValue
        == .record([
          "id": .string("name"), "alignment": .name("center"), "monospaced": .bool(true),
        ])
    )
    #expect(
      TableControlRow("a").disabled().descriptionValue
        == .record(["id": .string("a"), "disabled": .name("yes")])
    )
    #expect(
      TableControlRow("a", help: "First").disabled(reason: "Locked").descriptionValue
        == .record([
          "id": .string("a"), "help": .string("First"),
          "disabled": .record(["reason": .string("Locked")]),
        ])
    )
  }

  @Test
  func `a table row built from an array of pairs describes as its literal form does`() {
    let pairs: [(key: String, value: TableCell)] = [
      ("name", "alpha"), ("state", .badge("live", tone: .success)),
    ]
    let fromPairs = TableControlRow("a", cellPairs: pairs, help: "First")
    let literal = TableControlRow(
      "a",
      cells: ["name": "alpha", "state": .badge("live", tone: .success)],
      help: "First"
    )
    #expect(fromPairs.descriptionValue == literal.descriptionValue)
    #expect(
      TableControlRow("a", cellPairs: pairs + [("name", "beta")]).cells["name"] == "beta")
  }

  @Test
  func `a table cell describes as a record of the shape it holds`() {
    #expect(TableCell("alpha").descriptionValue == .record(["plain": .spans(["alpha"])]))
    #expect(
      TableCell.badge("live", tone: .success).descriptionValue
        == .record([
          "badge": .record(["text": .string("live"), "tone": .name("success")])
        ])
    )
    #expect(
      TableCell.text("up", dot: .success).descriptionValue
        == .record(["text": .record(["text": .spans(["up"]), "dot": .name("success")])])
    )
    #expect(
      TableCell.spark([1, 2]).descriptionValue
        == .record(["spark": .record(["values": .list([.number(1), .number(2)])])])
    )
    #expect(
      TableCell.button(TableControlButton("Open", action: "open").help("Not read"))
        .descriptionValue
        == .record(["button": .record(["text": .string("Open"), "act": .name("open")])])
    )
  }

  @Test
  func `a carousel's slide height describes by its unit`() {
    #expect(
      CarouselHeight.characters(40).descriptionValue
        == .record(["characters": .cells(40)]))
    #expect(CarouselHeight.lines(10).descriptionValue == .record(["lines": .cells(10)]))
    #expect(
      CarouselHeight.pixels(200).descriptionValue == .record(["pixels": .integer(200)]))
  }

  @Test
  func `a tree node describes its children only when it has some or was given a list`() {
    #expect(
      TreeNode("a", id: "a").descriptionValue
        == .record(["id": .string("a"), "label": .spans(["a"])])
    )
    #expect(
      TreeNode("a", id: "a", children: []).open().descriptionValue
        == .record([
          "id": .string("a"), "label": .spans(["a"]), "open": .bool(true),
          "children": .list([]),
        ])
    )
  }
}
