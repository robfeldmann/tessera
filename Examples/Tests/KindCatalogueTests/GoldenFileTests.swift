import CustomDump
import Foundation
import Tessera
import Testing
import _KindCatalogue

/// The files under `Examples/KindGoldens` against the catalogue and the kind pages: each is
/// a golden of a state the catalogue holds, in a cell of its kind's matrix, so a renamed or
/// removed state leaves none behind, and a drawn kind has a golden in every cell.
struct GoldenFileTests {
  /// `Examples/KindGoldens`, found from this file's own path: three components up (the
  /// file, `KindCatalogueTests`, and `Tests`), split at either separator so a Windows path
  /// works.
  private static let goldens: String = {
    var parts = #filePath.split(omittingEmptySubsequences: false) { "/\\".contains($0) }
    parts.removeLast(3)
    return (parts + ["KindGoldens"]).joined(separator: "/")
  }()

  /// Every file the catalogue's goldens are, as `<kind>/<state>/<file>`.
  private static var expected: Set<String> {
    GoldenMatrix.expectedFiles(
      of: Catalogue.states, cells: KindTable.cells(of:), widths: GoldenTests.widths)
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
      let exists = manager.fileExists(
        atPath: "\(directory)/\(subpath)", isDirectory: &isDirectory)
      return exists && isDirectory.boolValue ? nil : components.joined(separator: "/")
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

  @Test
  func `every state has a golden in each cell of its kind's matrix`() throws {
    let present = Set(try Self.files(under: Self.goldens))
    expectNoDifference(
      GoldenMatrix.missing(expected: Self.expected, present: present), [])
  }

  @Test
  func `a drawn kind is drawn in each colour tier and glyph family at each width`() {
    let state = KindState("row", "probe") { Text("x") }
    let files = GoldenMatrix.files(of: state, cells: "drawn", widths: [40, 80])
      .filter { $0.hasSuffix(".txt") && !$0.hasSuffix(".grid.txt") }
    expectNoDifference(
      files.map { String($0.dropFirst("row/probe/".count)) },
      [
        "40.txt", "80.txt", "40-ascii.txt", "80-ascii.txt", "40-derived.txt",
        "80-derived.txt",
      ])
  }

  @Test
  func `a fallback kind keeps the plain widths alone`() {
    let state = KindState("card", "probe") { Text("x") }
    let files = GoldenMatrix.files(of: state, cells: "fallback", widths: [40])
    expectNoDifference(files, ["card/probe/40.txt", "card/probe/40.grid.txt"])
  }

  @Test
  func `a stand in kind is drawn in each colour tier and glyph family`() {
    let state = KindState("card", "probe") { Text("x") }
    let files = GoldenMatrix.files(of: state, cells: "stand-in", widths: [40])
      .filter { !$0.hasSuffix(".grid.txt") }
    expectNoDifference(
      files,
      ["card/probe/40.txt", "card/probe/40-ascii.txt", "card/probe/40-derived.txt"])
  }

  @Test
  func `a kind no page names keeps the plain widths alone`() {
    let state = KindState("card", "probe") { Text("x") }
    let files = GoldenMatrix.files(of: state, cells: nil, widths: [40])
    expectNoDifference(files, ["card/probe/40.txt", "card/probe/40.grid.txt"])
  }

  @Test
  func `a drawn kind with one cell missing is reported`() {
    let state = KindState("row", "probe") { Text("x") }
    let expected = GoldenMatrix.expectedFiles(
      of: [state], cells: { _ in "drawn" }, widths: [40])
    var present = expected
    present.remove("row/probe/40-derived.grid.txt")
    present.remove("row/probe/40-ascii.txt")
    expectNoDifference(
      GoldenMatrix.missing(expected: expected, present: present),
      [
        "`KindGoldens/row/probe/40-ascii.txt` is missing from the matrix",
        "`KindGoldens/row/probe/40-derived.grid.txt` is missing from the matrix",
      ])
  }

  @Test
  func `an ascii cell is checked for characters above the tilde`() {
    let rows = ["+- card -+", "┌╌ card ╌┐", "x…"]
    expectNoDifference(
      GoldenMatrix.problems(
        textRows: rows, styles: [], in: GoldenShot(width: 40, axis: .ascii)),
      [
        "row 1 of an ascii cell holds a character above `~`: ┌╌ card ╌┐",
        "row 2 of an ascii cell holds a character above `~`: x…",
      ])
    expectNoDifference(
      GoldenMatrix.problems(
        textRows: rows, styles: [], in: GoldenShot(width: 40, axis: nil)),
      [])
  }

  @Test
  func `an ascii cell allows the characters the state's content declares and no others`()
  {
    let rows = ["a · b → c", "┌╌ card ╌┐", "x…"]
    expectNoDifference(
      GoldenMatrix.problems(
        textRows: rows, styles: [], contentCharacters: "·→",
        in: GoldenShot(width: 40, axis: .ascii)),
      [
        "row 1 of an ascii cell holds a character above `~`: ┌╌ card ╌┐",
        "row 2 of an ascii cell holds a character above `~`: x…",
      ])
  }

  @Test
  func `a cell other than the colour tier is checked for colour`() {
    let styles = ["bold", "fg=#ff0000", "bold bg=#00ff00"]
    for axis in [nil, GoldenAxis.ascii] {
      expectNoDifference(
        GoldenMatrix.problems(
          textRows: [], styles: styles, in: GoldenShot(width: 40, axis: axis)),
        [
          "a cell with no colour is styled `fg=#ff0000`",
          "a cell with no colour is styled `bold bg=#00ff00`",
        ])
    }
    expectNoDifference(
      GoldenMatrix.problems(
        textRows: [], styles: styles, in: GoldenShot(width: 40, axis: .derived)),
      [])
  }
}
