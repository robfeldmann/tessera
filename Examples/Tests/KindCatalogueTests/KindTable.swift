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

  /// Every kind page, in file-name order.
  static let entries: [Entry] = {
    var parts = #filePath.split(omittingEmptySubsequences: false) { "/\\".contains($0) }
    parts.removeLast(4)
    let directory = (parts + ["docs", "design", "kinds"]).joined(separator: "/")
    let files = (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
    return files.filter { $0.hasSuffix(".md") }.sorted().compactMap { file in
      guard
        let data = FileManager.default.contents(atPath: "\(directory)/\(file)"),
        let text = String(data: data, encoding: .utf8)
      else {
        return nil
      }
      let fields = frontmatter(text)
      guard let page = fields["page"], let wire = fields["wire"] else {
        return nil
      }
      return Entry(page: page, wire: wire, cells: fields["cells"])
    }
  }()

  /// The `cells` value of the kind named `wire`, or `nil` when no page names the kind.
  static func cells(of wire: String) -> String? {
    entries.first { $0.wire == wire }?.cells
  }

  /// The fields of `text`'s frontmatter, whatever its lines end with.
  private static func frontmatter(_ text: String) -> [String: String] {
    let lines = text.split(whereSeparator: \.isNewline)
    guard lines.first == "---" else {
      return [:]
    }
    var fields: [String: String] = [:]
    for line in lines.dropFirst() {
      if line == "---" {
        break
      }
      guard let colon = line.firstIndex(of: ":") else {
        continue
      }
      let key = line[..<colon].trimmingCharacters(in: .whitespaces)
      fields[key] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
    }
    return fields
  }
}
