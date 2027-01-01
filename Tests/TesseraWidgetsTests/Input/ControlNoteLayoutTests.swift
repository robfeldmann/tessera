import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

@MainActor
private final class NoteApp<Content: View>: @MainActor Application {
  private let content: Content

  var body: some View {
    content.inert()
  }

  init(_ content: Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

/// A reason under a control adds rows and moves nothing: the control keeps its width and
/// its place, and the reason wraps within it. A code's hint keeps its one line.
@MainActor
@Suite
struct `Control note layout` {
  private static let reason = "Locked during a deploy to production"

  private func lines<Content: View>(
    _ content: Content, columns: Int = 40, rows: Int = 8
  ) async throws -> [String] {
    let make: @MainActor () -> NoteApp<Content> = {
      NoteApp(content)
    }
    var lines: [String] = []
    try await HeadlessHost<NoteApp<Content>>.run(
      name: "note", viewport: .custom(TerminalSize(columns: columns, rows: rows)),
      profile: TerminalProfile(colors: .truecolor, theme: .probe), make: make
    ) { host in
      lines = (0..<rows).map { host.screen.text(ofRow: $0) }
    }
    return lines.map { line in
      String(line.reversed().drop { $0 == " " }.reversed())
    }
  }

  @Test
  func `a code in a row field stays put under a hint, a verdict or a reason`()
    async throws
  {
    let code = OneTimeCodeField(text: "48", length: 4)
    let hinted = code.hint("Sent to the phone that ends in 17")
    func field(_ code: OneTimeCodeField) async throws -> [String] {
      try await lines(Field("Code") { code }.fieldStyle(.row))
    }

    let bare = try await field(code)
    let changed = [
      try await field(hinted),
      try await field(hinted.state(.error)),
      try await field(code.disabled(reason: Self.reason)),
    ]

    for lines in changed {
      #expect(lines[0..<3] == bare[0..<3])
    }
  }

  @Test(arguments: [60, 80])
  func `two inputs in one field keep their places when one has a long reason`(
    columns: Int
  ) async throws {
    let plain = Field("Name") {
      Input(text: "api").disabled()
      Input(text: "b").disabled()
    }
    let reasoned = Field("Name") {
      Input(text: "api").disabled(reason: Self.reason)
      Input(text: "b").disabled(reason: Self.reason)
    }
    let first = Field("Name") {
      Input(text: "api").disabled(reason: Self.reason)
      Input(text: "b").disabled()
    }

    let bare = try await lines(plain, columns: columns)

    #expect(try await lines(reasoned, columns: columns)[0..<2] == bare[0..<2])
    #expect(try await lines(first, columns: columns)[0..<2] == bare[0..<2])
  }

  @Test
  func `a view beside a code does not move for its reason`() async throws {
    func row(_ code: OneTimeCodeField) -> some View {
      HStack(alignment: .top) {
        code
        Text("[end]")
      }
    }
    let code = OneTimeCodeField(text: "48", length: 4)

    let bare = try await lines(row(code.disabled()), columns: 60)
    let reasoned = try await lines(
      row(code.disabled(reason: "Sign in first with your account")), columns: 60)

    #expect(reasoned[0..<3] == bare[0..<3])
  }

  @Test
  func `a hint wider than its code keeps one line`() async throws {
    let hint = "Sent to the phone that ends in 17"

    let drawn = try await lines(OneTimeCodeField(text: "48", length: 4).hint(hint))

    #expect(drawn[3] == hint)
    #expect(drawn[4].isEmpty)
  }

  @Test(arguments: 1...4)
  func `a control a few columns wide draws its reason within it`(width: Int)
    async throws
  {
    let narrow = HStack(alignment: .top) {
      Input(text: "api").disabled(reason: "No 日本 here").frame(width: width)
      Text("|")
    }

    let drawn = try await lines(narrow, columns: 20, rows: 14)

    for line in drawn.dropFirst() {
      #expect(line.count <= width, "\(drawn)")
    }
    #expect(drawn[1].isEmpty == false)
  }

  @Test
  func `a code offered no width wraps its reason at its own`() async throws {
    let scrolled = ScrollView(.horizontal) {
      OneTimeCodeField(text: "48", length: 4).disabled(reason: Self.reason)
    }

    let drawn = try await lines(scrolled, columns: 60)

    #expect(drawn[3] == "Locked during a")
  }

  @Test
  func `a control keeps its rows in too little height, and its reason is cut`()
    async throws
  {
    let form = VStack {
      Input(text: "api").disabled(reason: "Locked").inputStyle(.field)
      Text("under")
    }

    let short = try await lines(form, columns: 20, rows: 4)
    let tall = try await lines(form, columns: 20, rows: 5)

    #expect(short[0..<3] == tall[0..<3])
    #expect(short[3] == "under")
    #expect(tall[3..<5] == ["Locked", "under"])
  }

  @Test
  func `an editor that fills its height leaves its reason a row`() async throws {
    let long = Editor(text: "one\ntwo\nthree\nfour\nfive\nsix").disabled(reason: "Locked")

    let drawn = try await lines(
      VStack {
        long.frame(height: 4)
        Text("under")
      }, columns: 20, rows: 6)

    #expect(drawn[2].contains("three"), "\(drawn)")
    #expect(drawn[3] == "Locked", "\(drawn)")
    #expect(drawn[4] == "under")
  }
}
