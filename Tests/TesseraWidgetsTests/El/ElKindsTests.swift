import InlineSnapshotTesting
import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// The El page's kind as the reference lists it, each prop under its reference name beside
/// the kind's.
let elTable: [KindTableRow] = [
  KindTableRow(
    "el",
    El<EmptyView>.self,
    props: [
      TableProp("tag", "tag", .string),
      TableProp("class", "class", .string),
      TableProp("attrs", "attributes", .record, keyed: true),
      TableProp("text", "text", .string),
      TableProp("type", "type", .name, names: spelled("checkbox", "radio")),
      TableProp("name", "name", .string),
      TableProp("value", "value", .string),
      TableProp("checked", "checked", .bool),
      TableProp("disabled", "disabled", .bool),
    ],
    common: [
      "role", "tone", "mark", "href", "title", "hovercard", "aria", "hidden", "key",
      "actions", "grow", "shrink", "basis", "min", "max",
    ]
  )
]

/// Views that together set every prop of the page's kind.
@MainActor
private var samples: [any View] {
  [
    El("p", text: "Runs: ") { Text("prod") }
      .class("lead")
      .data("state", "open"),
    El(type: .checkbox, name: "notify", value: "yes")
      .checked()
      .disabled(),
    El(type: .radio, name: "size"),
  ]
}

/// A section holding a line of text and a label of a long line.
@MainActor
private var notify: some View {
  El("section") {
    Text("Staging is picked")
    El("label") {
      Text("Notify the channel when the staging environment is picked")
    }
  }
}

@MainActor
@Suite
struct `El kinds` {
  @Test
  func `the El kind states and describes the props the reference lists`() throws {
    try checkTable(elTable, page: .el, samples: samples)
  }

  @Test
  func `the El page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(ElKinds.kinds) == 1)
  }

  @Test
  func `an element's tag is its description's label and a prop`() throws {
    let description = try #require(
      describedRoot(El("p", text: "Hi") { Text("a") }).viewDescription
    )
    #expect(description.label == "p")
    #expect(description.props["tag"] == .string("p"))
    #expect(description.props["text"] == .string("Hi"))
  }

  @Test
  func `a control's checked and disabled are absent until set`() throws {
    let plain = try #require(describedRoot(El(type: .radio)).viewDescription)
    #expect(plain.props["checked"] == nil)
    #expect(plain.props["disabled"] == nil)
    #expect(plain.props["type"] == .name("radio"))
    let set = try #require(describedRoot(El(type: .radio).checked()).viewDescription)
    #expect(set.props["checked"] == .bool(true))
  }

  @Test
  func `an element's attribute modifiers write one table of attributes`() throws {
    let cell = El("td") {}
      .data("col", "size")
      .aria("sort", "descending")
      .aria("hidden", true)
      .ariaRole("cell")
      .colspan(2)
      .attribute("rowspan", 1.5)
      .data("dropped", "yes")
      .data("dropped", nil)
    let description = try #require(describedRoot(cell).viewDescription)
    #expect(
      description.props["attributes"]
        == .record([
          "data-col": .string("size"), "aria-sort": .string("descending"),
          "aria-hidden": .bool(true), "role": .string("cell"), "colspan": .integer(2),
          "rowspan": .number(1.5),
        ])
    )
  }

  @Test
  func `an element's fallback box holds its tag and children at 80 columns`() {
    assertInlineSnapshot(of: drawnText(notify, columns: 80, rows: 7), as: .lines) {
      """
      ┌╌ el · section ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
      ╎Staging is picked                                          ╎
      ╎┌╌ el · label ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐╎
      ╎╎Notify the channel when the staging environment is picked╎╎
      ╎└╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `an element's fallback box cuts its heading and wraps its lines at 40 columns`() {
    assertInlineSnapshot(of: drawnText(notify, columns: 40, rows: 7), as: .lines) {
      """
      ┌╌ el · section ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
      ╎Staging is picked                    ╎
      ╎┌╌ el · label ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐╎
      ╎╎Notify the channel when the staging╎╎
      ╎╎environment is picked              ╎╎
      ╎└╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }
}
