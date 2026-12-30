import Foundation

/// The kind table: each kind page in `docs/design/kinds/`, read from its frontmatter.
enum KindTable {
  /// One kind page's frontmatter fields the tests use.
  struct Entry {
    /// The catalogue page the kind is shown on.
    var page: String
    /// The kind's wire name.
    var wire: String
    /// How the kind draws: `drawn` in its own cells, or `fallback` in a box.
    var cells: String?
  }

  /// Every kind the pages record, in file-name order.
  static let entries: [Entry] = {
    var parts = #filePath.split(omittingEmptySubsequences: false) { "/\\".contains($0) }
    parts.removeLast(4)
    let directory = (parts + ["docs", "design", "kinds"]).joined(separator: "/")
    let files = (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
    return files.filter { $0.hasSuffix(".md") }.sorted().flatMap { file -> [Entry] in
      guard
        let data = FileManager.default.contents(atPath: "\(directory)/\(file)"),
        let text = String(data: data, encoding: .utf8)
      else {
        return []
      }
      let fields = frontmatter(text)
      guard let page = fields["page"], let wires = fields["wire"] else {
        return []
      }
      return wires.split(separator: " ").map { wire in
        Entry(page: page, wire: String(wire), cells: fields["cells"])
      }
    }
  }()

  /// The `cells` value of the kind named `wire`, or `nil` when no page names the kind.
  static func cells(of wire: String) -> String? {
    entries.first { $0.wire == wire }?.cells
  }

  /// The fields of `text`'s frontmatter, whatever its lines end with. A block of `- name`
  /// lines is its names joined by spaces.
  private static func frontmatter(_ text: String) -> [String: String] {
    let lines = text.split(whereSeparator: \.isNewline)
    guard lines.first == "---" else {
      return [:]
    }
    var fields: [String: String] = [:]
    var key = ""
    for line in lines.dropFirst() {
      if line == "---" {
        break
      }
      if line.hasPrefix("- ") {
        fields[key] = [fields[key] ?? "", String(line.dropFirst(2))]
          .filter { !$0.isEmpty }.joined(separator: " ")
        continue
      }
      guard let colon = line.firstIndex(of: ":") else {
        continue
      }
      key = line[..<colon].trimmingCharacters(in: .whitespaces)
      fields[key] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
    }
    return fields
  }
}
