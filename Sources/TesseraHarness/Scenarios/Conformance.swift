import Foundation

/// Which wireframe fences of the design pages a scenario or a test pins.
///
/// A fence is pinned when a scenario holds `expect wireframe PAGE FENCE`, or a Swift source
/// calls `Wireframe.fence("PAGE", "FENCE")` in code, not in a comment, with PAGE the page's
/// path from the repository root and FENCE its `id` or its position. A scenario counts only
/// when it parses, and a pin names a page by the file it resolves to, so the page may be
/// given as an absolute path or from another directory. A fence nothing pins is held: it
/// says how the kind draws, and nothing checks that it does. A page whose `status` is
/// `implemented` holds no fence, because it says the kind draws as its wireframes show,
/// except a fence whose header says `waits=KIND`: it shows a kind that does not draw, and it
/// is reported as waiting on that kind. A hold is valid while the page `KIND.md` beside the
/// fence's page exists and says `cells: fallback` or `cells: stand-in`, and while nothing
/// pins the fence; it fails when it names no kind, a kind with no page, a kind whose page
/// says another `cells` or none, or a fence that is pinned.
package struct Conformance: Encodable, Equatable, Sendable {
  /// A wireframe fence and what pins it.
  package struct Fence: Encodable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
      case columns, id, index, line, pinnedBy, rows, waitsOn
    }

    package var columns: Int
    package var id: String?
    package var index: Int
    package var line: Int
    package var pinnedBy: [String]
    package var rows: Int

    /// The kind the fence's `waits=KIND` names, `nil` without one.
    package var waitsOn: String?

    /// What a fence is called in a report: its `id`, or its position.
    package var reference: String { id ?? String(index) }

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
      try container.encode(waitsOn, forKey: .waitsOn)
    }
  }

  /// A held fence whose hold is valid: the kind it waits on does not draw.
  package struct Waiting: Encodable, Equatable, Sendable {
    package var id: String
    package var kind: String
  }

  /// A fence whose `waits=KIND` is not valid, and why.
  package struct InvalidHold: Encodable, Equatable, Sendable {
    package var id: String
    package var message: String
  }

  /// One design page that has wireframe fences.
  package struct PageReport: Encodable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
      case fences, held, invalid, path, pinned, status, waiting
    }

    package var held: [String]
    package var invalid: [InvalidHold] = []
    package var waiting: [Waiting] = []
    package var path: String
    package var pinned: [String]
    package var status: String?
    package var fences: [Fence]

    /// The held fences nothing explains: those that wait on no valid kind.
    package var unexplained: [String] {
      let explained = Set(waiting.map(\.id)).union(invalid.map(\.id))
      return held.filter { !explained.contains($0) }
    }

    /// Whether the page breaks the rule: `implemented` with a held fence that waits on no
    /// kind, or any fence whose hold is not valid.
    package var violates: Bool {
      (status == "implemented" && !unexplained.isEmpty) || !invalid.isEmpty
    }

    /// The fields as the JSON form promises them: `status` is `null` for a page without one.
    package func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: CodingKeys.self)
      try container.encode(fences, forKey: .fences)
      try container.encode(held, forKey: .held)
      try container.encode(invalid, forKey: .invalid)
      try container.encode(path, forKey: .path)
      try container.encode(pinned, forKey: .pinned)
      try container.encode(status, forKey: .status)
      try container.encode(waiting, forKey: .waiting)
    }
  }

  /// A pin that names a page in scope and no fence of it.
  package struct Dangling: Encodable, Equatable, Sendable {
    package var file: String
    package var fence: String
    package var line: Int
    package var page: String
  }

  /// A file that cannot be read for what it holds: a page or a pin source that is not UTF-8
  /// text, whose `line` is 0, or a scenario that does not parse, so its pins cannot be
  /// counted.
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
      var summary =
        "\(page.violates ? "FAIL" : "ok  ") \(page.path) (\(status)): "
        + "\(page.pinned.count) pinned, \(page.held.count) held"
      var kinds: [String] = []
      for waiting in page.waiting where !kinds.contains(waiting.kind) {
        kinds.append(waiting.kind)
      }
      for kind in kinds {
        summary += ", \(page.waiting.filter { $0.kind == kind }.count) waiting on \(kind)"
      }
      lines.append(summary)
      for waiting in page.waiting {
        lines.append("  `\(waiting.id)` waiting on `\(waiting.kind)`")
      }
      for hold in page.invalid {
        lines.append("  held `\(hold.id)`: \(hold.message)")
      }
      if page.status == "implemented" {
        for id in page.unexplained {
          lines.append("  held `\(id)` on an `implemented` page: pin it with a scenario")
        }
      }
    }
    for pin in dangling {
      lines.append(
        "FAIL \(pin.file):\(pin.line): `\(pin.page)` has no fence `\(pin.fence)`")
    }
    for entry in unreadable {
      if entry.line == 0 {
        lines.append("FAIL \(entry.file): \(entry.message)")
      } else {
        lines.append(
          "FAIL \(entry.file):\(entry.line): the scenario does not parse, so its pins "
            + "are not counted: \(entry.message)")
      }
    }
    return lines.joined(separator: "\n") + "\n"
  }

  /// The conformance of the pages under `roots` (`.md` files, or directories of them), pinned
  /// by the `.swift` files under each of `pins` and the `.scn` files under `scenarios`, or
  /// under `pins` when `scenarios` is `nil`. A scenario parses with `knownApps` as the apps it may
  /// name.
  package static func report(
    pages roots: [String], pins pinRoots: [String], scenarios: String? = nil,
    knownApps: [String]
  ) -> Self {
    var unreadable: [Unreadable] = []
    let pages = roots.flatMap(files(under:)).filter { $0.hasSuffix(".md") }
      .compactMap { path -> Wireframe.Page? in
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
          unreadable.append(
            Unreadable(
              file: path, line: 0,
              message: "the page cannot be read as UTF-8 text, so it is not checked"))
          return nil
        }
        let page = Wireframe.parse(text, path: path)
        return page.wireframes.isEmpty ? nil : page
      }
    var uniquePages: [Wireframe.Page] = []
    for page in pages where !uniquePages.contains(where: { $0.path == page.path }) {
      uniquePages.append(page)
    }
    var pins: [Pin] = []
    var pinFiles: [String] = []
    for file in pinRoots.flatMap(files(under:))
    where scenarios == nil || file.hasSuffix(".swift") {
      pinFiles.append(file)
    }
    for file in scenarios.map(files(under:)) ?? [] where file.hasSuffix(".scn") {
      pinFiles.append(file)
    }
    var seenFiles: Set<String> = []
    for file in pinFiles where seenFiles.insert(canonical(file)).inserted {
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
          rows: wireframe.rowCount, waitsOn: wireframe.waits)
      }
      var waiting: [Waiting] = []
      var invalid: [InvalidHold] = []
      for fence in fences {
        guard let kind = fence.waitsOn else {
          continue
        }
        if let message = Self.problem(
          withHold: kind, pinned: fence.isPinned, on: page.path)
        {
          invalid.append(InvalidHold(id: fence.reference, message: message))
        } else {
          waiting.append(Waiting(id: fence.reference, kind: kind))
        }
      }
      reports.append(
        PageReport(
          held: fences.filter { !$0.isPinned }.map(\.reference),
          invalid: invalid, waiting: waiting,
          path: page.path,
          pinned: fences.filter(\.isPinned).map(\.reference),
          status: page.status, fences: fences))
    }
    let failing =
      reports.contains(where: \.violates) || !dangling.isEmpty || !unreadable.isEmpty
    return Self(
      dangling: dangling, exitCode: failing ? 1 : 0, pages: reports,
      unreadable: unreadable)
  }

  // MARK: Holds

  /// Why a fence's `waits=kind` is not a valid hold, or `nil` when it is: the page
  /// `kind.md` beside `page` must exist and say `cells: fallback` or `cells: stand-in`,
  /// and the fence must not be pinned.
  private static func problem(withHold kind: String, pinned: Bool, on page: String)
    -> String?
  {
    guard !kind.isEmpty else {
      return "`waits=` names no kind: write `waits=KIND`"
    }
    let isName = kind.allSatisfy { $0.isLowercase || $0.isNumber || $0 == "-" }
    let file = URL(fileURLWithPath: page).deletingLastPathComponent()
      .appendingPathComponent("\(kind).md")
    guard isName, let text = try? String(contentsOf: file, encoding: .utf8) else {
      return "waits on `\(kind)`, which is no kind: there is no page `\(kind).md` beside "
        + "this one"
    }
    switch Wireframe.parse(text, path: file.path).cells {
    case "fallback", "stand-in":
      break
    case "drawn":
      return "waits on `\(kind)`, which draws now: drop `waits=\(kind)` and pin the fence"
    case let cells:
      return "waits on `\(kind)`, whose page says "
        + (cells.map { "`cells: \($0)`" } ?? "no `cells:`")
        + ": a hold stands while it says `cells: fallback` or `cells: stand-in`"
    }
    if pinned {
      return "waits on `\(kind)` and is pinned: drop `waits=\(kind)`"
    }
    return nil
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
    return paths(under: base, prefix: "").sorted().map { base + "/" + $0 }
  }

  /// The files under `directory`, as paths from it joined by `/` on every platform, with
  /// hidden entries left out.
  private static func paths(under directory: String, prefix: String) -> [String] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
    var paths: [String] = []
    for name in names where !name.hasPrefix(".") {
      let path = "\(directory)/\(name)"
      var isDirectory: ObjCBool = false
      guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
        continue
      }
      if isDirectory.boolValue {
        paths += Self.paths(under: path, prefix: "\(prefix)\(name)/")
      } else {
        paths.append(prefix + name)
      }
    }
    return paths
  }

  /// The pins of one file: `expect wireframe` steps of a scenario that parses, and
  /// `Wireframe.fence` calls that are code.
  private static func pins(
    in file: String, knownApps: [String], unreadable: inout [Unreadable]
  ) -> [Pin] {
    guard file.hasSuffix(".scn") || file.hasSuffix(".swift") else {
      return []
    }
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else {
      unreadable.append(
        Unreadable(
          file: file, line: 0,
          message: "the file cannot be read as UTF-8 text, so its pins are not counted"))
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
    return FenceCallScanner.calls(in: text).map { call in
      Pin(
        file: file, line: call.line, page: call.page, fence: call.fence,
        resolvedPage: resolve(page: call.page, pinFile: file))
    }
  }
}
