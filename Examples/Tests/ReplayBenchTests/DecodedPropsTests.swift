import InlineSnapshotTesting
import SnapshotTesting
import SnapshotTestingCustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import ReplayBench
@testable import TesseraHarness

/// The props a decoded kind view describes, one line for each node under a `col`, with
/// the props in name order, each written as the harness projects it.
@MainActor
private func describedProps(_ children: [String]) async throws -> (
  props: [String], findings: [String], screen: [String]
) {
  let root = #"{"id":"main","k":"col","c":["# + children.joined(separator: ",") + "]}"
  let recording = try Recording(
    name: "props",
    lines: [
      #"{"t":0.0,"verb":"o","body":{"id":"s:1","mode":"inline","title":"props"}}"#,
      #"{"t":0.0,"verb":"f","body":{"sf":"s:1","s":1,"ops":[["add","main","s:1",null,"#
        + root + "]]}}",
    ])
  var registry = ApplicationRegistry()
  ReplayApp.register([recording], into: &registry)
  var lines: [String] = []
  var screen: [String] = []
  try await registry.withHeadlessHost(
    "replay/props", at: .custom(TerminalSize(columns: 80, rows: 60))
  ) { host in
    screen = host.screenRows
    // A `col` is the root the children sit in, and a stack under another kind is its body.
    let stacks: Set = ["col", "row"]
    var bodies: Set<String> = []
    lines = host.projection.nodes.compactMap { node in
      let isInBody = node.parent.map(bodies.contains) ?? false
      if isInBody || (node.props != nil && node.role.map(stacks.contains) != true) {
        bodies.insert(node.path)
      }
      let isBody = isInBody && node.role.map(stacks.contains) == true
      guard let props = node.props, node.role != "col", !isBody else {
        return nil
      }
      let fields = props.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }
      return "\(node.role ?? node.type) {\(fields.joined(separator: ", "))}"
    }
  }
  return (lines, Replay.findings(of: recording).all.map(\.description), screen)
}

@MainActor
struct DecodedPropsTests {
  @Test
  func `the layout kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/row","k":"row","p":{"gap":"sm","align":"center","justify":"between","wrap":true}}"#,
      #"{"id":"main/empty","k":"empty","p":{"variant":"drop","icon":"bell","title":"Nothing","text":"Drop files","frame":true,"over":true}}"#,
      #"{"id":"main/rule","k":"rule","p":{"variant":"note","label":"Today","icon":"bell","time":"09:41"}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: "row {alignment: name(center), justify: name(between), spacing: name(sm), wrap: true}",
        [1]: #"empty {framed: true, icon: name(bell), over: true, text: spans("Drop files"), title: spans("Nothing"), variant: name(drop)}"#,
        [2]: #"rule {icon: name(bell), label: spans("Today"), time: "09:41", variant: name(note)}"#,
        [3]: "icon {name: name(bell)}"
      ]
      """
    }
  }

  @Test
  func `a diff the wire gives no mode is in one column`() async throws {
    let result = try await describedProps([
      #"{"id":"main/diff","k":"diff","p":{"text":"@@ -1 +1 @@\n-a\n+b\n"}}"#,
      #"{"id":"main/auto","k":"diff","p":{"text":"@@ -1 +1 @@","mode":"auto"}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    let diffs = result.props.filter { $0.hasPrefix("diff ") }
    #expect(diffs.count == 2)
    #expect(diffs.first?.contains("mode: name(unified)") == true)
    #expect(diffs.last?.contains("mode: name(auto)") == true)
  }

  @Test
  func `the text kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/text","k":"text","p":{"text":"Hello","wrap":"char","truncate":"end","lines":3,"measure":"prose","cite":"pill","sources":true}}"#,
      #"{"id":"main/code","k":"code","p":{"text":"let x = 1","lang":"swift","path":"a.swift","numbers":true,"start":10,"wrap":true,"overview":true}}"#,
      #"{"id":"main/doc","k":"doc","p":{"text":"Write greet","edit":true,"comment":true,"comments":[{"id":"c1","quote":"greet","at":3,"note":"Rename it."},{"id":"c2","quote":"greet","note":"Say why."}],"jump":{"heading":0,"n":2}}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"text {cite: name(pill), lineLimit: 3, measure: name(prose), sources: true, text: spans("Hello"), truncationMode: name(tail), wrap: name(character)}"#,
        [1]: #"code {language: "swift", numbers: true, overview: true, path: "a.swift", start: 10, text: "let x = 1", wrap: true}"#,
        [2]: #"doc {comment: true, comments: [{at: 3, id: "c1", note: "Rename it.", quote: "greet"}, {id: "c2", note: "Say why.", quote: "greet"}], edit: true, jump: {heading: 0, n: 2}, text: "Write greet"}"#
      ]
      """
    }
  }

  @Test
  func `the input kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/input","k":"input","p":{"text":"abc","cursor":2,"placeholder":"Type","prompt":">","readonly":true,"variant":"well","anchor":1,"ghost":"abc","mode":"shell","lang":"swift","sendable":true,"keys":["Enter"],"icon":"bell","mono":true,"clear":true,"prefix":"$","suffix":"kg","unit":"kg","stepper":true}}"#,
      #"{"id":"main/secret","k":"input","p":{"text":"abc","ghost":"abcd","secret":true}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"input {anchor: 1, clear: true, cursor: 2, ghost: "abc", icon: name(bell), keyboardShortcut: ["Enter"], language: "swift", mode: "shell", mono: true, placeholder: spans("Type"), prefix: "$", prompt: spans(">"), readonly: true, sendable: true, stepper: true, suffix: "kg", text: "abc", unit: "kg", variant: name(well)}"#,
        [1]: #"input {ghost: "••••", secret: true, text: "•••"}"#
      ]
      """
    }
  }

  @Test
  func `a run's href is its hyperlink, and one no terminal can open is a finding`()
    async throws
  {
    let spans = try Spans(
      wire: .array([
        .object(["t": .string("docs"), "href": .string("file:///tmp/a.swift")])
      ]))

    #expect(spans.runs.map(\.style.hyperlink?.uri) == ["file:///tmp/a.swift"])
    let result = try await describedProps([
      #"{"id":"main/text","k":"text","p":{"spans":[{"t":"a","href":"https://a\u0007b"}]}}"#
    ])
    #expect(
      result.findings == [
        "kind `text`, prop `spans` has a span link no terminal can open, which is not "
          + "taken (node `main/text`)"
      ])
  }

  @Test
  func `what cannot be drawn inside a list costs only itself, and is a finding`()
    async throws
  {
    let result = try await describedProps([
      #"{"id":"main/picker","k":"picker","p":{"items":[{"id":"c","label":"Claude","icon":"claude"}]}}"#,
      #"{"id":"main/bar","k":"menubar","p":{"menus":[{"id":"s","label":"Services","items":[{"id":"e","label":"Every service","icon":"degraded"}]}]}}"#,
      #"{"id":"main/code","k":"code","p":{"text":"a\nb\nc","folds":[{"from":2,"to":3,"hovercard":{"k":"text"}}]}}"#,
      #"{"id":"main/meter","k":"meter","p":{"value":0.5,"marks":[{"at":0.8,"title":"compaction","icon":"context.speculation"}]}}"#,
    ])

    assertInlineSnapshot(of: result.findings, as: .customDump) {
      #"""
      [
        [0]: "kind `picker`, prop `items` has an icon inside it that cannot be drawn (field `icon`: `claude` is no icon the kind layer lists), which is not taken (node `main/picker`)",
        [1]: "kind `menubar`, prop `menus` has an icon inside it that cannot be drawn (field `icon`: `degraded` is no icon the kind layer lists), which is not taken (node `main/bar`)",
        [2]: "kind `code`, prop `folds` has a fold\'s `hovercard`, which is not taken (node `main/code`)",
        [3]: "kind `meter`, prop `marks` has an icon inside it that cannot be drawn (field `icon`: `context.speculation` is no icon the kind layer lists), which is not taken (node `main/meter`)"
      ]
      """#
    }
    assertInlineSnapshot(of: result.props, as: .customDump) {
      #"""
      [
        [0]: #"picker {items: [{id: "c", label: spans("Claude")}]}"#,
        [1]: #"menubar {menus: [{id: "s", items: [{row: {act: name(e), label: "Every service"}}], label: "Services"}]}"#,
        [2]: #"code {folds: [{from: 2, to: 3}], text: "a\nb\nc"}"#,
        [3]: #"gauge {marks: [{at: 0.8, title: "compaction"}], value: 0.5}"#,
        [4]: "pickerSheet {}"
      ]
      """#
    }
  }

  @Test
  func `an input takes its shortcut as one key or as a chord`() async throws {
    let result = try await describedProps([
      #"{"id":"main/one","k":"input","p":{"keys":"esc"}}"#,
      #"{"id":"main/chord","k":"input","p":{"keys":["cmd","f"]}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    #expect(
      result.props == [
        #"input {keyboardShortcut: ["esc"]}"#,
        #"input {keyboardShortcut: ["cmd", "f"]}"#,
      ])
  }

  @Test
  func `the data kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/badge","k":"badge","p":{"text":"beta"}}"#,
      #"{"id":"main/avatar","k":"avatar","p":{"variant":"square","text":"Ada","seed":"ada","icon":"bell","size":"lg","status":"success"}}"#,
      #"{"id":"main/kbd","k":"kbd","p":{"keys":["ctrl","c"]}}"#,
      #"{"id":"main/kv","k":"kv","p":{"items":[{"k":"build","v":"failing","icon":"x-circle","tone":"error"}]}}"#,
      #"{"id":"main/tree","k":"tree","p":{"nodes":[{"id":"n","label":"failing","icon":"x-circle","tone":"error"}]}}"#,
      #"{"id":"main/inline","k":"kv","p":{"items":[{"k":"ahead","v":"2"}],"layout":"inline"}}"#,
      #"{"id":"main/stats","k":"stats","p":{"items":[{"label":"Errors","value":"0.42%","sub":"past 15 min","tone":"warning","title":"Of requests"}]}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"badge {text: "beta"}"#,
        [1]: #"avatar {controlSize: name(lg), icon: name(bell), seed: "ada", status: name(success), text: "Ada", variant: name(square)}"#,
        [2]: #"kbd {keys: ["ctrl", "c"]}"#,
        [3]: #"kv {items: [{icon: name(xmarkCircle), key: spans("build"), tone: name(error), value: spans("failing")}]}"#,
        [4]: #"tree {nodes: [{icon: name(xmarkCircle), id: "n", label: spans("failing"), tone: name(error)}]}"#,
        [5]: #"kv {items: [{key: spans("ahead"), value: spans("2")}], layout: name(inline)}"#,
        [6]: #"stats {items: [{label: spans("Errors"), sub: spans("past 15 min"), tone: name(warning), value: spans("0.42%")}]}"#
      ]
      """
    }
  }

  @Test
  func `the lists kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/list","k":"list","p":{"selected":"a","filter":"x","empty":"none","max":3,"virtual":true},"c":[{"id":"main/list/a","k":"item","p":{"label":"Alpha","detail":"first","value":"a","icon":"bell","hint":["enter"],"disabled":true}}]}"#
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"list {empty: spans("none"), filter: "x", max: {fraction: 3.0}, selection: "a", virtual: true}"#,
        [1]: #"item {detail: spans("first"), disabled: true, hint: ["enter"], icon: name(bell), label: spans("Alpha"), value: spans("a")}"#
      ]
      """
    }
  }

  @Test
  func `a recorded breadcrumb's open fold draws its menu`() async throws {
    let crumbs = ["Zoo", "East", "Aviary", "Owls", "Barn"]
      .map { #"{"id":"\#($0)","label":"\#($0)"}"# }
      .joined(separator: ",")
    let result = try await describedProps([
      #"{"id":"main/trail","k":"breadcrumb","p":{"items":["# + crumbs
        + #"],"max":3,"open":true}}"#
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    // The fold keeps these off the trail, so only its menu draws them.
    for folded in ["East", "Aviary"] {
      #expect(result.screen.contains { $0.contains(folded) }, "\(result.screen)")
    }
  }

  @Test
  func `the work kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/stacktrace","k":"stacktrace","p":{"error":{"type":"TypeError","message":"boom"},"selected":0,"lang":"swift","variant":"mono"}}"#,
      #"{"id":"main/checklist","k":"checklist","p":{"phases":[{"id":"build","title":"Build","items":[]}],"mode":"hud","note":"1/3"}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"stacktrace {error: {message: "boom", type: "TypeError"}, language: "swift", selected: 0, variant: name(mono)}"#,
        [1]: #"button {keyboardShortcut: ["c"], title: "Copy"}"#,
        [2]: "buttonKeys {}",
        [3]: #"checklist {mode: name(hud), note: spans("1/3"), phases: [{id: "build", items: [], title: spans("Build")}]}"#
      ]
      """
    }
  }

  @Test
  func `the motion kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/spinner","k":"spinner","p":{"style":"orbit","label":"Working"}}"#,
      #"{"id":"main/progress","k":"progress","p":{"value":0.5,"label":"Half"}}"#,
      #"{"id":"main/shimmer","k":"shimmer","p":{"text":"Thinking","mode":"kitt"}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"spinner {label: spans("Working"), style: name(orbit)}"#,
        [1]: #"progressView {label: spans("Half"), value: 0.5}"#,
        [2]: #"shimmer {mode: name(kitt), text: spans("Thinking")}"#
      ]
      """
    }
  }

  @Test
  func `every look reaches its view, and a nested node with none takes the default`()
    async throws
  {
    let result = try await describedProps([
      #"{"id":"main/gutter","k":"split","p":{"variant":"gutter"}}"#,
      #"{"id":"main/hairline","k":"split","p":{"variant":"hairline"}}"#,
      #"{"id":"main/tiles","k":"split","p":{"variant":"tiles"}}"#,
      #"{"id":"main/panes","k":"split","p":{"variant":"gutter"},"c":[{"id":"main/panes/inner","k":"split","p":{"dir":"col"}}]}"#,
      #"{"id":"main/bar","k":"scroll","p":{"variant":"bar"}}"#,
      #"{"id":"main/fade","k":"scroll","p":{"variant":"fade"}}"#,
      #"{"id":"main/outer","k":"scroll","p":{"variant":"fade"},"c":[{"id":"main/outer/inner","k":"scroll","p":{"noun":"lines"}}]}"#,
      #"{"id":"main/line","k":"meter","p":{"style":"bar","value":0.5}}"#,
      #"{"id":"main/blocks","k":"meter","p":{"style":"blocks","value":0.5}}"#,
      #"{"id":"main/ring","k":"meter","p":{"style":"ring","value":0.5}}"#,
      #"{"id":"main/pulse","k":"skeleton","p":{"variant":"pulse"}}"#,
      #"{"id":"main/shimmer","k":"skeleton","p":{"variant":"shimmer"}}"#,
      #"{"id":"main/wire","k":"skeleton","p":{"variant":"wire"}}"#,
    ])
    #expect(result.findings.isEmpty, "\(result.findings)")
    // A `fade` scroll box also describes its pill, which says nothing about a look.
    let looks = result.props.filter { !$0.hasPrefix("button") }
    assertInlineSnapshot(of: looks, as: .customDump) {
      """
      [
        [0]: "split {variant: name(gutter)}",
        [1]: "split {variant: name(hairline)}",
        [2]: "split {variant: name(tiles)}",
        [3]: "split {variant: name(gutter)}",
        [4]: "split {axis: name(vertical)}",
        [5]: "scroll {variant: name(bar)}",
        [6]: "scroll {variant: name(fade)}",
        [7]: "scroll {variant: name(fade)}",
        [8]: #"scroll {noun: {regular: "lines"}}"#,
        [9]: "gauge {style: name(bar), value: 0.5}",
        [10]: "gauge {style: name(blocks), value: 0.5}",
        [11]: "gauge {style: name(ring), value: 0.5}",
        [12]: "skeleton {variant: name(pulse)}",
        [13]: "skeleton {variant: name(shimmer)}",
        [14]: "skeleton {variant: name(wire)}"
      ]
      """
    }
  }

  @Test
  func `the chrome kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/toast","k":"toast","p":{"text":"Saved","sub":"just now","ttl":5}}"#,
      #"{"id":"main/seg","k":"seg","p":{"text":"main","icon":"bell","side":"right","priority":2}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"toast {sub: "just now", text: "Saved", ttl: 5}"#,
        [1]: #"seg {icon: name(bell), priority: 2.0, side: name(right), text: spans("main")}"#
      ]
      """
    }
  }
}
