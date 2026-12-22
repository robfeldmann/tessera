import InlineSnapshotTesting
import ReplayBench
import SnapshotTesting
import SnapshotTestingCustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The props a decoded kind view describes, one line for each node under a `col`, with
/// the props in name order, each written as the harness projects it.
@MainActor
private func describedProps(_ children: [String]) async throws -> (
  props: [String], findings: [String]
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
  try await registry.withHeadlessHost(
    "replay/props", at: .custom(TerminalSize(columns: 80, rows: 60))
  ) { host in
    // A `col` is the root the children sit in or the body of the kind above it.
    lines = host.projection.nodes.compactMap { node in
      guard let props = node.props, node.role != "col" else {
        return nil
      }
      let fields = props.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }
      return "\(node.role ?? node.type) {\(fields.joined(separator: ", "))}"
    }
  }
  return (lines, Replay.findings(of: recording).all.map(\.description))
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
        [0]: #"text {cite: name(pill), lineLimit: 3, measure: name(prose), sources: true, text: spans("Hello"), truncationMode: name(end), wrap: name(char)}"#,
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
  func `the data kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/badge","k":"badge","p":{"text":"beta"}}"#,
      #"{"id":"main/avatar","k":"avatar","p":{"variant":"square","text":"Ada","seed":"ada","icon":"bell","size":"lg","status":"success"}}"#,
      #"{"id":"main/kbd","k":"kbd","p":{"keys":["ctrl","c"]}}"#,
      #"{"id":"main/kv","k":"kv","p":{"items":[{"k":"build","v":"failing","icon":"x-circle","tone":"error"}]}}"#,
      #"{"id":"main/tree","k":"tree","p":{"nodes":[{"id":"n","label":"failing","icon":"x-circle","tone":"error"}]}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"badge {text: "beta"}"#,
        [1]: "row {alignment: name(top), spacing: cells(0)}",
        [2]: #"avatar {icon: name(bell), seed: "ada", size: name(lg), status: name(success), text: "Ada", variant: name(square)}"#,
        [3]: #"kbd {keys: ["ctrl", "c"]}"#,
        [4]: #"kv {items: [{icon: name(xCircle), key: spans("build"), tone: name(error), value: spans("failing")}]}"#,
        [5]: #"tree {nodes: [{icon: name(xCircle), id: "n", label: spans("failing"), tone: name(error)}]}"#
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
  func `the work kinds' props reach their fields`() async throws {
    let result = try await describedProps([
      #"{"id":"main/agent","k":"agent","p":{"name":"scout","agent":"explore","task":"Find it","status":"running","model":"opus","depth":2,"collapsible":true,"collapsed":true}}"#,
      #"{"id":"main/shell","k":"shell","p":{"presentation":{"rows":[{"id":"r0","active":true}],"output":"ok"},"inspector":true,"replayEpoch":2,"liveOrigin":true,"stream":true,"cwd":"/tmp","lang":"zsh","preview":{"lines":4},"steps":true,"focus":["4294967295:1:2"]}}"#,
    ])

    #expect(result.findings.isEmpty, "\(result.findings)")
    assertInlineSnapshot(of: result.props, as: .customDump) {
      """
      [
        [0]: #"agent {agent: "explore", collapsed: true, collapsible: true, depth: 2, model: "opus", name: "scout", status: name(running), task: spans("Find it")}"#,
        [1]: #"shell {cwd: "/tmp", focus: ["4294967295:1:2"], inspector: true, lang: "zsh", liveOrigin: true, presentation: {output: "ok", rows: [{active: true, id: "r0"}]}, preview: {lines: cells(4)}, replayEpoch: 2, steps: true, stream: true}"#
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
        [1]: "toastLayer {}",
        [2]: #"seg {icon: name(bell), priority: 2.0, side: name(right), text: spans("main")}"#,
        [3]: "row {alignment: name(top), spacing: cells(0)}"
      ]
      """
    }
  }
}
