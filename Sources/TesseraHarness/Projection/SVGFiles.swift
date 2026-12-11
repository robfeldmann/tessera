import Foundation

/// Writes the pictures of screens as files: `run --svg` and `shot --svg`.
enum SVGFiles {
  /// The file `run --svg` writes a shot to: the scenario's path without its extension,
  /// mirrored under `directory`, then the shot's name with `.svg` added. Parent and current
  /// directory components and a drive's colon are dropped, so the file always lands inside
  /// `directory`.
  static func path(forShot name: String, ofScenario path: String, in directory: String)
    -> String
  {
    var scenario = path
    if scenario.hasSuffix(ScenarioFiles.fileExtension) {
      scenario.removeLast(ScenarioFiles.fileExtension.count)
    }
    let components = scenario.split { $0 == "/" || $0 == "\\" }
      .map { $0.replacingOccurrences(of: ":", with: "_") }
      .filter { $0 != "." && $0 != ".." && !$0.isEmpty }
    return ([directory] + components + [name + ".svg"]).joined(separator: "/")
  }

  /// Writes each picture of the scenario at `path` under `directory`, creating the
  /// directories.
  static func write(
    _ pictures: [ShotPicture], forScenario path: String, into directory: String
  ) throws {
    for picture in pictures {
      try write(
        picture.svg,
        toFile: Self.path(forShot: picture.name, ofScenario: path, in: directory))
    }
  }

  /// Writes `svg` to `file`, creating its directory.
  static func write(_ svg: String, toFile file: String) throws {
    let url = URL(fileURLWithPath: file)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(svg.utf8).write(to: url)
  }
}
