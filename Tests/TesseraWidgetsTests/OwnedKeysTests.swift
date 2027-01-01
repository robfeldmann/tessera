import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A control that draws Ctrl-Z as a key, in a state that changes which keys its view
/// declares.
enum ControlWithKey: CaseIterable, Sendable {
  case busyButton
  case button
  case buttonInButtons
  case buttonInStatus
  case buttonOfDisabledContent
  case buttonOfDisabledContentInButtons
  case disabledEditorButton
  case disabledInputButton
  case editorButton
  case inputButton
  case menu
  case menuBarRow
  case menuRow
  case pickerAction
  case pickerActionUnderMenu
  case pickerActionUnderQuestion
  case submenuRow
  case tableBarButton
  case tableCellButton
  case tableOfDisabledContent
  case toastButton

  /// The keys that bring the view into the state.
  var input: [KeyCode] {
    switch self {
    case .pickerActionUnderMenu: [.tab, .enter]
    case .submenuRow: [.down, .right]
    default: []
    }
  }

  @MainActor
  @ViewBuilder
  func view(isDisabled: Bool) -> some View {
    let button = Button("Undo").keyboardShortcut("ctrl", "z")
    let editorButton = EditorButton("undo", text: "Undo").keyboardShortcut("ctrl", "z")
      .disabled(isDisabled)
    let enabledEditorButton = EditorButton("undo", text: "Undo")
      .keyboardShortcut("ctrl", "z")
    let row = MenuItem(act: "undo", label: "Undo").keyboardShortcut("ctrl", "z")
      .disabled(isDisabled)
    let tableButton = TableControlButton("Undo", action: "undo").keyboardShortcut(
      "ctrl+z"
    )
    .disabled(isDisabled)
    switch self {
    case .busyButton:
      // With an icon the spinner takes the icon's place, and the key stays drawn.
      Button("Undo", icon: .check).keyboardShortcut("ctrl", "z").busy()
        .disabled(isDisabled)
    case .button: button.disabled(isDisabled)
    case .buttonInButtons: Buttons { button.disabled(isDisabled) }
    case .buttonInStatus: Status { StatusItem { button.disabled(isDisabled) } }
    case .buttonOfDisabledContent: button.disabledAround(isDisabled)
    case .buttonOfDisabledContentInButtons:
      Buttons { button.disabledAround(isDisabled) }
    case .disabledEditorButton:
      Editor(text: "text").buttons([enabledEditorButton]).disabled(isDisabled)
    case .disabledInputButton:
      Input(text: "text").buttons([enabledEditorButton]).disabled(isDisabled)
    case .editorButton: Editor(text: "text").buttons([editorButton])
    case .inputButton: Input(text: "text").buttons([editorButton])
    case .menu:
      Menu("More", items: [MenuItem(act: "one")]).keyboardShortcut(["ctrl", "z"])
        .disabled(isDisabled)
    case .menuBarRow:
      MenuBar([MenuBarMenu("Edit", id: "edit", items: [MenuItem(act: "one"), row])]).open(
        "edit")
    case .menuRow: Menu("More", items: [MenuItem(act: "one"), row]).open()
    case .pickerAction: picker(isDisabled: isDisabled)
    case .pickerActionUnderMenu:
      picker(isDisabled: isDisabled)
        .scopes([
          SearchPanelScopeRecord("Today", id: "today"),
          SearchPanelScopeRecord("Week", id: "week"),
        ])
        .scope("week")
    case .pickerActionUnderQuestion:
      picker(isDisabled: isDisabled).confirm(SearchPanelConfirm("Remove?"))
    case .submenuRow:
      Menu(
        "More",
        items: [
          MenuItem(act: "edit", label: "Edit").submenu([MenuItem(act: "one"), row])
        ]
      ).open()
    case .tableBarButton:
      table(cell: "one").multi().picked(["one"]).bar([tableButton])
    case .tableCellButton:
      table(cell: .button(tableButton)).selectable().selected("one")
    case .tableOfDisabledContent:
      table(cell: .button(tableButton.disabled(false))).selectable().selected("one")
        .disabledAround(isDisabled)
    case .toastButton:
      Toast("Removed", button: Button("Undo") {}.keyboardShortcut("ctrl", "z"))
        .disabledAround(isDisabled)
    }
  }

  @MainActor
  private func picker(isDisabled: Bool) -> SearchPanelControl<EmptyView> {
    SearchPanelControl(items: [SearchPanelRow("One", id: "one")], selection: "one")
      .actions([
        SearchPanelButton("Undo", id: "undo").keyboardShortcut("ctrl", "z")
          .disabled(isDisabled)
      ])
  }

  @MainActor
  private func table(cell: TableCell) -> TableControl {
    TableControl(
      columns: [TableControlColumn("cell", head: "Cell", grow: 1)],
      rows: [TableControlRow("one", cells: ["cell": cell])]
    )
    .onAction { _, _ in }
  }
}

/// A view that draws Ctrl-Z as a sample, and takes no part in input.
enum InertSample: CaseIterable, Sendable {
  case button
  case buttonInButtons
  case buttonInLayer
  case disabledContent
  case inDisabledContent
  case keyBinding

  @MainActor @ViewBuilder var view: some View {
    let button = Button("Undo").keyboardShortcut("ctrl", "z")
    switch self {
    case .button: button.inert()
    case .buttonInButtons: Buttons { button.inert() }
    case .buttonInLayer:
      EmptyView()
        .layer(
          isOpen: true, policy: .passive, placement: .screen(.bottom),
          closeEvent: { _ in Button.click }, content: { button }
        )
        .inert()
    case .disabledContent: button.disabledAround().inert()
    case .inDisabledContent: button.inert().disabledAround()
    case .keyBinding:
      Text("Undo").keyBinding("ctrl", "z", label: "undo") {}.inert()
    }
  }
}

/// Which keys a host leaves alone because a view on screen shows them.
@MainActor
struct OwnedKeysTests {
  private static let undo = Key(code: .character("z"), modifiers: .control)
  private static let size = TerminalSize(columns: 72, rows: 16)

  @Test(arguments: ControlWithKey.allCases, [false, true])
  func `a control owns the key it draws, and offers it to no one while disabled`(
    control: ControlWithKey, isDisabled: Bool
  ) {
    let graph = ViewGraph(
      root: { control.view(isDisabled: isDisabled) }, size: Self.size)
    graph.layoutIfNeeded()
    for code in control.input {
      _ = graph.dispatch(.key(Key(code: code)))
      graph.layoutIfNeeded()
    }

    let drawn = drawnText(of: graph, columns: Self.size.columns, rows: Self.size.rows)
    #expect(drawn.contains(/⌃ ?[zZ]/), "\(drawn)")
    #expect(graph.ownsKey(Self.undo), "\(drawn)")
    if isDisabled {
      #expect(
        !graph.keyDeclarations().contains { $0.declaration.key.matches(Self.undo) })
    }
  }

  /// A key of a row nobody sees now is the row's all the same: Ctrl-Z for Undo never pauses
  /// the program because another menu is open.
  @Test
  func `a menu bar owns the keys of every menu while one is open`() {
    let graph = ViewGraph(
      root: {
        MenuBar([
          MenuBarMenu("File", items: [MenuItem("New") {}]),
          MenuBarMenu("Edit", items: [MenuItem("Undo") {}.keyboardShortcut("ctrl", "z")]),
        ])
        .open("File")
      }, size: Self.size)
    graph.layoutIfNeeded()

    #expect(graph.ownsKey(Self.undo))
    #expect(!graph.keyDeclarations().contains { $0.declaration.key.matches(Self.undo) })
  }

  @Test(arguments: ["menu", "bar", "dropped"])
  func `a menu owns the keys of the rows under a disabled row`(place: String) {
    let items = [
      MenuItem("Edit").submenu([MenuItem("Undo") {}.keyboardShortcut("ctrl", "z")])
        .disabled()
    ]
    let graph = ViewGraph(
      root: {
        VStack {
          if place == "bar" {
            MenuBar([MenuBarMenu("File", items: items)])
          } else if place == "dropped" {
            // The group has no room for the menu, and declares its keys itself.
            Buttons {
              Button("Save")
              Menu("File", items: items)
            }
            .frame(width: 12)
          } else {
            Menu("File", items: items)
          }
        }
      }, size: Self.size)
    graph.layoutIfNeeded()

    #expect(graph.ownsKey(Self.undo))
    #expect(!graph.keyDeclarations().contains { $0.declaration.key.matches(Self.undo) })
  }

  @Test(arguments: InertSample.allCases)
  func `an inert sample does not own the key it draws`(sample: InertSample) {
    let graph = ViewGraph(root: { sample.view }, size: Self.size)

    #expect(!graph.ownsKey(Self.undo))
    #expect(!graph.keyDeclarations().contains { $0.declaration.key.matches(Self.undo) })
  }

  @Test
  func `no view owns a key none of them shows`() {
    let graph = ViewGraph(
      root: {
        VStack {
          Button("Undo").keyboardShortcut("ctrl", "y").disabled()
          Input(text: "text")
          Editor(text: "text")
        }
      }, size: Self.size)

    #expect(!graph.ownsKey(Self.undo))
  }
}
