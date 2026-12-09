import CustomDump
import Foundation
import ReplayBench
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The folder of recordings the environment names, `nil` when it names none.
private let recordingsFolder = Replay.folder(in: ProcessInfo.processInfo.environment)

/// Every recording in the folder the environment names, read once.
@MainActor
private let recordings: [Recording] = {
  guard let folder = recordingsFolder else {
    return []
  }
  do {
    return try Replay.recordings(in: folder)
  } catch {
    Issue.record("\(Replay.environmentVariable) names \(folder.path): \(error)")
    return []
  }
}()

/// Every recording of the folder `TESSERA_RECORDINGS` names, decoded and replayed.
@MainActor
@Suite(
  .enabled(
    if: recordingsFolder != nil,
    "\(Replay.environmentVariable) names no folder of recordings"))
struct RecordingFolderTests {
  nonisolated static let names: [String] = {
    guard let folder = recordingsFolder,
      let recordings = try? FileManager.default.contentsOfDirectory(atPath: folder.path)
    else { return [] }
    return recordings.filter { $0.hasSuffix(".jsonl") }.sorted()
      .map { String($0.dropLast(".jsonl".count)) }
  }()

  /// The kind and prop of every finding about a prop or value that swift-tsp's recordings
  /// raise, as `kind prop`, sorted. A recording that sends one that is not here fails its
  /// test, and so does a line here that no recording sends.
  static let notTaken: [String] = [
    "agent hovercard",
    "avatar icon",
    "button actions",
    "card actions",
    "code folds",
    "col actions",
    "col at",
    "col hub",
    "editor actions",
    "effort actions",
    "el actions",
    "el hovercard",
    "empty icon",
    "icon actions",
    "icon name",
    "image actions",
    "input keys",
    "input typeahead",
    "item actions",
    "item icon",
    "kbd actions",
    "list actions",
    "menubar menus",
    "meter actions",
    "meter marks",
    "nav items",
    "picker density",
    "picker icon",
    "picker items",
    "prefs pages",
    "row actions",
    "seg actions",
    "seg icon",
    "seg spans",
    "text actions",
    "text spans",
    "tool at",
    "tool preview",
  ]

  private func recording(named name: String) throws -> Recording {
    try #require(recordings.first { $0.name == name })
  }

  @Test
  func `the folder holds recordings and each one is read`() {
    #expect(!recordings.isEmpty)
    #expect(recordings.map(\.name) == Self.names)
  }

  @Test(arguments: names)
  func `every operation of a recording applies`(name: String) throws {
    let recording = try recording(named: name)

    #expect(recording.rejections.isEmpty, "\(name): \(recording.rejections)")
  }

  @Test(arguments: names)
  func `every kind a recording sends is a kind the registry holds or the list names`(
    name: String
  ) throws {
    let findings = Replay.findings(of: try recording(named: name))

    for kind in findings.kindsMissing {
      Issue.record(
        "recording `\(name)` sends the kind `\(kind)`, which the registry lacks")
    }
    for kind in findings.unknownKindsWithoutTesseraKind {
      Issue.record(
        "recording `\(name)` sends the kind `\(kind)`, which Tessera has no kind for",
        severity: .warning)
    }
  }

  /// The kind and prop of each finding about a prop or value, as `kind prop`, once each and
  /// sorted; a finding about a node's child names the kind alone.
  private func propsReported(in findings: Findings) -> [String] {
    var props: Set<String> = []
    for finding in findings.distinct where finding.problem != .unknownKind {
      props.insert(
        [finding.kind, finding.prop].compactMap(\.self).joined(separator: " "))
    }
    return props.sorted()
  }

  @Test(arguments: names)
  func `every prop and value a kind does not take in a recording is reported by name`(
    name: String
  ) throws {
    let reported = propsReported(in: Replay.findings(of: try recording(named: name)))

    for prop in reported where !Self.notTaken.contains(prop) {
      Issue.record(
        "recording `\(name)`: `\(prop)` is a prop or value the kind does not take")
    }
  }

  @Test
  func
    `the props and values the folder's recordings send that no kind takes are the listed ones`()
  {
    var reported: Set<String> = []
    for recording in recordings {
      reported.formUnion(propsReported(in: Replay.findings(of: recording)))
    }

    expectNoDifference(reported.sorted(), Self.notTaken)
  }

  /// What a recording draws at `viewport`, without the empty rows that end it, and the
  /// frames the checks say are clipped; the checks' errors fail the test.
  private func drawn(
    _ name: String, at viewport: Viewport, in registry: ApplicationRegistry
  )
    async throws -> (rows: [String], clipped: [String])
  {
    var result: (rows: [String], clipped: [String]) = ([], [])
    try await registry.withHeadlessHost("replay/\(name)", at: viewport) { host in
      let violations = Checker.run(CheckRule.allCases, on: host.projection)
      #expect(
        !violations.contains { $0.severity == "error" },
        "\(name): \(violations.map(\.text))")
      var rows = host.screenRows
      while rows.last?.allSatisfy({ $0 == " " }) == true {
        rows.removeLast()
      }
      var clipped: [String] = []
      for violation in violations where violation.rule == "frame-inside-clip" {
        clipped.append(violation.text)
      }
      result = (rows, clipped)
    }
    return result
  }

  @Test(arguments: names)
  func `a recording is registered and passes the checks at its viewport`(name: String)
    async throws
  {
    let recording = try recording(named: name)
    var registry = ApplicationRegistry()
    ReplayApp.register([recording], into: &registry)

    #expect(try registry.names() == ["replay/\(name)"])
    let viewport = ReplayApp.viewport(for: recording)
    guard case .custom(let size) = viewport else {
      Issue.record("\(name): the viewport is not a size")
      return
    }
    let taller = Viewport.custom(
      TerminalSize(columns: size.columns, rows: size.rows + 200))
    let atViewport = try await drawn(name, at: viewport, in: registry)
    let atTaller = try await drawn(name, at: taller, in: registry)

    #expect(!atViewport.rows.isEmpty, "\(name) draws nothing")
    #expect(
      atViewport.rows == atTaller.rows,
      "\(name): the viewport of \(size.rows) rows cuts the replay off")
    #expect(
      atViewport.clipped == atTaller.clipped,
      "\(name): the viewport of \(size.rows) rows clips frames the replay does not")
  }
}
