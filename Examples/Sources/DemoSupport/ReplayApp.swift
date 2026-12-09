import Foundation
import ReplayBench
import Tessera
import TesseraHarness

/// A recording as an app: the surface the recording shows, its nodes decoded into kind
/// views, stepped through the recording's messages.
///
/// The app starts at the last message that left a surface to show. `Right` and `Left` move
/// one message on and back, `Home` and `End` go to the first and the last, and `q` quits.
@MainActor
final class ReplayApp: @MainActor Application {
  /// The recording the app replays.
  let recording: Recording
  private let steps: [Int]
  private var position: Int
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    if let surface = recording.steps[steps[position]].shown {
      Replay.view(of: surface, findings: Findings())
    } else {
      Text("\(recording.name): nothing to show")
    }
  }

  /// The app replaying `recording`.
  init(_ recording: Recording) {
    self.recording = recording
    let shown = recording.steps.indices.filter { recording.steps[$0].shown != nil }
    steps = shown.isEmpty ? [0] : shown
    position = steps.count - 1
  }

  /// Registers every recording as `replay/<recording>`, at the width of the terminal it was
  /// recorded against.
  static func register(
    _ recordings: [Recording], into registry: inout ApplicationRegistry
  ) {
    for recording in recordings where !recording.steps.isEmpty {
      registry.register(
        "replay/\(recording.name)", viewports: [viewport(for: recording)]
      ) {
        ReplayApp(recording)
      }
    }
  }

  /// Registers the recordings in the folder `TESSERA_RECORDINGS` names, and nothing when it
  /// is unset. A folder or recording that cannot be read is said on standard error, and
  /// nothing is registered.
  static func registerFromEnvironment(
    _ environment: [String: String], into registry: inout ApplicationRegistry
  ) {
    guard let folder = Replay.folder(in: environment) else {
      return
    }
    do {
      register(try Replay.recordings(in: folder), into: &registry)
    } catch {
      FileHandle.standardError.write(
        Data("\(Replay.environmentVariable): \(folder.path): \(error)\n".utf8))
    }
  }

  /// The viewport a recording is checked at: its terminal's width, and room for what the
  /// recorded sessions draw.
  static func viewport(for recording: Recording) -> Viewport {
    .custom(TerminalSize(columns: recording.columns, rows: 150))
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.kind == .press else {
      return
    }
    if isQuitKey(key) {
      quitRequested = true
    }
    guard key.modifiers.isEmpty else {
      return
    }
    switch key.code {
    case .right: position = min(position + 1, steps.count - 1)
    case .left: position = max(position - 1, 0)
    case .home: position = 0
    case .end: position = steps.count - 1
    default: break
    }
  }
}
