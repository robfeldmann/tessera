import CustomDump
import Foundation
import KindCatalogue
import Testing

/// The files under `Examples/KindGoldens` against the catalogue: each is a golden of a state
/// the catalogue holds, at one of the widths, so a renamed or removed state leaves none
/// behind.
struct GoldenFileTests {
  /// `Examples/KindGoldens`, found from this file's own path: three components up (the
  /// file, `KindCatalogueTests`, and `Tests`), split at either separator so a Windows path
  /// works.
  private static let goldens: String = {
    var parts = #filePath.split(omittingEmptySubsequences: false) { "/\\".contains($0) }
    parts.removeLast(3)
    return (parts + ["KindGoldens"]).joined(separator: "/")
  }()

  /// Every file a state's goldens may be, as `<kind>/<state>/<file>`.
  private static var expected: Set<String> {
    var paths: Set<String> = []
    for state in Catalogue.states {
      for width in GoldenTests.widths {
        paths.insert("\(state.kind)/\(state.name)/\(width).txt")
        paths.insert("\(state.kind)/\(state.name)/\(width).grid.txt")
      }
    }
    return paths
  }

  /// The files under `directory`, as paths relative to it with `/` between components,
  /// leaving out hidden files such as a file manager's `.DS_Store`.
  private static func files(under directory: String) throws -> [String] {
    let manager = FileManager.default
    return try manager.subpathsOfDirectory(atPath: directory).compactMap { subpath in
      let components = subpath.split { "/\\".contains($0) }
      guard components.last?.hasPrefix(".") == false else {
        return nil
      }
      var isDirectory: ObjCBool = false
      manager.fileExists(atPath: "\(directory)/\(subpath)", isDirectory: &isDirectory)
      return isDirectory.boolValue ? nil : components.joined(separator: "/")
    }
  }

  @Test
  func `every file under the goldens belongs to a state of the catalogue at a width`()
    throws
  {
    let expected = Self.expected
    let strays = try Self.files(under: Self.goldens).filter { !expected.contains($0) }
    expectNoDifference(
      strays.sorted().map { "`KindGoldens/\($0)` belongs to no state and width" }, [])
  }
}
