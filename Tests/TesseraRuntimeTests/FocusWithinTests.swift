import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// What the fixture groups were told, and what the program chooses.
private final class Told {
  /// What each group's body last read, and how often it was evaluated.
  var within: [String: Bool] = [:]
  var evaluations: [String: Int] = [:]
  var contentBodies = 0
  var disabled = false
  var showsControl = true
  var capturing = false
  var isMenuOpen = false
}

/// A control that takes focus, and captures input when it is told to.
private struct Control: DescribedView {
  let name: String
  var takesFocus = true
  var captures = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "control", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var capturesInput: Bool {
    captures
  }

  var body: some View {
    TextRows(name)
  }
}

/// A control with a menu that it opens in a layer over the page.
private struct Menu: DescribedView {
  let told: Told

  var viewDescription: ViewDescription {
    ViewDescription(role: "menu")
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    TextRows("menu").layer(
      isOpen: told.isMenuOpen, policy: .exclusive, placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close", value: .string("now")) },
      content: { Control(name: "item") })
  }
}

/// A view told whether it holds the focused view, whose content does not draw it.
private struct Group<Content: View>: _FocusWithinView {
  let name: String
  let told: Told
  @ViewBuilder let content: Content

  var body: some View {
    EnvironmentReader { environment in
      VStack(spacing: 0) {
        TextRows(shown(environment.isFocusWithin))
        Slot(content).environment(\.isFocusWithin, false)
      }
    }
  }

  private func shown(_ within: Bool) -> String {
    told.within[name] = within
    told.evaluations[name, default: 0] += 1
    return within ? "\(name)*" : name
  }
}

/// Content that compares equal to every other, so the graph evaluates it again only when
/// its environment changes or focus moves within it.
private struct Unchanging: View, Equatable {
  let told: Told

  var body: some View {
    told.contentBodies += 1
    return TextRows("note")
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    true
  }
}

private let tab = InputEvent.key(Key(code: .tab))
private let size = TerminalSize(columns: 20, rows: 12)

/// Delivers `event` and brings the graph up to date, as the runtime does for one step.
@MainActor
private func step(_ event: InputEvent, in graph: ViewGraph) {
  _ = graph.dispatch(event)
  graph.update()
  graph.layoutIfNeeded()
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FocusWithinTests {
  @Test
  func `every group that holds the focused view is told, however deep`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Group(name: "outer", told: told) {
            Group(name: "inner", told: told) {
              Control(name: "a")
              Control(name: "b")
            }
            Control(name: "c")
          }
          Control(name: "d")
        }
      }, size: size)
    graph.layoutIfNeeded()
    var seen = [told.within]
    for _ in 0..<4 {
      step(tab, in: graph)
      seen.append(told.within)
    }

    #expect(
      seen == [
        ["inner": true, "outer": true],
        ["inner": true, "outer": true],
        ["inner": false, "outer": true],
        ["inner": false, "outer": false],
        ["inner": true, "outer": true],
      ])
  }

  @Test
  func `content that does not draw focus within stays as it is when the answer changes`()
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Group(name: "group", told: told) {
            Control(name: "a")
            Unchanging(told: told)
          }
          Control(name: "b")
        }
      }, size: size)
    graph.layoutIfNeeded()
    let content = told.contentBodies

    step(tab, in: graph)

    #expect(told.within["group"] == false)
    #expect(told.contentBodies == content)
  }

  @Test
  func `a group no longer holds focus once the focused view is gone or disabled`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Group(name: "first", told: told) {
            if told.showsControl {
              Control(name: "a")
            }
          }
          Group(name: "second", told: told) {
            Control(name: "b", takesFocus: !told.disabled)
          }
          Control(name: "c")
        }
      }, size: size)
    graph.layoutIfNeeded()
    #expect(told.within == ["first": true, "second": false])

    told.showsControl = false
    graph.update()
    graph.layoutIfNeeded()
    #expect(told.within == ["first": false, "second": true])

    told.disabled = true
    graph.update()
    graph.layoutIfNeeded()
    #expect(told.within == ["first": false, "second": false])
  }

  @Test
  func `a group keeps focus within while the focused view is scrolled out of sight`()
    throws
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        ScrollView {
          VStack(spacing: 0) {
            Group(name: "group", told: told) {
              Control(name: "a")
            }
            ForEach(0..<30, id: \.self) { row in
              TextRows("row \(row)")
            }
          }
        }
      }, size: size)
    graph.layoutIfNeeded()
    let focused = try #require(graph.focusedIdentity)
    let controlRow = TerminalPosition(column: 0, row: 1)
    #expect(graph.hitPath(at: controlRow).contains(focused))
    for _ in 0..<5 {
      step(
        .mouse(
          MouseEvent(kind: .scroll(.down), position: TerminalPosition(column: 1, row: 5))),
        in: graph)
    }

    #expect(!graph.hitPath(at: controlRow).contains(focused))
    #expect(told.within["group"] == true)
  }

  @Test
  func `a view that captures input takes focus within from the group until it ends`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Group(name: "group", told: told) {
            Control(name: "a")
          }
          Control(name: "menu", takesFocus: false, captures: told.capturing)
        }
      }, size: size)
    graph.layoutIfNeeded()
    var seen = [told.within["group"]]
    for capturing in [true, false] {
      told.capturing = capturing
      graph.update()
      graph.layoutIfNeeded()
      seen.append(told.within["group"])
    }

    #expect(seen == [true, false, true])
  }

  @Test
  func `a group keeps focus within while its control's own menu is open`() throws {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Group(name: "group", told: told) {
            Menu(told: told)
          }
          Control(name: "other")
        }
      }, size: size)
    graph.layoutIfNeeded()
    let control = try #require(graph.focusedIdentity)

    told.isMenuOpen = true
    graph.update()
    graph.layoutIfNeeded()

    #expect(graph.focusedIdentity != control)
    #expect(told.within["group"] == true)
  }
}
