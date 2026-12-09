import Foundation
import Tessera

/// Recordings of programs talking to a terminal, replayed as the kind views of Tessera.
///
/// A folder of `.jsonl` recordings, named by ``environmentVariable``, is read into
/// ``Recording``s; each step of a recording decodes into the view its surface draws.
public enum Replay {
  /// The environment variable that names the folder of recordings to replay.
  public static let environmentVariable = "TESSERA_RECORDINGS"

  /// The folder ``environmentVariable`` names in `environment`; `nil` when it is unset or
  /// empty.
  public static func folder(in environment: [String: String]) -> URL? {
    guard let path = environment[environmentVariable], !path.isEmpty else {
      return nil
    }
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let expanded = path == "~" || path.hasPrefix("~/") ? home + path.dropFirst() : path
    return URL(fileURLWithPath: expanded, isDirectory: true)
  }

  /// The recordings directly in `folder`, by name; the folders under it are left alone.
  public static func recordings(in folder: URL) throws -> [Recording] {
    let files = try FileManager.default.contentsOfDirectory(
      at: folder, includingPropertiesForKeys: nil)
    return try files.filter { $0.pathExtension == "jsonl" }
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
      .map { try Recording(contentsOf: $0) }
  }

  /// The view `surface` draws: its regions, one under the other, each decoded into the kind
  /// views of their nodes. What the decoder cannot place goes into `findings`.
  @MainActor
  public static func view(of surface: Surface, findings: Findings) -> AnyView {
    let decoder = WireDecoder(findings: findings)
    return AnyView(
      VStack(alignment: .leading, spacing: 0) {
        decoder.content(of: surface.document.regions)
      })
  }

  /// What the decoder could not place anywhere in `recording`: every surface at every step.
  @MainActor
  public static func findings(of recording: Recording) -> Findings {
    let findings = Findings()
    for step in recording.steps {
      for surface in step.surfaces {
        _ = view(of: surface, findings: findings)
      }
    }
    return findings
  }
}
