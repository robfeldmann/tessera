import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraWidgets
import Testing

@testable import TesseraHarness

/// A button group whose first button has a key and whose second has none.
final class KeyedGroupApp: Application {
  var body: some View {
    Buttons {
      Button("Deploy").keyboardShortcut("d")
      Button("Cancel")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// An inert tab strip, whose tabs draw and take no press, above a button group with no
/// keys made inert, whose buttons take none either.
private final class InertControlsApp: Application {
  var body: some View {
    VStack {
      TabBar(selection: "pods") {
        Text("Pods").tag("pods")
        Text("Logs").tag("logs")
      }
      .inert()
      Buttons {
        Button("Deploy")
        Button("Cancel")
      }
      .inert()
    }
  }

  func apply(_ event: InputEvent) {}
}

/// Two bars too narrow for their entries, the active one in the middle: one whose keys
/// step through the entries, and one with no key.
private final class NarrowTabsApp: Application {
  var body: some View {
    let items = ["Deploys", "Activity", "Configuration"].map { Text($0).tag($0) }
    VStack {
      TabBar(selection: "Activity") {
        for option in items {
          option
        }
      }.onSelect { _ in }.frame(width: 20)
      TabBar(selection: "Activity") {
        for option in items {
          option
        }
      }.keys(.none).onSelect { _ in }
        .frame(width: 20)
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A bar with a menu closed, whose keys step through the menu's rows.
private final class MenuTabsApp: Application {
  var body: some View {
    TabBar(selection: "Home") {
      Text("Home").tag("Home")
      Text("Docs").tag("Docs").menu {
        Text("Guide").tag("Guide")
      }
    }
    .onSelect { _ in }
  }

  func apply(_ event: InputEvent) {}
}

/// Two buttons with the same key, which routing gives to the first.
private final class TwinKeysApp: Application {
  var body: some View {
    VStack {
      Button("First").keyboardShortcut("d")
      Button("Second").keyboardShortcut("d")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A button group whose two buttons have the same key, which the group gives to the first.
private final class TwinKeysGroupApp: Application {
  var body: some View {
    Buttons {
      Button("Alpha").keyboardShortcut("d")
      Button("Beta").keyboardShortcut("d")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A menu bar with its menu open, which captures every key, above a button with a key.
private final class OpenMenuApp: Application {
  var body: some View {
    VStack {
      MenuBar([
        MenuBarMenu(
          "Deploy", id: "deploy",
          items: [MenuItem(act: "promote", label: "Promote").keyboardShortcut("p")])
      ])
      .open("deploy")
      Button("Logs").keyboardShortcut("l")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// The owner of an open layer of one row, which declares Enter for `entered` alone.
private struct RowMenu: DescribedView {
  let entered: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "rowMenu")
  }

  var isFocusable: Bool {
    true
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.enter), label: "enter", event: DescribedEvent(name: entered))
    ]
  }

  var body: some View {
    Text("menu").layer(
      isOpen: true, policy: .exclusive, placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") }, content: { Row() })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A row a press selects, with no key of its own.
private struct Row: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "row", label: "Promote")
  }

  var pointerInterest: PointerInterest {
    .presses
  }

  var body: some View {
    Text("Promote")
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "select")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// An app of one ``RowMenu``.
private final class RowMenuApp: Application {
  private let entered: String

  var body: some View {
    RowMenu(entered: entered)
  }

  init(entered: String) {
    self.entered = entered
  }

  func apply(_ event: InputEvent) {}
}

/// A menu bar with its menu open, whose rows show no shortcut.
private final class PlainMenuApp: Application {
  var body: some View {
    MenuBar([
      MenuBarMenu(
        "File", id: "file", items: [MenuItem(act: "new"), MenuItem(act: "quit")])
    ]).open("file")
  }

  func apply(_ event: InputEvent) {}
}

/// An open picker with a search, whose query a press puts the caret in.
private final class SearchApp: Application {
  var body: some View {
    Picker("Supper", selection: "Mice") {
      for name in ["Mice", "Plums"] {
        Text(name).tag(name)
      }
    }
    .searchable().open().onChange { _ in }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct PressesHaveKeysTests {
  /// The `presses-have-keys` violations of the app `make` builds, at 40 by 12, as the node
  /// and the detail of each.
  private func violations<App: Application>(
    of make: @escaping @MainActor () -> App
  ) async throws -> [String] {
    var registry = ApplicationRegistry()
    registry.register("app", viewports: [.desktop], make: make)
    let box = LinesBox()
    try await registry.withHeadlessHost(
      "app", at: .custom(TerminalSize(columns: 40, rows: 12))
    ) { host in
      box.lines = host.violations(of: [.pressesHaveKeys]).map {
        "\($0.node): \($0.detail)"
      }
    }
    return box.lines
  }

  @Test
  func `a group's key for one button does not reach the button beside it`() async throws {
    let found = try await violations { KeyedGroupApp() }

    #expect(found.count == 1)
    #expect(found.first?.contains(#"button "Cancel""#) == true)
  }

  @Test
  func `a key routing gives to another view does not reach the press`() async throws {
    let found = try await violations { TwinKeysApp() }

    #expect(found.count == 1)
    #expect(found.first?.contains(#"button "Second""#) == true)
  }

  @Test
  func `a key a group gives to its first button does not reach a later one`() async throws
  {
    let found = try await violations { TwinKeysGroupApp() }

    #expect(found.count == 1)
    #expect(found.first?.contains(#"button "Beta""#) == true)
  }

  @Test
  func `a view inside an inert view takes no press, so none is judged`() async throws {
    let found = try await violations { InertControlsApp() }

    #expect(found.isEmpty)
  }

  @Test
  func `the keys that step through a bar's entries reach the menus that hold entries`()
    async throws
  {
    let narrow = try await violations { NarrowTabsApp() }
    let menu = try await violations { MenuTabsApp() }

    #expect(menu.isEmpty, "\(menu)")
    // The entry and `More` of the bar with no key, and nothing of the one above it.
    #expect(narrow.count == 2, "\(narrow)")
    #expect(narrow.allSatisfy { $0.contains("index(1)") }, "\(narrow)")
  }

  @Test
  func `a key a layer's owner declares reaches the rows of the layer`() async throws {
    let menuBar = try await violations { PlainMenuApp() }
    let entered = try await violations { RowMenuApp(entered: "select") }

    #expect(menuBar.isEmpty, "\(menuBar)")
    #expect(entered.isEmpty, "\(entered)")
  }

  @Test
  func `a row of a layer whose owner has no key for its press is reported`() async throws
  {
    let found = try await violations { RowMenuApp(entered: "close") }

    #expect(found.count == 1)
    #expect(found.first?.contains(#"row "Promote""#) == true)
  }

  @Test
  func `the view that holds the keys of a layer is reached as a focused one is`()
    async throws
  {
    let found = try await violations { SearchApp() }

    #expect(found.isEmpty, "\(found)")
  }

  @Test
  func `while a view captures input, only its own presses are judged`() async throws {
    let found = try await violations { OpenMenuApp() }

    #expect(!found.contains { $0.contains(#"button "Logs""#) })
  }
}

private final class LinesBox {
  var lines: [String] = []
}
