#if os(macOS) || os(Linux)
  import Foundation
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

      /// What the program has reported.
      var reported: String {
        (try? String(contentsOf: report, encoding: .utf8)) ?? ""
      }

      /// Runs the host on the scripted program, or on `program`, between two readings of the
      /// terminal's settings.
      init(program: String? = nil) throws {
        let folder = FileManager.default.temporaryDirectory
          .appendingPathComponent("program-host-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
          at: folder, withIntermediateDirectories: true)
        report = folder.appendingPathComponent("report")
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
            "HOME": folder.path,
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
        #expect(output.contains("status \(status)"))
        let lines = output.split(whereSeparator: \.isNewline)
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
    func `a program that fails says so once the terminal is back`() async throws {
      let stage = try Stage(program: "echo no such luck; exit 3")
      try await stage.expectRestored(status: 0)
      let left = try #require(
        stage.output.range(of: "\u{1B}[?1049l", options: .backwards))
      let after = stage.output[left.upperBound...]
      #expect(after.contains("no such luck"))
      #expect(after.contains("exited with status 3"))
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
