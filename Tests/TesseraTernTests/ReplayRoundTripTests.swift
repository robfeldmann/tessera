import CustomDump
import Foundation
import KindCatalogueStates
import ReplayBenchDecoding
import Testing

/// What the emitter records of a catalogue page, read back by the replay bench: the reader
/// that takes the recording's lines and the decoder that turns its nodes into kind views.
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct ReplayRoundTripTests {
  /// The props of each page's recording that the decoder reports a finding for, as
  /// `kind prop`, sorted: a prop the emitter writes in a form other than the reference's.
  /// A page with none is not listed. A prop that is not here fails the test, and so does a
  /// line here that the decoder no longer reports.
  ///
  /// The findings' wording is not pinned: a decoder that reads a record's fields in the
  /// order a dictionary holds them names a different field from one run to the next.
  static let disagreements: [String: [String]] = [
    "Chrome": [
      "overlay anchor"
    ],
    "Data": [
      "avatars items",
      "table rows",
      "table sort",
      "tree nodes",
    ],
    "Input": [
      "calendar value",
      "date value",
      "editor buttons",
      "editor decor",
      "input buttons",
      "select options",
      "slider ticks",
      "slider value",
      "switch labels",
    ],
    "Layout": [
      "split min"
    ],
    "Lists": [
      "breadcrumb items",
      "menu items",
      "menubar menus",
      "nav items",
      "picker actions",
      "picker children",
      "picker hits",
      "picker items",
      "picker itemsAdd",
      "picker order",
      "picker scopes",
    ],
    "Motion": [
      "chart cells",
      "chart last",
    ],
    "Text": [
      "code marks"
    ],
    "Work": [
      "message actions",
      "prefs sections",
      "questions answers",
      "tool ask",
    ],
  ]

  /// The emitter's recording of the page called `title`, read as the bench reads a file.
  private func read(_ title: String) throws -> Recording {
    let page = try #require(Catalogue.pages.first { $0.title == title })
    let messages = try #require(String(bytes: try record(page).messages, encoding: .utf8))
    let lines =
      messages
      .split(separator: "\n", omittingEmptySubsequences: false)
      .map(String.init)
    return try Recording(name: title, lines: lines)
  }

  @Test(arguments: Catalogue.pages.map(\.title))
  func `every operation the emitter records of a page applies to a document`(
    title: String
  ) throws {
    let recording = try read(title)

    #expect(recording.rejections.isEmpty, "\(title): \(recording.rejections)")
    #expect(recording.columns == 80)
    #expect(
      recording.steps.contains { $0.shown?.document.regions.isEmpty == false },
      "\(title) shows nothing")
  }

  @Test(arguments: Catalogue.pages.map(\.title))
  func `every kind the emitter sends of a page is a kind the decoder holds`(
    title: String
  ) throws {
    let findings = Replay.findings(of: try read(title))

    #expect(findings.kindsMissing.isEmpty, "\(title)")
    #expect(findings.unknownKindsWithoutTesseraKind.isEmpty, "\(title)")
  }

  @Test(arguments: Catalogue.pages.map(\.title))
  func
    `every prop and value the emitter sends of a page is one the decoder takes or is listed`(
      title: String
    ) throws
  {
    let findings = Replay.findings(of: try read(title))

    let props = Set(
      findings.distinct.map {
        [$0.kind, $0.prop].compactMap(\.self).joined(separator: " ")
      }
    ).sorted()
    expectNoDifference(props, Self.disagreements[title] ?? [])
  }
}
