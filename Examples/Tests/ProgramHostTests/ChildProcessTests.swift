#if os(macOS) || os(Linux)
  import Foundation
  import Testing

  @testable import ProgramHost

  @MainActor
  @Suite(.serialized, .timeLimit(.minutes(1)))
  struct ChildProcessTests {
    struct TimedOut: Error {}

    private enum ChildState {
      case running, zombie, reaped
    }

    private func child(_ command: String, in folder: TemporaryFolder? = nil) throws
      -> ChildProcess
    {
      try ChildProcess(
        command: command,
        environment: ["PATH": "/usr/bin:/bin", "HOME": folder?.url.path ?? "/"],
        columns: 80, rows: 24)
    }

    private func wait(until condition: () -> Bool) async throws {
      let deadline = ContinuousClock.now + .seconds(20)
      while !condition() {
        guard ContinuousClock.now < deadline else {
          throw TimedOut()
        }
        try await Task.sleep(for: .milliseconds(5))
      }
    }

    private func end(of child: ChildProcess) async throws -> ChildProcess.End? {
      var end: ChildProcess.End?
      try await wait {
        _ = child.takeOutput()
        end = child.end()
        return end != nil
      }
      return end
    }

    /// What became of `process`, a child of this process, without taking its status.
    private func state(of process: pid_t) -> ChildState {
      var info = siginfo_t()
      guard waitid(P_PID, id_t(process), &info, WEXITED | WNOHANG | WNOWAIT) == 0 else {
        return .reaped
      }
      return info.si_signo == SIGCHLD ? .zombie : .running
    }

    @Test
    func `a running command that is let go ends and leaves no zombie`() async throws {
      var child: ChildProcess? = try child("echo ready; exec sleep 60")
      let process = try #require(child?.process)
      try await wait { child?.takeOutput().isEmpty == false }
      #expect(state(of: process) == .running)
      child = nil
      try await wait { state(of: process) == .reaped }
    }

    @Test
    func `an ended command that is let go unasked leaves no zombie`() async throws {
      var child: ChildProcess? = try child("exit 3")
      let process = try #require(child?.process)
      try await wait { state(of: process) == .zombie }
      child = nil
      try await wait { state(of: process) == .reaped }
    }

    @Test
    func `input the terminal has no room for follows in order without another call`()
      async throws
    {
      let folder = try TemporaryFolder()
      let received = folder.url.appendingPathComponent("received")
      let input = (0..<40_000).flatMap { Array("\($0) ".utf8) }
      let child = try child(
        "stty raw -echo; echo ready; head -c \(input.count) > \"$HOME/received\"",
        in: folder)
      var output: [UInt8] = []
      try await wait {
        output += child.takeOutput()
        return output.contains(UInt8(ascii: "y"))
      }

      child.send(Array(input.prefix(100_000)))
      child.send(Array(input.dropFirst(100_000)))
      try await wait {
        let size = try? FileManager.default.attributesOfItem(atPath: received.path)[.size]
        return size as? Int == input.count
      }
      #expect(try Array(Data(contentsOf: received)) == input)
      #expect(try await end(of: child) == .exited(0))
    }

    @Test
    func `a command gets no signal held back or ignored from the host`() async throws {
      var held = sigset_t()
      var before = sigset_t()
      sigemptyset(&held)
      sigaddset(&held, SIGTERM)
      pthread_sigmask(SIG_BLOCK, &held, &before)
      let handler = signal(SIGPIPE, SIG_IGN)
      let children = Result {
        try [SIGTERM, SIGPIPE].map {
          (signal: $0, child: try child("kill -\($0) $$; exit 0"))
        }
      }
      _ = signal(SIGPIPE, handler)
      pthread_sigmask(SIG_SETMASK, &before, nil)

      for (signal, child) in try children.get() {
        #expect(try await end(of: child) == .signalled(signal))
      }
    }

    @Test
    func `a command waits once 4 MB of its output are not taken`() async throws {
      let waiting = try child("exec yes")
      // Its output has as many turns to be read as that of the command beside it.
      let other = try child("head -c 12000000 /dev/zero")
      #expect(try await end(of: other) == .exited(0))
      let count = waiting.takeOutput().count
      #expect((4_194_304..<5_000_000).contains(count))
      try await wait { !waiting.takeOutput().isEmpty }
      waiting.signal(SIGKILL)
      #expect(try await end(of: waiting) == .signalled(SIGKILL))
    }

    @Test
    func `a command whose status went to someone else has ended`() async throws {
      let child = try child("exit 3")
      var status: Int32 = 0
      try await wait { waitpid(child.process, &status, WNOHANG) == child.process }
      #expect(try await end(of: child) == .unknown)
    }
  }
#endif
