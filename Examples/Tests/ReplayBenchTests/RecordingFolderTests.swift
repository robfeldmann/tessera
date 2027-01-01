import Foundation
import Tessera
import Testing
import _ReplayBench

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

/// A replay's viewport is not a size in cells.
private struct WrongViewport: Error {}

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

/// Every recording of the folder `TESSERA_RECORDINGS` names, decoded and replayed: each one
/// breaks no invariant rule that fails a check, at any of its messages, draws no fallback
/// box, and draws the bench's box only for a kind Tessera leaves out.
@MainActor
@Suite(
  .enabled(
    if: recordingsFolder != nil,
    "\(Replay.environmentVariable) names no folder of recordings"))
struct RecordingFolderTests {
  /// What a recording shows at one height of the screen.
  private struct Drawn {
    var rows: [String] = []
    /// The frames the checks say are clipped.
    var clipped: [String] = []
    /// The rows a layer covers.
    var layered: Set<Int> = []
    /// Where each view of the page that holds no others shows, under the layers too.
    var page: [String] = []
  }

  nonisolated static let names: [String] = {
    guard let folder = recordingsFolder,
      let recordings = try? FileManager.default.contentsOfDirectory(atPath: folder.path)
    else { return [] }
    return recordings.filter { $0.hasSuffix(".jsonl") }.sorted()
      .map { String($0.dropLast(".jsonl".count)) }
  }()

  /// Why a pair of kind and prop may be pinned in ``notTaken``, by the pair. A pinned pair
  /// with no reason here fails its recording's test.
  static let reasons: [String: String] = {
    let noActions =
      "the kind has no `actions`: a replay has no program to answer the act one names"
    // A name the kind layer lists no icon for is an alias or one of the program's own
    // symbol names; whether `Icon` resolves them is open in docs/design/kinds/icon.md.
    let noIcon =
      "the node draws without its icon, whose name the kind layer lists none for"
    let noEntryIcon =
      "an entry of the list draws without its icon, whose name the kind layer lists none for"
    var reasons: [String: String] = [
      "badge wobble": "`badge` has no `wobble`",
      "code folds":
        "a fold draws without its `hovercard`, which a `CodeFold` has no place for",
      "icon name":
        "an `icon` of a name the kind layer lists none for draws the box in its place",
      "col at": "`col` has no `at`",
      "col hub": "`col` has no `hub`",
      "input typeahead": "`input` has no `typeahead`",
      "picker density": "`picker` has no `density`",
      "seg spans": "a terminal run has no place for a span's effect `fx`",
      "text spans":
        "a terminal run has no place for a span's effect `fx` or citation `cite`",
    ]
    for pair in [
      "button", "card", "col", "editor", "icon", "image", "item", "kbd", "list", "meter",
      "row", "text",
    ] {
      reasons["\(pair) actions"] = noActions
    }
    reasons["seg actions"] =
      "`StatusItem` has no `actions`: the reference underlines such a `seg` on hover, and ours "
      + "does not"
    for pair in ["avatar icon", "empty icon", "item icon", "picker icon", "seg icon"] {
      reasons[pair] = noIcon
    }
    for pair in ["menubar menus", "meter marks", "nav items", "picker items"] {
      reasons[pair] = noEntryIcon
    }
    return reasons
  }()

  /// The kind and prop of every finding about a prop or value that a recording raises, as
  /// `kind prop`, sorted, by the recording's name; a recording with none is not here. A
  /// recording that sends one that is not on its line fails its test, and so does a line
  /// that the recording does not send. Each pair is in ``reasons``.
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
      "col actions"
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
    ],
    "omp-19.4.1-screen-usage": [
      "button actions",
      "col hub",
      "kbd actions",
    ],
    "omp-19.4.1-segments": [
      "seg icon",
      "seg spans",
    ],
    "omp-19.4.1-tool-wait": [
      "col actions"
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

    for pair in pinned where Self.reasons[pair] == nil {
      Issue.record("recording `\(name)` pins `\(pair)`, which has no reason")
    }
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

  @Test(arguments: names)
  func `every message of a recording breaks no rule and draws no fallback box`(
    name: String
  ) async throws {
    let recording = try recording(named: name)
    var registry = ApplicationRegistry()
    let app = ReplayApp(recording)
    // `layer-has-way-out` needs every part's press asked for, which is most of a check's
    // cost, and judges only an open layer, so it is checked when there is one.
    let rules = CheckRule.allCases.filter {
      $0.severity == .error && $0 != .layerHasWayOut
    }
    let viewport = try tallestViewport(recording)
    guard case .custom(let size) = viewport else { throw WrongViewport() }
    registry.register("replay/\(name)", viewports: [viewport]) { app }

    try await registry.withHeadlessHost("replay/\(name)", at: viewport) { host in
      for message in app.steps.indices {
        // A key reaches the app only when no view takes it, so the test sets the message
        // itself and sends the size again, which always reaches the app and draws it.
        app.position = message
        try await host.send(.resize(size))
        var errors = host.violations(of: rules)
        if !host.projection.layers.isEmpty {
          errors += host.violations(of: [.layerHasWayOut])
        }
        let boxes = host.projection.nodes.filter { $0.type == "FallbackBox" }
        guard errors.isEmpty, boxes.isEmpty else {
          Issue.record(
            "\(name), message \(message): \(boxes.count) fallback boxes, \(errors.map(\.text))"
          )
          return
        }
      }
    }
  }

  /// The screen every message of a recording is drawn on: the recording's width, and the
  /// rows of its tallest message or of a screen, so that no message is squeezed into fewer
  /// rows than it draws.
  private func tallestViewport(_ recording: Recording) throws -> Viewport {
    guard case .custom(let size) = ReplayApp.viewport(for: recording) else {
      throw WrongViewport()
    }
    var rows = max(size.rows, ReplayApp.screenRows)
    let app = ReplayApp(recording)
    let graph = ViewGraph(
      root: { app.body },
      size: TerminalSize(columns: size.columns, rows: 10_000))
    for message in app.steps.indices {
      app.position = message
      graph.update()
      graph.layoutIfNeeded()
      rows = max(rows, graph.diagnostics.nodes.first?.measuredSize?.rows ?? 0)
    }
    return .custom(TerminalSize(columns: size.columns, rows: rows))
  }

  /// What a recording draws at `viewport`; the checks' errors fail the test.
  private func drawn(
    _ name: String, at viewport: Viewport, in registry: ApplicationRegistry
  )
    async throws -> Drawn
  {
    var drawn = Drawn()
    try await registry.withHeadlessHost("replay/\(name)", at: viewport) { host in
      let violations = host.violations(of: CheckRule.allCases)
      #expect(
        !violations.contains { $0.severity == "error" },
        "\(name): \(violations.map(\.text))")
      drawn.rows = host.screenRows
      for violation in violations where violation.rule == "frame-inside-clip" {
        drawn.clipped.append(violation.text)
      }
      for frame in host.projection.layers.compactMap(\.frame) {
        drawn.layered.formUnion(frame.row..<frame.row + frame.rows)
      }
      for node in host.projection.nodes where node.layer == nil && node.children.isEmpty {
        let shown = node.frame.rect.intersection(node.clip.rect)
        drawn.page.append(
          "\(node.path) \(shown.map(String.init(describing:)) ?? "hidden")")
      }
    }
    return drawn
  }

  /// `rows` with the ones in `hidden` empty, without the empty rows that end them.
  private func trimmed(_ rows: [String], hiding hidden: Set<Int> = []) -> [String] {
    var page = rows.enumerated().map { hidden.contains($0.offset) ? "" : $0.element }
    while page.last?.allSatisfy({ $0 == " " }) == true {
      page.removeLast()
    }
    return page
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
    let atViewport = try await drawn(name, at: viewport, in: registry)
    let taller = Viewport.custom(
      TerminalSize(columns: size.columns, rows: size.rows + 200))
    let atTaller = try await drawn(name, at: taller, in: registry)

    #expect(!trimmed(atViewport.rows).isEmpty, "\(name) draws nothing")
    // A layer is placed against the screen, so its rows move with the screen's height. The
    // rows no layer covers on either screen compare as they are drawn, and what a layer
    // covers by where the page's views stand under it.
    let layered = atViewport.layered.union(atTaller.layered)
    #expect(
      trimmed(atViewport.rows, hiding: layered)
        == trimmed(atTaller.rows, hiding: layered),
      "\(name): the viewport of \(size.rows) rows cuts the replay off")
    #expect(
      atViewport.page == atTaller.page,
      "\(name): the viewport of \(size.rows) rows cuts or moves views of the replay")
    #expect(
      atViewport.clipped == atTaller.clipped,
      "\(name): the viewport of \(size.rows) rows clips frames the replay does not")
  }
}
