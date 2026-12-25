import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// One code of a wireframe that stacks several, drawn on a screen of its own, since a
/// screen has one focused view and a page draws several.
private struct Drawn {
  var code: Otp
  var style: OtpStyle
  var isFocused: Bool
  /// The rows of its cells and hint.
  var rows: Int
  /// Where the caret stands on a focused code.
  var caret: TerminalPosition?

  init(
    _ code: Otp, style: OtpStyle = .automatic, rows: Int = 3,
    caret: (column: Int, row: Int)? = nil
  ) {
    self.code = code
    self.style = style
    self.rows = rows
    isFocused = caret != nil
    self.caret = caret.map { TerminalPosition(column: $0.column, row: $0.row) }
  }
}

/// The code alone, or with a field under it that takes focus from it.
@MainActor
private final class CodeApp: @MainActor Application {
  private let drawn: Drawn

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      drawn.code.otpStyle(drawn.style)
      if !drawn.isFocused {
        Input("elsewhere")
      }
    }
  }

  init(_ drawn: Drawn) {
    self.drawn = drawn
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class Shot {
  var screen: ScreenGrid?
}

/// The screen of `drawn` in `columns` columns, without the field that takes its focus.
@MainActor
private func screen(
  of drawn: Drawn, columns: Int, profile: TerminalProfile
) async throws -> ScreenGrid {
  var registry = ApplicationRegistry()
  registry.register("code", viewports: [.desktop]) { CodeApp(drawn) }
  let shot = Shot()
  try await registry.withHeadlessHost(
    "code", at: .custom(TerminalSize(columns: columns, rows: drawn.rows + 1)),
    terminal: profile
  ) { host in
    if !drawn.isFocused {
      try await host.send(.key(Key(code: .tab)), queued: [])
    }
    shot.screen = host.screen
  }
  var screen = try #require(shot.screen)
  screen.rows.removeLast()
  return screen
}

extension Wireframe {
  /// The rows `range` of the wireframe, as one of their own.
  fileprivate func slice(_ range: Range<Int>) -> Self {
    func rows(of all: [String]) -> [String] {
      range.map { all.indices.contains($0) ? all[$0] : "" }
    }
    var slice = self
    slice.rows = rows(of: self.rows)
    if let styled {
      slice.styled?.rows = rows(of: styled.rows)
    }
    if let monochrome {
      slice.monochrome?.rows = rows(of: monochrome.rows)
    }
    return slice
  }
}

private let probe = TerminalProfile(colors: .truecolor, theme: .probe)
private let noColour = TerminalProfile(
  colors: .none, environment: ["NO_COLOR": "1"])
private let ascii = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)

/// The wireframes of the page of `Otp`: each code is the kind drawn as the page shows it.
@MainActor
@Suite
struct `Otp in the wireframes of its page` {
  private static let sent = "Code sent to •••• 17"
  private static let lapses = "Lapses in 0:24"
  private static let incorrect = "Incorrect code. Request a new one."

  private static let joined = Otp("48")
  private static let underline = Otp("4819", length: 4).group(0)
  private static let wrong = Otp("481927").state(.error)
  private static let empty = Otp().disabled()

  private static func focused(hint: String = sent) -> Drawn {
    Drawn(Otp("481", length: 6).hint(hint), rows: 4, caret: (13, 1))
  }

  private static func defaults(hint: String = sent) -> [Drawn] {
    [
      focused(hint: hint),
      Drawn(joined.hint(lapses), style: .joined, rows: 4),
      Drawn(underline, style: .underline, rows: 2),
      Drawn(Otp(length: 8).group(4)),
      Drawn(Otp("48").mask(.dot)),
      Drawn(Otp("48").mask(.character("*"))),
      Drawn(wrong.hint(incorrect), rows: 4),
      Drawn(underline.state(.success).hint("Verified"), style: .underline, rows: 3),
      Drawn(empty),
      Drawn(empty),
    ]
  }

  /// Holds `codes`, a blank row between them, to `wireframe` from its row `top`.
  private func pin(
    _ wireframe: Wireframe, from top: Int = 0, profile: TerminalProfile = probe,
    _ codes: [Drawn]
  ) async throws {
    var top = top
    for (index, drawn) in codes.enumerated() {
      let screen = try await screen(
        of: drawn, columns: wireframe.columns, profile: profile)
      let difference = wireframe.slice(top..<top + drawn.rows).difference(
        from: screen, column: 0, row: 0, isWholeScreen: true)
      #expect(
        difference == nil,
        "\(wireframe.reference), code \(index): \(difference.map { "\($0)" } ?? "")\n\(screen.textRows)"
      )
      if let caret = drawn.caret {
        #expect(screen.cursor == caret, "\(wireframe.reference), code \(index)")
      }
      top += drawn.rows + 1
    }
    #expect(
      top - 1 == wireframe.rowCount,
      "\(wireframe.reference) has \(wireframe.rowCount) rows")
  }

  @Test
  func `every look and state`() async throws {
    // The page's own line stands over the first code.
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/otp.md", "default-80"),
      Wireframe.fence("docs/design/kinds/otp.md", "default-40"),
    ] {
      try await pin(wireframe, from: 2, Self.defaults())
    }
  }

  @Test
  func `an entry step by step`() async throws {
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/otp.md", "entry-80"),
      Wireframe.fence("docs/design/kinds/otp.md", "entry-40"),
    ] {
      try await pin(
        wireframe,
        [Drawn(Otp("4819").hint(Self.lapses), rows: 4, caret: (16, 1))])
    }
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/otp.md", "entry-step-1-80"),
      Wireframe.fence("docs/design/kinds/otp.md", "entry-step-1-40"),
    ] {
      try await pin(
        wireframe,
        [Drawn(Self.wrong.hint(Self.incorrect), rows: 4, caret: (19, 1))])
    }
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/otp.md", "entry-step-2-80"),
      Wireframe.fence("docs/design/kinds/otp.md", "entry-step-2-40"),
    ] {
      try await pin(
        wireframe,
        [Drawn(Otp("481927").state(.success).hint("Verified"), rows: 4, caret: (19, 1))])
    }
  }

  @Test
  func `a focused code of each look`() async throws {
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/otp.md", "focused-80"),
      Wireframe.fence("docs/design/kinds/otp.md", "focused-40"),
    ] {
      try await pin(
        wireframe,
        [
          Drawn(Otp("481"), caret: (13, 1)),
          Drawn(Self.joined, style: .joined, caret: (5, 1)),
          Drawn(
            Otp("48", length: 4).group(0), style: .underline, rows: 2, caret: (9, 0)),
          Drawn(Otp("481927").cursor(1), caret: (4, 1)),
        ])
    }
  }

  @Test
  func `the preview`() async throws {
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/otp.md", "preview-80"),
      Wireframe.fence("docs/design/kinds/otp.md", "preview-40"),
    ] {
      try await pin(
        wireframe,
        [
          Self.focused(),
          Drawn(Self.joined, style: .joined),
          Drawn(Self.underline, style: .underline, rows: 2),
          Drawn(Self.wrong.hint(Self.incorrect), rows: 4),
          Drawn(Otp("48").mask(.dot)),
          Drawn(Self.empty),
        ])
    }
  }

  @Test
  func `disabled with a reason`() async throws {
    let locked = Otp("481").disabled(reason: "Too many attempts. Try again later.")
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/otp.md", "reason-40"),
      Wireframe.fence("docs/design/kinds/otp.md", "reason-20"),
    ] {
      try await pin(wireframe, [Drawn(locked, rows: wireframe.rowCount)])
    }
  }

  @Test
  func `a narrow code on one row`() async throws {
    try await pin(
      Wireframe.fence("docs/design/kinds/otp.md", "narrow-20"),
      [
        Drawn(Otp("481").hint(Self.sent), rows: 2, caret: (8, 0)),
        Drawn(Otp("48").mask(.dot), rows: 1),
        Drawn(Self.wrong.hint("Incorrect code"), rows: 2),
      ])
  }

  @Test
  func `ASCII glyphs`() async throws {
    let sent = "Code sent to **** 17"
    try await pin(
      Wireframe.fence("docs/design/kinds/otp.md", "ascii-40"), profile: ascii,
      [
        Self.focused(hint: sent),
        Drawn(Self.joined.hint(Self.lapses), style: .joined, rows: 4),
        Drawn(Self.wrong.hint(Self.incorrect), rows: 4),
        Drawn(
          Self.underline.state(.success).hint("Verified"), style: .underline, rows: 3),
      ])
  }

  @Test
  func `no color`() async throws {
    try await pin(
      Wireframe.fence("docs/design/kinds/otp.md", "no-colour-40"), profile: noColour,
      [
        Self.focused(),
        Drawn(Self.wrong.hint(Self.incorrect), rows: 4),
        Drawn(Self.empty),
      ])
  }
}
