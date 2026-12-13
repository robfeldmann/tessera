import Foundation
import TesseraTerminal

/// One `wireframe` fence of a design page, with the styled grid that belongs to it.
///
/// The page format is the one `docs/design.md` ("Wireframe conventions") fixes: a fence
/// headed `wireframe WxH`, optionally followed by `id=NAME` and `waits=KIND` (the kind a held
/// fence waits on to draw), and after it, optionally, a `text`
/// fence of three sections (`── chars ──`, `── style ──`, `── legend ──`) that colours it, and
/// then, optionally, a second one whose legend names attributes only: the same wireframe under
/// `NO_COLOR`. The first colour grid and the first monochrome grid after a wireframe belong to
/// it; a screen drawn with no colour is compared with the monochrome one.
/// A wireframe's identity is its page plus its `id`, or its 0-based position among the page's
/// wireframes when it has none.
package struct Wireframe: Equatable, Sendable {
  /// A styled grid: one letter under each cell, and what each letter stands for.
  package struct Styled: Equatable, Sendable {
    /// The style rows; a row shorter than its chars row leaves the rest default.
    package var rows: [String]

    /// The style words each letter stands for; the default letter, `.`, is the empty set.
    package var legend: [Character: Set<String>]

    /// Whether no legend entry names a colour: the grid of a screen drawn with no colour.
    package var isMonochrome: Bool {
      !legend.values.contains { words in
        words.contains { $0.hasPrefix("fg=") || $0.hasPrefix("bg=") }
      }
    }

    /// The style words of the cell at `row`, `column`.
    func words(row: Int, column: Int) -> Set<String> {
      guard rows.indices.contains(row) else {
        return []
      }
      let letters = Array(rows[row])
      guard letters.indices.contains(column), letters[column] != "." else {
        return []
      }
      return legend[letters[column]] ?? []
    }
  }

  /// A cell that is not what the wireframe draws.
  package struct Difference: Equatable, Sendable {
    package var row: Int
    package var column: Int
    package var message: String
    package var expected: String
    package var actual: String
  }

  /// A design page: its status, its `cells` when it is a kind page, and its wireframes in
  /// page order.
  package struct Page: Equatable, Sendable {
    package var path: String
    package var status: String?
    package var cells: String?
    package var wireframes: [Wireframe]

    /// The wireframe `reference` names, by `id` or by 0-based position.
    package func wireframe(_ reference: String) throws -> Wireframe {
      if let match = wireframes.first(where: { $0.id == reference }) {
        return match
      }
      if let position = Int(reference), wireframes.indices.contains(position) {
        return wireframes[position]
      }
      let known = wireframes.map(\.reference).joined(separator: ", ")
      throw Failure(
        message: "`\(path)` has no wireframe `\(reference)`; it has "
          + (known.isEmpty ? "none" : known))
    }
  }

  package struct Failure: Error, CustomStringConvertible {
    package var message: String
    package var description: String { message }
  }

  /// The page's path, as it was named.
  package var path: String

  /// The fence's `id=NAME`, when it has one.
  package var id: String?

  /// The kind the fence's `waits=KIND` names: the kind whose drawing the fence waits on. It is
  /// the empty string for `waits=` alone, and `nil` for a fence that waits on nothing.
  package var waits: String?

  /// The fence's 0-based position among the page's `wireframe` fences.
  package var index: Int

  /// The line of the page the fence's opening line is on, 1-based.
  package var line: Int

  package var columns: Int

  /// The rows, as written: trailing spaces are not part of a row.
  package var rows: [String]

  /// The colour and attributes, when the page has a colour grid for this wireframe.
  package var styled: Styled?

  /// The attributes alone, when the page has a monochrome grid for this wireframe.
  package var monochrome: Styled?

  /// What a fence is called in a page's reports and in a scenario: its `id`, or its position.
  package var reference: String { id ?? String(index) }

  package var rowCount: Int { rows.count }

  // MARK: Reading a page

  /// The page at `path`, resolved against `directory` and then each directory above it.
  package static func page(at path: String, from directory: String? = nil) throws -> Page
  {
    let url = try locate(path, from: directory)
    guard let text = try? String(contentsOf: url, encoding: .utf8) else {
      throw Failure(message: "`\(path)` is not a UTF-8 text file")
    }
    return parse(text, path: path)
  }

  /// The fence `reference` of the page at `path`, for a test that pins a wireframe.
  ///
  /// The path is relative to the repository root, found by walking up from `file`, the
  /// calling source file.
  package static func fence(
    _ path: String, _ reference: String, from file: StaticString = #filePath
  ) throws -> Self {
    let directory = URL(fileURLWithPath: "\(file)").deletingLastPathComponent().path
    return try page(at: path, from: directory).wireframe(reference)
  }

  static func locate(_ path: String, from directory: String?) throws -> URL {
    if path.hasPrefix("/") {
      return URL(fileURLWithPath: path)
    }
    var directory = URL(
      fileURLWithPath: directory ?? FileManager.default.currentDirectoryPath)
    while true {
      let candidate = directory.appendingPathComponent(path)
      if FileManager.default.fileExists(atPath: candidate.path) {
        return candidate
      }
      let parent = directory.deletingLastPathComponent()
      guard parent.path != directory.path else {
        throw Failure(
          message: "no design page `\(path)` found from the working directory up")
      }
      directory = parent
    }
  }

  /// Parses the text of a design page.
  package static func parse(_ text: String, path: String) -> Page {
    let lines = text.unicodeScalars.split(
      separator: "\n", omittingEmptySubsequences: false
    ).map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: "\r")) }

    var status: String?
    var cells: String?
    var start = 0
    if lines.first == "---", let end = lines.dropFirst().firstIndex(of: "---") {
      for line in lines[1..<end] {
        if line.hasPrefix("status:") {
          status = value(of: line, after: "status:")
        } else if line.hasPrefix("cells:") {
          cells = value(of: line, after: "cells:")
        }
      }
      start = end + 1
    }

    var wireframes: [Self] = []
    var offset = start
    while offset < lines.count {
      guard let fence = openFence(lines[offset]) else {
        offset += 1
        continue
      }
      var content: [String] = []
      var close = offset + 1
      while close < lines.count, !closes(lines[close], fence: fence) {
        content.append(lines[close])
        close += 1
      }
      let words = fence.info.split(separator: " ").map(String.init)
      if words.first == "wireframe" {
        let header = words.dropFirst()
        let size = header.first.flatMap { ScenarioParser.parseDimensions($0) }
        let id = header.dropFirst().first { $0.hasPrefix("id=") }
          .map { String($0.dropFirst(3)) }
        let waits = header.dropFirst().first { $0.hasPrefix("waits=") }
          .map { String($0.dropFirst(6)) }
        wireframes.append(
          Self(
            path: path, id: id, waits: waits, index: wireframes.count, line: offset + 1,
            columns: size?.0 ?? 0,
            rows: content.map(trimmedTrailing), styled: nil, monochrome: nil))
      } else if words.first == "text", !words.contains("standalone"),
        content.first == "── chars ──", !wireframes.isEmpty,
        let grid = styledGrid(content)
      {
        let last = wireframes.count - 1
        if grid.isMonochrome {
          wireframes[last].monochrome = wireframes[last].monochrome ?? grid
        } else {
          wireframes[last].styled = wireframes[last].styled ?? grid
        }
      }
      offset = close + 1
    }
    return Page(path: path, status: status, cells: cells, wireframes: wireframes)
  }

  /// A frontmatter line's value after `key`, without a trailing `#` comment.
  private static func value(of line: String, after key: String) -> String {
    line.dropFirst(key.count)
      .split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
      .trimmingCharacters(in: .whitespaces)
  }

  private static func openFence(_ line: String) -> (ticks: Int, info: String)? {
    let ticks = line.prefix { $0 == "`" }.count
    guard ticks >= 3 else {
      return nil
    }
    return (ticks, line.dropFirst(ticks).trimmingCharacters(in: .whitespaces))
  }

  private static func closes(_ line: String, fence: (ticks: Int, info: String)) -> Bool {
    let ticks = line.prefix { $0 == "`" }.count
    return ticks >= fence.ticks && line.dropFirst(ticks).allSatisfy { $0 == " " }
  }

  private static func trimmedTrailing(_ row: String) -> String {
    var row = row
    while row.last == " " { row.removeLast() }
    return row
  }

  private static func styledGrid(_ content: [String]) -> Styled? {
    guard let styleMarker = content.firstIndex(of: "── style ──"),
      let legendMarker = content.firstIndex(of: "── legend ──"),
      styleMarker < legendMarker
    else {
      return nil
    }
    var legend: [Character: Set<String>] = [".": []]
    for line in content[(legendMarker + 1)...] {
      guard let letter = line.first else { continue }
      var spec = line.dropFirst().trimmingCharacters(in: .whitespaces)
      if let divider = spec.range(of: " -- ") {
        spec = String(spec[..<divider.lowerBound])
      }
      let words = spec.split(separator: " ").map(String.init)
      legend[letter] = words == ["default"] ? [] : Set(words)
    }
    return Styled(
      rows: Array(content[(styleMarker + 1)..<legendMarker]).map(trimmedTrailing),
      legend: legend)
  }

  // MARK: Comparing with a screen

  /// The text of each display column of `row`: a wide character is its own text in its first
  /// column and empty in the one it also covers.
  static func columnTexts(of row: String) -> [String] {
    var columns: [String] = []
    for character in row {
      columns.append(String(character))
      if Cell(character: character).width == 2 {
        columns.append("")
      }
    }
    return columns
  }

  private static func trimmed(_ text: String) -> String {
    trimmedTrailing(text)
  }

  static func spell(_ words: Set<String>) -> String {
    words.isEmpty ? "default" : words.sorted().joined(separator: " ")
  }

  /// The first cell, from the screen's `column`, `row` onward, that is not what this
  /// wireframe draws, or `nil` when the region is the wireframe cell for cell.
  ///
  /// With `isWholeScreen`, every cell outside the region must also be blank. When the
  /// wireframe has a colour grid, the cells' styles must be the grid's too, which needs a
  /// screen shot under the probe theme; a screen drawn with no colour is held to the
  /// monochrome grid instead, when the wireframe has one.
  package func difference(
    from screen: ScreenGrid, column: Int, row: Int, isWholeScreen: Bool
  ) -> Difference? {
    let usesMonochrome = screen.drawsNoColor && monochrome != nil
    let styled = usesMonochrome ? monochrome : self.styled
    if styled != nil, !usesMonochrome, screen.palette == nil {
      return Difference(
        row: 0, column: 0,
        message:
          "the wireframe has a styled grid, which names roles, and the screen was not "
          + "drawn under `term colors=true theme=probe`, which tells them apart",
        expected: "(styled grid)", actual: "(no roles)")
    }
    for offset in 0..<rows.count {
      let expected = Self.columnTexts(of: rows[offset])
      let actualRow =
        screen.rows.indices.contains(row + offset) ? screen.rows[row + offset] : []
      for index in 0..<max(columns, expected.count) {
        let wanted = index < expected.count ? expected[index] : " "
        let cell =
          actualRow.indices.contains(column + index) ? actualRow[column + index] : nil
        let got = cell.map { $0.isContinuation ? "" : String($0.cell.character) } ?? " "
        if wanted != got {
          return difference(
            offset, index, screen: screen, row: row, column: column,
            message: "differs at row \(offset), column \(index)")
        }
        if let styled, let cell {
          let wantedWords = styled.words(row: offset, column: index)
          let gotWords = Set(
            ScreenGrid.style(of: cell.cell, palette: screen.palette)
              .split(separator: " ").map(String.init))
          if CellStyleSpec.canonical(wantedWords) != CellStyleSpec.canonical(gotWords) {
            return Difference(
              row: offset, column: index,
              message: "style differs at row \(offset), column \(index)",
              expected: Self.spell(wantedWords), actual: Self.spell(gotWords))
          }
        }
      }
    }
    guard isWholeScreen else {
      return nil
    }
    for (screenRow, cells) in screen.rows.enumerated() {
      for (screenColumn, cell) in cells.enumerated() {
        let inside =
          screenRow >= row && screenRow < row + rows.count
          && screenColumn >= column && screenColumn < column + columns
        if !inside, !cell.isContinuation, cell.cell.character != " " {
          return Difference(
            row: screenRow, column: screenColumn,
            message:
              "row \(screenRow), column \(screenColumn) is outside the wireframe's "
              + "\(columns)x\(rows.count) cells and is not blank",
            expected: "(blank)", actual: "|\(cell.cell.character)|")
        }
      }
    }
    return nil
  }

  private func difference(
    _ offset: Int, _ index: Int, screen: ScreenGrid, row: Int, column: Int,
    message: String
  ) -> Difference {
    let cells =
      screen.rows.indices.contains(row + offset) ? screen.rows[row + offset] : []
    var actual = ""
    for cell in cells.dropFirst(column).prefix(max(columns, 1)) where !cell.isContinuation
    {
      actual.append(cell.cell.character)
    }
    return Difference(
      row: offset, column: index, message: message,
      expected: "|\(rows[offset])|", actual: "|\(Self.trimmed(actual))|")
  }
}
