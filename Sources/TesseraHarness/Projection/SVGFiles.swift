import Foundation

/// Writes the pictures of screens as files: `run --svg` and `shot --svg`.
enum SVGFiles {
  /// The file `run --svg` writes a shot to: the scenario's path without its extension,
  /// mirrored under `directory`, then the shot's name with `.svg` added.
  ///
  /// The file always lands inside `directory`, and two paths that name different files get
  /// different files. A `.` component and an empty one are dropped, since they name the
  /// same file as the path without them. In a component, `%`, `:`, and `\` are written as
  /// `%25`, `%3A`, and `%5C`; a `..` component is written `%2E%2E`; and an absolute path
  /// starts with a `%2F` component. No other component can contain a `%`, so no two paths
  /// give the same file.
  static func path(forShot name: String, ofScenario path: String, in directory: String)
    -> String
  {
    var scenario = path
    if scenario.hasSuffix(ScenarioFiles.fileExtension) {
      scenario.removeLast(ScenarioFiles.fileExtension.count)
    }
    var components = scenario.split(separator: "/").filter { $0 != "." }
      .map { $0 == ".." ? "%2E%2E" : escaped(String($0)) }
    if scenario.hasPrefix("/") {
      components.insert("%2F", at: 0)
    }
    return ([directory] + components + [name + ".svg"]).joined(separator: "/")
  }

  private static func escaped(_ component: String) -> String {
    component.replacingOccurrences(of: "%", with: "%25")
      .replacingOccurrences(of: ":", with: "%3A")
      .replacingOccurrences(of: "\\", with: "%5C")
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
