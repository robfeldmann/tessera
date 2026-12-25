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

/// The wire names of the kinds Tessera leaves out, which a recording may still send.
private let omittedKinds: Set<String> = {
  let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  let list = root.appendingPathComponent("scripts/omitted-kinds.txt")
  let text = (try? String(contentsOf: list, encoding: .utf8)) ?? ""
  return Set(
    text.split(whereSeparator: \.isNewline).map(String.init).filter { !$0.hasPrefix("#") }
  )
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

  /// The kind and prop of every finding about a prop or value that a recording raises, as
  /// `kind prop`, sorted, by the recording's name; a recording with none is not here. A
  /// recording that sends one that is not on its line fails its test, and so does a line
  /// that the recording does not send.
  static let notTaken: [String: [String]] = [
    "omp-19.0.1-first-run": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.0.1-first-run-chunked": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.0.1-resume": [
      "card actions",
      "icon actions",
      "icon name",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "seg actions",
      "text actions",
      "text spans",
    ],
    "omp-19.0.1-tools-turn": [
      "card actions",
      "col actions",
      "icon actions",
      "icon name",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "seg actions",
      "text actions",
    ],
    "omp-19.1.0-first-run": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.1.0-first-run-chunked": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.1.1-first-run": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.1.1-first-run-chunked": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.2.1-first-run": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.2.1-first-run-chunked": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.3.0-first-run": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.3.0-first-run-chunked": [
      "button actions",
      "col actions",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.4.1-bash-running": [
      "col at",
      "col hub",
      "kbd actions",
    ],
    "omp-19.4.1-composer-edits": [
      "button actions",
      "col actions",
      "col hub",
      "icon name",
      "item icon",
      "kbd actions",
      "meter actions",
      "row actions",
      "text actions",
    ],
    "omp-19.4.1-first-run": [
      "button actions",
      "col actions",
      "col hub",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.4.1-first-run-chunked": [
      "button actions",
      "col actions",
      "col hub",
      "kbd actions",
      "meter actions",
      "meter marks",
      "row actions",
      "text actions",
    ],
    "omp-19.4.1-gallery": [
      "col actions",
      "text spans",
    ],
    "omp-19.4.1-screen-hotkeys": [
      "button actions",
      "col hub",
      "kbd actions",
    ],
    "omp-19.4.1-screen-plan-review": [
      "button actions",
      "col hub",
      "kbd actions",
      "list actions",
    ],
    "omp-19.4.1-screen-session-tree": [
      "col hub",
      "kbd actions",
      "picker icon",
    ],
    "omp-19.4.1-screen-sessions": [
      "col hub",
      "kbd actions",
      "picker density",
    ],
    "omp-19.4.1-screen-settings": [
      "col hub",
      "kbd actions",
      "seg actions",
      "seg icon",
      "seg spans",
    ],
    "omp-19.4.1-screen-usage": [
      "button actions",
      "col hub",
      "kbd actions",
    ],
    "small": [
      "badge wobble"
    ],
    "tern-sdk-0.2.0-elements-chrome": [
      "button actions",
      "seg actions",
    ],
    "tern-sdk-0.2.0-elements-data": [
      "avatar icon",
      "icon name",
      "image actions",
    ],
    "tern-sdk-0.2.0-elements-input": [
      "button actions",
      "editor actions",
      "input keys",
      "input typeahead",
    ],
    "tern-sdk-0.2.0-elements-layout": [
      "button actions",
      "empty icon",
    ],
    "tern-sdk-0.2.0-elements-lists": [
      "item actions",
      "item icon",
      "menubar menus",
      "nav items",
      "picker icon",
      "picker items",
    ],
    "tern-sdk-0.2.0-elements-text": [
      "code folds",
      "text actions",
      "text spans",
    ],
    "tern-sdk-0.2.0-example-ask": [
      "button actions"
    ],
    "tern-sdk-0.2.0-example-dashboard": [
      "button actions"
    ],
    "tern-sdk-swift-9f5c838-example-tty-chunked": [
      "button actions"
    ],
    "tern-sdk-swift-f7ed924-example-ask": [
      "button actions"
    ],
    "tern-sdk-swift-f7ed924-example-dashboard": [
      "button actions"
    ],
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
  func `every kind a recording sends is one the registry holds or Tessera leaves out`(
    name: String
  ) throws {
    let findings = Replay.findings(of: try recording(named: name))

    for kind in findings.kindsMissing where !omittedKinds.contains(kind) {
      Issue.record(
        "recording `\(name)` sends the kind `\(kind)`, which the registry lacks")
    }
  }

  /// The first finding of each pair of kind and prop about a prop or value, by the pair as
  /// `kind prop`, sorted; a finding about a node's child names the kind alone.
  private func propFindings(in findings: Findings) -> [(pair: String, finding: Finding)] {
    var first: [String: Finding] = [:]
    for finding in findings.all where finding.problem != .unknownKind {
      let pair = [finding.kind, finding.prop].compactMap(\.self).joined(separator: " ")
      if first[pair] == nil {
        first[pair] = finding
      }
    }
    return first.sorted { $0.key < $1.key }.map { (pair: $0.key, finding: $0.value) }
  }

  @Test(arguments: names)
  func `every prop and value a kind does not take in a recording is the pinned ones`(
    name: String
  ) throws {
    let pinned = Self.notTaken[name] ?? []
    let reported = propFindings(in: Replay.findings(of: try recording(named: name)))

    for (pair, finding) in reported where !pinned.contains(pair) {
      let sends = "recording `\(name)` sends `\(pair)`, which its pinned list lacks"
      Issue.record("\(sends): \(finding)")
    }
    let sent = Set(reported.map(\.pair))
    for pair in pinned where !sent.contains(pair) {
      Issue.record(
        "recording `\(name)` pins `\(pair)`, which it no longer sends")
    }
  }

  /// What a recording draws at `viewport`, without the empty rows that end it, the frames
  /// the checks say are clipped, and whether it has a layer open; the checks' errors fail
  /// the test.
  private func drawn(
    _ name: String, at viewport: Viewport, in registry: ApplicationRegistry
  )
    async throws -> (rows: [String], clipped: [String], isLayered: Bool)
  {
    var result: (rows: [String], clipped: [String], isLayered: Bool) = ([], [], false)
    try await registry.withHeadlessHost("replay/\(name)", at: viewport) { host in
      let violations = host.violations(of: CheckRule.allCases)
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
      result = (rows, clipped, !host.projection.layers.isEmpty)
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
    // A layer is placed against the screen, so where the screen is taller than the page its
    // rows move with the screen's height, and the two screens do not compare.
    guard !atViewport.isLayered || size.rows > ReplayApp.screenRows else {
      return
    }
    #expect(
      atViewport.rows == atTaller.rows,
      "\(name): the viewport of \(size.rows) rows cuts the replay off")
    #expect(
      atViewport.clipped == atTaller.clipped,
      "\(name): the viewport of \(size.rows) rows clips frames the replay does not")
  }
}
