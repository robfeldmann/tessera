import Foundation

/// Which wireframe fences of the design pages a scenario or a test pins.
///
/// A fence is pinned when a scenario holds `expect wireframe PAGE FENCE`, or a Swift source
/// calls `Wireframe.fence("PAGE", "FENCE")` in code, not in a comment, with PAGE the page's
/// path from the repository root and FENCE its `id` or its position. A scenario counts only
/// when it parses, and a pin names a page by the file it resolves to, so the page may be
/// given as an absolute path or from another directory. A fence nothing pins is held: it says how the
/// kind will draw, and nothing yet checks that it does. A page whose `status` is
/// `implemented` holds no fence, because it says the kind draws as its wireframes show.
package struct Conformance: Encodable, Equatable, Sendable {
  /// A wireframe fence and what pins it.
  package struct Fence: Encodable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
      case columns, id, index, line, pinnedBy, rows
    }

    package var columns: Int
    package var id: String?
    package var index: Int
    package var line: Int
    package var pinnedBy: [String]
    package var rows: Int

    /// Whether anything pins the fence.
    package var isPinned: Bool { !pinnedBy.isEmpty }

    /// The fields as the JSON form promises them: `id` is `null` for a fence without one.
    package func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: CodingKeys.self)
      try container.encode(columns, forKey: .columns)
      try container.encode(id, forKey: .id)
      try container.encode(index, forKey: .index)
      try container.encode(line, forKey: .line)
      try container.encode(pinnedBy, forKey: .pinnedBy)
      try container.encode(rows, forKey: .rows)
    }
  }

  /// One design page that has wireframe fences.
  package struct PageReport: Encodable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
      case fences, held, path, pinned, status
    }

    package var held: [String]
    package var path: String
    package var pinned: [String]
    package var status: String?
    package var fences: [Fence]

    /// Whether the page breaks the rule: `implemented` with a held fence.
    package var violates: Bool {
      status == "implemented" && !held.isEmpty
    }

    /// The fields as the JSON form promises them: `status` is `null` for a page without one.
    package func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: CodingKeys.self)
      try container.encode(fences, forKey: .fences)
      try container.encode(held, forKey: .held)
      try container.encode(path, forKey: .path)
      try container.encode(pinned, forKey: .pinned)
      try container.encode(status, forKey: .status)
    }
  }

  /// A pin that names a page in scope and no fence of it.
  package struct Dangling: Encodable, Equatable, Sendable {
    package var file: String
    package var fence: String
    package var line: Int
    package var page: String
  }

  /// A scenario under a pin root that does not parse, so its pins cannot be counted.
  package struct Unreadable: Encodable, Equatable, Sendable {
    package var file: String
    package var line: Int
    package var message: String
  }

  private struct Pin {
    var file: String
    var line: Int
    var page: String
    var fence: String
    var resolvedPage: String?
  }

  package var command = "conform"
  package var dangling: [Dangling]
  package var exitCode: Int32
  package var pages: [PageReport]
  package var unreadable: [Unreadable]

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
    for scenario in unreadable {
      lines.append(
        "FAIL \(scenario.file):\(scenario.line): the scenario does not parse, so its pins "
          + "are not counted: \(scenario.message)")
    }
    return lines.joined(separator: "\n") + "\n"
  }

  /// The conformance of the pages under `roots` (`.md` files, or directories of them), pinned
  /// by the `.swift` files under `pins` and the `.scn` files under `scenarios`, or under
  /// `pins` when `scenarios` is `nil`. A scenario parses with `knownApps` as the apps it may
  /// name.
  package static func report(
    pages roots: [String], pins pinRoot: String, scenarios: String? = nil,
    knownApps: [String]
  ) -> Self {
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
    var unreadable: [Unreadable] = []
    var pins: [Pin] = []
    for file in files(under: pinRoot) where scenarios == nil || file.hasSuffix(".swift") {
      pins += Self.pins(in: file, knownApps: knownApps, unreadable: &unreadable)
    }
    for file in scenarios.map(files(under:)) ?? [] where file.hasSuffix(".scn") {
      pins += Self.pins(in: file, knownApps: knownApps, unreadable: &unreadable)
    }
    var dangling: [Dangling] = []
    var reports: [PageReport] = []
    for page in uniquePages {
      var pinnedBy = [[String]](repeating: [], count: page.wireframes.count)
      let pageFile = canonical(page.path)
      for pin in pins where pin.resolvedPage == pageFile {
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
    let failing =
      reports.contains(where: \.violates) || !dangling.isEmpty || !unreadable.isEmpty
    return Self(
      dangling: dangling, exitCode: failing ? 1 : 0, pages: reports,
      unreadable: unreadable)
  }

  // MARK: Finding pins

  /// The file at `path`, with symbolic links and `.` and `..` resolved.
  private static func canonical(_ path: String) -> String {
    URL(fileURLWithPath: path).resolvingSymlinksInPath().path
  }

  /// The file a pin's `page` names: the page's path from the repository root, found by
  /// walking up from the pin's directory, then from the working directory.
  private static func resolve(page: String, pinFile: String) -> String? {
    let pinDirectory = URL(fileURLWithPath: pinFile).deletingLastPathComponent().path
    for directory in [pinDirectory, nil] {
      if let url = try? Wireframe.locate(page, from: directory) {
        return canonical(url.path)
      }
    }
    return nil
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

  /// The pins of one file: `expect wireframe` steps of a scenario that parses, and
  /// `Wireframe.fence` calls that are code.
  private static func pins(
    in file: String, knownApps: [String], unreadable: inout [Unreadable]
  ) -> [Pin] {
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else {
      return []
    }
    if file.hasSuffix(".scn") {
      do {
        let scenario = try ScenarioParser.parse(text, file: file, knownApps: knownApps)
        return scenario.lines.compactMap { line in
          guard case .expectWireframe(let page, let fence, _) = line.statement else {
            return nil
          }
          return Pin(
            file: file, line: line.number, page: page, fence: fence,
            resolvedPage: resolve(page: page, pinFile: file))
        }
      } catch let error as ScenarioParseError {
        unreadable.append(
          Unreadable(file: file, line: error.line, message: error.message))
        return []
      } catch {
        return []
      }
    }
    guard file.hasSuffix(".swift") else {
      return []
    }
    var pins: [Pin] = []
    for (offset, line) in text.split(separator: "\n", omittingEmptySubsequences: false)
      .enumerated()
    {
      guard let call = line.range(of: "Wireframe.fence("),
        line.range(of: "//").map({ $0.lowerBound > call.lowerBound }) ?? true
      else {
        continue
      }
      let quoted = line[call.upperBound...].split(
        separator: "\"", omittingEmptySubsequences: false)
      // `"page", "fence"` splits into: before, page, separator, fence, rest.
      if quoted.count >= 4 {
        let page = String(quoted[1])
        pins.append(
          Pin(
            file: file, line: offset + 1, page: page, fence: String(quoted[3]),
            resolvedPage: resolve(page: page, pinFile: file)))
      }
    }
    return pins
  }
}
