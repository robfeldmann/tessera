import Tessera
import TesseraHarness
import Testing

private struct Region: Identifiable {
  let id: Int
  let name: String
}

private let regions = [Region(id: 4, name: "Four"), Region(id: 5, name: "Five")]

private enum Phase {
  case one
  case two
}

/// Every form the builder takes, written as a program writes it.
@ChoiceBuilder<Int>
private func choices(showsMore: Bool, phase: Phase) -> ChoiceGroup<Int> {
  Text("Zero").tag(0)
  if showsMore {
    Text("One").tag(1)
  }
  if showsMore {
    Text("Yes").tag(2)
  } else {
    Text("No").tag(2)
  }
  switch phase {
  case .one: Text("First").tag(3)
  case .two: Text("Second").tag(3)
  }
  ForEach(regions) { region in
    Text(region.name).tag(region.id)
  }
  ForEach([6], id: \.self) { number in
    Text("Six").tag(number)
  }
  Section("Later") {
    for number in 7...8 {
      Text("N\(number)").tag(number)
    }
  }
}

/// A screen of one view and a value, which the view's binding writes.
@MainActor
private final class Screen: @MainActor Application {
  private var value: Int
  private let content: @MainActor (Binding<Int>) -> AnyView

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("value \(value)")
      content(Binding(get: { self.value }, set: { self.value = $0 }))
      Spacer()
    }
  }

  init(_ value: Int, content: @escaping @MainActor (Binding<Int>) -> AnyView) {
    self.value = value
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ChoiceBuilderTests {
  /// The rows of `content` over `value`, first as drawn and then after each of `keys`.
  private func rows(
    _ value: Int = 0, keys: [KeyCode] = [],
    @ViewBuilder content:
      @escaping @MainActor (
        Binding<Int>
      ) -> some View
  ) async throws -> [[String]] {
    let shown = Shown()
    var registry = ApplicationRegistry()
    registry.register("screen", viewports: [.desktop]) {
      Screen(value) { AnyView(content($0)) }
    }
    try await registry.withHeadlessHost(
      "screen", at: .custom(TerminalSize(columns: 70, rows: 16))
    ) { host in
      shown.rows.append(host.screenRows)
      for code in keys {
        try await host.send(.key(Key(code: code)), queued: [])
        shown.rows.append(host.screenRows)
      }
    }
    return shown.rows
  }

  /// The labels drawn, in order, without marks.
  private func words(_ rows: [String]) -> [String] {
    rows.dropFirst().flatMap { row in
      row.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
  }

  @Test
  func `a picker and a tab bar offer what every form of the builder makes, in order`()
    async throws
  {
    let more = ["Zero", "One", "Yes", "First", "Four", "Five", "Six", "N7", "N8"]
    let less = ["Zero", "No", "Second", "Four", "Five", "Six", "N7", "N8"]
    for (showsMore, phase, expected) in [(true, Phase.one, more), (false, .two, less)] {
      let picker = try await rows { value in
        Picker(selection: value) { choices(showsMore: showsMore, phase: phase) }
          .pickerStyle(.radioGroup)
      }
      let bar = try await rows { value in
        TabBar(selection: value) { choices(showsMore: showsMore, phase: phase) }.keys(
          .none)
      }
      #expect(words(picker[0]) == expected)
      #expect(words(bar[0]) == expected)
    }
  }

  @Test
  func `a menu draws the heading of a section, and none over a section with no choices`()
    async throws
  {
    let shown = try await rows(keys: [.enter]) { value in
      Picker(selection: value) {
        Text("Zero").tag(0)
        Section("Hidden") {
          if value.wrappedValue == 9 { Text("Nine").tag(9) }
        }
        Section("Later") { Text("One").tag(1) }
      }
    }
    let open = shown[1].joined(separator: "\n")
    #expect(open.contains("Later"))
    #expect(!open.contains("Hidden"))
  }

  @Test
  func `a value no choice has shows none chosen and stays until a person chooses`()
    async throws
  {
    let picker = try await rows(9, keys: [.enter]) { value in
      Picker(selection: value) {
        Text("Zero").tag(0)
        Text("One").tag(1)
      }
      .pickerStyle(.radioGroup)
    }
    #expect(picker[0][0].contains("value 9"))
    #expect(!picker[0].joined().contains("◉"))
    #expect(picker[1][0].contains("value 0"))

    let bar = try await rows(9) { value in
      TabBar(selection: value) {
        Text("Zero").tag(0)
        Text("One").tag(1)
      }
    }
    #expect(bar[0][0].contains("value 9"))
    #expect(words(bar[0]).contains("Zero"))
  }

  @Test
  func `of two choices with one tag the first is offered`() async throws {
    let picker = try await rows { value in
      Picker(selection: value) {
        Text("Zero").tag(0)
        Text("Again").tag(0)
        Text("One").tag(1)
      }
      .pickerStyle(.radioGroup)
    }
    let bar = try await rows { value in
      TabBar(selection: value) {
        Text("Zero").tag(0)
        Text("Again").tag(0)
        Text("One").tag(1)
      }
      .keys(.none)
    }
    #expect(words(picker[0]) == ["Zero", "One"])
    #expect(words(bar[0]) == ["Zero", "One"])
  }

  @Test
  func `a picker and a tab bar with nothing to offer draw and take keys`() async throws {
    for style in [PickerStyle.menu, .radioGroup, .segmented] {
      let picker = try await rows(keys: [.enter, .down]) { value in
        Picker(selection: value) {}.pickerStyle(style)
      }
      #expect(picker[2][0].contains("value 0"))
    }
    let bar = try await rows(keys: [.right]) { value in
      TabBar(selection: value) {}
    }
    #expect(bar[1][0].contains("value 0"))
  }
}

@MainActor
private final class Shown {
  var rows: [[String]] = []
}
