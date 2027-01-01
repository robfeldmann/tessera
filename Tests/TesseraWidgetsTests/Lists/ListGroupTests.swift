import Foundation
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// What a program can write around a `ForEach`.
enum GroupWrapper: CaseIterable {
  case accessibilityLabel
  case anyView
  case background
  case border
  case bounds
  case branch
  case custom
  case customModified
  case defaultFocus
  case disabled
  case environment
  case focused
  case focusGroup
  case frame
  case id
  case inert
  case keyBinding
  case layoutPriority
  case nested
  case overlay
  case padding
  case reader
  case scrollGeometry
  case stack
  case tone
}

typealias LetterRows = ForEach<[String], String, TupleView<Item>>

/// A view of a program whose body is several rows.
private struct Letters<Rows: View>: View {
  let rows: Rows

  var body: some View { rows }
}

/// A view of a program whose body holds its own type.
private struct Folder: View {
  let depth: Int

  var body: some View {
    if depth > 0 {
      Self(depth: depth - 1)
      ForEach(["f\(depth)"], id: \.self) { Item("row \($0)") }.disabled(false)
    }
  }
}

/// A row of a program that is one of three items, whichever of them it is.
private struct Numbered: View {
  let number: Int
  let count: () -> Void

  var body: some View {
    let _: Void = count()
    if number.isMultiple(of: 5) {
      Item("fifth \(number)").disabled()
    } else if number.isMultiple(of: 2) {
      Item("even \(number)").id(-number)
    } else {
      Item("odd \(number)")
    }
  }
}

/// A view of a program that is one item, through as many of its own type as `depth` says.
private struct Nested: View {
  let depth: Int

  var body: some View {
    if depth > 0 {
      Self(depth: depth - 1)
    } else {
      Item("row nested")
    }
  }
}

/// A row of a program that follows the time, and is empty from `end` on.
private struct Clock: View {
  let name: String
  var end = Duration.seconds(9)

  var body: some View {
    TimelineView(.every(.milliseconds(100))) { context in
      if context.now >= end {
        EmptyView()
      } else if context.now < .milliseconds(100) {
        Item("\(name) tick")
      } else {
        Item("\(name) tock")
      }
    }
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `The rows of a group with something around it` {
  private func graph(
    _ wrapper: GroupWrapper, selection: Binding<String?>
  ) -> ListGraph<AnyView> {
    func list<Group: View>(@ViewBuilder _ wrap: @escaping (LetterRows) -> Group)
      -> ListGraph<AnyView>
    {
      ListGraph(rows: 5) {
        AnyView(
          List(selection: selection) {
            Item("row first").id("first")
            wrap(ForEach(["a", "b", "c"], id: \.self) { Item("row \($0)") })
            Item("row last").id("last")
          })
      }
    }
    return switch wrapper {
    case .accessibilityLabel: list { $0.accessibilityLabel("Letters") }
    case .anyView: list { AnyView($0) }
    case .background: list { $0.background { Text(" ") } }
    case .border: list { $0.border() }
    case .bounds: list { $0.frame(minHeight: .lines(3)) }
    case .branch:
      list { rows in
        Letters(rows: rows.disabled(false))
        if selection.wrappedValue == "nothing" { rows.disabled() }
      }
    case .custom: list { Letters(rows: $0) }
    case .customModified: list { Letters(rows: $0.disabled(false)).padding(1) }
    case .defaultFocus: list { $0.prefersDefaultFocus() }
    case .disabled: list { $0.disabled(false) }
    case .environment: list { $0.environment(\.charset, .unicode) }
    case .focused: list { $0.focused(.constant(nil as Int?), equals: 1) }
    case .focusGroup: list { $0.focusGroup() }
    case .frame: list { $0.frame(width: 20, height: 5) }
    case .id: list { $0.id("letters") }
    case .inert: list { $0.inert(false) }
    case .keyBinding: list { $0.keyBinding("x", label: "close") {} }
    case .layoutPriority: list { $0.layoutPriority(1) }
    case .nested: list { AnyView($0.disabled(false).bold()).padding(1).inert(false) }
    case .overlay: list { $0.overlay(alignment: .topTrailing) { Text("!") } }
    case .padding: list { $0.padding(1) }
    case .reader: list { rows in EnvironmentReader { _ in rows } }
    case .scrollGeometry:
      list {
        $0.onScrollGeometryChange(for: Int.self) { _ in
          0
        } action: { _, _ in
        }
      }
    case .stack: list { rows in VStack(spacing: 1) { rows } }
    case .tone: list { $0.tone(.error) }
    }
  }

  @Test(arguments: GroupWrapper.allCases)
  func `are all shown and selected one after another`(_ wrapper: GroupWrapper) {
    var selection: String? = "first"
    let graph = graph(
      wrapper, selection: Binding(get: { selection }, set: { selection = $0 }))
    let rows = ["first", "a", "b", "c", "last"]
    #expect(graph.lines.count == rows.count)
    for (line, row) in zip(graph.lines, rows) {
      #expect(line.contains("row \(row)"), "\(graph.lines)")
    }
    graph.press(.tab)
    for row in rows.dropFirst() {
      graph.press(.down)
      #expect(selection == row)
    }
  }

  @Test(arguments: [false, true])
  func `are all passed over when the group is disabled or inert`(isInert: Bool) {
    var selection: String? = "first"
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        Item("first").id("first")
        if isInert {
          ForEach(["a", "b"], id: \.self) { Item($0) }.inert()
        } else {
          AnyView(ForEach(["a", "b"], id: \.self) { Item($0) }.disabled())
        }
        Item("last").id("last")
      }
    }
    graph.press(.tab, .down)
    #expect(selection == "last")
  }

  @Test
  func `are found by a click where they are drawn`() {
    var selection: String? = "first"
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        ForEach(["a", "b", "c"], id: \.self) { Item($0) }.inert(false).padding(1)
        Item("last").id("last")
      }
    }
    graph.send(listClick(column: 3, row: 2))
    #expect(selection == "c")
  }

  @Test
  func `are drawn as the tone of the group says`() {
    func styles(@ViewBuilder _ rows: @escaping () -> some View) -> [[Style]] {
      let graph = ListGraph { List { rows() } }
      var buffer = Buffer(size: TerminalSize(columns: 24, rows: 6))
      var cursor: TerminalPosition?
      withUnsafeMutablePointer(to: &buffer) { buffer in
        withUnsafeMutablePointer(to: &cursor) { cursor in
          graph.graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
        }
      }
      return (0..<3).map { row in (0..<24).map { buffer[row, $0].style } }
    }
    let each = styles {
      ForEach(["a", "b", "c"], id: \.self) { Item($0).tone(.error) }
    }
    let plain = styles { ForEach(["a", "b", "c"], id: \.self) { Item($0) } }
    #expect(each != plain)
    #expect(
      styles { ForEach(["a", "b", "c"], id: \.self) { Item($0) }.tone(.error) }
        == each)
  }

  @Test
  func `are those of the environment the list is in`() {
    var selection: String? = "first"
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        Item("first").id("first")
        EnvironmentReader { environment in
          ForEach(environment.disablesContent ? ["a", "b"] : ["c"], id: \.self) {
            Item($0)
          }
        }
        .environment(\.disablesContent, true)
        EnvironmentReader { environment in
          ForEach(environment.reducesMotion ? ["d", "e"] : [], id: \.self) { Item($0) }
        }
      }
      .reducesMotion()
    }
    graph.press(.tab)
    for row in ["a", "b", "d", "e"] {
      graph.press(.down)
      #expect(selection == row)
    }
  }

  @Test
  func `keep the key of the group once among the keys shown`() {
    var closed = 0
    let graph = ListGraph {
      VStack {
        List(selection: "a") {
          ForEach(["a", "b", "c"], id: \.self) { Item($0) }
            .keyBinding("x", label: "close") { closed += 1 }
        }
        .onSelect { _ in }
        KeyLegend()
      }
    }
    graph.press(.tab, .character("x"))
    #expect(closed == 1)
    #expect(
      graph.lines.joined().components(separatedBy: "close").count == 2, "\(graph.lines)")
  }

  /// The heading of a section is no row to select, whatever is around the section's rows and
  /// whether or not they are shown.
  @Test(arguments: [false, true], [false, true])
  func `never leave a section's key to its heading`(isOpen: Bool, isErased: Bool) {
    var selection: String? = "first"
    let graph = ListGraph(rows: 9) {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        Item("first").id("first")
        ForEach(["Fruit", "Bread"], id: \.self) { section in
          Item(section)
          if isErased {
            AnyView(ForEach(isOpen ? [section + "!"] : [], id: \.self) { Item($0) })
          } else if isOpen {
            Letters(
              rows: ForEach([section + "!"], id: \.self) { Item($0) }.disabled(false))
          }
        }
        Item("last").id("last")
      }
    }
    graph.press(.tab)
    for row in (isOpen ? ["Fruit!", "Bread!"] : []) + ["last"] {
      graph.press(.down)
      #expect(selection == row)
    }
  }

  @Test
  func `are found in a view that holds its own type`() {
    let graph = ListGraph {
      List(selection: .constant("f1" as String?)) { Folder(depth: 3) }
    }
    #expect(graph.lines.prefix(3).map { $0.contains("row f") } == [true, true, true])
    #expect(graph.lines[0].contains("row f1"))
  }

  @Test
  func `are built only in sight in a long list`() {
    var built = 0
    func count(_ number: Int) -> String {
      built += 1
      return "\(number)"
    }
    let graph = ListGraph {
      List(selection: "0") {
        ForEach(0..<10_000, id: \.self) { number in
          Item("row \(number)").id(count(number))
        }
        .disabled(false)
        .padding(1)
      }
    }
    #expect(graph.lines[5].contains("row 5"))
    #expect(built < 500)
  }

  @Test(arguments: [false, true])
  func `follow the time in a timeline whose content has an if`(isInViewOfItsOwn: Bool) {
    let graph = ListGraph {
      List(selection: "a") {
        ForEach(["a", "b"], id: \.self) { name in
          if isInViewOfItsOwn {
            Clock(name: name)
          } else {
            Clock(name: name).body
          }
        }
        Clock(name: "c").id("c")
      }
    }
    #expect(graph.lines.prefix(3).allSatisfy { $0.contains("tick") }, "\(graph.lines)")
    for beat in 1...3 {
      #expect(graph.graph.nextTick == .milliseconds(beat * 100))
      graph.graph.advance(to: .milliseconds(beat * 100))
      graph.graph.layoutIfNeeded()
      #expect(graph.lines.prefix(3).allSatisfy { $0.contains("tock") }, "\(graph.lines)")
    }
  }

  @Test
  func `stay in place as a blank row when a timeline's content becomes empty`() {
    var selection: String? = "a"
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        Item("first").id("a")
        Clock(name: "b", end: .milliseconds(200)).id("b")
        ForEach(["c"], id: \.self) { Clock(name: $0, end: .milliseconds(200)) }
        Item("last").id("d")
      }
    }
    graph.graph.advance(to: .milliseconds(200))
    graph.graph.layoutIfNeeded()
    #expect(graph.lines[0].contains("first"))
    #expect(graph.lines[1...2].allSatisfy { !$0.contains("t") }, "\(graph.lines)")
    #expect(graph.lines[3].contains("last"))
    graph.press(.tab, .end)
    #expect(selection == "d")
  }

  @Test
  func `are one row in a timeline around them`() {
    let graph = ListGraph {
      List(selection: "last") {
        TimelineView(.none) { _ in ForEach(["a", "b"], id: \.self) { Item($0) } }
        Item("last").id("last")
      }
    }
    #expect(graph.lines[1].contains("last"), "\(graph.lines)")
  }

  @Test
  func `are built only in sight when each is one of the branches of an if`() {
    var built = 0
    var selection: Int? = 1
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        ForEach(0..<10_000, id: \.self) { number in
          Numbered(number: number) { built += 1 }
        }
      }
    }
    #expect(built < 500)
    graph.press(.tab)
    // A disabled branch is passed over, and an `.id` in a branch names its row.
    for value in [-2, 3, -4, -6, 7] {
      graph.press(.down)
      #expect(selection == value)
    }
    #expect(graph.lines.contains { $0.contains("odd 7") }, "\(graph.lines)")
    #expect(built < 2_000)
    graph.press(.end)
    #expect(selection == 9_999)
  }

  @Test
  func `are found by the id that only one branch of an if gives them`() {
    let graph = ListGraph {
      List(selection: -8) {
        ForEach(0..<20, id: \.self) { Numbered(number: $0) {} }
      }
    }
    #expect(graph.lines.contains { $0.contains("even 8") }, "\(graph.lines)")
  }

  @Test
  func `are left out by an if without an else`() {
    let graph = ListGraph {
      List(selection: 1) {
        ForEach(0..<9, id: \.self) { number in
          if number.isMultiple(of: 2) { Item("row \(number)") }
        }
      }
    }
    #expect(graph.lines[1].contains("row 2"), "\(graph.lines)")
  }

  @Test
  func `are found through branches that hold their own type`() {
    let graph = ListGraph {
      List(selection: 1) {
        ForEach(0..<3, id: \.self) { Nested(depth: $0) }
      }
    }
    #expect(graph.lines.prefix(3).allSatisfy { $0.contains("row nested") })
  }
}
