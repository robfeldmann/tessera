import CustomDump
import Foundation
import InlineSnapshotTesting
import SnapshotTesting
import SnapshotTestingCustomDump
import TernWire
import Tessera
import Testing
import _ReplayBench

@testable import DemoSupport
@testable import TesseraHarness

/// The recording checked in beside these tests, which needs no folder of recordings.
private func smallRecording() throws -> Recording {
  let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Recordings/small.jsonl")
  return try Recording(contentsOf: url)
}

/// The nodes of `regions` as lines of `id kind`, each child indented under its parent.
private func outline(_ regions: [Node], depth: Int = 0) -> [String] {
  regions.flatMap { node in
    ["\(String(repeating: "  ", count: depth))\(node.id) \(node.kind.rawValue)"]
      + outline(node.children, depth: depth + 1)
  }
}

extension [String] {
  /// The rows as lines, without the empty ones that end them.
  fileprivate var withoutTrailingEmptyRows: String {
    var rows = self
    while rows.last?.allSatisfy({ $0 == " " }) == true {
      rows.removeLast()
    }
    return rows.joined(separator: "\n")
  }
}

/// The screens hosts showed, kept past their closures.
@MainActor
private final class ScreenRows {
  var values: [[String]] = []
}

/// Two boxes of a kind the registry does not hold, side by side, each three rows tall.
private func boxesRecording() throws -> Recording {
  try Recording(
    name: "short",
    lines: [
      #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"x"}}"#,
      #"{"t":0.0,"verb":"f","body":{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,{"id":"main","k":"row"}],["add","g","main",null,{"id":"g","k":"gizmo","c":[{"id":"g/t","k":"text","p":{"text":"inside"}}]}],["add","h","main",null,{"id":"h","k":"gizmo","c":[{"id":"h/t","k":"text","p":{"text":"inside"}}]}]]}}"#,
    ])
}

/// A surface drawn as ``Replay`` draws it and nothing else, so a screen too short for it
/// squeezes it, where `ReplayApp` cuts it off.
@MainActor
private final class SqueezedReplay: @MainActor Application {
  let surface: Surface
  let isFinished = false

  var body: some View {
    Replay.view(of: surface, findings: Findings())
  }

  init(_ surface: Surface) {
    self.surface = surface
  }

  func apply(_: InputEvent) {}
}

@MainActor
struct SmallRecordingTests {
  @Test
  func
    `a recording keeps the width its terminal answered with and a step for each surface message`()
    throws
  {
    let recording = try smallRecording()

    #expect(recording.name == "small")
    #expect(recording.columns == 60)
    #expect(recording.steps.count == 5)
  }

  @Test
  func `a recording that lists no hello reply has the width of the stand-in terminal`()
    throws
  {
    let recording = try Recording(
      name: "no-reply",
      lines: [
        #"{"t":0.0,"verb":"q","body":{"q":"hello","v":[1],"app":"x"}}"#,
        #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"x"}}"#,
      ])

    #expect(recording.columns == 45)
  }

  @Test
  func `an operation the document cannot apply is rejected with where it was`() throws {
    let recording = try smallRecording()

    assertInlineSnapshot(of: recording.rejections, as: .customDump) {
      """
      [
        [0]: "line 6, operation 3: no node `nope`"
      ]
      """
    }
  }

  @Test
  func `the frame operations build the document step by step`() throws {
    let recording = try smallRecording()
    let outlines = recording.steps.map { step in
      outline(step.shown?.document.regions ?? [])
    }

    assertInlineSnapshot(of: outlines, as: .customDump) {
      """
      [
        [0]: [],
        [1]: [
          [0]: "main col",
          [1]: "  main/title text",
          [2]: "  main/badge badge",
          [3]: "  main/card card",
          [4]: "    main/card/body text",
          [5]: "dock col",
          [6]: "  dock/hint text"
        ],
        [2]: [
          [0]: "main col",
          [1]: "  main/title text",
          [2]: "  main/note text",
          [3]: "  main/card card",
          [4]: "    main/card/body text",
          [5]: "  main/badge badge",
          [6]: "dock col"
        ],
        [3]: [
          [0]: "main col",
          [1]: "  main/title text",
          [2]: "  main/note text",
          [3]: "  main/card card",
          [4]: "    main/card/body text",
          [5]: "  main/badge badge",
          [6]: "  main/run gizmo",
          [7]: "    main/run/out text",
          [8]: "  main/mystery hologram",
          [9]: "dock col"
        ],
        [4]: [
          [0]: "main col",
          [1]: "  main/title text",
          [2]: "  main/note text",
          [3]: "  main/card card",
          [4]: "    main/card/body text",
          [5]: "  main/badge badge",
          [6]: "  main/run gizmo",
          [7]: "    main/run/out text",
          [8]: "  main/mystery hologram"
        ]
      ]
      """
    }
  }

  @Test
  func `a held arrow key steps through the recording and its release does not`()
    async throws
  {
    var registry = ApplicationRegistry()
    ReplayApp.register([try smallRecording()], into: &registry)
    let rows = ScreenRows()

    for events in [
      [(KeyCode.home, KeyEventKind.press), (.right, .press), (.right, .press)],
      [(.home, .press), (.right, .press), (.right, .repeat), (.right, .release)],
    ] {
      try await registry.withHeadlessHost("replay/small", at: .desktop) { host in
        for (code, kind) in events {
          try await host.send(.key(Key(code: code, kind: kind)))
        }
        rows.values.append(host.screenRows)
      }
    }

    expectNoDifference(rows.values.last, rows.values.first)
  }

  @Test
  func `text operations append to and splice a node's text`() throws {
    let recording = try smallRecording()
    let texts = recording.steps.compactMap { step in
      step.shown?.document.regions.first?.children.first?.props["text"]
    }

    assertInlineSnapshot(of: texts, as: .customDump) {
      """
      [
        [0]: .string("Hello"),
        [1]: .string("Jello, world"),
        [2]: .string("Jello, world"),
        [3]: .string("Jello, world")
      ]
      """
    }
  }

  @Test
  func `a closed surface that is kept is shown without its dock`() throws {
    let recording = try smallRecording()
    let last = try #require(recording.steps.last?.shown)

    #expect(!last.isOpen)
    #expect(last.document.regions.map(\.id) == ["main"])
  }

  @Test
  func `a node of an app's own cells is no finding`() throws {
    let recording = try Recording(
      name: "cells",
      lines: [
        #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"cells"}}"#,
        #"{"t":0.0,"verb":"f","body":{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,{"id":"main","k":"col","c":[{"id":"main/cells","k":"rows","p":{"cells":["plain"]}}]}]]}}"#,
      ])

    expectNoDifference(Replay.findings(of: recording).all.map(\.description), [])
  }

  @Test
  func `the decoder reports each prop and kind the kind layer does not hold`() throws {
    let findings = Replay.findings(of: try smallRecording())

    assertInlineSnapshot(of: findings.distinct.map(\.description), as: .customDump) {
      """
      [
        [0]: "kind `badge`, prop `wobble` is not taken",
        [1]: "unknown kind `gizmo`",
        [2]: "unknown kind `hologram`"
      ]
      """
    }
  }

  @Test
  func `the decoder reports a child its kind never draws`() throws {
    let recording = try Recording(
      name: "stray",
      lines: [
        #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"x"}}"#,
        #"{"t":0.0,"verb":"f","body":{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,"#
          + #"{"id":"main","k":"col","c":[{"id":"main/badge","k":"badge","p":{"text":"new"},"#
          + #""c":[{"id":"main/badge/stray","k":"text","p":{"text":"x"}}]}]}]]}}"#,
      ])

    let findings = Replay.findings(of: recording)

    assertInlineSnapshot(of: findings.all.map(\.description), as: .customDump) {
      """
      [
        [0]: "kind `badge` does not draw its child (node `main/badge/stray`)"
      ]
      """
    }
  }

  @Test
  func
    `a split's min record is the common bound and a row justified at its start is plain`()
    throws
  {
    let recording = try Recording(
      name: "bounds",
      lines: [
        #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"x"}}"#,
        #"{"t":0.0,"verb":"f","body":{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,"#
          + #"{"id":"main","k":"split","p":{"min":{"w":"30ch"}},"c":["#
          + #"{"id":"main/row","k":"row","p":{"justify":"start"}}]}]]}}"#,
      ])

    #expect(Replay.findings(of: recording).all.isEmpty)
  }

  @Test
  func `a chart reads the prop its kind draws and reports the other`() throws {
    let recording = try Recording(
      name: "charts",
      lines: [
        #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"x"}}"#,
        #"{"t":0.0,"verb":"f","body":{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,"#
          + #"{"id":"main","k":"col","c":["#
          + #"{"id":"main/heat","k":"chart","p":{"kind":"heatmap","cells":[[1,2],[3,null]],"#
          + #""series":[{"label":"a","value":1}]}},"#
          + #"{"id":"main/bad","k":"chart","p":{"kind":"heatmap","cells":"none","#
          + #""series":[1]}}]}]]}}"#,
      ])

    assertInlineSnapshot(
      of: Replay.findings(of: recording).all.map(\.description), as: .customDump
    ) {
      """
      [
        [0]: "kind `chart`, prop `series` is not taken (node `main/heat`)",
        [1]: #"kind `chart`, prop `cells`: expected a list, got "none" (node `main/bad`)"#,
        [2]: "kind `chart`, prop `series` is not taken (node `main/bad`)"
      ]
      """
    }
  }

  @Test
  func `a rejection names the line of the file it was on, counting the empty ones`()
    throws
  {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("\(UUID().uuidString).jsonl")
    defer { try? FileManager.default.removeItem(at: url) }
    let text = [
      #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"x"}}"#,
      "",
      #"{"t":0.0,"verb":"f","body":{"sf":"s:2","s":1,"ops":[]}}"#,
    ].joined(separator: "\n")
    try text.write(to: url, atomically: true, encoding: .utf8)

    let recording = try Recording(contentsOf: url)

    #expect(recording.rejections == ["line 3: `f` is for `s:2`, which is not open"])
  }

  @Test
  func `an o that adopts reopens the surface a close kept with its document`() throws {
    let recording = try Recording(
      name: "adopt",
      lines: [
        #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"x"}}"#,
        #"{"t":0.0,"verb":"f","body":{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,"#
          + #"{"id":"main","k":"text","p":{"text":"kept"}}]]}}"#,
        #"{"t":0.0,"verb":"x","body":{"id":"s:1","keep":true}}"#,
        #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","adopt":true}}"#,
        #"{"t":0.0,"verb":"o","body":{"id":"s:2","mode":"inline","adopt":true}}"#,
      ])

    let reopened = try #require(recording.steps[3].surfaces.first)
    #expect(reopened.isOpen)
    #expect(reopened.document.regions.map(\.id) == ["main"])
    let fresh = try #require(recording.steps[4].surfaces.last)
    #expect(fresh.id == "s:2")
    #expect(fresh.document.regions.isEmpty)
  }

  @Test
  func `the last step draws as the kind views of its nodes`() async throws {
    let recording = try smallRecording()
    var registry = ApplicationRegistry()
    ReplayApp.register([recording], into: &registry)

    try await registry.withHeadlessHost(
      "replay/small", at: ReplayApp.viewport(for: recording)
    ) { host in
      assertInlineSnapshot(of: host.screenRows.withoutTrailingEmptyRows, as: .lines) {
        """
        Jello, world
        note
        ╭─ Card ───────────────────────────────────────────────────╮
        │ inside                                                   │
        ╰──────────────────────────────────────────────────────────╯
        ▐new▌
        ┌╌ gizmo ╌╌╌╌┐
        ╎ok          ╎
        └╌╌╌╌╌╌╌╌╌╌╌╌┘
        ┌╌ hologram ╌╌╌╌┐
        └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
        """
      }
    }
  }

  @Test
  func `the checks find no error in the boxes of kinds the registry does not hold`()
    async throws
  {
    let recording = try smallRecording()
    var registry = ApplicationRegistry()
    ReplayApp.register([recording], into: &registry)

    try await registry.withHeadlessHost(
      "replay/small", at: ReplayApp.viewport(for: recording)
    ) { host in
      let errors = host.violations(of: CheckRule.allCases).filter {
        $0.severity == "error"
      }
      #expect(errors.map(\.text).isEmpty)
    }
  }

  @Test
  func `a recording with a layer open is a screen tall and passes the checks`()
    async throws
  {
    let recording = try Recording(
      name: "sheet",
      lines: [
        #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"x"}}"#,
        #"{"t":0.0,"verb":"f","body":{"sf":"s:1","s":1,"ops":[["add","layer","s:1",null,{"id":"layer","k":"col"}],["add","o","layer",null,{"id":"o","k":"overlay","p":{"modal":true,"head":"Usage"},"c":[{"id":"o/t","k":"text","p":{"text":"inside"}}]}]]}}"#,
      ])
    var registry = ApplicationRegistry()
    ReplayApp.register([recording], into: &registry)
    let viewport = ReplayApp.viewport(for: recording)

    try await registry.withHeadlessHost("replay/sheet", at: viewport) { host in
      #expect(viewport == .custom(TerminalSize(columns: 45, rows: 40)))
      #expect(host.screenRows.contains { $0.contains("inside") })
      let errors = host.violations(of: CheckRule.allCases).filter {
        $0.severity == "error"
      }
      #expect(errors.map(\.text).isEmpty)
    }
  }

  @Test
  func `a box with no room inside keeps its edge whole`() async throws {
    let surface = try #require(try boxesRecording().steps.last?.shown)
    var registry = ApplicationRegistry()
    registry.register("boxes", viewports: [.mobile]) { SqueezedReplay(surface) }

    try await registry.withHeadlessHost(
      "boxes", at: .custom(TerminalSize(columns: 40, rows: 2))
    ) { host in
      #expect(
        host.screenRows == [
          "┌╌ gizmo ╌╌╌╌┐┌╌ gizmo ╌╌╌╌┐",
          "└╌╌╌╌╌╌╌╌╌╌╌╌┘└╌╌╌╌╌╌╌╌╌╌╌╌┘",
        ])
      let errors = host.violations(of: CheckRule.allCases).filter {
        $0.severity == "error"
      }
      #expect(errors.map(\.text).isEmpty)
    }
  }

  @Test
  func `a surface taller than the screen is cut off at the bottom, not squeezed`()
    async throws
  {
    var registry = ApplicationRegistry()
    ReplayApp.register([try boxesRecording()], into: &registry)

    try await registry.withHeadlessHost(
      "replay/short", at: .custom(TerminalSize(columns: 40, rows: 2))
    ) { host in
      #expect(
        host.screenRows == [
          "┌╌ gizmo ╌╌╌╌┐┌╌ gizmo ╌╌╌╌┐",
          "╎inside      ╎╎inside      ╎",
        ])
      let errors = host.violations(of: CheckRule.allCases).filter {
        $0.severity == "error"
      }
      #expect(errors.map(\.text).isEmpty)
    }
  }

  @Test
  func `the viewport is as tall as the surface it shows and as wide as the terminal`()
    async throws
  {
    let recording = try smallRecording()
    var registry = ApplicationRegistry()
    ReplayApp.register([recording], into: &registry)
    let viewport = ReplayApp.viewport(for: recording)

    try await registry.withHeadlessHost("replay/small", at: viewport) { host in
      #expect(viewport == .custom(TerminalSize(columns: 60, rows: 11)))
      #expect(host.screenRows.last?.contains { $0 != " " } == true)
    }
  }

  @Test
  func `left steps back through the messages and end returns to the last`() async throws {
    let recording = try smallRecording()
    var registry = ApplicationRegistry()
    ReplayApp.register([recording], into: &registry)

    try await registry.withHeadlessHost(
      "replay/small", at: ReplayApp.viewport(for: recording)
    ) { host in
      let last = host.screenRows
      try await host.send(.key(Key(code: .left)))
      try await host.send(.key(Key(code: .left)))
      assertInlineSnapshot(of: host.screenRows.withoutTrailingEmptyRows, as: .lines) {
        """
        Jello, world
        note
        ╭─ Card ───────────────────────────────────────────────────╮
        │ inside                                                   │
        ╰──────────────────────────────────────────────────────────╯
        ▐new▌
        """
      }
      try await host.send(.key(Key(code: .end)))
      #expect(host.screenRows == last)
    }
  }

  @Test
  func `with no folder named nothing is registered`() throws {
    var registry = ApplicationRegistry()

    ReplayApp.registerFromEnvironment([:], into: &registry)
    ReplayApp.registerFromEnvironment([Replay.environmentVariable: ""], into: &registry)

    #expect(try registry.names().isEmpty)
  }

  @Test
  func `a folder of recordings registers each as replay slash its name`() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("Recordings").path
    var registry = ApplicationRegistry()

    ReplayApp.registerFromEnvironment(
      [Replay.environmentVariable: folder], into: &registry)

    #expect(try registry.names() == ["replay/small"])
    #expect(
      try registry.entry(named: "replay/small").viewports == [
        .custom(TerminalSize(columns: 60, rows: 11))
      ])
  }
}
