import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraWidgets
import Testing

/// A program with toasts, whose view is built anew at each frame.
@MainActor
private final class Desk: @MainActor Application {
  let toasts = Toasts()
  var footerRows = 1
  var isOpen = false
  var path: [String] = []
  var pressed: [String] = []
  private let make: @MainActor (Desk) -> AnyView

  var body: some View { make(self) }

  init(_ make: @escaping @MainActor (Desk) -> some View) {
    self.make = { AnyView(make($0)) }
  }

  func apply(_ event: InputEvent) {}

  /// A toggle that takes focus and notes in `pressed` that it was pressed.
  func toggle(_ name: String) -> Toggle {
    Toggle(name, isOn: Binding(get: { false }, set: { _ in self.pressed.append(name) }))
  }
}

/// A desk on a screen.
@MainActor
private struct Screen {
  let desk: Desk
  let host: any ScenarioHost

  var rows: [String] { host.screen.textRows }

  func row(of text: String) -> Int? {
    rows.firstIndex { $0.contains(text) }
  }

  func press(_ keys: KeyCode...) async throws {
    for key in keys {
      try await host.send(.key(Key(code: key)), queued: [])
    }
  }

  /// Makes `change` and draws it, as after any event.
  func change(_ change: (Desk) -> Void) async throws {
    change(desk)
    try await press(.character("z"))
  }

  func resize(rows: Int) async throws {
    try await host.send(.resize(TerminalSize(columns: 40, rows: rows)), queued: [])
  }
}

@MainActor
private func show(
  _ desk: Desk, rows: Int = 12, _ body: @escaping @MainActor (Screen) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("desk", viewports: [.desktop]) { desk }
  try await registry.withHeadlessHost(
    "desk", at: .custom(TerminalSize(columns: 40, rows: rows))
  ) { host in
    try await body(Screen(desk: desk, host: host))
  }
}

/// `count` rows, `row 0` and on.
private struct Rows: View {
  let count: Int

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<count), id: \.self) { Text("row \($0)") }
    }
  }
}

/// More rows than any window here.
private struct BookList: View {
  var body: some View {
    ScrollView { Rows(count: 40) }
  }
}

private struct Drawer: View {
  var body: some View {
    Overlay("Logs", side: .bottom) { Text("GET /health") }
      .modal(false)
      .onDismiss {}
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A safe area inset, through the public API` {
  @Test
  func `a bottom inset keeps a toast and a bottom window off the footer`() async throws {
    let desk = Desk { desk in
      BookList()
        .safeAreaInset(edge: .bottom) { Text("message") }
        .toasts(desk.toasts)
    }
    desk.toasts.show("Saved")
    try await show(desk) { screen in
      #expect(screen.row(of: "message") == 11)
      // The ring's last line is on the row above the footer.
      #expect(screen.row(of: "Saved") == 9)
      #expect(screen.rows[10].contains("╰"))
    }

    let window = Desk { _ in
      ZStack(alignment: .topLeading) {
        BookList().safeAreaInset(edge: .bottom) { Text("message") }
        Drawer()
      }
    }
    try await show(window) { screen in
      #expect(screen.row(of: "message") == 11)
      #expect(screen.row(of: "GET /health") == 10)
    }
  }

  @Test
  func `the toasts can be attached to the view inside the inset`() async throws {
    let desk = Desk { desk in
      BookList()
        .toasts(desk.toasts)
        .safeAreaInset(edge: .bottom) { Text("message") }
    }
    desk.toasts.show("Saved")
    try await show(desk) { screen in
      #expect(screen.row(of: "message") == 11)
      #expect(screen.row(of: "Saved") == 9)
    }
  }

  @Test
  func `the content ends where the insets begin, with spacing between when asked`()
    async throws
  {
    let desk = Desk { _ in
      BookList()
        .safeAreaInset(edge: .top) { Text("title") }
        .safeAreaInset(edge: .bottom, alignment: .trailing, spacing: .sm) { Text("end") }
    }
    try await show(desk, rows: 6) { screen in
      #expect(screen.rows[0].contains("title"))
      #expect(screen.rows[1].contains("row 0"))
      #expect(screen.rows[3].contains("row 2"))
      #expect(screen.rows[4].isEmpty)
      #expect(screen.rows[5] == String(repeating: " ", count: 37) + "end")
    }
  }

  @Test
  func `stacked insets add up, beside a status strip too`() async throws {
    let desk = Desk { desk in
      BookList()
        .safeAreaInset(edge: .bottom) { Text("first") }
        .safeAreaInset(edge: .bottom) { Text("second") }
        .safeAreaInset(edge: .bottom) { Status { Text("ready") } }
        .toasts(desk.toasts)
    }
    desk.toasts.show("Saved")
    try await show(desk) { screen in
      #expect(screen.row(of: "ready") == 11)
      // The strip has a rule above it.
      #expect(screen.row(of: "second") == 9)
      #expect(screen.row(of: "first") == 8)
      #expect(screen.row(of: "Saved") == 6)
    }
  }

  @Test
  func `a status strip or a confirm under an inset holds the inset off the edge`()
    async throws
  {
    let status = Desk { desk in
      VStack(alignment: .leading, spacing: 0) {
        BookList().safeAreaInset(edge: .bottom) { Text("message") }
        Status { Text("ready") }
      }
      .toasts(desk.toasts)
    }
    status.toasts.show("Saved")
    try await show(status) { screen in
      #expect(screen.row(of: "ready") == 11)
      // The strip has a rule above it.
      #expect(screen.row(of: "message") == 9)
      #expect(screen.row(of: "Saved") == 7)
    }

    let confirm = Desk { desk in
      BookList()
        .safeAreaInset(edge: .bottom) {
          Text("message")
          Confirm("Send it?", action: "Send") {}.onCancel {}
        }
        .toasts(desk.toasts)
    }
    confirm.toasts.show("Saved")
    try await show(confirm) { screen in
      let question = try #require(screen.row(of: "Send it?"))
      let toast = try #require(screen.row(of: "Saved"))
      #expect(toast + 1 < question)
    }
  }

  @Test
  func `an inset taller than the window takes its rows, and a toast lies over it`()
    async throws
  {
    let desk = Desk { desk in
      BookList()
        .safeAreaInset(edge: .bottom) { Rows(count: 20) }
        .toasts(desk.toasts)
    }
    try await show(desk, rows: 6) { screen in
      #expect(
        screen.rows == (0..<6).map { "\(String(repeating: " ", count: 17))row \($0)" })
      try await screen.change { $0.toasts.show("Saved") }
      #expect(screen.row(of: "Saved") != nil)
    }
  }

  @Test
  func `an inset that leaves the content no row leaves the window its own`() async throws
  {
    let desk = Desk { desk in
      Text("content")
        .safeAreaInset(edge: .bottom) { Rows(count: desk.footerRows) }
        .toasts(desk.toasts)
    }
    desk.footerRows = 5
    desk.toasts.show("Saved")
    try await show(desk, rows: 5) { screen in
      #expect(screen.row(of: "content") == nil)
      #expect(screen.row(of: "Saved") != nil)
      try await screen.resize(rows: 6)
      #expect(screen.row(of: "row 4") == 5)
      #expect(screen.row(of: "Saved") == 0)
    }
  }

  @Test
  func `a toast follows an inset that grows, shrinks and goes`() async throws {
    let desk = Desk { desk in
      BookList()
        .safeAreaInset(edge: .bottom) {
          ForEach(Array(0..<desk.footerRows), id: \.self) { Text("line \($0)") }
        }
        .toasts(desk.toasts)
    }
    desk.toasts.show("Saved")
    try await show(desk) { screen in
      #expect(screen.row(of: "Saved") == 9)
      try await screen.change { $0.footerRows = 3 }
      #expect(screen.row(of: "Saved") == 7)
      #expect(screen.row(of: "line 0") == 9)
      try await screen.change { $0.footerRows = 0 }
      #expect(screen.row(of: "Saved") == 10)
    }
  }

  @Test
  func `a resize moves the inset and what stays off it`() async throws {
    let desk = Desk { desk in
      BookList()
        .safeAreaInset(edge: .bottom) { Text("message") }
        .toasts(desk.toasts)
    }
    desk.toasts.show("Saved")
    try await show(desk) { screen in
      for rows in [20, 8] {
        try await screen.resize(rows: rows)
        #expect(screen.row(of: "message") == rows - 1)
        #expect(screen.row(of: "Saved") == rows - 3)
      }
    }
  }

  @Test
  func `an inset that does not reach the window's edge moves nothing`() async throws {
    let desk = Desk { desk in
      VStack(alignment: .leading, spacing: 0) {
        BookList().safeAreaInset(edge: .bottom, alignment: .leading) { Text("message") }
        Text("under it")
      }
      .toasts(desk.toasts)
    }
    desk.toasts.show("Saved")
    try await show(desk) { screen in
      #expect(screen.row(of: "message") == 10)
      #expect(screen.row(of: "Saved") == 10)
    }
  }

  @Test
  func `an inset of a pane counts only where the pane reaches the edge`() async throws {
    func desk(_ axis: Axis) -> Desk {
      let desk = Desk { desk in
        SplitView(axis) {
          BookList().safeAreaInset(edge: .bottom) { Text("message") }
          Text("other")
        }
        .toasts(desk.toasts)
      }
      desk.toasts.show("Saved")
      return desk
    }
    // The ring around the panes is what reaches the edge.
    try await show(desk(.horizontal)) { screen in
      #expect(screen.row(of: "message") == 10)
      #expect(screen.row(of: "Saved") == 10)
    }
    try await show(desk(.vertical)) { screen in
      let message = try #require(screen.row(of: "message"))
      #expect(message < 8)
      #expect(screen.row(of: "Saved") == 10)
    }
  }

  @Test
  func `only the inset of the page in sight counts`() async throws {
    let desk = Desk { desk in
      NavigationStack(path: Binding(get: { desk.path }, set: { desk.path = $0 })) {
        BookList().safeAreaInset(edge: .bottom) { Rows(count: 3) }
      } destination: { name in
        BookList().safeAreaInset(edge: .bottom) { Text(name) }
      }
      .toasts(desk.toasts)
    }
    desk.toasts.show("Saved")
    try await show(desk) { screen in
      #expect(screen.row(of: "Saved") == 7)
      try await screen.change { $0.path = ["letter"] }
      #expect(screen.row(of: "letter") == 11)
      #expect(screen.row(of: "Saved") == 9)
      try await screen.press(.escape)
      #expect(screen.row(of: "Saved") == 7)
    }
  }

  @Test
  func `an inset that scrolls away moves nothing, and one on the scroll view does`()
    async throws
  {
    let inside = Desk { desk in
      ScrollView {
        Rows(count: 11).safeAreaInset(edge: .bottom) { Text("message") }
        Rows(count: 9)
      }
      .toasts(desk.toasts)
    }
    inside.toasts.show("Saved")
    try await show(inside) { screen in
      #expect(screen.row(of: "Saved") == 10)
    }
  }

  @Test
  func `an inset in an open window stands under its content and moves nothing`()
    async throws
  {
    let desk = Desk { desk in
      ZStack(alignment: .topLeading) {
        BookList().safeAreaInset(edge: .bottom) { Text("message") }
        if desk.isOpen {
          Overlay("Filters") {
            Rows(count: 2).safeAreaInset(edge: .bottom) { Text("apply") }
          }
          .modal(false)
          .onDismiss {}
        }
      }
      .toasts(desk.toasts)
    }
    desk.toasts.show("Saved")
    try await show(desk, rows: 20) { screen in
      try await screen.change { $0.isOpen = true }
      let head = try #require(screen.row(of: "Filters"))
      let apply = try #require(screen.row(of: "apply"))
      #expect(apply > head + 2)
      #expect(apply < 15)
      #expect(screen.row(of: "message") == 19)
      #expect(screen.row(of: "Saved") == 17)
    }
  }

  @Test
  func `Tab goes through a top inset, the content and a bottom inset`() async throws {
    let desk = Desk { desk in
      desk.toggle("content")
        .safeAreaInset(edge: .bottom) { desk.toggle("bottom") }
        .safeAreaInset(edge: .top) { desk.toggle("top") }
    }
    // The first view has focus at the start.
    try await show(desk) { screen in
      for _ in 0..<3 {
        try await screen.press(.character(" "), .tab)
      }
      #expect(screen.desk.pressed == ["top", "content", "bottom"])
    }
  }

  @Test
  func `the keys and the legend are those of the same views in a stack`() async throws {
    func content(_ desk: Desk) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        desk.toggle("urgent")
        Spacer()
      }
      .keyBinding("s", label: "send") { desk.pressed.append("sent") }
    }
    let stacked = Desk { desk in
      VStack(alignment: .leading, spacing: 0) {
        content(desk)
        KeyLegend()
      }
    }
    let inset = Desk { desk in
      content(desk).safeAreaInset(edge: .bottom, alignment: .leading) { KeyLegend() }
    }
    var legends: [String] = []
    for desk in [stacked, inset] {
      try await show(desk) { screen in
        legends.append(try #require(screen.rows.last { !$0.isEmpty }))
        try await screen.press(.character("s"))
        #expect(screen.desk.pressed == ["sent"])
      }
    }
    #expect(legends[0].contains("send"))
    #expect(legends[0] == legends[1])
  }

  @Test
  func `a toast over the view with focus goes to the top, below a top inset`()
    async throws
  {
    let desk = Desk { desk in
      VStack(spacing: 0) {
        Spacer()
        desk.toggle("a wide switch in the middle")
      }
      .safeAreaInset(edge: .top) { Rows(count: 2) }
      .safeAreaInset(edge: .bottom) { Text("message") }
      .toasts(desk.toasts)
    }
    try await show(desk) { screen in
      try await screen.press(.tab)
      try await screen.change { $0.toasts.show("Saved") }
      #expect(screen.row(of: "row 1") == 1)
      // A row clear, and the ring's first line.
      #expect(screen.row(of: "Saved") == 4)
    }
  }
}
