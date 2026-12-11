import Foundation

/// Which wireframe fences of the design pages a scenario or a test pins.
///
/// A fence is pinned when a scenario holds `expect wireframe PAGE FENCE`, or a Swift source
/// calls `Wireframe.fence("PAGE", "FENCE")`, with PAGE the page's path from the repository
/// root and FENCE its `id` or its position. A fence nothing pins is held: it says how the
/// kind will draw, and nothing yet checks that it does. A page whose `status` is
/// `implemented` holds no fence, because it says the kind draws as its wireframes show.
package struct Conformance: Encodable, Equatable, Sendable {
  /// A wireframe fence and what pins it.
  package struct Fence: Encodable, Equatable, Sendable {
    package var columns: Int
    package var id: String?
    package var index: Int
    package var line: Int
    package var pinnedBy: [String]
    package var rows: Int

    /// Whether anything pins the fence.
    package var isPinned: Bool { !pinnedBy.isEmpty }
  }

  /// One design page that has wireframe fences.
  package struct PageReport: Encodable, Equatable, Sendable {
    package var held: [String]
    package var path: String
    package var pinned: [String]
    package var status: String?
    package var fences: [Fence]

    /// Whether the page breaks the rule: `implemented` with a held fence.
    package var violates: Bool {
      status == "implemented" && !held.isEmpty
    }
  }

  /// A pin that names a page in scope and no fence of it.
  package struct Dangling: Encodable, Equatable, Sendable {
    package var file: String
    package var fence: String
    package var line: Int
    package var page: String
  }

  private struct Pin {
    var file: String
    var line: Int
    var page: String
    var fence: String
  }

  package var command = "conform"
  package var dangling: [Dangling]
  package var exitCode: Int32
  package var pages: [PageReport]

  /// The text form: one line per page, then a line for each fence the page holds.
  package var text: String {
    var lines: [String] = []
    for page in pages {
      let status = page.status ?? "no status"
      lines.append(
        "\(page.violates ? "FAIL" : "ok  ") \(page.path) (\(status)): "
          + "\(page.pinned.count) pinned, \(page.held.count) held")
      if page.violates {
        for id in page.held {
          lines.append("  held `\(id)` on an `implemented` page: pin it with a scenario")
        }
      }
    }
    for pin in dangling {
      lines.append(
        "FAIL \(pin.file):\(pin.line): `\(pin.page)` has no fence `\(pin.fence)`")
    }
    return lines.joined(separator: "\n") + "\n"
  }

  /// The conformance of the pages under `roots` (`.md` files, or directories of them), pinned
  /// by the `.scn` and `.swift` files under `pinRoots`.
  package static func report(pages roots: [String], pinRoots: [String]) -> Self {
    let pages = roots.flatMap(files(under:)).filter { $0.hasSuffix(".md") }
      .compactMap { path -> Wireframe.Page? in
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
          return nil
        }
        let page = Wireframe.parse(text, path: path)
        return page.wireframes.isEmpty ? nil : page
      }
    var uniquePages: [Wireframe.Page] = []
    for page in pages where !uniquePages.contains(where: { $0.path == page.path }) {
      uniquePages.append(page)
    }
    let pins = pinRoots.flatMap(files(under:)).flatMap(pins(in:))
    var dangling: [Dangling] = []
    var reports: [PageReport] = []
    for page in uniquePages {
      var pinnedBy = [[String]](repeating: [], count: page.wireframes.count)
      for pin in pins where normalized(pin.page) == normalized(page.path) {
        if let fence = try? page.wireframe(pin.fence) {
          let source = "\(pin.file):\(pin.line)"
          if !pinnedBy[fence.index].contains(source) {
            pinnedBy[fence.index].append(source)
          }
        } else {
          dangling.append(
            Dangling(file: pin.file, fence: pin.fence, line: pin.line, page: page.path))
        }
      }
      let fences = page.wireframes.map { wireframe in
        Fence(
          columns: wireframe.columns, id: wireframe.id, index: wireframe.index,
          line: wireframe.line, pinnedBy: pinnedBy[wireframe.index].sorted(),
          rows: wireframe.rowCount)
      }
      reports.append(
        PageReport(
          held: fences.filter { !$0.isPinned }.map { $0.id ?? String($0.index) },
          path: page.path,
          pinned: fences.filter(\.isPinned).map { $0.id ?? String($0.index) },
          status: page.status, fences: fences))
    }
    let failing = reports.contains(where: \.violates) || !dangling.isEmpty
    return Self(dangling: dangling, exitCode: failing ? 1 : 0, pages: reports)
  }

  // MARK: Finding pins

  private static func normalized(_ path: String) -> String {
    var path = path
    while path.hasPrefix("./") {
      path.removeFirst(2)
    }
    return path
  }

  /// The files under `root`, in sorted order: `root` itself when it is a file.
  private static func files(under root: String) -> [String] {
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: root, isDirectory: &isDirectory) else {
      return []
    }
    guard isDirectory.boolValue else {
      return [root]
    }
    let base = root.hasSuffix("/") ? String(root.dropLast()) : root
    let names = FileManager.default.enumerator(atPath: base)?.compactMap { $0 as? String }
    return (names ?? []).filter { !$0.hasPrefix(".") && !$0.contains("/.") }.sorted()
      .map { base + "/" + $0 }
  }

  private static func pins(in file: String) -> [Pin] {
    let isScenario = file.hasSuffix(".scn")
    guard isScenario || file.hasSuffix(".swift"),
      let text = try? String(contentsOfFile: file, encoding: .utf8)
    else {
      return []
    }
    var pins: [Pin] = []
    for (offset, line) in text.split(separator: "\n", omittingEmptySubsequences: false)
      .enumerated()
    {
      if isScenario {
        let words = line.split(separator: " ").map(String.init)
        if words.count >= 4, words[0] == "expect", words[1] == "wireframe" {
          pins.append(Pin(file: file, line: offset + 1, page: words[2], fence: words[3]))
        }
      } else if let range = line.range(of: "Wireframe.fence(") {
        let quoted = line[range.upperBound...].split(
          separator: "\"", omittingEmptySubsequences: false)
        // `"page", "fence"` splits into: before, page, separator, fence, rest.
        if quoted.count >= 4 {
          pins.append(
            Pin(
              file: file, line: offset + 1, page: String(quoted[1]),
              fence: String(quoted[3])))
        }
      }
    }
    return pins
  }
}
