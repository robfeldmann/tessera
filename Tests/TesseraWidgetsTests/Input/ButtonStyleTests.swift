import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite
struct `Button styles` {
  @Test
  func `a style reaches every button under it, and the nearest one wins`() {
    let view = Col {
      Button("Retry")
      Card("Build") { Button("Open") }
      Button("Close").buttonStyle(.automatic)
    }
    .buttonStyle(.plain)

    #expect(sentLooks(of: "button", in: view) == [.name("quiet"), .name("quiet"), nil])
    #expect(drawnText(view, columns: 20, rows: 7).hasPrefix("Retry\n"))
  }

  @Test(arguments: [(ButtonRole.danger, "danger"), (.primary, "primary")])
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
    let items = [MenuItem("open", label: "Open")]
    let quiet = try describedRoot(Menu("File", items: items).buttonStyle(.plain))
    let primary = try describedRoot(
      Menu("File", items: items).trigger(.primary).buttonStyle(.plain))

    #expect(quiet.viewDescription?.props["trigger"] == .name("quiet"))
    #expect(primary.viewDescription?.props["trigger"] == .name("primary"))
  }

  @Test
  func `a table's button takes the style around the table, unless it has its own`() throws
  {
    let table = Table(
      columns: [TableColumn("act")],
      rows: [
        TableRow("a", cells: ["act": .button(TableButton("Open"))]),
        TableRow("b", cells: ["act": .button(TableButton("Open", style: .automatic))]),
        TableRow("c", cells: ["act": .button(TableButton("Open", role: .danger))]),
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
  func `an input's button takes the style around the input, unless it has its own`()
    throws
  {
    let input = Input("").buttons([
      EditorButton("clear", text: "Clear"),
      EditorButton("find", text: "Find", style: .automatic),
      EditorButton("stop", text: "Stop", role: .danger),
    ])
    let described = try describedRoot(input.buttonStyle(.plain))
    guard case .list(let buttons)? = described.viewDescription?.props["buttons"] else {
      Issue.record("The input sends no buttons.")
      return
    }
    let looks = buttons.map { button -> DescriptionValue? in
      guard case .record(let fields) = button else {
        return nil
      }
      return fields["variant"]
    }

    #expect(looks == [.name("quiet"), nil, .name("danger")])
  }
}
