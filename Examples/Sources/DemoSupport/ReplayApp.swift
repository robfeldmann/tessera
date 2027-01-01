import Foundation
import Tessera
import TesseraHarness
import _ReplayBench

/// A recording as an app: the surface the recording shows, its nodes decoded into kind
/// views, stepped through the recording's messages.
///
/// The app starts at the last message that left a surface to show. `Right` and `Left` move
/// one message on and back, `Home` and `End` go to the first and the last, and `q` quits.
/// Each of these keys reaches the app only when no view takes it, so a message with a
/// focused input, a picker, or an open layer may not be stepped from the keyboard.
///
/// A message that draws more rows than the screen has is cut off at the bottom.
@MainActor
final class ReplayApp: @MainActor Application {
  /// A recording with the viewport it is checked at.
  private typealias Replayed = (recording: Recording, viewport: Viewport)

  /// The recordings of each folder read so far, with their viewports: a folder's
  /// recordings do not change while the process runs, and measuring them is the slow part
  /// of building a registry that every test and command builds.
  private static var replayed: [URL: [Replayed]] = [:]

  /// The height of the screen a recording with an open layer is checked at. A recording
  /// carries its terminal's width and no height.
  static let screenRows = 40

  /// The recording the app replays.
  let recording: Recording
  /// The messages to step through, as indices into the recording's steps: each one that
  /// left a surface to show.
  let steps: [Int]

  /// The message shown, as an index into ``steps``.
  var position: Int

  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    if let surface = recording.steps[steps[position]].shown {
      OwnHeight {
        Replay.view(of: surface, findings: Findings())
      }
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
    register(
      recordings.map { ($0, viewport(for: $0)) }, into: &registry)
  }

  private static func register(
    _ replayed: [Replayed], into registry: inout ApplicationRegistry
  ) {
    for (recording, viewport) in replayed where !recording.steps.isEmpty {
      registry.register("replay/\(recording.name)", viewports: [viewport]) {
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
    if let replayed = replayed[folder] {
      register(replayed, into: &registry)
      return
    }
    do {
      let replayed = try Replay.recordings(in: folder).map { ($0, viewport(for: $0)) }
      self.replayed[folder] = replayed
      register(replayed, into: &registry)
    } catch {
      FileHandle.standardError.write(
        Data("\(Replay.environmentVariable): \(folder.path): \(error)\n".utf8))
    }
  }

  /// The viewport a recording is checked at: its terminal's width, and the height its
  /// shown surface measures to at that width, so no row of what it draws is cut off. A
  /// layer is drawn over the screen and adds no height to the page under it, so a surface
  /// with one open is checked at a screen's height or more.
  ///
  /// A surface taller than a screen is not squeezed into one: a column offered less than it
  /// needs gives its last children no rows, and the checks cannot see a view that was given
  /// none. It is offered 10,000 rows, more than any recording draws, to measure it.
  static func viewport(for recording: Recording) -> Viewport {
    let app = ReplayApp(recording)
    let graph = ViewGraph(
      root: { app.body },
      size: TerminalSize(columns: recording.columns, rows: 10_000)
    )
    graph.update()
    graph.layoutIfNeeded()
    let nodes = graph.diagnostics.nodes
    let rows = nodes.first?.measuredSize?.rows ?? 1
    // The first node is the page's root; a layer's root is the other node with no parent.
    let hasLayer = nodes.dropFirst().contains { $0.parentIdentity == nil }
    return .custom(
      TerminalSize(columns: recording.columns, rows: max(rows, hasLayer ? screenRows : 1))
    )
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.kind != .release else {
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

/// Its one child at the child's own height, proposed no height, so a surface taller than
/// the screen is cut off at the bottom and not squeezed into it. It reports no more rows
/// than it is offered.
private struct OwnHeight: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let size = subviews[0].sizeThatFits(ProposedSize(width: proposal.width, height: nil))
    return TerminalSize(
      columns: size.columns, rows: min(size.rows, proposal.height ?? size.rows))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: nil))
  }
}
