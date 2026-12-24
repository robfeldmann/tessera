import Tessera
@_spi(Kinds) import TesseraCore
import TesseraTerminalInput
import Testing

/// A program with a focus value, and what its page shows.
private final class Form {
  /// The value, which ``binding`` reads and writes.
  var focus: String?
  /// What was written through ``binding``, and how often it was read.
  var writes: [String?] = []
  var reads = 0
  /// What the setter keeps of a value it is given.
  var keep: (String?) -> String? = \.self

  var disabled: Set<String> = []
  var inert: Set<String> = []
  var absent: Set<String> = []
  var isLayerOpen = false
  var policy = LayerPolicy.exclusive
  /// Whether the dialog's fields take focus, or its owner has the dialog's keys.
  var isDialogFocusable = true
  var scrollRow = 0
  /// What a field runs for Enter and for a press.
  var act: (String) -> Void = { _ in }

  var binding: Binding<String?> {
    Binding(
      get: {
        self.reads += 1
        return self.focus
      },
      set: {
        self.writes.append($0)
        self.focus = self.keep($0)
      })
  }

  var offset: Binding<TerminalPosition> {
    Binding(
      get: { TerminalPosition(column: 0, row: self.scrollRow) },
      set: { self.scrollRow = $0.row })
  }
}

private struct Field: DescribedView {
  let name: String
  var isFocusable = true
  var key = KeyPattern(.enter)
  var act: (String) -> Void = { _ in }

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var pointerInterest: PointerInterest {
    .presses
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(key, label: "act", event: DescribedEvent(name: "act"))
    ]
  }

  var body: some View {
    Text(name)
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    pointer.kind == .press(.left) ? DescribedEvent(name: "act") : nil
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    act(name)
    return .handled
  }
}

/// A line that opens a dialog.
private struct DialogOwner<Content: View>: DescribedView {
  let isOpen: Bool
  var policy = LayerPolicy.exclusive
  @ViewBuilder let content: () -> Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "owner")
  }

  var body: some View {
    Text("owner")
      .layer(
        isOpen: isOpen, policy: policy, placement: .screen(.center),
        closeEvent: { _ in DescribedEvent(name: "close") }, content: content)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A view that stays as it is for as long as it has the same form.
private struct Frozen: Equatable, View {
  let form: Form

  var body: some View {
    Field(name: "frozen").focused(form.binding, equals: "frozen")
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.form === rhs.form
  }
}

private let enter = InputEvent.key(Key(code: .enter))
private let tab = InputEvent.key(Key(code: .tab))

private func press(row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .press(.left), position: TerminalPosition(column: 0, row: row)))
}

/// Four fields, of which two rows show at a time, each with a second name, `problem` and its
/// own; a field with no name, `plain`; and a dialog of a field with no name and the named
/// field `reason`.
@MainActor
private func page(_ form: Form) -> ViewGraph {
  graph {
    ScrollView(offset: form.offset) {
      VStack(spacing: 0) {
        ForEach(["name", "email", "region", "notes"], id: \.self) { name in
          if !form.absent.contains(name) {
            Field(
              name: name, isFocusable: !form.disabled.contains(name), act: form.act
            )
            .inert(form.inert.contains(name))
            .focused(form.binding, equals: name)
            .focused(form.binding, equals: "problem \(name)")
          }
        }
      }
    }
    .frame(height: 2)
    Field(name: "plain", act: form.act)
    DialogOwner(isOpen: form.isLayerOpen, policy: form.policy) {
      VStack(spacing: 0) {
        Field(name: "dialog", isFocusable: form.isDialogFocusable)
        Field(name: "reason", isFocusable: form.isDialogFocusable)
          .focused(form.binding, equals: "reason")
      }
    }
  }
}

/// A graph of `content`, laid out.
@MainActor
private func graph(@ViewBuilder _ content: @escaping () -> some View) -> ViewGraph {
  let graph = ViewGraph(
    root: { VStack(spacing: 0) { content() } }, size: TerminalSize(columns: 20, rows: 8))
  graph.layoutIfNeeded()
  return graph
}

/// Makes `change` in a step of its own, as a host does, and answers what has focus then.
@MainActor
@discardableResult
private func step(_ graph: ViewGraph, _ change: () -> Void = {}) -> String {
  graph.beginStep()
  change()
  graph.update()
  graph.layoutIfNeeded()
  return focused(graph)
}

@MainActor
private func focused(_ graph: ViewGraph) -> String {
  graph.focusedIdentity.flatMap { graph.view(at: $0) as? Field }?.name ?? "-"
}

/// The labels of `nodes` and of what they hold, in document order.
private func labels(of nodes: [DescribedNode]) -> [String] {
  nodes.flatMap { node in
    (node.viewDescription?.label.map { [$0] } ?? []) + labels(of: node.children)
  }
}

// MARK: - Focus that moves

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FocusValueTests {
  @Test
  func `a move from one named view to another sets the value once`() {
    let form = Form()
    let graph = page(form)
    form.writes = []

    step(graph) { _ = graph.dispatch(tab) }

    #expect(form.focus == "email")
    #expect(form.writes == ["email"])
  }

  @Test
  func `a move to a view with no name sets the value to nil`() {
    let form = Form()
    form.focus = "notes"
    let graph = page(form)

    #expect(step(graph) { _ = graph.dispatch(tab) } == "plain")
    #expect(form.focus == nil)
    #expect(form.writes == [nil])
  }

  @Test
  func `a view that takes no focus acts by key and by press and leaves the value`() {
    let form = Form()
    form.focus = "email"
    var saves = 0
    let graph = graph {
      Field(name: "email").focused(form.binding, equals: "email")
      Field(name: "save", isFocusable: false, key: KeyPattern(.character("s"))) { _ in
        saves += 1
      }
    }

    step(graph) { _ = graph.dispatch(.key(Key(code: .character("s")))) }
    step(graph) { _ = graph.dispatch(press(row: 1)) }

    #expect(graph.focusChangesThisStep.isEmpty)
    #expect(saves == 2)
    #expect(form.focus == "email")
    #expect(form.writes.isEmpty)
  }

  @Test
  func `the value is set before the next event is handled`() {
    let form = Form()
    var seen: String?
    form.act = { _ in seen = form.focus }
    let graph = page(form)

    _ = graph.dispatch(tab)
    _ = graph.dispatch(enter)

    #expect(seen == "email")
  }

  @Test
  func `a view that shows the value shows the new one in the frame of the move`() {
    let form = Form()
    let graph = graph {
      Field(name: "first").focused(form.binding, equals: "first")
      Field(name: "second").focused(form.binding, equals: "second")
      Field(name: "at \(form.focus ?? "-")", isFocusable: false)
    }

    _ = graph.dispatch(tab)
    graph.layoutIfNeeded()

    #expect(labels(of: graph.describedNodes()) == ["first", "second", "at second"])
  }

  @Test
  func `the innermost name of a value is written, and each value has its own`() {
    let form = Form()
    let other = Form()
    let graph = graph {
      Field(name: "first")
      VStack(spacing: 0) {
        Field(name: "street").focused(form.binding, equals: "street")
      }
      .focused(form.binding, equals: "address")
      .focused(other.binding, equals: "address")
    }

    step(graph) { _ = graph.dispatch(tab) }

    #expect(form.focus == "street")
    #expect(form.writes == ["street"])
    #expect(other.focus == "address")
  }

  @Test
  func `a move between two values that read alike clears the first`() {
    let first = Form()
    let second = Form()
    let graph = graph {
      Field(name: "first").focused(first.binding, equals: "email")
      Field(name: "second").focused(second.binding, equals: "email")
    }
    #expect(first.focus == "email")
    #expect(second.focus == nil)

    step(graph) { _ = graph.dispatch(tab) }

    #expect(first.focus == nil)
    #expect(second.focus == "email")
  }

  @Test
  func `two values that start alike are told apart once one of them changes`() {
    let first = Form()
    let second = Form()
    first.focus = "email"
    second.focus = "email"
    let graph = graph {
      Field(name: "email").focused(first.binding, equals: "email")
      Field(name: "name").focused(first.binding, equals: "name")
      Field(name: "other").focused(second.binding, equals: "email")
    }

    #expect(step(graph) { _ = graph.dispatch(tab) } == "name")

    #expect(first.focus == "name")
    #expect(second.focus == nil)
  }

  @Test
  func `a name asked for in one of two forms with the same names goes to that form`() {
    let shipping = Form()
    let billing = Form()
    let graph = graph {
      Field(name: "shipping street").focused(shipping.binding, equals: "street")
      Field(name: "shipping city").focused(shipping.binding, equals: "city")
      Field(name: "billing street").focused(billing.binding, equals: "street")
      Field(name: "billing city").focused(billing.binding, equals: "city")
    }
    #expect(shipping.focus == "street")
    #expect(billing.focus == nil)

    #expect(step(graph) { billing.focus = "street" } == "billing street")

    #expect(shipping.focus == nil)
    #expect(billing.focus == "street")
  }

  @Test
  func `a name asked for in a form that came later goes to that form`() {
    let shipping = Form()
    let billing = Form()
    var hasBilling = false
    let graph = graph {
      Field(name: "shipping street").focused(shipping.binding, equals: "street")
      if hasBilling {
        Field(name: "billing street").focused(billing.binding, equals: "street")
      }
    }
    #expect(step(graph) { hasBilling = true } == "shipping street")

    #expect(step(graph) { billing.focus = "street" } == "billing street")
    #expect(shipping.focus == nil)
    #expect(billing.focus == "street")
  }

  @Test
  func `values of two types that read alike are two values`() {
    var whole: Int? = 1
    var small: Int8? = 1
    let graph = graph {
      Field(name: "whole")
        .focused(Binding(get: { whole }, set: { whole = $0 }), equals: 1)
      Field(name: "small")
        .focused(Binding(get: { small }, set: { small = $0 }), equals: 1)
    }

    #expect(focused(graph) == "whole")
    #expect(whole == 1)
    #expect(small == nil)
  }

  @Test
  func `rows that trade places write nothing, and a new name of the view is written`() {
    let form = Form()
    form.focus = "a"
    var rows = ["a", "b"]
    var suffix = ""
    let graph = graph {
      ForEach(rows, id: \.self) { row in
        Field(name: row).focused(form.binding, equals: row + suffix)
      }
    }

    #expect(step(graph) { rows = ["b", "a"] } == "a")
    #expect(form.writes.isEmpty)
    #expect(step(graph) { suffix = "!" } == "a")
    #expect(form.writes == ["a!"])
  }

  @Test
  func `a graph that routes no input neither reads nor writes the value`() {
    let form = Form()
    form.focus = "email"
    let graph = ViewGraph(
      root: { Field(name: "email").focused(form.binding, equals: "email") },
      size: TerminalSize(columns: 20, rows: 2))
    graph.routesInput = false

    graph.update()
    graph.layoutIfNeeded()

    #expect(form.reads == 0)
    #expect(form.writes.isEmpty)
  }
}

// MARK: - A name the program sets

extension FocusValueTests {
  @Test
  func `a name gives focus to a view out of sight and scrolls to it`() {
    let form = Form()
    let graph = page(form)
    form.writes = []

    #expect(step(graph) { form.focus = "notes" } == "notes")
    #expect(graph.focusChangesThisStep.map(\.cause) == [.programmatic])
    #expect(form.scrollRow == 2)
    #expect(form.writes.isEmpty)
  }

  @Test
  func `the name the value already has asks for nothing`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.scrollRow = 2 }

    #expect(step(graph) { form.focus = "name" } == "name")
    #expect(form.scrollRow == 2)
  }

  @Test
  func `a second name brings the focused view back into sight each time`() {
    let form = Form()
    let graph = page(form)

    for _ in 0..<2 {
      step(graph) { form.scrollRow = 2 }
      #expect(form.scrollRow == 2)
      #expect(step(graph) { form.focus = "problem name" } == "name")
      #expect(form.scrollRow == 0)
      #expect(form.focus == "name")
    }
  }

  @Test
  func `a name set as a press is handled wins over the view pressed`() {
    let form = Form()
    form.act = { _ in form.focus = "notes" }
    let graph = page(form)

    #expect(step(graph) { _ = graph.dispatch(press(row: 1)) } == "notes")
    #expect(form.focus == "notes")
  }

  @Test
  func `nil set by the program moves no focus and is set back`() {
    let form = Form()
    let graph = page(form)

    #expect(step(graph) { form.focus = nil } == "name")
    #expect(form.focus == "name")
  }

  @Test(arguments: ["disabled", "inert", "absent"])
  func `a name of no view that takes focus moves nothing and is set back`(
    _ reason: String
  ) {
    let form = Form()
    switch reason {
    case "disabled": form.disabled = ["region"]
    case "inert": form.inert = ["region"]
    default: form.absent = ["region"]
    }
    let graph = page(form)
    step(graph) { _ = graph.dispatch(tab) }

    #expect(step(graph) { form.focus = "region" } == "email")
    #expect(form.focus == "email")
    let later = step(graph) {
      form.disabled = []
      form.inert = []
      form.absent = []
    }
    #expect(later == "email")
  }

  @Test
  func `a name is met by a view the same update adds`() {
    let form = Form()
    form.absent = ["region"]
    let graph = page(form)

    let name = step(graph) {
      form.absent = []
      form.focus = "region"
    }

    #expect(name == "region")
  }

  @Test
  func `of two views with one name the first that takes focus is given it`() {
    let form = Form()
    var isDisabled = true
    let graph = graph {
      Field(name: "first")
      Field(name: "a", isFocusable: !isDisabled).focused(form.binding, equals: "x")
      Field(name: "b").focused(form.binding, equals: "x")
      Field(name: "c").focused(form.binding, equals: "x")
    }

    #expect(step(graph) { form.focus = "x" } == "b")
    step(graph) {
      isDisabled = false
      form.focus = nil
    }
    #expect(form.focus == "x")
    #expect(focused(graph) == "b")
  }

  @Test
  func `the name of a group gives focus to its default field, in sight or not`() {
    let form = Form()
    let graph = graph {
      ScrollView(offset: form.offset) {
        VStack(spacing: 0) {
          Field(name: "first")
          VStack(spacing: 0) {
            Field(name: "plain")
            Field(name: "preferred").prefersDefaultFocus()
          }
          .focused(form.binding, equals: "group")
        }
      }
      .frame(height: 1)
    }

    #expect(step(graph) { form.focus = "group" } == "preferred")
    #expect(form.scrollRow == 2)
    #expect(form.focus == "group")
  }

  @Test
  func `the name of a group that has focus leaves focus on the view in it`() {
    let form = Form()
    let graph = graph {
      VStack(spacing: 0) {
        Field(name: "street")
        Field(name: "city")
      }
      .focused(form.binding, equals: "address")
      .focused(form.binding, equals: "problem address")
    }
    #expect(step(graph) { _ = graph.dispatch(tab) } == "city")

    #expect(step(graph) { form.focus = "problem address" } == "city")
    #expect(form.focus == "address")
  }

  @Test
  func `a view in a parent that is not evaluated again is given focus`() {
    let form = Form()
    let graph = graph {
      Field(name: "first")
      Frozen(form: form)
    }

    #expect(step(graph) { form.focus = "frozen" } == "frozen")
  }
}

// MARK: - A setter with a will of its own

extension FocusValueTests {
  @Test
  func `a setter that keeps the former name keeps focus there`() {
    let form = Form()
    form.focus = "email"
    form.keep = { _ in "email" }
    let graph = page(form)

    #expect(step(graph) { _ = graph.dispatch(tab) } == "email")
    #expect(form.focus == "email")
    #expect(form.writes == ["region"])
  }

  @Test
  func `a setter that changes another value has focus follow that value`() {
    let first = Form()
    let second = Form()
    first.focus = "email"
    let graph = graph {
      Field(name: "name").focused(first.binding, equals: "name")
      Field(name: "email").focused(first.binding, equals: "email")
      Field(name: "other").focused(second.binding, equals: "other")
    }
    second.keep = {
      first.focus = "name"
      return $0
    }

    #expect(step(graph) { _ = graph.dispatch(tab) } == "name")
    #expect(first.focus == "name")
    #expect(second.focus == nil)
  }

  @Test
  func `a setter that keeps nothing is written to once for each move`() {
    let form = Form()
    form.keep = { _ in nil }
    let graph = page(form)
    #expect(form.writes == ["name"])

    #expect(step(graph) { _ = graph.dispatch(tab) } == "email")
    step(graph)

    #expect(form.writes == ["name", "email"])
  }

  @Test
  func `a setter that always names another view stops being answered`() {
    let form = Form()
    let graph = page(form)
    form.writes = []
    form.keep = { $0 == "name" ? "problem email" : "problem name" }

    step(graph) { _ = graph.dispatch(tab) }

    #expect((1...4).contains(form.writes.count))
    #expect(!graph.needsLayout)
  }
}

// MARK: - Where focus is placed

extension FocusValueTests {
  @Test
  func `the value at launch comes before default focus, which gives nil its name`() {
    let named = Form()
    named.focus = "email"
    let unnamed = Form()
    func launch(_ form: Form) -> ViewGraph {
      graph {
        Field(name: "email").focused(form.binding, equals: "email")
        Field(name: "default").prefersDefaultFocus()
          .focused(form.binding, equals: "default")
      }
    }

    #expect(focused(launch(named)) == "email")
    #expect(named.writes.isEmpty)
    #expect(focused(launch(unnamed)) == "default")
    #expect(unnamed.focus == "default")
  }

  @Test
  func `at launch the name of a field comes before that of a group around it`() {
    let form = Form()
    let other = Form()
    form.focus = "city"
    other.focus = "address"
    let graph = graph {
      VStack(spacing: 0) {
        Field(name: "street")
        Field(name: "city").focused(form.binding, equals: "city")
      }
      .focused(other.binding, equals: "address")
    }

    #expect(focused(graph) == "city")
    #expect(graph.focusChangesThisStep.map(\.cause) == [.defaultFocus])
  }

  @Test
  func `a row without focus may go when its value is found by index`() {
    var rows: [String?] = [nil, nil, nil]
    let graph = graph {
      ForEach(Array(rows.indices), id: \.self) { index in
        Field(name: "\(index)")
          .focused(
            Binding(get: { rows[index] }, set: { rows[index] = $0 }), equals: "row")
      }
    }
    #expect(rows == ["row", nil, nil])

    #expect(step(graph) { rows.removeLast() } == "0")
    #expect(rows == ["row", nil])
  }

  @Test
  func `a setter may remove the row focus leaves when one value names all rows`() {
    let form = Form()
    form.focus = "c"
    var rows = ["a", "b", "c"]
    form.keep = { new in
      if form.focus == "c", new != "c" {
        rows.removeLast()
      }
      return new
    }
    let graph = graph {
      ForEach(rows, id: \.self) { Field(name: $0).focused(form.binding, equals: $0) }
    }

    #expect(step(graph) { _ = graph.dispatch(tab) } == "a")
    #expect(form.focus == "a")
    #expect(rows == ["a", "b"])
  }

  @Test
  func `a graph that routes no input lets go of a named view that goes away`() {
    final class Token {}
    weak var held: Token?
    func binding() -> Binding<String?> {
      let token = Token()
      held = token
      return Binding(get: { withExtendedLifetime(token) { nil } }, set: { _ in })
    }
    var isShown = true
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          if isShown {
            Field(name: "email").focused(binding(), equals: "email")
          }
        }
      }, size: TerminalSize(columns: 20, rows: 2))
    graph.routesInput = false
    graph.update()
    graph.layoutIfNeeded()
    #expect(held != nil)

    isShown = false
    graph.update()
    graph.layoutIfNeeded()

    #expect(held == nil)
  }

  @Test
  func `the focused view that goes gives the value the name of the next, or nil`() {
    let form = Form()
    let graph = page(form)
    form.writes = []

    #expect(step(graph) { form.absent = ["name"] } == "email")
    #expect(form.writes == ["email"])
    #expect(
      step(graph) { form.absent = ["name", "email", "region", "notes"] } == "plain")
    #expect(form.writes == ["email", nil])
  }

  @Test
  func `a view that takes the place of the focused one with its name has focus`() {
    let form = Form()
    form.focus = "email"
    var isWide = true
    let graph = graph {
      Field(name: "first").focused(form.binding, equals: "first")
      if isWide {
        Field(name: "wide").focused(form.binding, equals: "email")
      } else {
        Field(name: "narrow").focused(form.binding, equals: "email")
      }
    }

    #expect(step(graph) { isWide = false } == "narrow")
    #expect(form.writes.isEmpty)
  }

  @Test
  func `a layout that shows another view with the name keeps focus on the name`() {
    let form = Form()
    form.focus = "email"
    let graph = graph {
      Field(name: "first").focused(form.binding, equals: "first")
      ViewThatFits {
        Field(name: "a field that is wide").focused(form.binding, equals: "email")
        VStack(spacing: 0) {
          Text("email")
          Field(name: "narrow").focused(form.binding, equals: "email")
        }
      }
    }
    #expect(focused(graph) == "a field that is wide")

    #expect(
      step(graph) { graph.resize(to: TerminalSize(columns: 10, rows: 8)) } == "narrow")
    #expect(form.focus == "email")
    #expect(form.writes.isEmpty)
  }
}

// MARK: - Layers and screens

extension FocusValueTests {
  @Test(arguments: [LayerPolicy.exclusive, .shared])
  func `a layer that opens and closes over a view leaves the value its name`(
    _ policy: LayerPolicy
  ) {
    let form = Form()
    form.policy = policy
    let graph = page(form)
    form.writes = []

    #expect(step(graph) { form.isLayerOpen = true } == "dialog")
    #expect(step(graph) { form.isLayerOpen = false } == "name")

    #expect(form.writes.isEmpty)
  }

  @Test
  func `a name set as a layer opens gives focus to its view in the layer`() {
    let form = Form()
    let graph = page(form)

    let name = step(graph) {
      form.isLayerOpen = true
      form.focus = "reason"
    }

    #expect(name == "reason")
    #expect(form.focus == "reason")
    #expect(graph.focusChangesThisStep.map(\.cause) == [.layerOpened])
  }

  @Test
  func `a name under an open layer waits for the layer to close`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }

    #expect(step(graph) { form.focus = "region" } == "dialog")
    #expect(form.focus == "region")
    #expect(step(graph) { form.isLayerOpen = false } == "region")
    #expect(graph.focusChangesThisStep.map(\.cause) == [.programmatic])
  }

  @Test
  func `a name set in the update that closes a layer wins over the way back`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }

    let name = step(graph) {
      form.isLayerOpen = false
      form.focus = "notes"
    }

    #expect(name == "notes")
  }

  @Test(arguments: [true, false])
  func `a second name set as a layer closes brings the view it covered into sight`(
    _ isDialogFocusable: Bool
  ) {
    let form = Form()
    form.isDialogFocusable = isDialogFocusable
    let graph = page(form)
    #expect(step(graph) { form.scrollRow = 2 } == "name")
    step(graph) { form.isLayerOpen = true }
    #expect(form.scrollRow == 2)

    let name = step(graph) {
      form.isLayerOpen = false
      form.focus = "problem name"
    }

    #expect(name == "name")
    #expect(form.scrollRow == 0)
  }

  @Test(arguments: ["nil", "another", "a move"])
  func `a name that waits gives way to what the value is next`(_ change: String) {
    let form = Form()
    form.focus = "email"
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }
    step(graph) { form.focus = "region" }

    let expected: String
    switch change {
    case "nil":
      step(graph) { form.focus = nil }
      expected = "email"
    case "another":
      step(graph) { form.focus = "notes" }
      expected = "notes"
    default:
      #expect(step(graph) { _ = graph.dispatch(tab) } == "reason")
      #expect(form.focus == "reason")
      expected = "email"
    }

    #expect(step(graph) { form.isLayerOpen = false } == expected)
    #expect(form.focus == expected)
  }

  @Test
  func `nil set in the update that closes the layer leaves focus to go back`() {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }
    step(graph) { form.focus = "region" }

    let name = step(graph) {
      form.isLayerOpen = false
      form.focus = nil
    }

    #expect(name == "name")
    #expect(form.focus == "name")
  }

  @Test(arguments: ["disabled", "absent"])
  func `a name that waits for a view that stops taking focus is set back`(
    _ reason: String
  ) {
    let form = Form()
    let graph = page(form)
    step(graph) { form.isLayerOpen = true }
    step(graph) { form.focus = "region" }
    step(graph) {
      if reason == "disabled" {
        form.disabled = ["region"]
      } else {
        form.absent = ["region"]
      }
    }

    #expect(step(graph) { form.isLayerOpen = false } == "name")
    #expect(form.focus == "name")
  }

  @Test
  func `a pushed screen takes the name, and coming back gives it again`() {
    let form = Form()
    var path: [Int] = []
    let graph = graph {
      NavigationStack(path: Binding(get: { path }, set: { path = $0 })) {
        Field(name: "first").focused(form.binding, equals: "first")
        Field(name: "second").focused(form.binding, equals: "second")
      } destination: { (_: Int) in
        Field(name: "pushed")
      }
      .frame(height: 3)
    }
    step(graph) { _ = graph.dispatch(tab) }
    form.writes = []

    #expect(step(graph) { path = [1] } == "pushed")
    #expect(form.writes == [nil])
    #expect(step(graph) { form.focus = "first" } == "pushed")
    #expect(form.focus == nil)
    #expect(step(graph) { path = [] } == "second")
    #expect(form.focus == "second")
  }

  @Test
  func `the value of a dialog over a page with the same names is nil once it closes`() {
    let form = Form()
    let dialog = Form()
    let graph = graph {
      Field(name: "email").focused(form.binding, equals: "email")
      DialogOwner(isOpen: form.isLayerOpen) {
        VStack(spacing: 0) {
          Field(name: "dialog name").focused(dialog.binding, equals: "name")
          Field(name: "dialog email").focused(dialog.binding, equals: "email")
        }
      }
    }
    step(graph) { form.isLayerOpen = true }
    #expect(step(graph) { _ = graph.dispatch(tab) } == "dialog email")

    #expect(step(graph) { form.isLayerOpen = false } == "email")
    #expect(form.focus == "email")
    #expect(dialog.focus == nil)
    #expect(step(graph) { form.isLayerOpen = true } == "dialog name")
  }

  @Test
  func `a name that waits is not taken for the same name in the dialog over it`() {
    let form = Form()
    let dialog = Form()
    form.isLayerOpen = true
    let graph = graph {
      Field(name: "one").focused(form.binding, equals: "one")
      Field(name: "two").focused(form.binding, equals: "two")
      DialogOwner(isOpen: form.isLayerOpen) {
        VStack(spacing: 0) {
          Field(name: "dialog one").focused(dialog.binding, equals: "one")
          Field(name: "dialog two").focused(dialog.binding, equals: "two")
        }
      }
    }
    #expect(focused(graph) == "dialog one")
    #expect(step(graph) { form.focus = "two" } == "dialog one")

    #expect(step(graph) { _ = graph.dispatch(tab) } == "dialog two")
    #expect(step(graph) { _ = graph.dispatch(tab) } == "dialog one")
    #expect(form.focus == "two")

    #expect(step(graph) { form.isLayerOpen = false } == "two")
    #expect(dialog.focus == nil)
  }

  @Test
  func `a screen whose opener is gone gives focus to the view the value names`() {
    let form = Form()
    var path: [Int] = []
    var hasOpener = true
    let graph = graph {
      NavigationStack(path: Binding(get: { path }, set: { path = $0 })) {
        if hasOpener {
          Field(name: "opener")
        }
        Field(name: "first")
        Field(name: "email").focused(form.binding, equals: "email")
      } destination: { (_: Int) in
        Field(name: "pushed").focused(form.binding, equals: "email")
      }
      .frame(height: 4)
    }
    #expect(focused(graph) == "opener")
    #expect(step(graph) { path = [1] } == "pushed")
    #expect(form.focus == "email")
    step(graph) { hasOpener = false }

    #expect(step(graph) { path = [] } == "email")
    #expect(form.focus == "email")
  }
}
