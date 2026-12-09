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
  }

  @Test(arguments: Catalogue.pages.map(\.title))
  func `every prop and value the emitter sends of a page is one the decoder takes`(
    title: String
  ) throws {
    let findings = Replay.findings(of: try read(title))

    let props = Set(
      findings.distinct.map {
        [$0.kind, $0.prop].compactMap(\.self).joined(separator: " ")
      }
    ).sorted()
    expectNoDifference(props, [])
  }
}
