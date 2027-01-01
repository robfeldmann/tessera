import CustomDump
import Foundation
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// A directory of its own, removed when the test ends.
private struct Scratch {
  let directory = FileManager.default.temporaryDirectory
    .appendingPathComponent("demos-tests-\(UUID().uuidString)")

  var review: URL { directory.appendingPathComponent("demo-review.json") }

  init() throws {
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true)
  }

  func write(_ text: String, to name: String = "demo-review.json") throws {
    try text.write(
      to: directory.appendingPathComponent(name), atomically: true, encoding: .utf8)
  }

  func read(_ name: String = "demo-review.json") throws -> String {
    try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
  }

  /// The entries of the review file, each field as a string.
  func demos() throws -> [String: [String: String]] {
    let json = try JSONSerialization.jsonObject(with: Data(read().utf8)) as? [String: Any]
    return try #require(json?["demos"] as? [String: [String: String]])
  }

  func remove() { try? FileManager.default.removeItem(at: directory) }
}

private func demo(_ name: String, hash: String = "1") -> DemoListing {
  DemoListing(name: name, summary: "What \(name) shows", views: ["List"], hash: hash)
}

private let stamp = Date(timeIntervalSince1970: 1_767_225_600)

@MainActor
struct DemoReviewTests {
  @Test
  func `a demo is new, then seen, approved, and changed when its source is`() throws {
    let scratch = try Scratch()
    defer { scratch.remove() }
    let review = DemoReview(url: scratch.review) { stamp }

    #expect(review.status(of: demo("queue")) == .new)
    review.markSeen(demo("queue"))
    #expect(review.status(of: demo("queue")) == .seen)
    review.setApproved(demo("queue"), true)
    #expect(review.status(of: demo("queue")) == .approved)
    // Opening it again keeps the approval of the same source.
    review.markSeen(demo("queue"))
    #expect(review.status(of: demo("queue")) == .approved)

    let edited = demo("queue", hash: "2")
    #expect(review.status(of: edited) == .changed)
    review.markSeen(edited)
    #expect(review.status(of: edited) == .seen)

    review.setApproved(edited, true)
    review.setApproved(edited, false)
    #expect(review.status(of: edited) == .seen)
  }

  @Test
  func `a mark is saved at once and read by the next run`() throws {
    let scratch = try Scratch()
    defer { scratch.remove() }

    DemoReview(url: scratch.review) { stamp }.setApproved(demo("queue"), true)

    expectNoDifference(
      try scratch.demos(),
      ["queue": ["status": "approved", "date": "2026-01-01T00:00:00Z", "hash": "1"]])
    #expect(DemoReview(url: scratch.review).status(of: demo("queue")) == .approved)
  }

  @Test
  func `two copies keep each other's marks`() throws {
    let scratch = try Scratch()
    defer { scratch.remove() }
    let first = DemoReview(url: scratch.review)
    let second = DemoReview(url: scratch.review)
    let stale = DemoReview(url: scratch.review)

    first.setApproved(demo("queue"), true)
    second.markSeen(demo("counter"))
    first.markSeen(demo("worlds"))

    expectNoDifference(
      try scratch.demos().mapValues { $0["status"] },
      ["queue": "approved", "counter": "seen", "worlds": "seen"])

    // A copy that has not read the approval since still says Approve on its button.
    #expect(stale.status(of: demo("queue")) == .new)
    stale.setApproved(demo("queue"), true)
    #expect(try scratch.demos()["queue"]?["status"] == "approved")
  }

  @Test(arguments: [
    "{", #"{"version": 2, "demos": {}}"#,
    #"{"version": 1, "demos": {"a": {"status": "liked"}}}"#,
  ])
  func `a file it cannot read is said so, and kept before the first save`(
    contents: String
  ) throws {
    let scratch = try Scratch()
    defer { scratch.remove() }
    try scratch.write(contents)

    let review = DemoReview(url: scratch.review)
    #expect(review.notice == "Unreadable: .../demo-review.json")
    #expect(try scratch.read() == contents)

    review.markSeen(demo("queue"))
    #expect(review.notice == "Set aside: demo-review.json.unreadable")
    #expect(try scratch.read("demo-review.json.unreadable") == contents)
    #expect(try scratch.demos().keys.sorted() == ["queue"])
  }

  @Test
  func `what it does not know stays in the file`() throws {
    let scratch = try Scratch()
    defer { scratch.remove() }
    try scratch.write(
      #"""
      {"version": 1, "note": "keep", "demos": {
        "gone": {"status": "seen", "date": "d", "hash": "h"},
        "queue": {"status": "seen", "date": "d", "hash": "1", "rank": "3"}}}
      """#)

    DemoReview(url: scratch.review).setApproved(demo("queue"), true)

    #expect(try scratch.read().contains(#""note" : "keep""#))
    #expect(try scratch.demos()["gone"] == ["status": "seen", "date": "d", "hash": "h"])
    #expect(try scratch.demos()["queue"]?["rank"] == "3")
  }
}

/// A launcher that records what it was asked and answers when the test says.
@MainActor
private final class StandIn {
  var asked: [String] = []
  private var done: (@MainActor (Result<String?, DemoLaunchFailure>) -> Void)?

  var launch: DemoLauncher {
    { name, previous, done in
      self.asked.append("\(name) after \(previous ?? "none")")
      self.done = done
    }
  }

  func answer(_ result: Result<String?, DemoLaunchFailure>) {
    done?(result)
    done = nil
  }
}

@MainActor
private final class Clock {
  var now = stamp
}

@MainActor
struct DemoShelfTests {
  private func run(
    _ scratch: Scratch, _ standIn: StandIn, _ clock: Clock,
    _ body: @escaping @MainActor (HeadlessScreen) async throws -> Void
  ) async throws {
    let review = DemoReview(url: scratch.review) { stamp }
    let shelf = DemoShelf(
      demos: [demo("counter"), demo("queue")], review: review, launcher: standIn.launch
    ) { clock.now }
    var registry = ApplicationRegistry()
    registry.register("shelf", viewports: [.desktop]) { shelf }
    try await registry.withHeadlessHost("shelf", at: .desktop) { host in
      try await body(
        HeadlessScreen(
          text: { host.screenRows.joined(separator: "\n") },
          press: { try await host.send(.key(Key(code: $0, kind: $1))) }))
    }
  }

  @Test
  func `a held or twice pressed Enter opens one demo`() async throws {
    let scratch = try Scratch()
    defer { scratch.remove() }
    let standIn = StandIn()
    let clock = Clock()

    try await run(scratch, standIn, clock) { screen in
      try await screen.press(.enter, .press)
      // While the launcher runs, another demo is not asked for.
      clock.now += 5
      try await screen.press(.down, .press)
      try await screen.press(.enter, .press)
      standIn.answer(.success("7"))
      // A held key repeats faster than the pause, however long it is held.
      for _ in 0..<40 {
        clock.now += 0.05
        try await screen.press(.enter, .repeat)
      }
    }

    expectNoDifference(standIn.asked, ["counter after none"])
  }

  @Test
  func `the next opening hands back only what the last one returned`() async throws {
    let scratch = try Scratch()
    defer { scratch.remove() }
    let standIn = StandIn()
    let clock = Clock()

    try await run(scratch, standIn, clock) { screen in
      try await screen.press(.character("n"), .press)
      standIn.answer(.success("7"))
      clock.now += 5
      try await screen.press(.character("n"), .press)
      standIn.answer(.failure(DemoLaunchFailure(reason: "No room.")))
      clock.now += 5
      try await screen.press(.character("n"), .press)
    }

    expectNoDifference(
      standIn.asked, ["counter after none", "queue after 7", "queue after 7"])
  }

  @Test
  func `a demo that did not open shows why and is not marked`() async throws {
    let scratch = try Scratch()
    defer { scratch.remove() }
    let standIn = StandIn()

    try await run(scratch, standIn, Clock()) { screen in
      try await screen.press(.enter, .press)
      #expect(screen.text().contains("Opening counter…"))
      standIn.answer(.failure(DemoLaunchFailure(reason: "No room.")))
      try await screen.press(.down, .press)
      #expect(screen.text().contains("No room."))
      #expect(screen.text().contains("2 to look at"))
    }

    #expect(!FileManager.default.fileExists(atPath: scratch.review.path))
  }

  @Test
  func `without a launcher it names the command to type`() {
    var reason: String?
    DemoLaunch.launcher(environment: [:])("queue", nil) { result in
      if case .failure(let failure) = result { reason = failure.reason }
    }

    #expect(reason == "To open it: mise run dev:launch queue")
  }

  @Test
  func `every demo names sources that exist, and every demo file is some demo's`() throws
  {
    let root = DemoListing.sourceRoot
    var claimed = DemoShelf.sources
    for demo in Demos.handMade {
      claimed += demo.sources
    }
    for path in claimed {
      #expect(
        FileManager.default.fileExists(atPath: root.appendingPathComponent(path).path))
    }
    let shared: Set = [
      "Demo.swift", "DemoSetting.swift", "Demos.swift", "KindNames.swift",
      "KindStateApp.swift",
      "QuitKey.swift", "ReplayApp.swift", "Looks",
    ]
    let files = try FileManager.default.contentsOfDirectory(
      atPath: root.appendingPathComponent("DemoSupport").path)
    expectNoDifference(
      files.filter { !shared.contains($0) && !claimed.contains("DemoSupport/" + $0) }, [])
    for demo in Demos.handMade {
      #expect(demo.summary.count <= 37, "\(demo.name): \(demo.summary)")
    }
  }
}

/// What a test reads from a headless host and sends to it.
@MainActor
private struct HeadlessScreen {
  let text: () -> String
  let press: (KeyCode, KeyEventKind) async throws -> Void
}

#if !os(Windows)
  /// `scripts/demo-launch.sh` against a `rex` that only writes down what it is asked.
  @MainActor
  struct DemoLaunchScriptTests {
    private static var repository: URL {
      DemoListing.sourceRoot.deletingLastPathComponent().deletingLastPathComponent()
    }

    private static let inRex = ["REX_BLOCK": "b-1", "TESSERA_BINARY": "/built/tessera"]

    private func script(
      _ arguments: [String], in scratch: Scratch, environment: [String: String]
    ) throws -> (status: Int32, output: String, errors: String) {
      let rex = scratch.directory.appendingPathComponent("rex")
      try scratch.write(
        """
        #!/usr/bin/env bash
        printf '[%s]' "$@" >> "\(scratch.directory.path)/asked"
        echo >> "\(scratch.directory.path)/asked"
        [[ $1 == split ]] && echo '{"block_ids": ["b-2"]}'
        exit 0
        """, to: "rex")
      try FileManager.default.setAttributes(
        [.posixPermissions: 0o755], ofItemAtPath: rex.path)

      let process = Process()
      process.executableURL = Self.repository.appendingPathComponent(
        "scripts/demo-launch.sh")
      process.arguments = arguments
      var variables = ProcessInfo.processInfo.environment
      variables["REX_BLOCK"] = nil
      variables["PATH"] =
        scratch.directory.path + ":" + (variables["PATH"] ?? "/usr/bin:/bin")
      variables.merge(environment) { $1 }
      process.environment = variables
      let output = Pipe()
      let errors = Pipe()
      process.standardOutput = output
      process.standardError = errors
      try process.run()
      process.waitUntilExit()
      return (
        process.terminationStatus,
        String(bytes: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
          ?? "",
        String(bytes: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
          ?? ""
      )
    }

    @Test
    func `it splits to the right of its own block and prints the new one`() throws {
      let scratch = try Scratch()
      defer { scratch.remove() }

      let result = try script(["queue"], in: scratch, environment: Self.inRex)

      #expect(result.status == 0)
      #expect(result.output == "b-2\n")
      let root = Self.repository.path
      expectNoDifference(
        try scratch.read("asked"),
        "[split][-b][b-1][--split=right][--json][--cwd][\(root)][--label][queue]"
          + "[--][/built/tessera][launch][queue]\n")
    }

    @Test
    func `it closes the block it is handed, and no other, before the split`() throws {
      let scratch = try Scratch()
      defer { scratch.remove() }

      _ = try script(["queue", "b-7"], in: scratch, environment: Self.inRex)

      let asked = try scratch.read("asked").split(separator: "\n")
      #expect(asked.first == "[block][close][b-7]")
      #expect(asked.count == 2)
    }

    @Test
    func `outside Rex it asks nothing and names the command`() throws {
      let scratch = try Scratch()
      defer { scratch.remove() }

      let result = try script(["queue", "b-7"], in: scratch, environment: [:])

      #expect(result.status != 0)
      #expect(result.errors == "Not in Rex. Run: mise run dev:launch queue\n")
      #expect(!FileManager.default.fileExists(atPath: scratch.directory.path + "/asked"))
    }

    @Test
    func `the launcher answers with what the script printed or its reason`() async throws
    {
      let scratch = try Scratch()
      defer { scratch.remove() }
      let file = scratch.directory.appendingPathComponent("launch")
      try scratch.write(
        """
        #!/usr/bin/env bash
        if [[ $1 == queue ]]; then echo "h-$2"; else echo "No room." >&2; exit 1; fi
        """, to: "launch")
      try FileManager.default.setAttributes(
        [.posixPermissions: 0o755], ofItemAtPath: file.path)
      let launcher = DemoLaunch.run(file.path)

      func answer(_ name: String) async -> Result<String?, DemoLaunchFailure> {
        await withCheckedContinuation { continuation in
          launcher(name, "9") { continuation.resume(returning: $0) }
        }
      }

      let opened = await answer("queue")
      #expect(opened == .success("h-9"))
      let refused = await answer("counter")
      #expect(refused == .failure(DemoLaunchFailure(reason: "No room.")))
    }
  }
#endif
