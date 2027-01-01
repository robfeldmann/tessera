import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The acts a table reports.
@MainActor
private final class ActionLog {
  var acts: [String] = []
}

/// What the buttons in the list `prop` of the described `view` are sent as.
@MainActor
private func sentButtonLooks<Root: View>(
  _ prop: String, in view: Root
) throws -> [DescriptionValue?] {
  let described = try describedRoot(view)
  guard case .list(let buttons)? = described.viewDescription?.props[prop] else {
    Issue.record("The view sends no \(prop).")
    return []
  }
  return buttons.map { button in
    guard case .record(let fields) = button else {
      return nil
    }
    return fields["variant"]
  }
}

/// A table of a name and three buttons with keys, one row picked, over a selection bar.
///
/// Each button names `style`, or none when it is `nil`.
@MainActor
private func buttonTable(style: ButtonStyle?, log: ActionLog) -> TableControl {
  func button(_ label: String, key: String) -> TableControlButton {
    TableControlButton(label, action: ActionName(label), style: style).keyboardShortcut(
      key)
  }
  return TableControl(
    columns: ["name", "go", "cut", "end"].map { TableControlColumn($0) },
    rows: [
      TableControlRow(
        "a",
        cells: [
          "name": "one", "go": .button(button("Go", key: "g")),
          "cut": .button(button("Cut", key: "x")),
          "end": .button(button("End", key: "e")),
        ])
    ]
  )
  .multi().picked(["a"])
  .bar([
    TableControlButton("Copy", action: "Copy", style: style),
    TableControlButton("Drop", action: "Drop", style: style),
  ])
  .onAction { action, _ in log.acts.append(action.name) }
}

@MainActor
@Suite
struct `Button styles` {
  @Test
  func `a style reaches every button under it, and the nearest one wins`() {
    let view = VStack {
      Button("Retry")
      Card("Build") { Button("Open") }
      Button("Close").buttonStyle(.automatic)
    }
    .buttonStyle(.plain)

    #expect(sentLooks(of: "button", in: view) == [.name("quiet"), .name("quiet"), nil])
    #expect(drawnText(view, columns: 20, rows: 7).hasPrefix("Retry\n"))
  }

  @Test(arguments: [(ButtonRole.destructive, "danger"), (.primary, "primary")])
  func `a role wins over the plain style, in what is drawn and in what is sent`(
    role: ButtonRole, sent: String
  ) {
    let button = Button("Delete", role: role)
    let plain = button.buttonStyle(.plain)

    #expect(sentLooks(of: "button", in: plain) == [.name(sent)])
    #expect(drawnText(plain, columns: 12, rows: 1) == "▐Delete▌")
  }

  @Test
  func `the buttons of a confirm keep their looks under a style`() {
    let confirm = Confirm("Delete it?", action: "Delete")

    for style in [ButtonStyle.automatic, .plain] {
      #expect(
        sentLooks(of: "button", in: confirm.buttonStyle(style))
          == sentLooks(of: "button", in: confirm))
      #expect(
        drawnText(confirm.buttonStyle(style), columns: 40, rows: 4)
          == drawnText(confirm, columns: 40, rows: 4))
    }
  }

  @Test
  func `a menu's trigger takes the style, and its role wins`() throws {
    let items = [MenuItem(act: "open", label: "Open")]
    let quiet = try describedRoot(Menu("File", items: items).buttonStyle(.plain))
    let primary = try describedRoot(
      Menu("File", items: items).role(.primary).buttonStyle(.plain))

    #expect(quiet.viewDescription?.props["trigger"] == .name("quiet"))
    #expect(primary.viewDescription?.props["trigger"] == .name("primary"))
  }

  @Test
  func `a table's button takes the style around the table, unless it has its own`() throws
  {
    let table = TableControl(
      columns: [TableControlColumn("act")],
      rows: [
        TableControlRow("a", cells: ["act": .button(TableControlButton("Open"))]),
        TableControlRow(
          "b", cells: ["act": .button(TableControlButton("Open", style: .automatic))]),
        TableControlRow(
          "c", cells: ["act": .button(TableControlButton("Open", role: .destructive))]),
      ])
    let described = try describedRoot(table.buttonStyle(.plain))
    guard case .list(let rows)? = described.viewDescription?.props["rows"] else {
      Issue.record("The table sends no rows.")
      return
    }
    let looks = rows.map { row -> DescriptionValue? in
      guard case .record(let row) = row, case .record(let cells)? = row["cells"],
        case .record(let cell)? = cells["act"], case .record(let button)? = cell["button"]
      else {
        return nil
      }
      return button["variant"]
    }

    #expect(looks == [.name("quiet"), nil, .name("danger")])
    #expect(
      drawnText(table.buttonStyle(.plain), columns: 20, rows: 5)
        != drawnText(table, columns: 20, rows: 5))
  }

  @Test
  func `the buttons of an input, an editor and a table's bar are sent in the style`()
    throws
  {
    let buttons = [
      EditorButton("clear", text: "Clear"),
      EditorButton("find", text: "Find", style: .automatic),
      EditorButton("stop", text: "Stop", role: .destructive),
    ]
    let bar = [
      TableControlButton("Clear"), TableControlButton("Find", style: .automatic),
      TableControlButton("Stop", role: .destructive),
    ]
    let table = TableControl(
      columns: [TableControlColumn("a")], rows: [TableControlRow("r")]
    ).bar(bar)
    let looks: [DescriptionValue?] = [.name("quiet"), nil, .name("danger")]

    #expect(
      try sentButtonLooks(
        "buttons", in: Input(text: "").buttons(buttons).buttonStyle(.plain))
        == looks)
    #expect(
      try sentButtonLooks(
        "buttons", in: Editor(text: "").buttons(buttons).buttonStyle(.plain))
        == looks)
    #expect(try sentButtonLooks("bar", in: table.buttonStyle(.plain)) == looks)
  }

  /// Twenty-six columns hold the plain buttons beside the text, and not the capped ones.
  @Test(arguments: [60, 26])
  func `an input and an editor give plain buttons the room they draw in`(columns: Int) {
    func buttons(_ style: ButtonStyle?) -> [EditorButton] {
      ["Clear", "Find", "Go"].map { EditorButton(ActionName($0), text: $0, style: style) }
    }

    #expect(
      drawnText(
        Input(text: "x").buttons(buttons(nil)).buttonStyle(.plain), columns: columns,
        rows: 5)
        == drawnText(Input(text: "x").buttons(buttons(.plain)), columns: columns, rows: 5)
    )
    #expect(
      drawnText(
        Editor(text: "x").buttons(buttons(nil)).buttonStyle(.plain), columns: columns,
        rows: 6)
        == drawnText(
          Editor(text: "x").buttons(buttons(.plain)), columns: columns, rows: 6))
  }

  @Test
  func `a click in a table under a style runs the button drawn there`() {
    let size = TerminalSize(columns: 48, rows: 5)
    func acts<Root: View>(_ view: Root, _ log: ActionLog) -> [String] {
      let graph = ViewGraph(root: { view }, size: size)
      graph.layoutIfNeeded()
      return (0..<size.rows * size.columns).map { cell in
        log.acts = []
        let position = TerminalPosition(
          column: cell % size.columns, row: cell / size.columns)
        for kind in [MouseEventKind.press(.left), .release(.left)] {
          _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
          graph.layoutIfNeeded()
        }
        return log.acts.joined()
      }
    }
    let log = ActionLog()
    let styled = acts(buttonTable(style: nil, log: log).buttonStyle(.plain), log)

    #expect(styled == acts(buttonTable(style: .plain, log: log), log))
    #expect(Set(styled).isSuperset(of: ["Go", "Cut", "End", "Copy", "Drop"]))
  }

  @Test
  func `a table under a style answers the keys of the buttons it draws, at every width`()
  {
    func acts<Root: View>(_ view: Root, _ log: ActionLog, width: Int) -> [String] {
      log.acts = []
      let graph = ViewGraph(
        root: { view }, size: TerminalSize(columns: width, rows: 5))
      for code in [KeyCode.tab, .character("g"), .character("x"), .character("e")] {
        graph.layoutIfNeeded()
        _ = graph.dispatch(.key(Key(code: code)))
      }
      return log.acts
    }
    let log = ActionLog()
    var counts: Set<Int> = []
    for width in 8..<44 {
      let styled = acts(
        buttonTable(style: nil, log: log).buttonStyle(.plain), log, width: width)
      counts.insert(styled.count)
      #expect(
        styled == acts(buttonTable(style: .plain, log: log), log, width: width),
        "at \(width) columns")
    }

    #expect(counts.count > 1, "Some widths cut a button's column and some do not.")
  }

  @Test
  func `the button of a toast keeps its look under a style`() {
    let toast = Toast("Region changed").onAction("undo", label: "Undo") {}

    #expect(drawnText(toast, columns: 40, rows: 6).contains("▐Undo"))
    #expect(
      drawnText(toast.buttonStyle(.plain), columns: 40, rows: 6)
        == drawnText(toast, columns: 40, rows: 6))
  }
}
