#if os(macOS) || os(Linux)
  import Foundation
  import Tessera
  import Testing

  @testable import ProgramHost

  /// The host as it is started from a shell, in a terminal the test plays, with a scripted
  /// program in it.
  @MainActor
  @Suite(.serialized, .timeLimit(.minutes(1)))
  struct HostedProgramTests {
    struct TimedOut: Error {
      var output: String
      var report: String
    }

    /// The terminal the host runs in and the file the program reports to.
    @MainActor
    private final class Stage {
      let terminal: ChildProcess
      let report: URL
      private(set) var output = ""
      private let folder: TemporaryFolder

      /// What the program has reported.
      var reported: String {
        (try? String(contentsOf: report, encoding: .utf8)) ?? ""
      }

      /// Runs the host on the scripted program, or on `program`, whose home holds the report,
      /// between two readings of the terminal's settings.
      init(program: String? = nil) throws {
        folder = try TemporaryFolder()
        report = folder.url.appendingPathComponent("report")
        let recording = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
          .appendingPathComponent("Recordings/clicks.jsonl").path
        let scripted = try Products.path(of: "ScriptedProgram")
        let tessera = try Products.path(of: "tessera")
        terminal = try ChildProcess(
          command: """
            stty -g; '\(tessera)' launch program; echo "status $?"; stty -g
            """,
          environment: [
            "PATH": "/usr/bin:/bin", "TERM": "xterm-256color", "COLORTERM": "truecolor",
            "HOME": folder.url.path,
            ProgramApp.environmentVariable: program
              ?? "exec '\(scripted)' '\(recording)' '\(report.path)'",
          ],
          columns: 80, rows: 24)
      }

      func press(_ keys: String) {
        terminal.send(Array(keys.utf8))
      }

      func wait(until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(20)
        while !condition() {
          read()
          guard ContinuousClock.now < deadline else {
            throw TimedOut(output: output, report: reported)
          }
          try await Task.sleep(for: .milliseconds(10))
        }
      }

      /// Waits for the shell to end and checks that its terminal is as it was.
      func expectRestored(status: Int) async throws {
        var end: ChildProcess.End?
        try await wait {
          end = terminal.end()
          return end != nil
        }
        read()
        #expect(end == .exited(0))
        let lines = output.split(whereSeparator: \.isNewline)
        #expect(lines.dropLast().last?.hasSuffix("status \(status)") == true)
        #expect(lines.first == lines.last)
        for mode in ["1049", "1006", "2004"] {
          #expect(
            output.components(separatedBy: "\u{1B}[?\(mode)h").count
              == output.components(separatedBy: "\u{1B}[?\(mode)l").count)
        }
      }

      private func read() {
        let bytes = terminal.takeOutput()
        // swiftlint:disable:next optional_data_string_conversion
        let text = String(decoding: bytes, as: UTF8.self)
        output += text
        // The host asks its own terminal what it is, too.
        if text.contains("\u{1B}[c") { press("\u{1B}[?62;c") }
      }
    }

    @Test
    func `clicks keys and sizes reach the program and its end gives the terminal back`()
      async throws
    {
      let stage = try Stage()
      try await stage.wait { stage.output.contains("Hello, world") }
      try await stage.wait { stage.reported.contains(#""ev":"ack""#) }
      #expect(stage.reported.contains(#""r":"hello""#))
      #expect(stage.reported.contains("device attributes"))

      stage.press("\u{1B}[<0;2;2M\u{1B}[<0;2;2m")
      try await stage.wait { stage.reported.contains(#""act":"send""#) }

      stage.terminal.resize(columns: 70, rows: 20)
      try await stage.wait { stage.reported.contains(#""cols":70"#) }
      try await stage.wait { stage.reported.contains("size 70x19\n") }

      stage.press("\u{3}")
      try await stage.wait { stage.reported.contains("key 3\n") }
      stage.press("q")
      try await stage.expectRestored(status: 0)
    }

    @Test
    func `the stop button hangs the program up`() async throws {
      let stage = try Stage()
      try await stage.wait { stage.output.contains("Hello, world") }
      stage.press("\u{1B}[<0;78;24M\u{1B}[<0;78;24m")
      try await stage.expectRestored(status: 0)
    }

    @Test
    func `a program that ignores the hang-up is killed by the button's second press`()
      async throws
    {
      let stage = try Stage(program: "trap '' HUP; echo stubborn; exec sleep 60")
      try await stage.wait { stage.output.contains("stubborn\u{1B}") }
      stage.press("\u{1B}[<0;78;24M\u{1B}[<0;78;24m")
      try await stage.wait { stage.output.contains("Kill") }
      stage.press("\u{1B}[<0;78;24M\u{1B}[<0;78;24m")
      try await stage.expectRestored(status: 0)
    }

    @Test
    func `a program that fails on the hang-up has ended as asked`() async throws {
      let stage = try Stage(
        program: "trap 'exit 9' HUP; echo ready; while :; do sleep 0.1; done")
      try await stage.wait { stage.output.contains("ready\u{1B}") }
      stage.press("\u{1B}[<0;78;24M\u{1B}[<0;78;24m")
      try await stage.expectRestored(status: 0)
      #expect(!stage.output.contains("exited with status"))
    }

    @Test
    func `a large paste reaches the program whole and before the key behind it`()
      async throws
    {
      let stage = try Stage(
        program: #"stty raw -echo; echo ready; exec cat > "$HOME/report""#)
      try await stage.wait { stage.output.contains("ready\u{1B}") }
      let text = String(repeating: "paste ", count: 10_000)
      stage.press("\u{1B}[200~\(text)\u{1B}[201~\u{3}")
      try await stage.wait { stage.reported.hasSuffix("\u{3}") }
      #expect(stage.reported == text + "\u{3}")
      stage.press("\u{1B}[<0;78;24M\u{1B}[<0;78;24m")
      try await stage.expectRestored(status: 0)
    }

    @Test
    func `a program is told of a message it leaves unfinished`() async throws {
      let stage = try Stage(
        program: #"""
          stty raw -echo; printf '\033_tsp;o;c=1;m=1;{\033\\'; exec cat > "$HOME/report"
          """#)
      try await stage.wait { stage.reported.contains(#""ev":"error""#) }
      stage.press("\u{1B}[<0;78;24M\u{1B}[<0;78;24m")
      try await stage.expectRestored(status: 0)
    }

    @Test
    func `a program that fails says so once the terminal is back`() async throws {
      let stage = try Stage(program: "echo no such luck; exit 3")
      try await stage.expectRestored(status: 3)
      let left = try #require(
        stage.output.range(of: "\u{1B}[?1049l", options: .backwards))
      let after = stage.output[left.upperBound...]
      #expect(after.contains("no such luck"))
      #expect(after.contains("exited with status 3"))
    }

    @Test
    func `a program ended by a signal gives 128 and the signal`() async throws {
      let stage = try Stage(program: "kill -TERM $$")
      try await stage.expectRestored(status: 143)
    }

    @Test
    func `a program that cannot be started gives 126`() async throws {
      let result = await #expect(
        processExitsWith: .exitCode(126), observing: [\.standardErrorContent]
      ) { @MainActor in
        // No descriptor is left for the program's terminal.
        while dup(STDERR_FILENO) >= 0 {}
        ProgramApp(command: "true").apply(.resize(TerminalSize(columns: 80, rows: 24)))
        exit(0)
      }
      let words = try #require(result).standardErrorContent
      #expect(String(bytes: words, encoding: .utf8)?.contains("true: openpty") == true)
    }
  }

  /// The programs built with the tests, which stand beside the tests' own binary or the
  /// bundle that holds it.
  private enum Products {
    static func path(of name: String) throws -> String {
      #if os(Linux)
        let binary = try FileManager.default.destinationOfSymbolicLink(
          atPath: "/proc/self/exe")
      #else
        var info = Dl_info()
        try #require(dladdr(#dsohandle, &info) != 0)
        let binary = String(cString: info.dli_fname)
      #endif
      var directory = URL(fileURLWithPath: binary).deletingLastPathComponent()
      while directory.pathComponents.count > 1 {
        let path = directory.appendingPathComponent(name).path
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
          !isDirectory.boolValue, FileManager.default.isExecutableFile(atPath: path)
        {
          return path
        }
        directory.deleteLastPathComponent()
      }
      return try #require(nil, "No program \(name) beside \(binary) or above it")
    }
  }
#endif
