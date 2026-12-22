import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
@_spi(Kinds) import TesseraWidgets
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
      Tabs(
        [TabsItem("Pods", id: "pods"), TabsItem("Logs", id: "logs")], selection: "pods"
      )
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

/// Two strips too narrow for their tabs, the active one in the middle: an underline strip,
/// whose keys step through the tabs, and a segmented strip, which declares no key.
private final class NarrowTabsApp: Application {
  var body: some View {
    let tabs = ["Deploys", "Activity", "Configuration"].map {
      TabsItem(Spans([TextSpan($0)]), id: $0)
    }
    Col {
      Tabs(tabs, selection: "Activity").onSelect { _ in }.frame(width: 20)
      Tabs(tabs, selection: "Activity").variant(.segmented).onSelect { _ in }
        .frame(width: 20)
    }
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

/// A menubar with its menu open, which captures every key, above a button with a key.
private final class OpenMenuApp: Application {
  var body: some View {
    VStack {
      Menubar([
        MenubarMenu(
          "Deploy", id: "deploy",
          items: [MenuItem("promote", label: "Promote").keyboardShortcut("p")])
      ])
      .open("deploy")
      Button("Logs").keyboardShortcut("l")
    }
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
  func `the keys that step through a strip's tabs reach its chevrons`() async throws {
    let found = try await violations { NarrowTabsApp() }

    // The segmented strip has no key, so its tab and its chevrons are reported alike.
    #expect(found.count == 2)
    #expect(found.contains { $0.contains(#"tab "Activity""#) })
    #expect(found.contains { $0.contains("2 tabArrow parts") })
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
