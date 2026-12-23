import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private let columns = 24

enum SampleKind: CaseIterable, Sendable {
  case date, editor, input, select

  var rows: Int { self == .editor ? 2 : 1 }
}

/// How a terminal draws a field, and the edges focus puts on it there.
struct SampleMode: CustomTestStringConvertible, Sendable {
  static let all = [
    Self(
      testDescription: "color", colors: .truecolor, glyphs: .unicode, theme: .probe,
      edges: ["┃", "┃"]),
    Self(
      testDescription: "no color", colors: .none, glyphs: .unicode, edges: ["▌", "▐"]),
    Self(
      testDescription: "light slots", colors: .ansi16, glyphs: .unicode, theme: .light,
      edges: ["▌", "▐"]),
    Self(
      testDescription: "ASCII", colors: .truecolor, glyphs: .ascii, theme: .probe,
      edges: [">", "<"]),
    Self(
      testDescription: "ASCII, no color", colors: .none, glyphs: .ascii,
      edges: [">", "<"]),
  ]

  var testDescription: String
  var colors: TerminalColors
  var glyphs: TerminalGlyphs
  var theme: TerminalTheme?
  var edges: [Character]
}

private struct FieldSample: View {
  var kind: SampleKind
  var isFocused: Bool
  var isInvalid: Bool

  var body: some View {
    field.environment(\.isFieldInvalid, isInvalid).inert(!isFocused)
  }

  @ViewBuilder private var field: some View {
    switch kind {
    case .input: Input("api-gateway")
    case .select: Select(["eu-west-1", "us-east-1"], selection: "eu-west-1")
    case .date: DateView(.day("2026-10-30")).onChange { _ in }
    case .editor: Editor("one\ntwo")
    }
  }
}

private final class FieldSampleApp: @MainActor Application {
  let body: FieldSample

  init(_ well: FieldSample) {
    body = well
  }

  func apply(_ event: InputEvent) {}
}

/// The cells of each row of a field of `kind`, drawn as `mode` draws it.
@MainActor
private func cells(
  _ kind: SampleKind, _ mode: SampleMode, isFocused: Bool, isInvalid: Bool = false
) async throws -> [[RenderedCell]] {
  let well = FieldSample(kind: kind, isFocused: isFocused, isInvalid: isInvalid)
  let make: @MainActor () -> FieldSampleApp = { FieldSampleApp(well) }
  var rows: [[RenderedCell]] = []
  try await HeadlessHost<FieldSampleApp>.run(
    name: "well",
    viewport: .custom(TerminalSize(columns: columns, rows: kind.rows)),
    profile: TerminalProfile(colors: mode.colors, glyphs: mode.glyphs, theme: mode.theme),
    make: make
  ) { host in
    rows = host.screen.rows.map { $0.map(\.cell) }
  }
  return rows
}

@MainActor
@Suite
struct `A field's focus` {
  @Test(arguments: SampleKind.allCases, SampleMode.all)
  func `keeps the fill and puts its edges on it at both ends of every row`(
    kind: SampleKind, mode: SampleMode
  ) async throws {
    let rest = try await cells(kind, mode, isFocused: false)
    let focused = try await cells(kind, mode, isFocused: true)

    for (row, resting) in zip(focused, rest) {
      #expect([row[0].character, row[columns - 1].character] == mode.edges)
      #expect(row[0].bold && row[columns - 1].bold)
      #expect(row.map(\.background) == resting.map(\.background))
    }
  }

  @Test(arguments: SampleKind.allCases, SampleMode.all)
  func `draws the same edges in the error color on a refused value`(
    kind: SampleKind, mode: SampleMode
  ) async throws {
    let rest = try await cells(kind, mode, isFocused: false, isInvalid: true)
    let focused = try await cells(kind, mode, isFocused: true, isInvalid: true)

    for (row, resting) in zip(focused, rest) {
      #expect([row[0].character, row[columns - 1].character] == mode.edges)
      #expect(row[0].bold && row[columns - 1].bold)
      // The edge at rest is in the error color already, wherever there is color.
      #expect(row[0].foreground == resting[0].foreground)
      #expect(row.map(\.background) == resting.map(\.background))
    }
  }
}
