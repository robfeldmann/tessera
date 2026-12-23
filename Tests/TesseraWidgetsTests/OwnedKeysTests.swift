import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A view that shows a control with Ctrl-Z for its key, disabled.
enum DisabledKeyHolder: CaseIterable, Sendable {
  case button
  case buttonInButtons
  case buttonInDisabledContent
  case buttonInStatus
  case editorButton
  case editorOfButton
  case inputButton
  case inputOfButton
  case menu
  case menubarRow
  case menuRow
  case pickerAction

  @MainActor @ViewBuilder var view: some View {
    switch self {
    case .button:
      button.disabled()
    case .buttonInButtons:
      Buttons { button.disabled() }
    case .buttonInDisabledContent:
      button.disabledContent()
    case .buttonInStatus:
      Status { Seg { button.disabled() } }
    case .editorButton:
      Editor("text").buttons([editorButton.disabled()])
    case .editorOfButton:
      Editor("text").buttons([editorButton]).disabled()
    case .inputButton:
      Input("text").buttons([editorButton.disabled()])
    case .inputOfButton:
      Input("text").buttons([editorButton]).disabled()
    case .menu:
      Menu("More", items: ["one"]).keyboardShortcut(["ctrl", "z"]).disabled()
    case .menuRow:
      Menu("More", items: ["one", row]).open()
    case .menubarRow:
      Menubar([MenubarMenu("Edit", id: "edit", items: ["one", row])]).open("edit")
    case .pickerAction:
      Picker(items: [PickerItem("One", id: "one")], selection: "one")
        .actions([
          PickerAction("Undo", id: "undo").keyboardShortcut("ctrl", "z").disabled()
        ])
    }
  }

  @MainActor private var button: Button {
    Button("Undo").keyboardShortcut("ctrl", "z")
  }

  private var editorButton: EditorButton {
    EditorButton("undo", text: "Undo").keyboardShortcut("ctrl", "z")
  }

  private var row: MenuItem {
    MenuItem("undo", label: "Undo").keyboardShortcut("ctrl", "z").disabled()
  }
}

/// Which keys a host leaves alone because a view on screen shows them.
@MainActor
struct OwnedKeysTests {
  private static let undo = Key(code: .character("z"), modifiers: .control)

  @Test(arguments: DisabledKeyHolder.allCases)
  func `a disabled control owns the key it shows and offers it to no one`(
    holder: DisabledKeyHolder
  ) {
    let graph = ViewGraph(
      root: { holder.view }, size: TerminalSize(columns: 60, rows: 16))

    #expect(graph.ownsKey(Self.undo))
    #expect(!graph.keyDeclarations().contains { $0.declaration.key.matches(Self.undo) })
  }

  @Test
  func `no view owns a key none of them shows`() {
    let graph = ViewGraph(
      root: {
        VStack {
          Button("Undo").keyboardShortcut("ctrl", "y").disabled()
          Input("text")
          Editor("text")
        }
      }, size: TerminalSize(columns: 60, rows: 16))

    #expect(!graph.ownsKey(Self.undo))
  }
}
